import 'package:flutter/material.dart';
import '../services/profile_service.dart';
import '../services/web_io.dart';
import '../theme.dart';

/// Settings section "Factuurontwerp" / "Invoice design": logo, PDF colors
/// and PDF font for invoices and quotes, with a small live preview.
class InvoiceDesignCard extends StatefulWidget {
  final bool isNl;
  const InvoiceDesignCard({super.key, required this.isNl});

  @override
  State<InvoiceDesignCard> createState() => _InvoiceDesignCardState();
}

class _InvoiceFont {
  final String value;
  final String labelNl;
  final String labelEn;
  final String? previewFamily;
  const _InvoiceFont(this.value, this.labelNl, this.labelEn, this.previewFamily);
}

class _InvoiceDesignCardState extends State<InvoiceDesignCard> {
  static const String _defaultPrimary = '#1B3A4B';
  static const String _defaultAccent = '#C9A96E';
  static const String _defaultFont = 'Helvetica';

  static const _fonts = <_InvoiceFont>[
    _InvoiceFont('Helvetica', 'Modern', 'Modern', null),
    _InvoiceFont('Times-Roman', 'Klassiek', 'Classic', 'serif'),
    _InvoiceFont('Courier', 'Typemachine', 'Monospace', 'monospace'),
  ];

  static const _swatches = <String>[
    '#1B3A4B', // BigDogg teal (default primary)
    '#C9A96E', // BigDogg gold (default accent)
    '#0F172A', // slate near-black
    '#1E40AF', // blue
    '#0E7490', // cyan
    '#15803D', // green
    '#A16207', // amber
    '#B91C1C', // red
    '#9333EA', // purple
    '#DB2777', // pink
    '#475569', // grey
    '#000000', // black
  ];

  String? _logoUrl;
  bool _uploadingLogo = false;
  bool _removingLogo = false;
  String _businessName = '';
  String _invoicePrimary = _defaultPrimary;
  String _invoiceAccent = _defaultAccent;
  String _invoiceFont = _defaultFont;
  bool _saving = false;
  String? _success;
  String? _error;

  bool get isNl => widget.isNl;

  @override
  void initState() {
    super.initState();
    final cached = ProfileService.peekProfile();
    if (cached != null && cached['profile'] != null) {
      _applyProfile(cached['profile']);
    }
    _loadProfile();
  }

  void _applyProfile(dynamic p) {
    _businessName = (p['business_name'] ?? p['full_name'] ?? '').toString();
    _logoUrl = (p['logo_url']?.toString() ?? '').isNotEmpty ? p['logo_url'] : null;
    _invoicePrimary = (p['invoice_primary_color']?.toString() ?? '').isNotEmpty
        ? p['invoice_primary_color']
        : _defaultPrimary;
    _invoiceAccent = (p['invoice_accent_color']?.toString() ?? '').isNotEmpty
        ? p['invoice_accent_color']
        : _defaultAccent;
    final font = p['invoice_font']?.toString();
    _invoiceFont = _fonts.any((f) => f.value == font) ? font! : _defaultFont;
  }

  Future<void> _loadProfile() async {
    final result = await ProfileService.getProfile();
    if (!mounted) return;
    if (result['success'] == true && result['profile'] != null) {
      setState(() => _applyProfile(result['profile']));
    }
  }

  Future<void> _pickAndUploadLogo() async {
    final picked = await pickFiles(
      accept: 'image/png,image/jpeg,image/jpg,image/webp',
    );
    if (picked == null || picked.isEmpty) return;
    final file = picked.first;
    setState(() {
      _uploadingLogo = true;
      _error = null;
      _success = null;
    });
    final result = await ProfileService.uploadLogo(
      bytes: file.bytes,
      fileName: file.name,
    );
    if (!mounted) return;
    setState(() {
      _uploadingLogo = false;
      if (result['success']) {
        _logoUrl = result['logo_url'];
        _success = isNl ? 'Logo opgeslagen' : 'Logo saved';
      } else {
        _error = result['message'];
      }
    });
  }

