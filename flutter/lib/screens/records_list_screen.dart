import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config.dart';
import '../models/calibration_models.dart';
import '../services/pro_service.dart';
import '../services/record_repository.dart';
import '../widgets/pro_upgrade_sheet.dart';
import 'record_editor_screen.dart';

const _accent = Color(0xFF00D4FF);
const _surface = Color(0xFF12121A);
const _card = Color(0xFF19192A);

/// Free tier keeps up to this many saved records; Pro is unlimited.
const int kFreeRecordLimit = 3;

class RecordsListScreen extends StatefulWidget {
  const RecordsListScreen({super.key});

  @override
  State<RecordsListScreen> createState() => _RecordsListScreenState();
}

class _RecordsListScreenState extends State<RecordsListScreen> {
  final _repo = RecordRepository.instance;
  String _query = '';
  String? _tagFilter;

  @override
  void initState() {
    super.initState();
    _repo.load();
  }

  List<CalibrationRecord> get _filtered {
    return _repo.records.where((r) {
      if (_tagFilter != null && !r.tags.contains(_tagFilter)) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return r.tag.toLowerCase().contains(q) ||
          r.description.toLowerCase().contains(q) ||
          r.location.toLowerCase().contains(q) ||
          r.serialNumber.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _newRecord() async {
    if (!ProService.instance.isPro && _repo.count >= kFreeRecordLimit) {
      final ok = await requirePro(context);
      if (!ok) return;
    }
    final rec = _repo.create();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RecordEditorScreen(record: rec, isNew: true),
      ),
    );
    setState(() {});
  }

  Future<void> _open(CalibrationRecord r) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RecordEditorScreen(record: r)),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _surface,
        title: const Text('Calibration Records'),
        actions: kIapEnabled
            ? [
                ListenableBuilder(
                  listenable: ProService.instance,
                  builder: (_, _) => ProService.instance.isPro
                      ? const Padding(
                          padding: EdgeInsets.only(right: 12),
                          child: Center(
                            child: Text('PRO',
                                style: TextStyle(
                                    color: _accent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12)),
                          ),
                        )
                      : TextButton(
                          onPressed: () => showProUpgradeSheet(context),
                          child: const Text('Go Pro',
                              style: TextStyle(color: _accent)),
                        ),
                ),
              ]
            : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _accent,
        foregroundColor: const Color(0xFF0A0A0F),
        onPressed: _newRecord,
        icon: const Icon(Icons.add),
        label: const Text('New'),
      ),
      body: ListenableBuilder(
        listenable: _repo,
        builder: (context, _) {
          final items = _filtered;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search tag, description, S/N…',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: _card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              if (_repo.allTags.isNotEmpty)
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      _tagChip(null, 'All'),
                      for (final t in _repo.allTags) _tagChip(t, t),
                    ],
                  ),
                ),
              if (!ProService.instance.isPro)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Text(
                    '${_repo.count}/$kFreeRecordLimit free records used',
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ),
              Expanded(
                child: items.isEmpty
                    ? _empty()
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: items.length,
                        itemBuilder: (_, i) => _recordCard(items[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tagChip(String? tag, String label) {
    final selected = _tagFilter == tag;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        backgroundColor: _card,
        selectedColor: _accent,
        labelStyle: TextStyle(
            color: selected ? const Color(0xFF0A0A0F) : Colors.white70,
            fontSize: 12),
        onSelected: (_) => setState(() => _tagFilter = tag),
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.assignment_outlined,
              size: 48, color: Colors.white24),
          const SizedBox(height: 12),
          const Text('No records yet',
              style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 4),
          const Text('Tap “New” to document a calibration',
              style: TextStyle(color: Colors.white38, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _recordCard(CalibrationRecord r) {
    final passed = r.passed;
    return Card(
      color: _surface,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => _open(r),
        title: Text(r.tag.isEmpty ? '(untagged)' : r.tag,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (r.description.isNotEmpty)
              Text(r.description,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(DateFormat('yyyy-MM-dd').format(r.calDate ?? r.updatedAt),
                style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (r.photos.isNotEmpty) ...[
              const Icon(Icons.photo, size: 14, color: Colors.white38),
              Text(' ${r.photos.length}',
                  style: const TextStyle(color: Colors.white38, fontSize: 12)),
              const SizedBox(width: 8),
            ],
            if (passed != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (passed ? const Color(0xFF22C55E) : Colors.redAccent)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(passed ? 'PASS' : 'FAIL',
                    style: TextStyle(
                        color: passed
                            ? const Color(0xFF22C55E)
                            : Colors.redAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.bold)),
              ),
          ],
        ),
      ),
    );
  }
}
