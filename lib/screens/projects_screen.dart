import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_config.dart';
import '../services/expenses_service.dart';
import '../services/offline_queue.dart';
import '../services/local_storage_service.dart';
import '../providers/app_provider.dart';
import '../theme.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});
  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  List<dynamic> _projects = [];
  bool _loading = true;

  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  /// Paint instantly from the last cached list so revisiting the tab never
  /// flashes a spinner; the network refresh updates in place underneath.
  void _bootstrapFromCache() {
    final cached = LocalStorageService.get('projects');
    if (cached is List && cached.isNotEmpty) {
      _projects = cached;
      _loading = false;
    }
  }

  Future<void> _load() async {
    if (_projects.isEmpty) setState(() => _loading = true);
    try {
      final token = await _getToken();
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/v1/projects/'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (!mounted) return;
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body);
        final fresh = (data['projects'] as List?) ?? const [];
        setState(() { _projects = fresh; _loading = false; });
        await LocalStorageService.save('projects', fresh);
      } else {
        setState(() => _loading = false);
      }
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _createProject(String name, String desc, String color) async {
    final token = await _getToken();
    final result = await OfflineQueue.postOrEnqueue(
      url: '${ApiConfig.baseUrl}/api/v1/projects/',
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: {'name': name, 'description': desc, 'color': color},
      label: 'Project: $name',
    );
    if (result['offline'] == true && mounted) {
      final isNl = context.read<AppProvider>().language == 'nl';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: BigDoggTheme.warning,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        content: Text(isNl
            ? 'Geen verbinding — project wordt later aangemaakt.'
            : 'Offline — project will be created later.'),
      ));
    }
    _load();
  }

  Future<void> _deleteProject(String id) async {
    final token = await _getToken();
    final result = await OfflineQueue.deleteOrEnqueue(
      url: '${ApiConfig.baseUrl}/api/v1/projects/$id',
      headers: {'Authorization': 'Bearer $token'},
      label: 'Project verwijderen: $id',
    );
    if (result['offline'] == true && mounted) {
      final isNl = context.read<AppProvider>().language == 'nl';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: BigDoggTheme.warning,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        content: Text(isNl
            ? 'Geen verbinding — wordt verwijderd zodra je online bent.'
            : 'Offline — will be deleted once you are back online.'),
      ));
      return;
    }
    _load();
  }

  Future<void> _addHoursToProject(String projectId, double hours, String date, String description) async {
    final token = await _getToken();
    final result = await OfflineQueue.postOrEnqueue(
      url: '${ApiConfig.baseUrl}/api/v1/hours/',
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: {
        'hours': hours,
        'date': date,
        'description': description,
        'project_id': projectId,
      },
      label: 'Uren bij project: ${hours}h $date',
    );
    if (result['offline'] == true && mounted) {
      final isNl = context.read<AppProvider>().language == 'nl';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: BigDoggTheme.warning,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        content: Text(isNl
            ? 'Geen verbinding — uren worden later verstuurd.'
            : 'Offline — hours will be sent later.'),
      ));
    }
    await _load();
  }

  Future<List<dynamic>> _fetchInvoices() async {
    try {
      final token = await _getToken();
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/v1/invoices/'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (r.statusCode == 200) return jsonDecode(r.body)['invoices'] ?? [];
    } catch (_) {}
    return [];
  }

  Future<void> _linkInvoiceToProject(String invoiceId, String projectId) async {
    final token = await _getToken();
    await http.patch(
      Uri.parse('${ApiConfig.baseUrl}/api/v1/invoices/$invoiceId'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode({'project_id': projectId}),
    );
    await _load();
  }

  @override
  void initState() { super.initState(); _bootstrapFromCache(); _load(); }

  void _showCreateDialog(bool isNl) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String color = '#1B3A4B';
    final colors = ['#1B3A4B', '#C9A96E', '#166534', '#1D4ED8', '#7C3AED', '#DC2626', '#EA580C'];

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(isNl ? 'Nieuw project' : 'New project'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: InputDecoration(labelText: isNl ? 'Naam' : 'Name'), autofocus: true),
              const SizedBox(height: 12),
              TextField(controller: descCtrl, decoration: InputDecoration(labelText: isNl ? 'Omschrijving' : 'Description')),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: colors.map((c) {
                  final col = Color(int.parse(c.replaceFirst('#', '0xFF')));
                  return GestureDetector(
                    onTap: () => setSt(() => color = c),
                    child: Container(
                      width: 32, height: 32,
                      decoration: BoxDecoration(
                        color: col, shape: BoxShape.circle,
                        border: Border.all(color: color == c ? BigDoggTheme.gold500 : Colors.transparent, width: 3),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isNl ? 'Annuleren' : 'Cancel')),
            ElevatedButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                _createProject(nameCtrl.text.trim(), descCtrl.text.trim(), color);
              },
              child: Text(isNl ? 'Aanmaken' : 'Create'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddHoursDialog(bool isNl, String projectId) async {
    final hoursCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String date = DateTime.now().toIso8601String().substring(0, 10);
    double? added;

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(isNl ? 'Uren toevoegen' : 'Log hours'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: hoursCtrl,
                decoration: InputDecoration(labelText: isNl ? 'Aantal uren' : 'Hours'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx, initialDate: DateTime.now(),
                    firstDate: DateTime(2000), lastDate: DateTime.now(),
                  );
                  if (picked != null) setSt(() => date = picked.toIso8601String().substring(0, 10));
                },
                child: InputDecorator(
                  decoration: InputDecoration(labelText: isNl ? 'Datum' : 'Date'),
                  child: Text(date),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                decoration: InputDecoration(labelText: isNl ? 'Omschrijving (optioneel)' : 'Description (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isNl ? 'Annuleren' : 'Cancel')),
            ElevatedButton(
              onPressed: () {
                final h = double.tryParse(hoursCtrl.text);
                if (h == null || h <= 0) return;
                added = h;
                Navigator.pop(ctx);
              },
              child: Text(isNl ? 'Opslaan' : 'Save'),
            ),
          ],
        ),
      ),
    );
    if (added != null) await _addHoursToProject(projectId, added!, date, descCtrl.text.trim());
  }

  Future<void> _showLinkInvoiceDialog(bool isNl, String projectId) async {
    final invoices = await _fetchInvoices();
    if (!mounted) return;
    String? picked;

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(isNl ? 'Factuur koppelen' : 'Link invoice'),
        content: invoices.isEmpty
            ? Text(isNl ? 'Geen facturen gevonden.' : 'No invoices found.')
            : SizedBox(
                width: double.maxFinite,
                height: 300,
                child: ListView.builder(
                  itemCount: invoices.length,
                  itemBuilder: (_, i) {
                    final inv = invoices[i];
                    final clientName = inv['clients']?['contact_name'] ?? inv['client_name'] ?? '';
                    return ListTile(
                      title: Text(inv['invoice_number'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: Text('$clientName  \u00b7  \u20ac${inv['total_incl_btw'] ?? 0}', style: const TextStyle(fontSize: 12)),
                      trailing: inv['project_id'] != null
                          ? const Icon(Icons.link, color: BigDoggTheme.teal700, size: 16)
                          : null,
                      onTap: () {
                        picked = inv['id'];
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(isNl ? 'Annuleren' : 'Cancel')),
        ],
      ),
    );
    if (picked != null) await _linkInvoiceToProject(picked!, projectId);
  }

  Future<Map<String, dynamic>?> _fetchEntries(String projectId) async {
    try {
      final token = await _getToken();
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/v1/projects/$projectId/entries'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (r.statusCode == 200) return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (_) {}
    return null;
  }

  void _showExpenseResult(Map<String, dynamic> result, bool isNl) {
    if (!mounted) return;
    if (result['offline'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: BigDoggTheme.warning,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        content: Text(isNl
            ? 'Geen verbinding — uitgave wordt later verwerkt.'
            : 'Offline — expense will be processed later.'),
      ));
    } else if (result['success'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: BigDoggTheme.error,
        behavior: SnackBarBehavior.floating,
        content: Text(result['message']?.toString() ??
            (isNl ? 'Er ging iets mis' : 'Something went wrong')),
      ));
    }
  }

  Future<void> _showAddExpenseDialog(bool isNl, String projectId) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add_circle_outline, color: BigDoggTheme.teal800),
              title: Text(isNl ? 'Nieuwe uitgave' : 'New expense'),
              onTap: () => Navigator.pop(ctx, 'new'),
            ),
            ListTile(
              leading: const Icon(Icons.link, color: BigDoggTheme.teal800),
              title: Text(isNl ? 'Bestaande uitgave koppelen' : 'Link existing expense'),
              onTap: () => Navigator.pop(ctx, 'link'),
            ),
          ],
        ),
      ),
    );
    if (choice == 'new') await _showNewExpenseDialog(isNl, projectId);
    if (choice == 'link') await _showLinkExpenseDialog(isNl, projectId);
  }

  Future<void> _showNewExpenseDialog(bool isNl, String projectId) async {
    final descCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    int btwRate = 21;
    String category = 'general';
    String date = DateTime.now().toIso8601String().substring(0, 10);
    bool save = false;

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(isNl ? 'Uitgave toevoegen' : 'Add expense'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: descCtrl,
                  decoration: InputDecoration(labelText: isNl ? 'Omschrijving' : 'Description'),
                  autofocus: true,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amtCtrl,
                  decoration: InputDecoration(labelText: isNl ? 'Bedrag ex BTW (€)' : 'Amount ex VAT (€)'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: btwRate,
                  decoration: const InputDecoration(labelText: 'BTW'),
                  items: const [
                    DropdownMenuItem(value: 21, child: Text('21%')),
                    DropdownMenuItem(value: 9, child: Text('9%')),
                    DropdownMenuItem(value: 0, child: Text('0%')),
                  ],
                  onChanged: (v) => setSt(() => btwRate = v!),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx, initialDate: DateTime.parse(date),
                      firstDate: DateTime(2000), lastDate: DateTime.now(),
                    );
                    if (picked != null) setSt(() => date = picked.toIso8601String().substring(0, 10));
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(labelText: isNl ? 'Datum' : 'Date'),
                    child: Text(date),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: InputDecoration(labelText: isNl ? 'Categorie' : 'Category'),
                  items: [
                    DropdownMenuItem(value: 'general', child: Text(isNl ? 'Algemeen' : 'General')),
                    DropdownMenuItem(value: 'travel', child: Text(isNl ? 'Reizen' : 'Travel')),
                    DropdownMenuItem(value: 'materials', child: Text(isNl ? 'Materialen' : 'Materials')),
                    const DropdownMenuItem(value: 'software', child: Text('Software')),
                    DropdownMenuItem(value: 'food', child: Text(isNl ? 'Eten & Drinken' : 'Food & Drinks')),
                    DropdownMenuItem(value: 'office', child: Text(isNl ? 'Kantoor' : 'Office')),
                    DropdownMenuItem(value: 'other', child: Text(isNl ? 'Overig' : 'Other')),
                  ],
                  onChanged: (v) => setSt(() => category = v!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isNl ? 'Annuleren' : 'Cancel')),
            ElevatedButton(
              onPressed: () {
                final amount = double.tryParse(amtCtrl.text.replaceAll(',', '.'));
                if (descCtrl.text.trim().isEmpty || amount == null || amount <= 0) return;
                save = true;
                Navigator.pop(ctx);
              },
              child: Text(isNl ? 'Opslaan' : 'Save'),
            ),
          ],
        ),
      ),
    );
    if (!save) return;
    final result = await ExpensesService.createExpense(
      description: descCtrl.text.trim(),
      amountExBtw: double.parse(amtCtrl.text.replaceAll(',', '.')),
      btwRate: btwRate,
      category: category,
      expenseDate: date,
      projectId: projectId,
    );
    _showExpenseResult(result, isNl);
    await _load();
  }

  Future<void> _showLinkExpenseDialog(bool isNl, String projectId) async {
    final res = await ExpensesService.getExpenses();
    if (!mounted) return;
    final unlinked = ((res['expenses'] as List?) ?? const [])
        .where((e) => e['project_id'] == null)
        .take(50)
        .toList();
    String? picked;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isNl ? 'Uitgave koppelen' : 'Link expense'),
        content: unlinked.isEmpty
            ? Text(isNl ? 'Geen ongekoppelde uitgaven gevonden.' : 'No unlinked expenses found.')
            : SizedBox(
                width: double.maxFinite,
                height: 300,
                child: ListView.builder(
                  itemCount: unlinked.length,
                  itemBuilder: (_, i) {
                    final e = unlinked[i];
                    return ListTile(
                      title: Text(e['description'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: Text('${e['expense_date'] ?? ''}  \u00b7  \u20ac${_fmt(e['amount_ex_btw'])} ex BTW', style: const TextStyle(fontSize: 12)),
                      onTap: () {
                        picked = e['id'];
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isNl ? 'Annuleren' : 'Cancel')),
        ],
      ),
    );
    if (picked == null) return;
    final result = await ExpensesService.setExpenseProject(picked!, projectId);
    _showExpenseResult(result, isNl);
    await _load();
  }

  Future<void> _unlinkExpense(bool isNl, String expenseId) async {
    final result = await ExpensesService.setExpenseProject(expenseId, null);
    _showExpenseResult(result, isNl);
    await _load();
  }

  void _showDetail(Map p, bool isNl) {
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => _ProjectDetailSheet(
        project: p,
        isNl: isNl,
        currentProject: () => _projects.firstWhere((x) => x['id'] == p['id'], orElse: () => p) as Map,
        loadEntries: () => _fetchEntries(p['id']),
        onAddHours: () => _showAddHoursDialog(isNl, p['id']),
        onAddExpense: () => _showAddExpenseDialog(isNl, p['id']),
        onLinkInvoice: () => _showLinkInvoiceDialog(isNl, p['id']),
        onUnlinkExpense: (id) => _unlinkExpense(isNl, id),
        onDelete: () => _deleteProject(p['id']),
        fmt: _fmt,
        row: _row,
      ),
    );
  }

  String _fmt(dynamic v) => (v is num) ? v.toStringAsFixed(2) : (v?.toString() ?? '0');

  Widget _row(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: BigDoggTheme.lightTextSecondary, fontSize: 14)),
        Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, fontSize: bold ? 15 : 14, color: BigDoggTheme.teal800)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final isNl = context.watch<AppProvider>().language == 'nl';
    return Stack(
      children: [
        _loading
            ? const Center(child: CircularProgressIndicator())
            : _projects.isEmpty
                ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.folder_outlined, size: 64, color: BigDoggTheme.lightTextHint),
                    const SizedBox(height: 16),
                    Text(isNl ? 'Nog geen projecten' : 'No projects yet',
                        style: const TextStyle(fontSize: 18, color: BigDoggTheme.lightTextSecondary)),
                    const SizedBox(height: 8),
                    Text(isNl ? 'Tik + om een project aan te maken' : 'Tap + to create a project',
                        style: const TextStyle(color: BigDoggTheme.lightTextHint)),
                  ]))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _projects.length,
                    itemBuilder: (_, i) {
                      final p = _projects[i];
                      final col = Color(int.parse((p['color'] ?? '#1B3A4B').replaceFirst('#', '0xFF')));
                      return GestureDetector(
                        onTap: () => _showDetail(p, isNl),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: BigDoggTheme.lightSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: BigDoggTheme.lightBorder),
                          ),
                          child: Row(
                            children: [
                              Container(width: 12, height: 12, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(p['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, color: BigDoggTheme.teal800)),
                                  Text('${p['invoice_count'] ?? 0} ${isNl ? 'facturen' : 'invoices'} \u00b7 \u20ac${_fmt(p['total_revenue'])} ${isNl ? 'omzet' : 'revenue'} \u00b7 ${_fmt(p['total_hours'])}u \u00b7 \u20ac${_fmt(p['total_expenses'])} ${isNl ? 'kosten' : 'expenses'}',
                                      style: const TextStyle(fontSize: 12, color: BigDoggTheme.lightTextSecondary)),
                                ]),
                              ),
                              Text('\u20ac${_fmt(p['profit'])}', style: const TextStyle(fontWeight: FontWeight.bold, color: BigDoggTheme.teal800)),
                              const SizedBox(width: 6),
                              const Icon(Icons.chevron_right, color: BigDoggTheme.lightTextSecondary, size: 18),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
        Positioned(bottom: 16, right: 16,
            child: FloatingActionButton(onPressed: () => _showCreateDialog(isNl), child: const Icon(Icons.add))),
      ],
    );
  }
}
class _ProjectDetailSheet extends StatefulWidget {
  final Map project;
  final bool isNl;
  final Map Function() currentProject;
  final Future<Map<String, dynamic>?> Function() loadEntries;
  final Future<void> Function() onAddHours;
  final Future<void> Function() onAddExpense;
  final Future<void> Function() onLinkInvoice;
  final Future<void> Function(String expenseId) onUnlinkExpense;
  final Future<void> Function() onDelete;
  final String Function(dynamic) fmt;
  final Widget Function(String, String, {bool bold}) row;