  Future<void> _removeLogo() async {
    setState(() {
      _removingLogo = true;
      _error = null;
      _success = null;
    });
    final result = await ProfileService.removeLogo();
    if (!mounted) return;
    setState(() {
      _removingLogo = false;
      if (result['success']) {
        _logoUrl = null;
        _success = isNl ? 'Logo verwijderd' : 'Logo removed';
      } else {
        _error = result['message'];
      }
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });
    final result = await ProfileService.saveProfile(
      invoicePrimaryColor: _invoicePrimary,
      invoiceAccentColor: _invoiceAccent,
      invoiceFont: _invoiceFont,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (result['success']) {
        _success = isNl ? 'Factuurontwerp opgeslagen' : 'Invoice design saved';
      } else {
        _error = result['message'];
      }
    });
  }

  Color _hexToColor(String hex) {
    var s = hex.trim();
    if (s.startsWith('#')) s = s.substring(1);
    if (s.length == 6) s = 'FF$s';
    return Color(int.tryParse(s, radix: 16) ?? 0xFF1B3A4B);
  }

  _InvoiceFont get _selectedFont =>
      _fonts.firstWhere((f) => f.value == _invoiceFont, orElse: () => _fonts.first);

  Future<void> _pickColor(
      {required String current, required void Function(String) onPicked}) async {
    final ctrl = TextEditingController(text: current);
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          String selected = ctrl.text.trim();
          return AlertDialog(
            title: Text(isNl ? 'Kies een kleur' : 'Pick a color'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _swatches.map((hex) {
                      final isSelected = hex.toLowerCase() == selected.toLowerCase();
                      return GestureDetector(
                        onTap: () {
                          setSt(() => ctrl.text = hex);
                          Navigator.pop(ctx, hex);
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: _hexToColor(hex),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected ? Colors.black : Colors.black12,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(isNl ? 'Of voer een hex-code in' : 'Or enter a hex code',
                      style: const TextStyle(
                          fontSize: 12,
                          color: BigDoggTheme.lightTextSecondary)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: ctrl,
                    decoration: const InputDecoration(
                      hintText: '#1B3A4B',
                      isDense: true,
                    ),
                    onChanged: (v) => setSt(() {}),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, null),
                  child: Text(isNl ? 'Annuleren' : 'Cancel')),
              ElevatedButton(
                onPressed: () {
                  var v = ctrl.text.trim();
                  if (v.isEmpty) {
                    Navigator.pop(ctx, null);
                    return;
                  }
                  if (!v.startsWith('#')) v = '#$v';
                  final ok = RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(v);
                  Navigator.pop(ctx, ok ? v.toUpperCase() : null);
                },
                child: Text(isNl ? 'Opslaan' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => onPicked(picked));
    }
  }

  Widget _colorSwatchRow({
    required String label,
    required String currentHex,
    required void Function(String) onPick,
  }) {
    return InkWell(
      onTap: () => _pickColor(current: currentHex, onPicked: onPick),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _hexToColor(currentHex),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.black12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  Text(currentHex,
                      style: const TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: BigDoggTheme.lightTextSecondary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                size: 18, color: BigDoggTheme.lightTextHint),
          ],
        ),
      ),
    );
  }

  Widget _subheading(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(text,
            style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: BigDoggTheme.lightTextPrimary)),
      );

  Widget _logoSection() {
    final busy = _uploadingLogo || _removingLogo;
    return Row(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: BigDoggTheme.lightBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: BigDoggTheme.lightBorder),
          ),
          child: _logoUrl != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.network(
                    _logoUrl!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.broken_image_outlined,
                        color: BigDoggTheme.lightTextHint),
                  ),
                )
              : const Icon(Icons.business_outlined,
                  size: 36, color: BigDoggTheme.lightTextHint),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: busy ? null : _pickAndUploadLogo,
                  icon: _uploadingLogo
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.upload_outlined, size: 18),
                  label: Text(
                    _uploadingLogo
                        ? (isNl ? 'Uploaden...' : 'Uploading...')
                        : _logoUrl != null
                            ? (isNl ? 'Logo wijzigen' : 'Change logo')
                            : (isNl ? 'Logo uploaden' : 'Upload logo'),
                    style: const TextStyle(fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BigDoggTheme.teal800,
                    padding:
                        const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                  ),
                ),
              ),
              if (_logoUrl != null)
                TextButton.icon(
                  onPressed: busy ? null : _removeLogo,
                  icon: _removingLogo
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.delete_outline, size: 16),
                  label: Text(isNl ? 'Logo verwijderen' : 'Remove logo',
                      style: const TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(
                    foregroundColor: BigDoggTheme.error,
                    minimumSize: const Size(0, 32),
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                isNl ? 'PNG, JPG of WEBP · max 2MB' : 'PNG, JPG or WEBP · max 2MB',
                style: const TextStyle(
                    fontSize: 11, color: BigDoggTheme.lightTextHint),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _fontSection() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _fonts.map((f) {
        return ChoiceChip(
          label: Text(isNl ? f.labelNl : f.labelEn,
              style: TextStyle(fontFamily: f.previewFamily, fontSize: 13)),
          selected: _invoiceFont == f.value,
          selectedColor: BigDoggTheme.teal800.withOpacity(0.12),
          onSelected: (_) => setState(() => _invoiceFont = f.value),
        );
      }).toList(),
    );
  }

  Widget _preview() {
    final primary = _hexToColor(_invoicePrimary);
    final accent = _hexToColor(_invoiceAccent);
    final family = _selectedFont.previewFamily;
    final name = _businessName.isNotEmpty
        ? _businessName
        : (isNl ? 'Jouw bedrijf' : 'Your business');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: BigDoggTheme.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (_logoUrl != null) ...[
                SizedBox(
                  width: 36,
                  height: 36,
                  child: Image.network(_logoUrl!,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontFamily: family,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: primary)),
              ),
              Text('2026-0001',
                  style: TextStyle(
                      fontFamily: family,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: primary)),
            ],
          ),
          const SizedBox(height: 6),
          Container(height: 3, color: accent),
          const SizedBox(height: 8),
          Text(isNl ? 'FACTUUR' : 'INVOICE',
              style: TextStyle(
                  fontFamily: family,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: accent)),
          const SizedBox(height: 4),
          Text(
            isNl
                ? 'Bedankt voor uw opdracht.'
                : 'Thank you for your business.',
            style: TextStyle(fontFamily: family, fontSize: 12, color: primary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCustomColor = _invoicePrimary.toUpperCase() != _defaultPrimary ||
        _invoiceAccent.toUpperCase() != _defaultAccent;
    return Container(
      decoration: BoxDecoration(
        color: BigDoggTheme.lightSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BigDoggTheme.lightBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isNl ? 'Factuurontwerp' : 'Invoice design',
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: BigDoggTheme.teal800)),
          const SizedBox(height: 4),
          Text(
            isNl
                ? 'Logo, kleuren en lettertype van je factuur- en offerte-PDF\'s.'
                : 'Logo, colors and font of your invoice and quote PDFs.',
            style: const TextStyle(
                fontSize: 13, color: BigDoggTheme.lightTextSecondary),
          ),
          if (_error != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                  color: BigDoggTheme.errorBg,
                  borderRadius: BorderRadius.circular(8)),
              child: Text(_error!,
                  style: const TextStyle(color: BigDoggTheme.error)),
            ),
          if (_success != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                  color: BigDoggTheme.successBg,
                  borderRadius: BorderRadius.circular(8)),
              child: Text(_success!,
                  style: const TextStyle(color: BigDoggTheme.success)),
            ),
          _subheading(isNl ? 'Bedrijfslogo' : 'Company logo'),
          _logoSection(),
          _subheading(isNl ? 'Kleuren' : 'Colors'),
          _colorSwatchRow(
            label: isNl ? 'Hoofdkleur (regels)' : 'Primary (lines & text)',
            currentHex: _invoicePrimary,
            onPick: (v) => _invoicePrimary = v,
          ),
          const Divider(height: 1),
          _colorSwatchRow(
            label: isNl ? 'Accentkleur (totaalstreep)' : 'Accent (totals line)',
            currentHex: _invoiceAccent,
            onPick: (v) => _invoiceAccent = v,
          ),
          if (isCustomColor)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _invoicePrimary = _defaultPrimary;
                  _invoiceAccent = _defaultAccent;
                }),
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(
                    isNl ? 'Herstel BigDogg kleuren' : 'Reset to BigDogg colors',
                    style: const TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  foregroundColor: BigDoggTheme.teal700,
                  minimumSize: const Size(0, 32),
                ),
              ),
            ),
          _subheading(isNl ? 'Lettertype' : 'Font'),
          _fontSection(),
          _subheading(isNl ? 'Voorbeeld' : 'Preview'),
          _preview(),
          const SizedBox(height: 6),
          Text(
            isNl
                ? 'Geldt voor de PDF van je facturen en offertes. Wijzigingen verschijnen op nieuwe verzendingen.'
                : 'Applies to the PDF of your invoices and quotes. Changes show on the next send.',
            style: const TextStyle(
                fontSize: 11, color: BigDoggTheme.lightTextHint),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text(isNl ? 'Ontwerp opslaan' : 'Save design'),
            ),
          ),
        ],
      ),
    );
  }
}
