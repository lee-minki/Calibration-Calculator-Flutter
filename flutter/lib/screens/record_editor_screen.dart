import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/calibration_models.dart';
import '../services/record_repository.dart';
import '../services/export_service.dart';

const _accent = Color(0xFF00D4FF);
const _surface = Color(0xFF12121A);
const _card = Color(0xFF19192A);

/// Create / edit a single calibration record.
class RecordEditorScreen extends StatefulWidget {
  const RecordEditorScreen({super.key, required this.record, this.isNew = false});

  final CalibrationRecord record;
  final bool isNew;

  @override
  State<RecordEditorScreen> createState() => _RecordEditorScreenState();
}

class _RecordEditorScreenState extends State<RecordEditorScreen> {
  late final CalibrationRecord r = widget.record;
  final _repo = RecordRepository.instance;
  final _picker = ImagePicker();

  // Text controllers for instrument + range + meta fields.
  late final Map<String, TextEditingController> _c = {
    'tag': TextEditingController(text: r.tag),
    'description': TextEditingController(text: r.description),
    'location': TextEditingController(text: r.location),
    'manufacturer': TextEditingController(text: r.manufacturer),
    'model': TextEditingController(text: r.model),
    'serial': TextEditingController(text: r.serialNumber),
    'inputLow': TextEditingController(text: _fmt(r.inputLow)),
    'inputHigh': TextEditingController(text: _fmt(r.inputHigh)),
    'inputUnit': TextEditingController(text: r.inputUnit),
    'outputLow': TextEditingController(text: _fmt(r.outputLow)),
    'outputHigh': TextEditingController(text: _fmt(r.outputHigh)),
    'outputUnit': TextEditingController(text: r.outputUnit),
    'tolerance': TextEditingController(text: _fmt(r.tolerancePctSpan)),
    'technician': TextEditingController(text: r.technician),
    'reference': TextEditingController(text: r.referenceStandard),
    'environment': TextEditingController(text: r.environment),
    'notes': TextEditingController(text: r.notes),
  };

  // Per-point readings.
  late final List<TextEditingController> _found = [
    for (final p in r.points) TextEditingController(text: _fmtN(p.asFound)),
  ];
  late final List<TextEditingController> _left = [
    for (final p in r.points) TextEditingController(text: _fmtN(p.asLeft)),
  ];

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  static String _fmtN(double? v) => v == null ? '' : _fmt(v);

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final c in [..._found, ..._left]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(String key, double fallback) =>
      double.tryParse(_c[key]!.text.trim()) ?? fallback;

  /// Pulls the live form state into the record model.
  void _sync() {
    r
      ..tag = _c['tag']!.text.trim()
      ..description = _c['description']!.text.trim()
      ..location = _c['location']!.text.trim()
      ..manufacturer = _c['manufacturer']!.text.trim()
      ..model = _c['model']!.text.trim()
      ..serialNumber = _c['serial']!.text.trim()
      ..inputLow = _num('inputLow', 0)
      ..inputHigh = _num('inputHigh', 100)
      ..inputUnit = _c['inputUnit']!.text.trim()
      ..outputLow = _num('outputLow', 4)
      ..outputHigh = _num('outputHigh', 20)
      ..outputUnit = _c['outputUnit']!.text.trim()
      ..tolerancePctSpan = _num('tolerance', 0.5)
      ..technician = _c['technician']!.text.trim()
      ..referenceStandard = _c['reference']!.text.trim()
      ..environment = _c['environment']!.text.trim()
      ..notes = _c['notes']!.text.trim();
    for (var i = 0; i < r.points.length; i++) {
      r.points[i].asFound = double.tryParse(_found[i].text.trim());
      r.points[i].asLeft = double.tryParse(_left[i].text.trim());
    }
  }

