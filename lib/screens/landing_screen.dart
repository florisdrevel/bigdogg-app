import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme.dart';
import '../services/support_service.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  bool _isNl = true;

  // Anchors for the hero's "Bekijk hoe het werkt" link and the nav links.
  final GlobalKey _featuresKey = GlobalKey();
  final GlobalKey _pricingKey = GlobalKey();
  final GlobalKey _compareKey = GlobalKey();

  String t(String nl, String en) => _isNl ? nl : en;

  // ─── Layout ─────────────────────────────────────────────────────
  // Every section is a full-width band whose content sits in one shared
  // inner container, so the trust strip, pricing and final CTA no longer
  // float as narrower boxes on the page background.
  static const double _maxContentWidth = 1120;
  static const String _font = BigDoggTheme.fontFamily;

  Widget _band({
    required bool isWide,
    required Widget child,
    Color? color,
    Gradient? gradient,
    Border? border,
    double vertical = 64,
    Key? key,
  }) {
    return Container(
      key: key,
      width: double.infinity,
      decoration:
          BoxDecoration(color: color, gradient: gradient, border: border),
      padding:
          EdgeInsets.symmetric(horizontal: isWide ? 48 : 16, vertical: vertical),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxContentWidth),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }

  /// Button label style. Always sets the brand font: a `textStyle` passed to
  /// `styleFrom` replaces the theme's (which carries the font), so without
  /// it buttons render in Roboto on web.
  TextStyle _btnText(double size, {FontWeight weight = FontWeight.w700}) =>
      TextStyle(fontFamily: _font, fontSize: size, fontWeight: weight);

  Widget _sectionTitle(String title, String? subtitle, bool isWide,
      {Color color = BigDoggTheme.teal800}) {
    return Column(
      children: [
        Text(
          title,
          style: TextStyle(
              fontSize: isWide ? 30 : 24,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -0.5),
          textAlign: TextAlign.center,
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
                fontSize: 15,
                color: BigDoggTheme.lightTextSecondary,
                height: 1.5),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  // ─── Hero / CTA background gradient ─────────────────────────────
  // Decided: keep the hand-picked mint→cream tints (#F0FDFA → #FFFBEB) to match
  // the live bigdogg.nl look. These intentionally sit outside theme.dart.
  // Flip to `true` only if we later want the on-token teal100 → lightBg ramp.
  static const bool _useOnTokenHeroGradient = false;

  LinearGradient get _heroGradient => _useOnTokenHeroGradient
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BigDoggTheme.teal100, BigDoggTheme.lightBg],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF0FDFA), Color(0xFFFFFBEB)],
        );

  void _scrollTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
      alignment: 0.02,
    );
  }

  void _scrollToFeatures() => _scrollTo(_featuresKey);

  Future<void> _openUrl(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {/* best effort */}
  }

  Uri get _privacyUri => kIsWeb
      ? Uri.base.resolve('/privacy.html')
      : Uri.parse('https://bigdogg.nl/privacy.html');

  // ─── Shared CTAs ────────────────────────────────────────────────
  // One accent action repeated down the page. Teal-filled / white text:
  // strong, accessible contrast and on-brand. Gold stays the highlight accent.
  // Primary and ghost buttons share one fixed height so they line up.
  static const double _ctaHeight = 56;

  Widget _primaryCta(String label,
      {bool large = false, bool fullWidth = false}) {
    final btn = ElevatedButton(
      onPressed: () => context.go('/register'),
      style: ElevatedButton.styleFrom(
        backgroundColor: BigDoggTheme.teal800,
        foregroundColor: Colors.white,
        minimumSize: Size(0, large ? _ctaHeight : 48),
        padding: EdgeInsets.symmetric(horizontal: large ? 28 : 24),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(large ? 12 : 10)),
        textStyle: _btnText(large ? 16 : 15),
        elevation: large ? 3 : 1,
      ),
      child: Text(label),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }

  Widget _ghostCta(String label, VoidCallback onPressed,
      {bool fullWidth = false}) {
    final btn = OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: BigDoggTheme.teal800,
        side: const BorderSide(color: BigDoggTheme.teal800, width: 1.5),
        minimumSize: const Size(0, _ctaHeight),
        padding: const EdgeInsets.symmetric(horizontal: 28),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: _btnText(16, weight: FontWeight.w600),
      ),
      child: Text(label),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth > 800;

    return Scaffold(
      backgroundColor: BigDoggTheme.lightBg,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildNav(isWide, screenWidth),
            _buildHero(isWide),
            _buildTrustStrip(isWide),
            _buildValueBand(isWide),
            _buildFeatures(isWide),
            _buildSwitching(isWide),
            _buildSupportCallout(isWide),
            if (kIsWeb) _buildPricing(isWide),
            if (kIsWeb) _buildComparison(isWide),
            _buildFinalCta(isWide),
            _buildAppStoreSection(isWide),
            _buildFooter(isWide),
          ],
        ),
      ),
    );
  }

  // ─── Nav ────────────────────────────────────────────────────────
  Widget _navLink(String label, VoidCallback onPressed, {bool compact = false}) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label,
          style: TextStyle(
              fontFamily: _font,
              color: BigDoggTheme.teal800,
              fontWeight: FontWeight.w600,
              fontSize: compact ? 12.5 : 13)),
    );
  }

  Widget _buildNav(bool isWide, double screenWidth) {
    // "Prijzen" stays visible on phones; only on very narrow screens is it
    // dropped so the bar never overflows.
    final showMobilePricing = kIsWeb && screenWidth >= 350;
    return _band(
      isWide: isWide,
      vertical: 10,
      color: BigDoggTheme.lightSurface,
      border: Border(bottom: BorderSide(color: BigDoggTheme.lightBorder)),
      child: Row(
        children: [
          Image.asset('assets/images/logo.png',
              width: isWide ? 72 : 52, height: isWide ? 72 : 52),
          const Spacer(),
          _langToggle(),
          const SizedBox(width: 8),
          if (isWide) ...[
            if (kIsWeb) ...[
              _navLink(t('Prijzen', 'Pricing'), () => _scrollTo(_pricingKey)),
              _navLink(t('Vergelijken', 'Compare'),
                  () => _scrollTo(_compareKey)),
            ],
            _navLink(t('Inloggen', 'Sign in'), () => context.go('/login')),
            const SizedBox(width: 4),
          ] else ...[
            if (showMobilePricing)
              _navLink(t('Prijzen', 'Pricing'), () => _scrollTo(_pricingKey),
                  compact: true),
            IconButton(
              onPressed: () => context.go('/login'),
              icon: const Icon(Icons.login_rounded,
                  color: BigDoggTheme.teal800, size: 20),
              tooltip: t('Inloggen', 'Sign in'),
              padding: const EdgeInsets.all(6),
              constraints:
                  const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
            const SizedBox(width: 4),
          ],
          ElevatedButton(
            onPressed: () => context.go('/register'),
            style: ElevatedButton.styleFrom(
              backgroundColor: BigDoggTheme.teal800,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 40),
              padding: EdgeInsets.symmetric(horizontal: isWide ? 20 : 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              textStyle: _btnText(isWide ? 13 : 12.5),
              elevation: 0,
            ),
            child: Text(t('Start gratis', 'Start free')),
          ),
        ],
      ),
    );
  }

  Widget _langToggle() {
    return GestureDetector(
      onTap: () => setState(() => _isNl = !_isNl),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: BigDoggTheme.gold500.withOpacity(0.12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: BigDoggTheme.gold500.withOpacity(0.4)),
        ),
        child: Text(
          _isNl ? 'EN' : 'NL',
          style: const TextStyle(
              color: BigDoggTheme.gold600,
              fontWeight: FontWeight.w700,
              fontSize: 12),
        ),
      ),
    );
  }

  // ─── Hero ───────────────────────────────────────────────────────
  Widget _buildHero(bool isWide) {
    return _band(
      isWide: isWide,
      vertical: isWide ? 88 : 48,
      gradient: _heroGradient,
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 3, child: _buildHeroText(isWide)),
                const SizedBox(width: 64),
                Expanded(flex: 2, child: _buildHeroCard()),
              ],
            )
          : Column(
              children: [
                _buildHeroText(isWide),
                const SizedBox(height: 40),
                _buildHeroCard(),
              ],
            ),
    );
  }

  Widget _buildHeroText(bool isWide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: BigDoggTheme.gold500.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: BigDoggTheme.gold500.withOpacity(0.4)),
          ),
          child: Text(
            t('Boekhoudprogramma voor zzp\'ers',
                'Bookkeeping software for Dutch freelancers'),
            style: const TextStyle(
                color: BigDoggTheme.gold600,
                fontWeight: FontWeight.w600,
                fontSize: 13),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          t(
            'Minder tijd kwijt aan je boekhouding.\nMeer aan ondernemen.',
            'Less time on your books.\nMore on your business.',
          ),
          style: TextStyle(
            fontSize: isWide ? 44 : 30,
            fontWeight: FontWeight.w800,
            color: BigDoggTheme.teal800,
            height: 1.18,
            letterSpacing: -1.2,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          t(
            kIsWeb
                ? 'Facturen maken met AI, bonnen scannen, uren bijhouden en elk kwartaal je btw-overzicht klaar. €11,99 per maand, of €9,99 per maand bij jaarbetaling (incl. btw).'
                : 'Facturen maken met AI, bonnen scannen, uren bijhouden en elk kwartaal je btw-overzicht klaar.',
            kIsWeb
                ? 'Create invoices with AI, scan receipts, track your hours and get your VAT overview ready every quarter. €11.99 a month, or €9.99 a month billed yearly (incl. VAT).'
                : 'Create invoices with AI, scan receipts, track your hours and get your VAT overview ready every quarter.',
          ),
          style: TextStyle(
            fontSize: isWide ? 17 : 15,
            color: BigDoggTheme.lightTextSecondary,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 32),
        if (isWide)
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _primaryCta(
                  t('Probeer 30 dagen gratis', 'Try free for 30 days'),
                  large: true),
              _ghostCta(t('Bekijk hoe het werkt', 'See how it works'),
                  _scrollToFeatures),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _primaryCta(
                  t('Probeer 30 dagen gratis', 'Try free for 30 days'),
                  large: true, fullWidth: true),
              const SizedBox(height: 10),
              _ghostCta(t('Bekijk hoe het werkt', 'See how it works'),
                  _scrollToFeatures,
                  fullWidth: true),
            ],
          ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            _trustBadge(const Icon(Icons.lock_outline,
                    size: 14, color: BigDoggTheme.lightTextSecondary),
                t('Geen creditcard nodig', 'No credit card needed')),
            _trustBadge(const Icon(Icons.event_available_outlined,
                    size: 14, color: BigDoggTheme.lightTextSecondary),
                t('Stopt vanzelf, je hoeft niets op te zeggen',
                    'Ends by itself, nothing to cancel')),
            _trustBadge(const _NlFlag(width: 16),
                t('Gemaakt in Nederland', 'Made in the Netherlands')),
          ],
        ),
      ],
    );
  }

  Widget _trustBadge(Widget leading, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        leading,
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(
                color: BigDoggTheme.lightTextSecondary, fontSize: 12.5)),
      ],
    );
  }

  Widget _winDot() => Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: BigDoggTheme.lightTextHint.withOpacity(0.4),
          shape: BoxShape.circle,
        ),
      );

  Widget _buildHeroCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: BigDoggTheme.lightSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BigDoggTheme.lightBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 40,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          // App-window chrome so the card reads as a product screenshot,
          // not a business card. No duplicate logo here — the nav has it.
          Row(
            children: [
              _winDot(),
              const SizedBox(width: 6),
              _winDot(),
              const SizedBox(width: 6),
              _winDot(),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: BigDoggTheme.gold500.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.auto_awesome,
                        size: 12, color: BigDoggTheme.gold600),
                    SizedBox(width: 4),
                    Text('AI-factuur',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: BigDoggTheme.gold600)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: BigDoggTheme.lightBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BigDoggTheme.lightBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('FACTUUR',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: BigDoggTheme.teal800,
                            fontSize: 11,
                            letterSpacing: 1.2)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: BigDoggTheme.success.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(t('Betaald', 'Paid'),
                          style: const TextStyle(
                              color: BigDoggTheme.success,
                              fontSize: 10,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text('Studio Voorbeeld B.V.',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: BigDoggTheme.lightTextPrimary,
                        fontSize: 13)),
                const Text('2026-000042',
                    style: TextStyle(
                        color: BigDoggTheme.lightTextSecondary,
                        fontSize: 11)),
                const SizedBox(height: 10),
                const Divider(height: 1),
                const SizedBox(height: 10),
                _invoiceLineItem(
                    t('Coaching — 5 dagen', 'Coaching — 5 days'),
                    '€ 3.025,00'),
                _invoiceLineItem('21% BTW', '€ 635,25'),
                const Divider(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(t('Totaal', 'Total'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: BigDoggTheme.teal800,
                              fontSize: 13)),
                    ),
                    const SizedBox(width: 8),
                    const Text('€ 3.660,25',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: BigDoggTheme.teal800,
                            fontSize: 14)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BigDoggTheme.teal800.withOpacity(0.05),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: BigDoggTheme.teal800.withOpacity(0.15)),
            ),
            child: Row(
              children: [
                const Icon(Icons.smart_toy_outlined,
                    color: BigDoggTheme.teal800, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t(
                      '"5 dagen coaching voor Studio Voorbeeld" →',
                      '"5 days coaching for Studio Voorbeeld" →',
                    ),
                    style: const TextStyle(
                        fontSize: 12,
                        color: BigDoggTheme.teal800,
                        fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t('AI maakt je factuur in een paar seconden.',
                'AI writes your invoice in seconds.'),
            style: const TextStyle(
                fontSize: 11, color: BigDoggTheme.lightTextHint),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _invoiceLineItem(String label, String amount) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 11, color: BigDoggTheme.lightTextSecondary),
            ),
          ),
          const SizedBox(width: 8),
          Text(amount,
              style: const TextStyle(
                  fontSize: 11, color: BigDoggTheme.lightTextSecondary)),
        ],
      ),
    );
  }

  // ─── Honest trust strip ─────────────────────────────────────────
  // Each item carries its own icon, so nothing is left dangling when the
  // strip wraps on a phone (the old "·" separators did).
  Widget _buildTrustStrip(bool isWide) {
    const iconColor = BigDoggTheme.gold400;
    final items = <(Widget, String)>[
      (
        const _NlFlag(width: 18),
        t('Gemaakt in Nederland', 'Built in the Netherlands')
      ),
      (
        const Icon(Icons.cloud_done_outlined, size: 16, color: iconColor),
        t('Opgeslagen in Frankfurt (EU)', 'Stored in Frankfurt (EU)')
      ),
      (
        const Icon(Icons.lock_outline, size: 16, color: iconColor),
        t('Geen creditcard nodig', 'No credit card needed')
      ),
      (
        const Icon(Icons.event_available_outlined,
            size: 16, color: iconColor),
        t('Proef stopt vanzelf', 'Trial ends by itself')
      ),
    ];
    return _band(
      isWide: isWide,
      vertical: isWide ? 22 : 18,
      color: BigDoggTheme.teal800,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: isWide ? 36 : 20,
        runSpacing: 10,
        children: [
          for (final item in items)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                item.$1,
                const SizedBox(width: 8),
                Text(
                  item.$2,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: isWide ? 14 : 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  // ─── Value band: the 3 highlighted strengths ────────────────────
  Widget _buildValueBand(bool isWide) {
    final cards = [
      {
        'icon': Icons.smart_toy_outlined,
        'title': t('Factuur uit één zin', 'Invoice from one sentence'),
        'body': t(
          'Jij typt één zin, BigDogg vult klant, bedragen en btw in. Jij controleert en verstuurt.',
          'You type one sentence, BigDogg fills in the client, amounts and VAT. You check it and send it.',
        ),
      },
      {
        'icon': Icons.insights_outlined,
        'title':
            t('Jaarrapport mét belastingtips', 'Annual report with tax tips'),
        'body': t(
          'Aan het eind van het jaar een compleet rapport met suggesties voor aftrekposten op basis van jouw eigen cijfers.',
          'At year-end, a complete report with deduction suggestions based on your own numbers.',
        ),
      },
      {
        'icon': Icons.upload_file_outlined,
        'title': t('Snel overstappen', 'Switch quickly'),
        'body': t(
          'Upload je oude facturen als pdf. De AI leest bedragen, btw en datums uit, jij controleert.',
          'Upload your old invoices as PDFs. The AI reads the amounts, VAT and dates; you check them.',
        ),
      },
    ];

    return _band(
      isWide: isWide,
      child: Column(
        children: [
          _sectionTitle(
            t('AI doet het zware werk. Jij houdt de controle.',
                'AI does the heavy lifting. You stay in control.'),
            t('Drie dingen waarmee BigDogg je tijd bespaart.',
                'Three ways BigDogg saves you time.'),
            isWide,
          ),
          const SizedBox(height: 40),
          isWide
              // IntrinsicHeight + stretch gives the three cards equal height.
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: cards
                        .map((c) => Expanded(child: _highlightCard(c)))
                        .toList(),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: cards
                      .map((c) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _highlightCard(c),
                          ))
                      .toList(),
                ),
        ],
      ),
    );
  }

  Widget _highlightCard(Map c) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: BigDoggTheme.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BigDoggTheme.lightBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BigDoggTheme.gold500.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(c['icon'] as IconData,
                color: BigDoggTheme.gold600, size: 24),
          ),
          const SizedBox(height: 16),
          Text(c['title'] as String,
              style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  color: BigDoggTheme.teal800,
                  letterSpacing: -0.3,
                  height: 1.3)),
          const SizedBox(height: 8),
          Text(c['body'] as String,
              style: const TextStyle(
                  color: BigDoggTheme.lightTextSecondary,
                  fontSize: 14,
                  height: 1.55)),
        ],
      ),
    );
  }

  // ─── Features, grouped by benefit & ranked ──────────────────────
  Widget _buildFeatures(bool isWide) {
    final groups = [
      {
        'icon': Icons.receipt_long_outlined,
        'title': t('Facturen & btw, zonder gedoe',
            'Invoices & VAT, without the hassle'),
        'payoff': t('Van klus naar verstuurde factuur in een paar minuten.',
            'From job done to invoice sent in a few minutes.'),
        'items': [
          t('AI-facturen uit één zin, jij controleert',
              'AI invoices from one sentence, you check them'),
          t('Btw-overzicht per kwartaal: daarmee vul je je aangifte in Mijn Belastingdienst in',
              'Quarterly VAT overview: use it to fill in your return in the tax office portal'),
          t('iDEAL- en creditcard-betaallink op de factuur (via Stripe)',
              'iDEAL & card payment link on the invoice (via Stripe)'),
          t('Offertes maken en omzetten naar facturen',
              'Create quotes and turn them into invoices'),
        ],
      },
      {
        'icon': Icons.query_stats_outlined,
        'title': t('Grip op je cijfers', 'A grip on your numbers'),
        'payoff':
            t('Altijd weten waar je staat.', 'Always know where you stand.'),
        'items': [
          t('Jaarrapport met tips voor aftrekposten',
              'Annual report with deduction tips'),
          t('Urencriterium-tracker (1.225 uur)',
              'Hours-criterion tracker (1,225 hours)'),
          t('Investeringen en afschrijvingen automatisch berekend',
              'Investments and depreciation calculated automatically'),
        ],
      },
      {
        'icon': Icons.account_balance_outlined,
        'title': t('Je bank en bonnen op één plek',
            'Your bank and receipts in one place'),
        'payoff': t('Minder overtypen.', 'Less retyping.'),
        'items': [
          t('Bankkoppeling: je transacties komen vanzelf binnen',
              'Bank connection: your transactions come in automatically'),
          t('Bonnen scannen: AI leest bedrag, btw en categorie, jij controleert',
              'Scan receipts: AI reads the amount, VAT and category, you check them'),
        ],
      },
      {
        'icon': Icons.support_agent_outlined,
        'title':
            t('Hulp van een mens', 'Help from a human'),
        'payoff': t('Vastgelopen? Mail ons, of vraag een videogesprek aan.',
            'Stuck? Email us, or ask for a video call.'),
        'items': [
          t('Persoonlijke support + videogesprek met de oprichter',
              'Personal support + video call with the founder'),
          t('Accountant-portaal: geef je boekhouder alleen-lezen toegang',
              'Accountant portal: give your bookkeeper read-only access'),
          t('Klanten vullen hun eigen gegevens in (self-onboarding)',
              'Clients fill in their own details (self-onboarding)'),
        ],
      },
    ];

    return _band(
      key: _featuresKey,
      isWide: isWide,
      color: BigDoggTheme.lightSurface,
      child: Column(
        children: [
          _sectionTitle(
            t('Alles wat je nodig hebt, en niets wat je niet gebruikt.',
                'Everything you need, and nothing you don\'t.'),
            t('Gegroepeerd op wat het je oplevert. Het belangrijkste eerst.',
                'Grouped by what it does for you. The most important first.'),
            isWide,
          ),
          const SizedBox(height: 48),
          if (isWide)
            Column(
              children: [
                // IntrinsicHeight bounds the row's height so the two cards can
                // stretch to equal height. Without it, a stretch-Row inside a
                // scroll view gets unbounded height and throws (blanking the
                // rest of the page).
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _benefitGroupCard(groups[0])),
                      Expanded(child: _benefitGroupCard(groups[1])),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _benefitGroupCard(groups[2])),
                      Expanded(child: _benefitGroupCard(groups[3])),
                    ],
                  ),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: groups
                  .map((g) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _benefitGroupCard(g),
                      ))
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _benefitGroupCard(Map g) {
    final items = (g['items'] as List).cast<String>();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: BigDoggTheme.lightBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BigDoggTheme.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BigDoggTheme.teal800.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(g['icon'] as IconData,
                    color: BigDoggTheme.teal800, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(g['title'] as String,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: BigDoggTheme.teal800,
                        letterSpacing: -0.3,
                        height: 1.25)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(g['payoff'] as String,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: BigDoggTheme.gold600,
                  height: 1.4)),
          const SizedBox(height: 16),
          ...items.asMap().entries.map((e) => Padding(
                padding: EdgeInsets.only(
                    bottom: e.key == items.length - 1 ? 0 : 10),
                child: _featureLine(e.value),
              )),
        ],
      ),
    );
  }

  Widget _featureLine(String text,
      {Color textColor = BigDoggTheme.lightTextSecondary,
      Color iconColor = BigDoggTheme.success}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(Icons.check_circle_outline, size: 16, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              style:
                  TextStyle(fontSize: 13.5, color: textColor, height: 1.45)),
        ),
      ],
    );
  }

  // ─── Switching section (slim, honest, no per-brand grid) ────────
  Widget _switchReason(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.check_circle,
            size: 20, color: BigDoggTheme.success),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  fontSize: 14.5,
                  color: BigDoggTheme.lightTextPrimary,
                  height: 1.5)),
        ),
      ],
    );
  }

  // Import banner — the main objection-killer for people leaving another
  // tool. Honest about what it does: PDF import, AI reads, you check.
  Widget _buildImportHighlight(bool isWide) {
    final steps = [
      t('Upload je oude facturen en kosten als pdf',
          'Upload your old invoices and costs as PDFs'),
      t('De AI leest bedragen, btw en datums uit',
          'The AI reads the amounts, VAT and dates'),
      t('Jij controleert, en je overzicht is bijgewerkt',
          'You check them, and your overview is up to date'),
    ];

    final iconBox = Container(
      padding: EdgeInsets.all(isWide ? 16 : 12),
      decoration: BoxDecoration(
        color: BigDoggTheme.gold500,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(Icons.upload_file_rounded,
          color: Colors.white, size: isWide ? 30 : 24),
    );

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Snel overstappen: upload je oude facturen als pdf.',
              'Switch quickly: upload your old invoices as PDFs.'),
          style: TextStyle(
            color: Colors.white,
            fontSize: isWide ? 26 : 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          t(
            'Uit je vorige boekhoudpakket, van je boekhouder of gewoon als pdf. De AI leest bedragen, btw en datums uit en zet alles klaar; jij controleert. Import werkt met pdf-bestanden, niet met csv- of exportbestanden.',
            'From your previous accounting tool, your bookkeeper or just as PDFs. The AI reads the amounts, VAT and dates and sets everything up; you check it. Import works with PDF files, not CSV or export files.',
          ),
          style: const TextStyle(
              color: Colors.white70, fontSize: 14.5, height: 1.55),
        ),
        const SizedBox(height: 18),
        ...steps.asMap().entries.map((e) => Padding(
              padding: EdgeInsets.only(
                  bottom: e.key == steps.length - 1 ? 0 : 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: BigDoggTheme.gold500,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text('${e.key + 1}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(e.value,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1.4)),
                  ),
                ],
              ),
            )),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.lock_outline,
                  size: 15, color: BigDoggTheme.gold400),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    t(
                        'Je gegevens worden opgeslagen in Frankfurt (EU). Voor het uitlezen van facturen en bonnen gebruiken we AI van Anthropic. ',
                        'Your data is stored in Frankfurt (EU). To read invoices and receipts we use AI from Anthropic. '),
                    style: const TextStyle(
                        color: BigDoggTheme.gold400,
                        fontSize: 12.5,
                        height: 1.45,
                        fontWeight: FontWeight.w600),
                  ),
                  InkWell(
                    onTap: () => _openUrl(_privacyUri),
                    child: Text(
                      t('Lees onze privacyverklaring.',
                          'Read our privacy statement.'),
                      style: const TextStyle(
                          color: BigDoggTheme.gold400,
                          fontSize: 12.5,
                          height: 1.45,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                          decorationColor: BigDoggTheme.gold400),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isWide ? 36 : 24),
      decoration: BoxDecoration(
        color: BigDoggTheme.teal800,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: BigDoggTheme.teal800.withOpacity(0.25),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                iconBox,
                const SizedBox(width: 24),
                Expanded(child: textBlock),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                iconBox,
                const SizedBox(height: 16),
                textBlock,
              ],
            ),
    );
  }

  Widget _buildSwitching(bool isWide) {
    final reasons = [
      t('Jij typt één zin, BigDogg vult klant, bedragen en btw in. Jij controleert en verstuurt.',
          'You type one sentence, BigDogg fills in the client, amounts and VAT. You check it and send it.'),
      t('AI-jaarrapport met tips voor aftrekposten op basis van jouw cijfers.',
          'AI annual report with deduction tips based on your numbers.'),
      if (kIsWeb)
        t('€11,99 per maand, of €9,99 per maand bij jaarbetaling (incl. btw). Eén plan, alles inbegrepen.',
            '€11.99 a month, or €9.99 a month billed yearly (incl. VAT). One plan, everything included.')
      else
        t('Eén plan, alles inbegrepen: geen losse pakketten of add-ons.',
            'One plan, everything included: no separate plans or add-ons.'),
      t('Menselijke support: e-mail én een videogesprek als het nodig is.',
          'Human support: email and a video call if you need it.'),
    ];

    return _band(
      isWide: isWide,
      child: Column(
        children: [
          _sectionTitle(
            t('Overstappen van je huidige pakket of boekhouder?',
                'Switching from your current tool or bookkeeper?'),
            t(
              'Wij zeggen niet dat anderen slecht zijn. Dit is gewoon wat BigDogg anders doet.',
              'We\'re not saying others are bad. This is simply what BigDogg does differently.',
            ),
            isWide,
          ),
          const SizedBox(height: 36),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(isWide ? 32 : 22),
            decoration: BoxDecoration(
              color: BigDoggTheme.lightSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: BigDoggTheme.lightBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            _switchReason(reasons[0]),
                            const SizedBox(height: 16),
                            _switchReason(reasons[1]),
                          ],
                        ),
                      ),
                      const SizedBox(width: 40),
                      Expanded(
                        child: Column(
                          children: [
                            _switchReason(reasons[2]),
                            const SizedBox(height: 16),
                            _switchReason(reasons[3]),
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      for (var i = 0; i < reasons.length; i++) ...[
                        if (i > 0) const SizedBox(height: 16),
                        _switchReason(reasons[i]),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 24),
          _buildImportHighlight(isWide),
        ],
      ),
    );
  }

  // ─── Support callout ─────────────────────────────────────────────
  Widget _buildSupportCallout(bool isWide) {
    return _band(
      isWide: isWide,
      vertical: isWide ? 32 : 24,
      color: BigDoggTheme.lightBg,
      child: Container(
        padding: EdgeInsets.all(isWide ? 36 : 24),
        decoration: BoxDecoration(
          color: BigDoggTheme.teal800,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: BigDoggTheme.teal800.withOpacity(0.25),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: isWide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _supportAvatar(big: true),
                  const SizedBox(width: 28),
                  Expanded(child: _supportTextBlock()),
                  const SizedBox(width: 24),
                  _supportButton(),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _supportAvatar(big: false),
                  const SizedBox(height: 16),
                  _supportTextBlock(),
                  const SizedBox(height: 20),
                  SizedBox(width: double.infinity, child: _supportButton()),
                ],
              ),
      ),
    );
  }

  Widget _supportAvatar({required bool big}) {
    final size = big ? 80.0 : 64.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: BigDoggTheme.gold500,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: BigDoggTheme.gold500.withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Icon(Icons.person_rounded,
          color: Colors.white, size: size * 0.55),
    );
  }

  Widget _supportTextBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Vastgelopen? Dan bel ik je gewoon op.',
              'Stuck? I\'ll just call you.'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          t(
            'BigDogg is gebouwd met AI, maar de mensen erachter zijn gewoon menselijk. Kom je er niet uit via e-mail? Dan spring ik, de oprichter, zelf op een videogesprek met je om het op te lossen. Geen chatbot, geen ticketsysteem. Gewoon een gesprek.',
            'BigDogg is built with AI, but the people behind it are entirely human. If email doesn\'t solve it, I, the founder, will personally jump on a video call with you to sort it out. No chatbot, no ticket queue. Just a conversation.',
          ),
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 14,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          t('E-mail support + persoonlijk videogesprek indien nodig · info@bigdogg.nl',
              'Email support + personal video call if needed · info@bigdogg.nl'),
          style: const TextStyle(
            color: BigDoggTheme.gold400,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  Widget _supportButton() {
    return ElevatedButton(
      onPressed: () => _showSupportDialog(context),
      style: ElevatedButton.styleFrom(
        backgroundColor: BigDoggTheme.gold500,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10)),
        textStyle: _btnText(14),
        elevation: 0,
      ),
      child: Text(t('Stel je vraag', 'Ask a question')),
    );
  }

  void _showSupportDialog(BuildContext ctx) {
    showDialog(
      context: ctx,
      builder: (_) => _SupportDialog(isNl: _isNl),
    );
  }

  // ─── Pricing (web only) ─────────────────────────────────────────
  // Two equal cards, prices incl. btw with the excl. amounts beside them.
  // Never a bare "€9,99 per maand": always "bij jaarbetaling".
  Widget _buildPricing(bool isWide) {
    final included = [
      t('Onbeperkt facturen en offertes', 'Unlimited invoices and quotes'),
      t('AI-factuur uit één zin', 'AI invoice from one sentence'),
      t('Bonnen scannen met AI', 'Receipt scanning with AI'),
      t('Btw-overzicht per kwartaal', 'Quarterly VAT overview'),
      t('Jaarrapport met tips voor aftrekposten',
          'Annual report with deduction tips'),
      t('Urencriterium en afschrijvingen', 'Hours criterion and depreciation'),
      t('Bankkoppeling', 'Bank connection'),
      t('Betaallink via Stripe (iDEAL, creditcard)',
          'Payment link via Stripe (iDEAL, card)'),
      t('Accountant-portaal', 'Accountant portal'),
      t('Oude facturen importeren als pdf', 'Import old invoices as PDF'),
      t('Menselijke support, videogesprek als het nodig is',
          'Human support, video call if needed'),
      t('AI: maximaal 200 acties per dag (fair use)',
          'AI: up to 200 actions per day (fair use)'),
    ];

    final monthly = _priceCard(
      highlight: false,
      fillHeight: isWide,
      title: t('Maandelijks', 'Monthly'),
      badge: null,
      price: t('€11,99', '€11.99'),
      per: t('/ maand', '/ month'),
      lines: [
        t('incl. btw (€9,91 excl. btw)', 'incl. VAT (€9.91 excl. VAT)'),
        t('Maandelijks opzegbaar', 'Cancel monthly'),
      ],
    );
    final yearly = _priceCard(
      highlight: true,
      fillHeight: isWide,
      title: t('Jaarlijks', 'Yearly'),
      badge: t('Bespaar €24 per jaar', 'Save €24 a year'),
      price: t('€9,99', '€9.99'),
      per: t('/ maand bij jaarbetaling', '/ month billed yearly'),
      lines: [
        t('€119,88 per jaar incl. btw', '€119.88 a year incl. VAT'),
        t('€99,07 excl. btw (€8,26 per maand)',
            '€99.07 excl. VAT (€8.26 a month)'),
        t('Per jaar vooruit betaald', 'Paid a year in advance'),
      ],
    );

    return _band(
      key: _pricingKey,
      isWide: isWide,
      color: BigDoggTheme.lightSurface,
      child: Column(
        children: [
          _sectionTitle(
            t('Eén plan. Alles inbegrepen.', 'One plan. Everything included.'),
            t('Prijzen incl. btw. Kies maandelijks of jaarlijks.',
                'Prices incl. VAT. Choose monthly or yearly.'),
            isWide,
          ),
          const SizedBox(height: 40),
          if (isWide)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: monthly),
                  const SizedBox(width: 16),
                  Expanded(child: yearly),
                ],
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [monthly, const SizedBox(height: 16), yearly],
            ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(isWide ? 28 : 20),
            decoration: BoxDecoration(
              color: BigDoggTheme.lightBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: BigDoggTheme.lightBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('In allebei inbegrepen', 'Included in both'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: BigDoggTheme.teal800),
                ),
                const SizedBox(height: 14),
                LayoutBuilder(builder: (context, c) {
                  final cols = c.maxWidth > 760 ? 3 : (c.maxWidth > 480 ? 2 : 1);
                  final w = (c.maxWidth - (cols - 1) * 16) / cols;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 10,
                    children: included
                        .map((s) => SizedBox(width: w, child: _featureLine(s)))
                        .toList(),
                  );
                }),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.cloud_done_outlined,
                          size: 16, color: BigDoggTheme.teal600),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t('Opgeslagen in Frankfurt (EU)',
                            'Stored in Frankfurt (EU)'),
                        style: const TextStyle(
                            color: BigDoggTheme.lightTextSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            t(
                '30 dagen gratis, zonder creditcard. Na de proefperiode stopt je toegang vanzelf. Je kiest zelf of en wanneer je een abonnement neemt. Betalen via Stripe met iDEAL of creditcard.',
                '30 days free, no credit card. When the trial ends, your access simply stops. You decide if and when to subscribe. Pay via Stripe with iDEAL or card.'),
            style: const TextStyle(
                fontSize: 14,
                color: BigDoggTheme.lightTextSecondary,
                height: 1.55),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          // Referral rule, as implemented in maybe_grant_referral_bonus:
          // every 2 signups via your link = 1 free month, max 3. The invited
          // person gets the normal trial, nothing extra.
          Text(
            t(
                'Nodig andere zzp\'ers uit: voor elke 2 aanmeldingen via jouw link krijg je een maand gratis (maximaal 3 maanden).',
                'Invite other freelancers: for every 2 sign-ups via your link you get one month free (up to 3 months).'),
            style: const TextStyle(
                fontSize: 14,
                color: BigDoggTheme.lightTextPrimary,
                fontWeight: FontWeight.w500,
                height: 1.55),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _priceCard({
    required bool highlight,
    required String title,
    required String? badge,
    required String price,
    required String per,
    required List<String> lines,
    required bool fillHeight,
  }) {
    final fg = highlight ? Colors.white : BigDoggTheme.teal800;
    final sub = highlight ? Colors.white70 : BigDoggTheme.lightTextSecondary;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: highlight ? BigDoggTheme.teal800 : BigDoggTheme.lightSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: highlight ? BigDoggTheme.teal800 : BigDoggTheme.lightBorder,
            width: highlight ? 1 : 1.5),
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
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700, color: fg)),
              if (badge != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: BigDoggTheme.gold500,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(badge,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              Text(price,
                  style: TextStyle(
                      fontSize: 44,
                      height: 1.0,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: fg)),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(per, style: TextStyle(color: sub, fontSize: 14)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...lines.map((l) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(l,
                    style: TextStyle(color: sub, fontSize: 13.5, height: 1.4)),
              )),
          // Only inside the wide IntrinsicHeight row is the height bounded;
          // a Spacer in the stacked phone layout would throw.
          if (fillHeight) const Spacer(),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => context.go('/register'),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    highlight ? BigDoggTheme.gold500 : BigDoggTheme.teal800,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 52),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                textStyle: _btnText(15),
                elevation: 0,
              ),
              child: Text(t('Probeer 30 dagen gratis', 'Try free for 30 days')),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Honest price comparison (web only) ─────────────────────────
  // Every figure below was read from the vendor's own pricing page on
  // 16 Dec 2026. Re-check monthly and update _compareCheckedOn. No
  // "beter"/"goedkoopste"; the rows where others are cheaper or can do
  // more (direct btw filing) stay in on purpose.
  static const String _compareCheckedOnNl = '16 december 2026';
  static const String _compareCheckedOnEn = '16 December 2026';

  Widget _buildComparison(bool isWide) {
    // (name, plan, yearly p/m, monthly p/m, trial, source label, source url, note)
    final rows = <List<String>>[
      [
        'BigDogg',
        t('één plan', 'one plan'),
        t('€8,26 excl. btw (€9,99 incl.)', '€8.26 excl. VAT (€9.99 incl.)'),
        t('€9,91 excl. btw (€11,99 incl.)', '€9.91 excl. VAT (€11.99 incl.)'),
        t('30 dagen, geen creditcard', '30 days, no credit card'),
        'bigdogg.nl',
        '',
        t('Onbeperkt facturen. Dient de btw-aangifte niet zelf in.',
            'Unlimited invoices. Does not file the VAT return itself.'),
      ],
      [
        'Moneybird',
        'Start',
        '€15\u00A0¹',
        '€18\u00A0¹',
        t('60 dagen', '60 days'),
        'moneybird.nl/prijzen',
        'https://www.moneybird.nl/prijzen/',
        t('Max. 200 facturen per maand. Kan de btw-aangifte direct indienen.',
            'Max. 200 invoices a month. Can file the VAT return directly.'),
      ],
      [
        'Jortt',
        'ZZP',
        '€19,95',
        '€21,95',
        t('30 dagen', '30 days'),
        'jortt.nl/prijs',
        'https://www.jortt.nl/prijs/',
        t('Welkomstactie: eerste 3 maanden €9,95.',
            'Welcome offer: first 3 months €9.95.'),
      ],
      [
        'Tellow',
        'Basis',
        '€12,99',
        t('niet vermeld', 'not listed'),
        t('geen; 14 dagen geld terug', 'none; 14-day money back'),
        'tellow.nl/prijs',
        'https://www.tellow.nl/prijs/',
        '',
      ],
      [
        'e-Boekhouden.nl',
        t('ZZP Pakket', 'ZZP plan'),
        t('n.v.t.', 'n/a'),
        t('€9,95; eerste 12 maanden €4,98\u00A0¹',
            '€9.95; first 12 months €4.98\u00A0¹'),
        t('14 dagen', '14 days'),
        'e-boekhouden.nl/prijzen',
        'https://www.e-boekhouden.nl/prijzen',
        t('Max. 240 boekingen per boekjaar. In je eerste jaar is e-Boekhouden.nl goedkoper dan BigDogg.',
            'Max. 240 bookings per financial year. In your first year e-Boekhouden.nl is cheaper than BigDogg.'),
      ],
    ];

    final headers = [
      t('Pakket (plan)', 'Product (plan)'),
      t('Per maand bij jaarbetaling', 'Per month, billed yearly'),
      t('Per maand bij maandbetaling', 'Per month, billed monthly'),
      t('Proef', 'Trial'),
      t('Bron', 'Source'),
    ];

    Widget sourceLink(List<String> r) {
      if (r[6].isEmpty) {
        return Text(r[5],
            style: const TextStyle(
                fontSize: 13, color: BigDoggTheme.lightTextSecondary));
      }
      return InkWell(
        onTap: () => _openUrl(Uri.parse(r[6])),
        child: Text(r[5],
            style: const TextStyle(
                fontSize: 13,
                color: BigDoggTheme.teal600,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: BigDoggTheme.teal600)),
      );
    }

    Widget nameCell(List<String> r, bool own) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r[0],
                style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: own ? FontWeight.w800 : FontWeight.w700,
                    color: BigDoggTheme.teal800)),
            Text(r[1],
                style: const TextStyle(
                    fontSize: 12.5, color: BigDoggTheme.lightTextSecondary)),
          ],
        );

    TextStyle cellStyle(bool own) => TextStyle(
        fontSize: 13.5,
        height: 1.4,
        color: BigDoggTheme.lightTextPrimary,
        fontWeight: own ? FontWeight.w700 : FontWeight.w400);

    final Widget table;
    if (isWide) {
      table = Container(
        decoration: BoxDecoration(
          color: BigDoggTheme.lightSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: BigDoggTheme.lightBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Table(
          columnWidths: const {
            0: FlexColumnWidth(1.2),
            1: FlexColumnWidth(1.5),
            2: FlexColumnWidth(1.5),
            3: FlexColumnWidth(1.2),
            4: FlexColumnWidth(1.3),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.top,
          children: [
            TableRow(
              decoration: const BoxDecoration(color: BigDoggTheme.teal800),
              children: headers
                  .map((h) => Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        child: Text(h,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700)),
                      ))
                  .toList(),
            ),
            for (var i = 0; i < rows.length; i++)
              TableRow(
                decoration: BoxDecoration(
                  color: i == 0
                      ? BigDoggTheme.gold500.withOpacity(0.12)
                      : (i.isEven
                          ? BigDoggTheme.lightBg
                          : BigDoggTheme.lightSurface),
                ),
                children: [
                  _cell(nameCell(rows[i], i == 0)),
                  _cell(Text(rows[i][2], style: cellStyle(i == 0))),
                  _cell(Text(rows[i][3], style: cellStyle(i == 0))),
                  _cell(Text(rows[i][4], style: cellStyle(false))),
                  _cell(Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      sourceLink(rows[i]),
                      if (rows[i][7].isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(rows[i][7],
                            style: const TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: BigDoggTheme.lightTextSecondary)),
                      ],
                    ],
                  )),
                ],
              ),
          ],
        ),
      );
    } else {
      // Phones: one compact card per product instead of a wide table.
      table = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: i == 0
                    ? BigDoggTheme.gold500.withOpacity(0.12)
                    : BigDoggTheme.lightSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: i == 0
                        ? BigDoggTheme.gold500.withOpacity(0.5)
                        : BigDoggTheme.lightBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  nameCell(rows[i], i == 0),
                  const SizedBox(height: 8),
                  _mobileRow(headers[1], rows[i][2], cellStyle(i == 0)),
                  _mobileRow(headers[2], rows[i][3], cellStyle(i == 0)),
                  _mobileRow(headers[3], rows[i][4], cellStyle(false)),
                  if (rows[i][7].isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(rows[i][7],
                        style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: BigDoggTheme.lightTextSecondary)),
                  ],
                  const SizedBox(height: 6),
                  sourceLink(rows[i]),
                ],
              ),
            ),
        ],
      );
    }

    const noteStyle = TextStyle(
        fontSize: 13, height: 1.5, color: BigDoggTheme.lightTextSecondary);

    return _band(
      key: _compareKey,
      isWide: isWide,
      color: BigDoggTheme.lightBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(
            t('Wat kost boekhouden voor zzp\'ers? Eerlijk vergeleken.',
                'What does bookkeeping cost a Dutch freelancer? An honest comparison.'),
            t(
                'We vergelijken het plan dat het meest lijkt op BigDogg. Prijzen excl. btw zoals vermeld op de prijspagina van elk pakket, gecontroleerd op $_compareCheckedOnNl. Prijzen veranderen; klik de bron voor de actuele prijs.',
                'We compare the plan most like BigDogg. Prices excl. VAT as listed on each vendor\'s pricing page, checked on $_compareCheckedOnEn. Prices change; tap the source for the current price.'),
            isWide,
          ),
          const SizedBox(height: 28),
          table,
          const SizedBox(height: 14),
          Text(
              t('¹ De prijspagina vermeldt niet of de prijs incl. of excl. btw is.',
                  '¹ The pricing page does not say whether the price includes VAT.'),
              style: noteStyle),
          const SizedBox(height: 4),
          Text(
              t('e-Boekhouden.nl: starters kunnen tot 15 maanden gratis gebruiken vanaf hun KvK-inschrijving.',
                  'e-Boekhouden.nl: starters can use it free for up to 15 months from their KvK registration.'),
              style: noteStyle),
          const SizedBox(height: 4),
          Text(
              t('Er bestaan ook gratis pakketten met beperkingen, zoals Jortt Starter, Tellow Gratis en Rompslomp Starter.',
                  'Free plans with limits also exist, such as Jortt Starter, Tellow Gratis and Rompslomp Starter.'),
              style: noteStyle),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: BigDoggTheme.infoBg.withOpacity(0.6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BigDoggTheme.info.withOpacity(0.25)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline,
                    size: 18, color: BigDoggTheme.info),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t(
                        'BigDogg dient je btw-aangifte niet zelf in. Je krijgt per kwartaal een btw-overzicht; daarmee vul je je aangifte zelf in via Mijn Belastingdienst Zakelijk. Moneybird kan de btw-aangifte wel direct indienen.',
                        'BigDogg does not file your VAT return for you. You get a quarterly VAT overview and use it to file the return yourself in the Dutch tax office portal (Mijn Belastingdienst Zakelijk). Moneybird can file the VAT return directly.'),
                    style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.5,
                        color: BigDoggTheme.lightTextPrimary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: child,
      );

  Widget _mobileRow(String label, String value, TextStyle valueStyle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: BigDoggTheme.lightTextSecondary)),
          ),
          const SizedBox(width: 8),
          Expanded(flex: 6, child: Text(value, style: valueStyle)),
        ],
      ),
    );
  }

  // ─── Final CTA ──────────────────────────────────────────────────
  Widget _buildFinalCta(bool isWide) {
    return _band(
      isWide: isWide,
      gradient: _heroGradient,
      child: Column(
        children: [
          Text(
            t('Klaar om tijd terug te winnen?', 'Ready to win back your time?'),
            style: TextStyle(
                fontSize: isWide ? 32 : 26,
                fontWeight: FontWeight.w800,
                color: BigDoggTheme.teal800,
                letterSpacing: -0.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            t(
              'Probeer BigDogg 30 dagen gratis. Geen creditcard nodig, en de proef stopt vanzelf: je hoeft niets op te zeggen.',
              'Try BigDogg free for 30 days. No credit card needed, and the trial ends by itself: there is nothing to cancel.',
            ),
            style: const TextStyle(
                fontSize: 16,
                color: BigDoggTheme.lightTextSecondary,
                height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          _primaryCta(t('Probeer 30 dagen gratis', 'Try free for 30 days'),
              large: true),
          const SizedBox(height: 16),
          Text(
            kIsWeb
                ? t(
                    'Daarna €11,99 per maand, of €9,99 per maand bij jaarbetaling (incl. btw), alleen als jij daarvoor kiest.',
                    'After that €11.99 a month, or €9.99 a month billed yearly (incl. VAT), only if you choose to.')
                : t('30 dagen gratis proberen. De proef stopt vanzelf.',
                    '30-day free trial. It ends by itself.'),
            style: const TextStyle(
                color: BigDoggTheme.lightTextSecondary, fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ─── App store badges ────────────────────────────────────────────
  // No native iOS App Store listing: Apple's Guideline 3.1.1 requires any
  // subscription content gated behind an outside purchase to also be sold
  // via In-App Purchase, and BigDogg doesn't qualify for the reader-app
  // exception that lets apps like Netflix skip that. Rather than pay
  // Apple's cut, iOS distribution is the installable web app (Add to Home
  // Screen) instead — this badge points there.
  static const String _playUrl =
      'https://play.google.com/store/apps/details?id=nl.bigdogg.app';

  Future<void> _openStoreUrl(String url) => _openUrl(Uri.parse(url));

  void _showIosInstallInstructions(BuildContext context) {
    final steps = [
      (
        Icons.language_rounded,
        t('Open bigdogg.nl in Safari', 'Open bigdogg.nl in Safari'),
        t('Werkt alleen in Safari, niet in Chrome of een andere browser.',
            'Only works in Safari — not Chrome or another browser.'),
      ),
      (
        Icons.ios_share_rounded,
        t('Tik op het deel-icoon', 'Tap the Share icon'),
        t('Het vierkantje met het pijltje omhoog, onderin (of bovenin op iPad) de balk.',
            'The square icon with an arrow pointing up, in the bottom bar (or top bar on iPad).'),
      ),
      (
        Icons.add_box_outlined,
        t('Kies "Zet op beginscherm"', 'Choose "Add to Home Screen"'),
        t('Scroll in het menu naar beneden tot je deze optie ziet.',
            'Scroll down the menu until you see this option.'),
      ),
      (
        Icons.check_circle_outline_rounded,
        t('Tik op "Voeg toe"', 'Tap "Add"'),
        t('BigDogg verschijnt als app-icoon op je beginscherm.',
            'BigDogg appears as an app icon on your home screen.'),
      ),
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            t('Installeer op je iPhone/iPad', 'Install on your iPhone/iPad')),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                      bottom: i == steps.length - 1 ? 0 : 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: BigDoggTheme.teal800,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(steps[i].$1, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${i + 1}. ${steps[i].$2}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              steps[i].$3,
                              style: TextStyle(
                                  fontSize: 12.5,
                                  color: BigDoggTheme.lightTextSecondary,
                                  height: 1.3),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(t('Begrepen', 'Got it')),
          ),
        ],
      ),
    );
  }

  Widget _buildAppStoreSection(bool isWide) {
    final play = _storeBadge(
      icon: Icons.shop_outlined,
      topLine: t('Beschikbaar op', 'Get it on'),
      bottomLine: 'Google Play',
      onTap: () => _openStoreUrl(_playUrl),
    );
    final appStore = Builder(
      builder: (ctx) => _storeBadge(
        icon: Icons.ios_share_rounded,
        topLine: t('Voor iPhone/iPad', 'For iPhone/iPad'),
        bottomLine: t('Beginscherm', 'Home Screen'),
        onTap: () => _showIosInstallInstructions(ctx),
      ),
    );

    return _band(
      isWide: isWide,
      vertical: isWide ? 56 : 40,
      color: BigDoggTheme.lightSurface,
      child: Column(
        children: [
          Text(
            t('Ook beschikbaar als app', 'Also available as an app'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isWide ? 28 : 22,
              fontWeight: FontWeight.bold,
              color: BigDoggTheme.teal800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t('Android-app in Google Play. Op iPhone en iPad zet je BigDogg op je beginscherm.',
                'Android app on Google Play. On iPhone and iPad, add BigDogg to your home screen.'),
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 14, color: BigDoggTheme.lightTextSecondary),
          ),
          const SizedBox(height: 28),
          if (isWide)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                play,
                const SizedBox(width: 16),
                appStore,
              ],
            )
          else
            Column(
              children: [
                play,
                const SizedBox(height: 16),
                appStore,
              ],
            ),
        ],
      ),
    );
  }

  /// Official-badge-proportioned button (~3:1). Dark pill, store icon on
  /// the left, two stacked text lines on the right.
  Widget _storeBadge({
    required IconData icon,
    required String topLine,
    required String bottomLine,
    VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1.0 : 0.55,
      child: Material(
        color: Colors.black,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 180,
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: 28),
                const SizedBox(width: 10),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      topLine,
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          height: 1.1),
                    ),
                    Text(
                      bottomLine,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          height: 1.2),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Footer ──────────────────────────────────────────────────────
  // Legal identity (KvK, address) is intentionally absent until the owner
  // supplies it; no placeholders are shipped.
  Widget _footerLink(String label, VoidCallback onTap) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label,
          style: const TextStyle(
              fontFamily: _font, color: Colors.white70, fontSize: 12.5)),
    );
  }

  Widget _buildFooter(bool isWide) {
    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset('assets/images/logo.png', width: 28, height: 28),
        const SizedBox(width: 8),
        const Text('BigDogg',
            style:
                TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ],
    );
    final langToggle = GestureDetector(
      onTap: () => setState(() => _isNl = !_isNl),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: BigDoggTheme.gold500.withOpacity(0.18),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: BigDoggTheme.gold500.withOpacity(0.4)),
        ),
        child: Text(
          _isNl ? 'EN' : 'NL',
          style: const TextStyle(
              color: BigDoggTheme.gold400,
              fontWeight: FontWeight.w700,
              fontSize: 11),
        ),
      ),
    );
    final links = Wrap(
      alignment: isWide ? WrapAlignment.end : WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        langToggle,
        _footerLink(t('Algemene voorwaarden', 'Terms & Conditions'),
            () => _showTerms(context)),
        _footerLink(t('Privacy', 'Privacy'), () => _openUrl(_privacyUri)),
        _footerLink('info@bigdogg.nl',
            () => _openUrl(Uri(scheme: 'mailto', path: 'info@bigdogg.nl'))),
        _footerLink(t('Inloggen', 'Sign in'), () => context.go('/login')),
      ],
    );
    final copyright = Text(
      t('© 2026 BigDogg · Voor Nederlandse zzp\'ers',
          '© 2026 BigDogg · For Dutch freelancers'),
      style: const TextStyle(color: Colors.white54, fontSize: 12),
      textAlign: isWide ? TextAlign.start : TextAlign.center,
    );

    return _band(
      isWide: isWide,
      vertical: 28,
      color: BigDoggTheme.teal800,
      child: isWide
          ? Row(
              children: [
                brand,
                const SizedBox(width: 24),
                copyright,
                const SizedBox(width: 24),
                Expanded(child: links),
              ],
            )
          : Column(
              children: [
                brand,
                const SizedBox(height: 12),
                links,
                const SizedBox(height: 8),
                copyright,
              ],
            ),
    );
  }

  // ─── Terms dialog ────────────────────────────────────────────────
  void _showTerms(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 600),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: BigDoggTheme.teal800,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(15)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('Algemene Voorwaarden', 'Terms & Conditions'),
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 18),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _termsText(),
                    style: const TextStyle(
                        fontSize: 13,
                        color: BigDoggTheme.lightTextPrimary,
                        height: 1.7),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border(
                      top: BorderSide(color: BigDoggTheme.lightBorder)),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(t('Sluiten', 'Close')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _termsText() {
    if (_isNl) {
      return '''Algemene Voorwaarden — BigDogg
Versie 1.0 | Ingangsdatum: 1 januari 2026

1. OVER BIGDOGG
BigDogg is een online boekhoud- en facturatiedienst voor zelfstandigen en ZZP'ers in Nederland, aangeboden door BigDogg (hierna: "BigDogg", "wij", "ons"). Door gebruik te maken van onze diensten ga je akkoord met deze voorwaarden.

2. DIENSTVERLENING
BigDogg biedt tools voor facturatie, uitgavenbeheer, BTW-overzichten en financiële rapportages. Wij streven naar correctheid en beschikbaarheid van onze diensten, maar bieden geen garanties met betrekking tot volledigheid of geschiktheid voor specifieke fiscale of juridische doeleinden.

3. ABONNEMENT EN BETALING
Je start met een gratis proefperiode van 30 dagen. Hiervoor is geen betaalmethode vereist en er vindt geen automatische incasso of omzetting naar een betaald abonnement plaats. Na afloop van de proefperiode moet je zelf actief een betaald abonnement starten via bigdogg.nl om de dienst te blijven gebruiken; gebeurt dit niet, dan vervalt simpelweg de toegang.

Je kunt je proefperiode gratis verlengen via het referralprogramma in de app: voor elke 2 aanmeldingen via jouw referrallink krijg je 1 gratis extra maand, tot een maximum van 3 bonusmaanden (90 extra dagen).

Het betaalde abonnement bedraagt €11,99 per maand of €119,88 per jaar (€9,99 per maand bij jaarbetaling), inclusief btw, en wordt afgesloten via bigdogg.nl. Opzegging kan op elk moment via de instellingen in de app. Je behoudt toegang tot het einde van de lopende betaalperiode.

4. VERANTWOORDELIJKHEID VOOR ADMINISTRATIE
BigDogg ondersteunt jou bij je administratie, maar de volledige verantwoordelijkheid voor de juistheid, volledigheid en tijdige indiening van je belastingaangiftes, facturen en overige administratieve verplichtingen ligt bij jou als gebruiker. Wij raden je nadrukkelijk aan om regelmatig lokale back-ups te maken van al je facturen, rapporten en financiële documenten door deze te downloaden en op te slaan op een eigen, veilige locatie. BigDogg is niet aansprakelijk voor verlies van gegevens als gevolg van technische storingen, beëindiging van het account of andere omstandigheden buiten onze directe controle.

5. GEGEVENSVERWERKING EN PRIVACY
Wij verwerken persoonsgegevens in overeenstemming met de Algemene Verordening Gegevensbescherming (AVG). Je gegevens worden uitsluitend gebruikt voor het leveren van de dienst en worden niet verkocht aan derden. Bij beëindiging van je account worden je gegevens verwijderd conform ons bewaarbeleid.

6. AANSPRAKELIJKHEIDSBEPERKING
BigDogg is niet aansprakelijk voor indirecte schade, gederfde inkomsten, gemiste belastingvoordelen of schade voortvloeiend uit onjuist gebruik van het platform. De totale aansprakelijkheid van BigDogg is beperkt tot het bedrag dat je in de afgelopen drie maanden aan ons hebt betaald.

7. INTELLECTUEEL EIGENDOM
Alle inhoud, functionaliteiten en technologie van BigDogg zijn eigendom van BigDogg en mogen niet worden gekopieerd, verspreid of gebruikt zonder schriftelijke toestemming.

8. WIJZIGINGEN
Wij behouden het recht voor deze voorwaarden te wijzigen. Wezenlijke wijzigingen worden ten minste 30 dagen van tevoren per e-mail aangekondigd. Voortgezet gebruik van de dienst na de ingangsdatum van de wijziging geldt als aanvaarding.

9. TOEPASSELIJK RECHT
Op deze voorwaarden is Nederlands recht van toepassing. Geschillen worden voorgelegd aan de bevoegde rechter in Nederland.

10. CONTACT
Voor vragen over deze voorwaarden: info@bigdogg.nl''';
    } else {
      return '''Terms & Conditions — BigDogg
Version 1.0 | Effective date: 1 January 2026

1. ABOUT BIGDOGG
BigDogg is an online accounting and invoicing service for freelancers in the Netherlands, provided by BigDogg (hereinafter: "BigDogg", "we", "us"). By using our services, you agree to these terms.

2. SERVICES
BigDogg provides tools for invoicing, expense management, VAT overviews and financial reporting. We strive for accuracy and availability of our services, but make no guarantees regarding completeness or suitability for specific tax or legal purposes.

3. SUBSCRIPTION AND PAYMENT
You start with a 30-day free trial. No payment method is required to start it, and it does not automatically charge you or convert into a paid subscription. After the trial ends, you must actively start a paid subscription via bigdogg.nl to continue using the service; if you don't, access simply ends.

You can extend your trial for free through the in-app referral program: for every 2 sign-ups via your referral link, you get 1 free extra month, up to a maximum of 3 bonus months (90 extra days).

The paid subscription costs €11.99 per month or €119.88 per year (€9.99 per month billed yearly), including VAT, and is started via bigdogg.nl. You may cancel at any time via the settings in the app. You retain access until the end of the current billing period.

4. RESPONSIBILITY FOR YOUR ADMINISTRATION
BigDogg supports you in managing your administration, but full responsibility for the accuracy, completeness and timely submission of your tax returns, invoices and other administrative obligations rests with you as the user. We strongly encourage you to regularly create local backups of all your invoices, reports and financial documents by downloading and saving them to a secure location of your own. BigDogg is not liable for data loss resulting from technical failures, account termination or other circumstances beyond our direct control.

5. DATA PROCESSING AND PRIVACY
We process personal data in accordance with the General Data Protection Regulation (GDPR). Your data is used solely to provide the service and is not sold to third parties. Upon account termination, your data will be deleted in accordance with our retention policy.

6. LIMITATION OF LIABILITY
BigDogg is not liable for indirect damages, lost revenue, missed tax benefits or damage resulting from improper use of the platform. BigDogg's total liability is limited to the amount you have paid us in the preceding three months.

7. INTELLECTUAL PROPERTY
All content, features and technology of BigDogg are owned by BigDogg and may not be copied, distributed or used without written permission.

8. CHANGES
We reserve the right to amend these terms. Material changes will be announced by email at least 30 days in advance. Continued use of the service after the effective date of the change constitutes acceptance.

9. GOVERNING LAW
These terms are governed by Dutch law. Disputes will be submitted to the competent court in the Netherlands.

10. CONTACT
For questions about these terms: info@bigdogg.nl''';
    }
  }
}

