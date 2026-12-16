import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../services/api_config.dart';
import '../theme.dart';

/// Web pricing chooser. Opened by the native app's paywall modal in an
/// in-app web view at `https://www.bigdogg.nl/#/pricing?email=…&token=…`.
///
/// The `token` query parameter carries the user's Supabase access token
/// so the backend can identify them without a separate web login. We
/// keep it in memory only (no localStorage / no Shared­Preferences) —
/// after the user picks a plan we POST to /checkout and redirect the
/// window to Stripe Checkout.
class PricingScreen extends StatefulWidget {
  const PricingScreen({super.key});

  @override
  State<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends State<PricingScreen> {
  String? _token;
  String? _email;
  String? _busyPlan;
  String? _error;
  bool _isNl = true;

  String t(String nl, String en) => _isNl ? nl : en;

  @override
  void initState() {
    super.initState();
    // Pull token + email out of the URL right away. Both are optional —
    // organic visitors without a token still see the cards but get
    // bounced to /register instead of straight checkout.
    final state = GoRouterState.of(context);
    _token = state.uri.queryParameters['token'];
    _email = state.uri.queryParameters['email'];
    final lang = state.uri.queryParameters['lang'];
    if (lang == 'en') _isNl = false;
  }

  Future<void> _onPlanTapped(String plan) async {
    // Without a token we can't call /checkout — route the user through
    // signup, preserving their plan choice so the register screen can
    // chain back here.
    if (_token == null || _token!.isEmpty) {
      context.go('/register?plan=$plan'
          '${(_email ?? '').isNotEmpty ? '&email=${Uri.encodeQueryComponent(_email!)}' : ''}');
      return;
    }

    setState(() {
      _busyPlan = plan;
      _error = null;
    });
    try {
      final resp = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/v1/subscription/checkout'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'plan': plan,
          if ((_email ?? '').isNotEmpty) 'email': _email,
        }),
      );
      final data = jsonDecode(resp.body);
      if (resp.statusCode != 200) {
        setState(() {
          _busyPlan = null;
          _error = (data is Map ? data['detail']?.toString() : null) ??
              t('Er ging iets mis. Probeer het opnieuw.',
                  'Something went wrong. Please try again.');
        });
        return;
      }
      // Monthly / yearly: redirect the current window to Stripe Checkout.
      final url = data['checkout_url']?.toString();
      if (url == null || url.isEmpty) {
        setState(() {
          _busyPlan = null;
          _error = t('Geen checkout link ontvangen.',
              'No checkout link received.');
        });
        return;
      }
      await _navigateExternal(url);
    } catch (e) {
      setState(() {
        _busyPlan = null;
        _error = t('Verbindingsfout. Controleer je internet.',
            'Connection error. Check your internet.');
      });
    }
  }

  Future<void> _navigateExternal(String url) async {
    final uri = Uri.parse(url);
    if (kIsWeb) {
      // Replace the current window so the user lands on Stripe inside
      // the same webview — keeps the in-app browser experience clean.
      await launchUrl(uri, webOnlyWindowName: '_self');
    } else {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 900;

    return Scaffold(
      backgroundColor: BigDoggTheme.lightBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
              horizontal: isWide ? 48 : 20, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_token == null || _token!.isEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => context.go('/'),
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: Text(t('Terug naar bigdogg.nl',
                            'Back to bigdogg.nl')),
                      ),
                    ),
                  _header(),
                  const SizedBox(height: 32),
                  _cards(isWide),
                  if (_token == null || _token!.isEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      t(
                          'Nieuw bij BigDogg? Je begint met 30 dagen gratis, zonder creditcard. De proef stopt vanzelf; je kiest zelf of en wanneer je een abonnement neemt.',
                          'New to BigDogg? You start with 30 days free, no credit card. The trial ends by itself; you decide if and when to subscribe.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 14,
                          color: BigDoggTheme.lightTextSecondary,
                          height: 1.5),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: BigDoggTheme.errorBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: BigDoggTheme.error.withOpacity(0.4)),
                      ),
                      child: Text(_error!,
                          style: const TextStyle(
                              color: BigDoggTheme.error,
                              fontWeight: FontWeight.w600)),
                    ),
                  ],
                  const SizedBox(height: 40),
                  Center(
                    child: Text(
                      t(
                          'Betalingen verlopen veilig via Stripe · iDEAL & creditcard',
                          'Payments securely via Stripe · iDEAL & credit card'),
                      style: const TextStyle(
                          color: BigDoggTheme.lightTextHint, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Image.asset('assets/images/logo.png', width: 56, height: 56),
        const SizedBox(height: 12),
        Text(
          t('Kies je BigDogg plan', 'Choose your BigDogg plan'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            color: BigDoggTheme.teal800,
            letterSpacing: -0.6,
            fontFamily: 'PlusJakartaSans',
          ),
        ),
        const SizedBox(height: 10),
        Text(
          t(
            'Eén plan, alles inbegrepen. Prijzen incl. btw.',
            'One plan, everything included. Prices incl. VAT.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 15,
              color: BigDoggTheme.lightTextSecondary,
              height: 1.5),
        ),
      ],
    );
  }

  Widget _cards(bool isWide) {
    final monthly = _planCard(
      plan: 'monthly',
      title: t('Maandelijks', 'Monthly'),
      priceLine: '€11,99',
      priceSub: t('/ maand incl. btw', '/ month incl. VAT'),
      tagline: t('€9,91 excl. btw · maandelijks opzegbaar',
          '€9.91 excl. VAT · cancel monthly'),
      bullets: [
        t('Onbeperkt facturen en offertes', 'Unlimited invoices and quotes'),
        t('AI-factuurassistent', 'AI invoice assistant'),
        t('Jaarrapport met tips voor aftrekposten',
            'Annual report with deduction tips'),
        t('Btw-overzicht per kwartaal', 'Quarterly VAT overview'),
        t('Oude facturen importeren als pdf', 'Import old invoices as PDF'),
      ],
      ctaLabel: t('Start maandelijks', 'Start monthly'),
      highlight: false,
    );
    final yearly = _planCard(
      plan: 'yearly',
      title: t('Jaarlijks', 'Yearly'),
      priceLine: '€119,88',
      priceSub: t('/ jaar incl. btw', '/ year incl. VAT'),
      tagline: t('€9,99 per maand bij jaarbetaling · Bespaar €24 per jaar',
          '€9.99 a month billed yearly · Save €24 a year'),
      bullets: [
        t('Alles van Maandelijks', 'Everything in Monthly'),
        t('€99,07 per jaar excl. btw (€8,26 per maand)',
            '€99.07 a year excl. VAT (€8.26 a month)'),
        t('Eén keer per jaar vooruit betalen',
            'One payment a year, in advance'),
      ],
      ctaLabel: t('Start jaarlijks', 'Start yearly'),
      highlight: true,
    );

    if (isWide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: monthly),
            const SizedBox(width: 16),
            Expanded(child: yearly),
          ],
        ),
      );
    }
    return Column(
      children: [
        monthly,
        const SizedBox(height: 16),
        yearly,
      ],
    );
  }

  Widget _planCard({
    required String plan,
    required String title,
    required String priceLine,
    required String priceSub,
    required String tagline,
    required List<String> bullets,
    required String ctaLabel,
    required bool highlight,
  }) {
    final busy = _busyPlan == plan;
    final disabled = _busyPlan != null && !busy;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: highlight ? BigDoggTheme.teal800 : BigDoggTheme.lightSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: highlight
              ? BigDoggTheme.teal800
              : BigDoggTheme.lightBorder,
        ),
        boxShadow: highlight
            ? [
                BoxShadow(
                  color: BigDoggTheme.teal800.withOpacity(0.25),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ]
            : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (highlight) ...[
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: BigDoggTheme.gold500,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                t('AANBEVOLEN', 'RECOMMENDED'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 1,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: highlight ? Colors.white : BigDoggTheme.teal800,
              fontFamily: 'PlusJakartaSans',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                priceLine,
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w800,
                  color: highlight ? Colors.white : BigDoggTheme.teal800,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  priceSub,
                  style: TextStyle(
                    fontSize: 14,
                    color: highlight
                        ? Colors.white70
                        : BigDoggTheme.lightTextSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            tagline,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: highlight
                  ? BigDoggTheme.gold400
                  : BigDoggTheme.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 18),
          ...bullets.map((b) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(Icons.check_circle_outline,
                          size: 16,
                          color: highlight
                              ? BigDoggTheme.gold400
                              : BigDoggTheme.success),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        b,
                        style: TextStyle(
                          fontSize: 14,
                          color: highlight
                              ? Colors.white
                              : BigDoggTheme.lightTextPrimary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              )),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: disabled ? null : () => _onPlanTapped(plan),
              style: ElevatedButton.styleFrom(
                backgroundColor: highlight
                    ? BigDoggTheme.gold500
                    : BigDoggTheme.teal800,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(
                    fontFamily: BigDoggTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w700),
              ),
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Text(ctaLabel),
            ),
          ),
        ],
      ),
    );
  }

}