  Future<void> _save() async {
    _sync();
    await _repo.upsert(r);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Delete record?'),
        content: Text(r.tag.isEmpty ? 'This record' : r.tag),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete',
                style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _repo.delete(r.id);
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: _surface,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: _accent),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: _accent),
              title: const Text('Choose from library'),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked =
        await _picker.pickImage(source: source, maxWidth: 2000, imageQuality: 80);
    if (picked == null) return;
    final stored = await _repo.importPhoto(picked.path);
    setState(() => r.photos.add(RecordPhoto(path: stored, caption: 'As-Found')));
  }

  Future<void> _addTag() async {
    final controller = TextEditingController();
    final tag = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Add tag'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. pressure, unit-1'),
          onSubmitted: (v) => Navigator.pop(c, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, controller.text),
              child: const Text('Add')),
        ],
      ),
    );
    if (tag != null && tag.trim().isNotEmpty) {
      setState(() => r.tags.add(tag.trim()));
    }
  }

  Future<void> _pickDate(bool isDue) async {
    final initial = (isDue ? r.nextDueDate : r.calDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => isDue ? r.nextDueDate = picked : r.calDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _surface,
        title: Text(widget.isNew ? 'New Record' : 'Edit Record'),
        actions: [
          if (!widget.isNew)
            IconButton(
              icon: const Icon(Icons.ios_share, size: 20),
              tooltip: 'Export',
              onPressed: () {
                _sync();
                showExportSheet(context, r);
              },
            ),
          if (!widget.isNew)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _section('Instrument', [
            _field('tag', 'Tag number', hint: 'PT-101'),
            _field('description', 'Description', hint: 'Boiler drum pressure'),
            _field('location', 'Location / area'),
            Row(children: [
              Expanded(child: _field('manufacturer', 'Manufacturer')),
              const SizedBox(width: 8),
              Expanded(child: _field('model', 'Model')),
            ]),
            _field('serial', 'Serial number'),
          ]),
          _section('Range', [
            Row(children: [
              Expanded(child: _field('inputLow', 'Input low', number: true)),
              const SizedBox(width: 8),
              Expanded(child: _field('inputHigh', 'Input high', number: true)),
              const SizedBox(width: 8),
              SizedBox(width: 70, child: _field('inputUnit', 'Unit')),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _field('outputLow', 'Output low', number: true)),
              const SizedBox(width: 8),
              Expanded(child: _field('outputHigh', 'Output high', number: true)),
              const SizedBox(width: 8),
              SizedBox(width: 70, child: _field('outputUnit', 'Unit')),
            ]),
            const SizedBox(height: 12),
            _transferDropdown(),
            const SizedBox(height: 8),
            _field('tolerance', 'Tolerance (± % span)', number: true),
          ]),
          _multiPointSection(),
          _photosSection(),
          _section('Calibration details', [
            _field('technician', 'Technician'),
            Row(children: [
              Expanded(child: _dateTile('Cal date', r.calDate, false)),
              const SizedBox(width: 8),
              Expanded(child: _dateTile('Next due', r.nextDueDate, true)),
            ]),
            _field('reference', 'Reference standard', hint: 'Fluke 754 S/N…'),
            _field('environment', 'Environment', hint: '23 °C, 45 %RH'),
            _field('notes', 'Notes', lines: 3),
          ]),
          _tagsSection(),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: const Color(0xFF0A0A0F),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _save,
            child: const Text('Save record',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ---- section helpers ----

  Widget _section(String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(),
              style: const TextStyle(
                  color: Colors.white38, fontSize: 11, letterSpacing: 1)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _field(String key, String label,
      {String? hint, bool number = false, int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: _c[key],
        maxLines: lines,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : TextInputType.text,
        inputFormatters: number
            ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))]
            : null,
        onChanged: number ? (_) => setState(() {}) : null,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          isDense: true,
          filled: true,
          fillColor: _card,
          border:
              OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.white10),
          ),
        ),
      ),
    );
  }

  Widget _transferDropdown() {
    return DropdownButtonFormField<TransferFunction>(
      initialValue: r.transferFunction,
      dropdownColor: _card,
      decoration: InputDecoration(
        labelText: 'Transfer function',
        isDense: true,
        filled: true,
        fillColor: _card,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      items: TransferFunction.values
          .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
          .toList(),
      onChanged: (v) =>
          setState(() => r.transferFunction = v ?? TransferFunction.linear),
    );
  }

  Widget _multiPointSection() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('AS-FOUND / AS-LEFT',
                  style: TextStyle(
                      color: Colors.white38, fontSize: 11, letterSpacing: 1)),
              _passBadge(r.passed),
            ],
          ),
          const SizedBox(height: 8),
          // header row
          const Row(children: [
            _HCell('%', flex: 2),
            _HCell('Ideal', flex: 3),
            _HCell('As-Found', flex: 3),
            _HCell('As-Left', flex: 3),
            _HCell('Err%', flex: 2),
          ]),
          const Divider(color: Colors.white12, height: 12),
          for (var i = 0; i < r.points.length; i++) _pointRow(i),
        ],
      ),
    );
  }

  Widget _pointRow(int i) {
    final p = r.points[i];
    final ideal = r.idealOutputAt(p.percent);
    final leftErr = r.errorPctSpan(p.percent, double.tryParse(_left[i].text));
    final ok = leftErr == null ? null : leftErr.abs() <= r.tolerancePctSpan;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
              flex: 2,
              child: Text(p.percent.toStringAsFixed(0),
                  style: const TextStyle(color: Colors.white70))),
          Expanded(
              flex: 3,
              child: Text(ideal.toStringAsFixed(3),
                  style: const TextStyle(color: Colors.white38, fontSize: 12))),
          Expanded(flex: 3, child: _cellInput(_found[i])),
          Expanded(flex: 3, child: _cellInput(_left[i])),
          Expanded(
            flex: 2,
            child: Text(
              leftErr == null ? '—' : leftErr.toStringAsFixed(2),
              style: TextStyle(
                fontSize: 12,
                color: ok == null
                    ? Colors.white38
                    : (ok ? const Color(0xFF22C55E) : Colors.redAccent),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cellInput(TextEditingController c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: TextField(
        controller: c,
        keyboardType:
            const TextInputType.numberWithOptions(decimal: true, signed: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))
        ],
        style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
        textAlign: TextAlign.center,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 6),
          filled: true,
          fillColor: _card,
          border:
              OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: Colors.white10),
          ),
        ),
      ),
    );
  }

  Widget _passBadge(bool? passed) {
    if (passed == null) {
      return const Text('—', style: TextStyle(color: Colors.white38));
    }
    final pass = passed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: (pass ? const Color(0xFF22C55E) : Colors.redAccent)
            .withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        pass ? 'PASS' : 'FAIL',
        style: TextStyle(
          color: pass ? const Color(0xFF22C55E) : Colors.redAccent,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _photosSection() {
    return _section('Photos (before / after)', [
      SizedBox(
        height: 96,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (var i = 0; i < r.photos.length; i++) _photoThumb(i),
            GestureDetector(
              onTap: _addPhoto,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: _card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                child: const Icon(Icons.add_a_photo_outlined,
                    color: _accent),
              ),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _photoThumb(int i) {
    final photo = r.photos[i];
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Column(
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(File(photo.path),
                    width: 80, height: 80, fit: BoxFit.cover),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: GestureDetector(
                  onTap: () => setState(() => r.photos.removeAt(i)),
                  child: Container(
                    decoration: const BoxDecoration(
                        color: Colors.black54, shape: BoxShape.circle),
                    child: const Icon(Icons.close,
                        size: 16, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(
            width: 80,
            child: GestureDetector(
              onTap: () => _editCaption(i),
              child: Text(photo.caption,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: Colors.white54)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editCaption(int i) async {
    final controller = TextEditingController(text: r.photos[i].caption);
    final v = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Caption'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, controller.text),
              child: const Text('OK')),
        ],
      ),
    );
    if (v != null) setState(() => r.photos[i].caption = v);
  }

  Widget _dateTile(String label, DateTime? date, bool isDue) {
    return InkWell(
      onTap: () => _pickDate(isDue),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(color: Colors.white38, fontSize: 11)),
            const SizedBox(height: 4),
            Text(
              date == null ? 'Set…' : DateFormat('yyyy-MM-dd').format(date),
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tagsSection() {
    return _section('Tags', [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < r.tags.length; i++)
            Chip(
              label: Text(r.tags[i]),
              backgroundColor: _card,
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () => setState(() => r.tags.removeAt(i)),
            ),
          ActionChip(
            avatar: const Icon(Icons.add, size: 16, color: _accent),
            label: const Text('Add'),
            backgroundColor: _card,
            onPressed: _addTag,
          ),
        ],
      ),
    ]);
  }
}

class _HCell extends StatelessWidget {
  const _HCell(this.label, {required this.flex});
  final String label;
  final int flex;
  @override
  Widget build(BuildContext context) => Expanded(
        flex: flex,
        child: Text(label,
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
      );
}
