import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'api_cache.dart';
import 'mem_cache.dart';
import 'local_storage_service.dart';
import 'offline_queue.dart';
import 'push_service.dart';

/// Outcome of a token-refresh attempt. Lets callers distinguish a dead
/// session (→ route to /login) from a transient network failure (→ serve
/// cache / stay put), instead of lumping both into a misleading "offline".
enum TokenStatus { ok, expired, networkError }

class AuthService {
  static const String baseUrl = ApiConfig.baseUrl;

  // Single-flight guard for token refresh. Supabase rotates refresh
  // tokens on each use, so concurrent refreshes race — one rotation
  // invalidates the others and the user ends up silently logged out.
  // Every caller awaits the same in-flight Completer.
  static Completer<TokenStatus>? _refreshInFlight;

  /// Fires (value=true) when the session is genuinely gone — i.e. a refresh
  /// was attempted and the server REJECTED the refresh token (expired /
  /// revoked), as opposed to a transient network failure. The app listens
  /// and routes to /login, instead of showing a misleading "offline" state
  /// that forced a manual log-out/log-in. Reset on a successful login.
  static final ValueNotifier<bool> sessionExpired = ValueNotifier<bool>(false);

  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  static Future<Map<String, dynamic>> register(
    String email,
    String password,
    String fullName,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ref = prefs.getString('pending_referral_code');

      final body = <String, dynamic>{
        'email': email,
        'password': password,
        'full_name': fullName,
      };
      if (ref != null && ref.trim().isNotEmpty) {
        body['ref'] = ref.trim();
      }

      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        // Clear the pending referral code so it isn't reused next signup
        await prefs.remove('pending_referral_code');
        return {'success': true, 'data': data};
      }
      return {'success': false, 'message': data['detail'] ?? 'Registration failed'};
    } catch (e) {
      return {'success': false, 'message': 'Connection error. Please try again.'};
    }
  }

  static Future<Map<String, dynamic>> login(
    String email,
    String password, {
    bool rememberMe = true,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final prefs = await SharedPreferences.getInstance();
        final previousUserId = prefs.getString('user_id');
        final newUserId = data['user']['id'];
        if (previousUserId != null && previousUserId != newUserId) {
          await _clearAccountData();
        }
        await prefs.setString('access_token', data['access_token']);
        await prefs.setString('refresh_token', data['refresh_token']);
        await prefs.setInt(
            'refresh_token_saved_at', DateTime.now().millisecondsSinceEpoch);
        await prefs.setString('user_id', data['user']['id']);
        await prefs.setString('full_name', data['user']['full_name']);
        await prefs.setString('user_email', data['user']['email']);
        // Remember-me drives the auto-redirect on app start. When false,
        // the user will land on /login again next visit even though the
        // token is still in storage — same as a session-only login.
        await prefs.setBool('remember_me', rememberMe);
        // Fresh session — clear any stale "session expired" signal.
        sessionExpired.value = false;
        return {'success': true, 'data': data};
      }
      return {'success': false, 'message': data['detail'] ?? 'Invalid email or password'};
    } catch (e) {
      return {'success': false, 'message': 'Connection error. Please try again.'};
    }
  }

  /// Force-refresh the Supabase session, reporting WHY it failed so callers
  /// can tell "session expired → go to login" apart from "offline → serve
  /// cache". Concurrent callers share one in-flight refresh.
  static Future<TokenStatus> _refreshStatus() async {
    final pending = _refreshInFlight;
    if (pending != null) return pending.future;
    final completer = Completer<TokenStatus>();
    _refreshInFlight = completer;
    try {
      final status = await _attemptRefresh();
      completer.complete(status);
      return status;
    } finally {
      _refreshInFlight = null;
    }
  }

  /// One refresh HTTP round-trip, with a single retry on an apparent
  /// rejection. This is a false-logout guard, not a security relaxation:
  /// Supabase rotates the refresh token on every use but honors a short
  /// reuse-interval grace period, so presenting the same token again
  /// shortly after succeeds instead of erroring — which is exactly what
  /// covers two real races we hit in practice: (a) our own earlier refresh
  /// succeeded server-side but the HTTP response never reached the app
  /// (backgrounded mid-request, dropped connection), and (b) another
  /// browser tab rotated the same token a moment ago (web's
  /// SharedPreferences is plain localStorage — tabs share it, but nothing
  /// coordinates who refreshes). Either way the token on disk is still
  /// "the last one we know about", so retrying it is safe and correct; a
  /// genuinely dead session just fails the same way twice, one extra
  /// round-trip before we log the user out.
  static Future<TokenStatus> _attemptRefresh({bool isRetry = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refresh_token');
    if (refreshToken == null || refreshToken.isEmpty) {
      debugPrint('[Auth] refresh: no stored refresh_token, isRetry=$isRetry');
      return TokenStatus.expired;
    }
    // Diagnostic only: age of the stored refresh_token, to tell "server
    // rejected a fresh token" apart from "we've been carrying a stale,
    // already-rotated token for a while" when a failure is investigated.
    final savedAtMs = prefs.getInt('refresh_token_saved_at');
    final ageSec = savedAtMs == null
        ? null
        : ((DateTime.now().millisecondsSinceEpoch - savedAtMs) / 1000).round();
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/refresh'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      ).timeout(const Duration(seconds: 10));
      debugPrint('[Auth] refresh: HTTP ${response.statusCode}, '
          'isRetry=$isRetry, storedTokenAgeSec=$ageSec');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await prefs.setString('access_token', data['access_token']);
        await prefs.setString('refresh_token', data['refresh_token']);
        await prefs.setInt(
            'refresh_token_saved_at', DateTime.now().millisecondsSinceEpoch);
        return TokenStatus.ok;
      }
      // Distinguish a genuinely rejected refresh token (dead session) from
      // a transient server error. Only the former should bounce the user to
      // login; a 5xx/429 blip just means "try later" → treat as offline.
      final code = response.statusCode;
      if (code != 400 && code != 401 && code != 403) {
        debugPrint('[Auth] refresh: treating ${response.statusCode} as '
            'networkError (not 400/401/403)');
        return TokenStatus.networkError;
      }
      if (!isRetry) {
        await Future.delayed(const Duration(milliseconds: 1500));
        return _attemptRefresh(isRetry: true);
      }
      debugPrint('[Auth] refresh: EXPIRED after retry, HTTP $code, '
          'storedTokenAgeSec=$ageSec → routing to /login');
      return TokenStatus.expired;
    } catch (e) {
      // Couldn't reach the server (timeout / no network) → NOT expired,
      // just offline. Caller should serve cache, never route to login.
      debugPrint('[Auth] refresh: exception "$e", isRetry=$isRetry → '
          'treating as networkError');
      return TokenStatus.networkError;
    }
  }

  /// Back-compat boolean wrapper (true only on a successful refresh).
  static Future<bool> refreshToken() async =>
      (await _refreshStatus()) == TokenStatus.ok;

  /// Ensure we hold a usable access token, refreshing if it's missing or
  /// within five minutes of expiry. The network refresh runs on its OWN
  /// budget — callers MUST invoke this OUTSIDE any short data-call timeout
  /// (e.g. before [ApiCache.read]) so a slow refresh never trips the offline
  /// detector. Returns the refresh outcome.
  static Future<TokenStatus> ensureFreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) return _refreshStatus();
    try {
      final parts = token.split('.');
      if (parts.length != 3) return _refreshStatus();
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      ) as Map<String, dynamic>;
      final exp = payload['exp'];
      if (exp is! int) return _refreshStatus();
      final expiresAt =
          DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true);
      final remaining =
          expiresAt.difference(DateTime.now().toUtc()).inSeconds;
      if (remaining < 300) return _refreshStatus();
      return TokenStatus.ok;
    } catch (_) {
      return _refreshStatus();
    }
  }

  /// Back-compat boolean wrapper used by existing call sites.
  static Future<bool> refreshTokenIfNeeded() async =>
      (await ensureFreshToken()) == TokenStatus.ok;

  static Future<Map<String, dynamic>> resetPassword(String email) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/reset-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'message': data['detail'] ?? 'Error sending reset email'};
    } catch (e) {
      return {'success': false, 'message': 'Connection error. Please try again.'};
    }
  }

  static Future<Map<String, dynamic>> changePassword(
    String currentPassword,
    String newPassword, {
    bool isNl = true,
  }) async {
    try {
      await refreshTokenIfNeeded();
      final token = await _getToken();
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/change-password'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'current_password': currentPassword,
          'new_password': newPassword,
        }),
      );
      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {
        'success': false,
        'message': _accountErrorMessage(response, isNl,
            fallback: isNl
                ? 'Wachtwoord wijzigen mislukt'
                : 'Failed to change password'),
      };
    } catch (e) {
      return {
        'success': false,
        'message': isNl
            ? 'Verbindingsfout. Probeer het opnieuw.'
            : 'Connection error. Please try again.',
      };
    }
  }

  static Future<Map<String, dynamic>> deleteAccount(
    String currentPassword, {
    bool isNl = true,
  }) async {
    try {
      await refreshTokenIfNeeded();
      final token = await _getToken();
      final response = await http.delete(
        Uri.parse('$baseUrl/api/v1/auth/delete-account'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'current_password': currentPassword}),
      );
      if (response.statusCode == 200) {
        try {
          await logout();
        } catch (_) {}
        return {'success': true};
      }
      return {
        'success': false,
        'message': _accountErrorMessage(response, isNl,
            fallback: isNl
                ? 'Account verwijderen mislukt'
                : 'Failed to delete account'),
      };
    } catch (e) {
      return {
        'success': false,
        'message': isNl
            ? 'Verbindingsfout. Probeer het opnieuw.'
            : 'Connection error. Please try again.',
      };
    }
  }

  static String _accountErrorMessage(
    http.Response response,
    bool isNl, {
    required String fallback,
  }) {
    dynamic detail;
    try {
      final body = jsonDecode(response.body);
      if (body is Map) detail = body['detail'];
    } catch (_) {}
    if (response.statusCode == 401 && detail == 'Current password is incorrect') {
      return isNl
          ? 'Huidig wachtwoord is onjuist'
          : 'Current password is incorrect';
    }
    if (response.statusCode == 401) {
      return isNl
          ? 'Je sessie is verlopen. Log opnieuw in.'
          : 'Your session has expired. Please log in again.';
    }
    if (response.statusCode == 429) {
      return isNl
          ? 'Te veel pogingen. Probeer het later opnieuw.'
          : 'Too many attempts. Please try again later.';
    }
    if (detail is String && detail.isNotEmpty) return detail;
    return fallback;
  }

  // Device-level preferences that must survive a logout. These aren't
  // tied to the account/session — wiping them on logout is what made the
  // welcome tour re-appear after every re-login (has_seen_walkthrough got
  // cleared) and reset the user's theme/language.
  static const List<String> _devicePrefKeys = [
    'theme',
    'language',
    'walkthrough_seen_version',
    'has_seen_walkthrough', // legacy key, preserved for migration
    'accountant_portal_lang',
  ];

  static Future<void> _clearAccountData() async {
    await ApiCache.clearAll();
    MemCache.clearAll();
    // Persistent Hive cache too — never leave one user's financial
    // data accessible to the next person who opens the app.
    await LocalStorageService.clearAll();
    await OfflineQueue.clear();
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    // Best-effort and time-boxed: a dead network or an already-expired
    // session must never keep the user from logging out.
    await Future.wait([
      PushService.unregisterFromBackend()
          .timeout(const Duration(seconds: 8), onTimeout: () {}),
      _revokeServerSession(prefs.getString('access_token')),
    ]);
    await _clearAccountData();
    // Snapshot the device-level prefs, clear everything (tokens, user
    // info, cached per-account flags), then restore the device prefs.
    final preserved = <String, Object>{};
    for (final key in _devicePrefKeys) {
      final value = prefs.get(key);
      if (value != null) preserved[key] = value;
    }
    await prefs.clear();
    for (final entry in preserved.entries) {
      final v = entry.value;
      if (v is String) {
        await prefs.setString(entry.key, v);
      } else if (v is bool) {
        await prefs.setBool(entry.key, v);
      } else if (v is int) {
        await prefs.setInt(entry.key, v);
      } else if (v is double) {
        await prefs.setDouble(entry.key, v);
      }
    }
  }

  static Future<void> _revokeServerSession(String? accessToken) async {
    if (accessToken == null || accessToken.isEmpty) return;
    try {
      await http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/logout'),
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token') != null;
  }
}
