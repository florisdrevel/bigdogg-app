import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'web_io.dart';

/// Single shared "download → in-app loading screen → open" flow used by EVERY
/// PDF download button in the app (invoices, quotes, VAT report, annual report).
///
/// Native (Android/iOS): show an in-app loading dialog, download the PDF bytes,
/// then hand them to the system viewer / share sheet (via [downloadBytes] →
/// Printing.sharePdf) — instead of kicking the user out to a blank browser tab.
/// Web: open in a new browser tab, which is the expected download UX there.
///
/// `url` is the bare PDF endpoint; the account JWT never goes in the URL.
/// Native sends it as an Authorization header. A browser tab can't send
/// headers, so web exchanges it for a short-lived download token bound to
/// `scope` (must match the backend route, e.g. `invoice_pdf:<id>`).
/// 90s timeout covers slow generation (e.g. AI tax tips on the annual report).
Future<void> openPdfInApp(
  BuildContext context, {
  required String url,
  required String scope,
  required String filename,
  required bool isNl,
}) async {
  if (kIsWeb) {
    final pending = isStandaloneWebApp() ? null : openPendingWindow();
    final target = await _signedDownloadUrl(url, scope);
    if (target == null) {
      pending?.close();
      if (context.mounted) _error(context, isNl);
      return;
    }
    if (pending != null && pending.navigate(target)) return;
    pending?.close();
    final uri = Uri.parse(target);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else if (context.mounted) {
        _error(context, isNl);
      }
    } catch (_) {
      if (context.mounted) _error(context, isNl);
    }
    return;
  }

  _showLoadingDialog(context, isNl);
  try {
    final token = await _accessToken();
    final resp = await http.get(
      Uri.parse(url),
      headers: {
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 90));
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
      await openPdfFile(filename, resp.bodyBytes);
    } else if (context.mounted) {
      _error(context, isNl);
    }
  } catch (_) {
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    if (context.mounted) _error(context, isNl);
  }
}

Future<String?> _accessToken() async {
  await AuthService.refreshTokenIfNeeded();
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('access_token');
}

Future<String?> _signedDownloadUrl(String url, String scope) async {
  try {
    final token = await _accessToken();
    if (token == null || token.isEmpty) return null;
    final resp = await http
        .post(
          Uri.parse('${ApiConfig.baseUrl}/api/v1/downloads/token'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'scope': scope}),
        )
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) return null;
    final dt = (jsonDecode(resp.body) as Map<String, dynamic>)['token'];
    if (dt is! String || dt.isEmpty) return null;
    return withQueryParam(url, 'dt', dt);
  } catch (_) {
    return null;
  }
}

String withQueryParam(String url, String key, String value) {
  final uri = Uri.parse(url);
  return uri.replace(
    queryParameters: {...uri.queryParameters, key: value},
  ).toString();
}

void _showLoadingDialog(BuildContext context, bool isNl) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor:
                    AlwaysStoppedAnimation<Color>(BigDoggTheme.teal800),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isNl ? 'PDF wordt voorbereid…' : 'Preparing your PDF…',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: BigDoggTheme.teal800,
                  fontFamily: 'PlusJakartaSans'),
            ),
            const SizedBox(height: 8),
            Text(
              isNl
                  ? 'Even geduld — de PDF opent zo automatisch.'
                  : 'One moment — the PDF will open automatically.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey[600], height: 1.45),
            ),
          ],
        ),
      ),
    ),
  );
}

void _error(BuildContext context, bool isNl) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(isNl ? 'Kan PDF niet openen' : 'Could not open PDF'),
    backgroundColor: BigDoggTheme.error,
  ));
}