  const _ProjectDetailSheet({
    required this.project,
    required this.isNl,
    required this.currentProject,
    required this.loadEntries,
    required this.onAddHours,
    required this.onAddExpense,
    required this.onLinkInvoice,
    required this.onUnlinkExpense,
    required this.onDelete,
    required this.fmt,
    required this.row,
  });

  @override
  State<_ProjectDetailSheet> createState() => _ProjectDetailSheetState();
}

class _ProjectDetailSheetState extends State<_ProjectDetailSheet> {
  late Map _p = widget.project;
  Map<String, dynamic>? _entries;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  Future<void> _loadEntries() async {
    final e = await widget.loadEntries();
    if (mounted) setState(() => _entries = e);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {}
    if (!mounted) return;
    setState(() { _p = widget.currentProject(); _busy = false; });
    await _loadEntries();
  }

  ButtonStyle get _btnStyle => OutlinedButton.styleFrom(
        foregroundColor: BigDoggTheme.teal800,
        side: const BorderSide(color: BigDoggTheme.teal800),
        padding: const EdgeInsets.symmetric(vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      );

  Widget _action(IconData icon, String label, Future<void> Function() action) => Expanded(
        child: OutlinedButton.icon(
          onPressed: _busy ? null : () => _run(action),
          icon: Icon(icon, size: 16),
          label: Text(label, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis),
          style: _btnStyle,
        ),
      );

  Widget _entryTile(String title, String subtitle, String trailing, {Widget? action}) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(title.isEmpty ? '—' : title, style: const TextStyle(fontSize: 14, color: BigDoggTheme.teal800)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: BigDoggTheme.lightTextSecondary)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(trailing, style: const TextStyle(fontWeight: FontWeight.w600, color: BigDoggTheme.teal800)),
            if (action != null) action,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isNl = widget.isNl;
    final p = _p;
    final fmt = widget.fmt;
    final row = widget.row;
    final color = Color(int.parse((p['color'] ?? '#1B3A4B').replaceFirst('#', '0xFF')));
    final expenses = (_entries?['expenses'] as List?) ?? const [];
    final hours = (_entries?['hours'] as List?) ?? const [];
    return DraggableScrollableSheet(
      initialChildSize: 0.65, minChildSize: 0.4, maxChildSize: 0.92, expand: false,
      builder: (_, ctrl) => Container(
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(
          children: [
            Container(margin: const EdgeInsets.symmetric(vertical: 10), width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(p['name'] ?? '', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: BigDoggTheme.teal800))),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: BigDoggTheme.error),
                    onPressed: () { Navigator.pop(context); widget.onDelete(); },
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      _action(Icons.access_time, isNl ? 'Uren toevoegen' : 'Log hours', widget.onAddHours),
                      const SizedBox(width: 10),
                      _action(Icons.shopping_bag_outlined, isNl ? 'Uitgave toevoegen' : 'Add expense', widget.onAddExpense),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _action(Icons.receipt_long_outlined, isNl ? 'Factuur koppelen' : 'Link invoice', widget.onLinkInvoice),
                    ],
                  ),
                ],
              ),
            ),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                controller: ctrl,
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    row(isNl ? 'Facturen' : 'Invoices', '${p['invoice_count'] ?? 0}'),
                    row(isNl ? 'Omzet ex BTW' : 'Revenue ex VAT', '€${fmt(p['total_revenue'])}'),
                    row(isNl ? 'Kosten ex BTW' : 'Expenses ex VAT', '€${fmt(p['total_expenses'])}'),
                    const Divider(),
                    row(isNl ? 'Winst' : 'Profit', '€${fmt(p['profit'])}', bold: true),
                    row(isNl ? 'Uren' : 'Hours', '${fmt(p['total_hours'])} u'),
                    if ((p['description'] ?? '').isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Align(alignment: Alignment.centerLeft,
                          child: Text(p['description'], style: const TextStyle(color: BigDoggTheme.lightTextSecondary, fontSize: 14))),
                    ],
                    const SizedBox(height: 8),
                    if (_entries == null)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    else ...[
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text('${isNl ? 'Uitgaven' : 'Expenses'} (${expenses.length})',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: BigDoggTheme.teal800)),
                        children: expenses.isEmpty
                            ? [Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(isNl ? 'Nog geen uitgaven' : 'No expenses yet',
                                    style: const TextStyle(color: BigDoggTheme.lightTextHint, fontSize: 13)))]
                            : expenses.map<Widget>((e) => _entryTile(
                                  e['description'] ?? '',
                                  '${e['expense_date'] ?? ''} · ${e['btw_rate'] ?? 0}% BTW',
                                  '€${fmt(e['amount_ex_btw'])}',
                                  action: IconButton(
                                    tooltip: isNl ? 'Ontkoppelen' : 'Unlink',
                                    icon: const Icon(Icons.link_off, size: 18, color: BigDoggTheme.lightTextSecondary),
                                    onPressed: _busy ? null : () => _run(() => widget.onUnlinkExpense(e['id'])),
                                  ),
                                )).toList(),
                      ),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text('${isNl ? 'Uren' : 'Hours'} (${hours.length})',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: BigDoggTheme.teal800)),
                        children: hours.isEmpty
                            ? [Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(isNl ? 'Nog geen uren' : 'No hours yet',
                                    style: const TextStyle(color: BigDoggTheme.lightTextHint, fontSize: 13)))]
                            : hours.map<Widget>((h) => _entryTile(
                                  h['description'] ?? '',
                                  h['date'] ?? '',
                                  '${fmt(h['hours'])} u',
                                )).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