// ─── Support dialog ─────────────────────────────────────────────
class _SupportDialog extends StatefulWidget {
  final bool isNl;
  const _SupportDialog({required this.isNl});

  @override
  State<_SupportDialog> createState() => _SupportDialogState();
}

class _SupportDialogState extends State<_SupportDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  String _preferred = 'email'; // 'email' | 'video'
  bool _submitting = false;
  bool _submitted = false;
  String? _error;

  String t(String nl, String en) => widget.isNl ? nl : en;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final msg = _message.text.trim();
    if (name.isEmpty ||
        email.isEmpty ||
        msg.isEmpty ||
        !email.contains('@')) {
      setState(() => _error =
          t('Vul alle velden in.', 'Please fill in all fields.'));
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final ok = await SupportService.submit(
      name: name,
      email: email,
      message: msg,
      preferredContact: _preferred,
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (ok) {
        _submitted = true;
      } else {
        _error = t(
          'Versturen mislukt. Mail ons op info@bigdogg.nl',
          'Couldn\'t send. Email us at info@bigdogg.nl',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: BigDoggTheme.lightSurface,
      insetPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 680),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        child: SingleChildScrollView(
          child: _submitted ? _buildSuccess() : _buildForm(),
        ),
      ),
    );
  }

  Widget _buildSuccess() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: BigDoggTheme.success.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.check_rounded,
              color: BigDoggTheme.success, size: 32),
        ),
        const SizedBox(height: 16),
        Text(
          t('Bedankt!', 'Thanks!'),
          style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: BigDoggTheme.teal800,
              letterSpacing: -0.4),
        ),
        const SizedBox(height: 8),
        Text(
          t('Ik neem binnen 24 uur contact met je op.',
              'I\'ll be in touch within 24 hours.'),
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 14,
              color: BigDoggTheme.lightTextSecondary,
              height: 1.5),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: BigDoggTheme.teal800,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(t('Sluiten', 'Close')),
          ),
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                t('Stel je vraag', 'Ask a question'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: BigDoggTheme.teal800,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close,
                  color: BigDoggTheme.lightTextSecondary),
              onPressed: () => Navigator.of(context).pop(),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          t('Ik kom binnen 24 uur bij je terug.',
              'I\'ll get back to you within 24 hours.'),
          style: const TextStyle(
              fontSize: 13, color: BigDoggTheme.lightTextSecondary),
        ),
        const SizedBox(height: 18),
        _label(t('Naam', 'Name')),
        const SizedBox(height: 6),
        TextField(controller: _name, decoration: _decoration()),
        const SizedBox(height: 14),
        _label(t('E-mailadres', 'Email address')),
        const SizedBox(height: 6),
        TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: _decoration()),
        const SizedBox(height: 14),
        _label(t('Je vraag', 'Your question')),
        const SizedBox(height: 6),
        TextField(
            controller: _message, maxLines: 4, decoration: _decoration()),
        const SizedBox(height: 18),
        _label(t('Hoe wil je antwoord?', 'How would you like a reply?')),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
                child: _prefChip('email', Icons.email_outlined,
                    t('E-mail', 'Email'))),
            const SizedBox(width: 8),
            Expanded(
                child: _prefChip('video', Icons.videocam_outlined,
                    t('Videogesprek', 'Video call'))),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: BigDoggTheme.error.withOpacity(0.10),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_rounded,
                    color: BigDoggTheme.error, size: 16),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(_error!,
                        style: const TextStyle(
                            color: BigDoggTheme.error, fontSize: 12))),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _submitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: BigDoggTheme.teal800,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              textStyle: const TextStyle(
                  fontFamily: BigDoggTheme.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w700),
              elevation: 0,
            ),
            child: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white))
                : Text(t('Versturen', 'Send')),
          ),
        ),
      ],
    );
  }

  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: BigDoggTheme.teal800,
            letterSpacing: 0.1),
      );

  InputDecoration _decoration() => InputDecoration(
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: BigDoggTheme.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: BigDoggTheme.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide:
              const BorderSide(color: BigDoggTheme.teal800, width: 1.5),
        ),
      );

  Widget _prefChip(String value, IconData icon, String label) {
    final selected = _preferred == value;
    return GestureDetector(
      onTap: () => setState(() => _preferred = value),
      child: Container(
        padding:
            const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? BigDoggTheme.teal800
              : BigDoggTheme.lightSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? BigDoggTheme.teal800
                : BigDoggTheme.lightBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 16,
                color: selected
                    ? Colors.white
                    : BigDoggTheme.lightTextSecondary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                      ? Colors.white
                      : BigDoggTheme.lightTextPrimary,
                  fontSize: 13,
                  fontWeight:
                      selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small drawn Dutch flag. Replaces the 🇳🇱 emoji, which made Flutter web
/// download a ~710 KB colour-emoji font just to draw it.
class _NlFlag extends StatelessWidget {
  final double width;
  const _NlFlag({this.width = 16});

  @override
  Widget build(BuildContext context) {
    final h = width * 2 / 3;
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: Colors.black.withOpacity(0.15), width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: ColoredBox(color: Color(0xFFAE1C28))),
          Expanded(child: ColoredBox(color: Colors.white)),
          Expanded(child: ColoredBox(color: Color(0xFF21468B))),
        ],
      ),
    );
  }
}
