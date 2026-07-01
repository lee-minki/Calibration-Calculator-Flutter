import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/calibration_models.dart';

/// Local, file-backed store for [CalibrationRecord]s.
///
/// Records live in a single JSON file in the app documents directory; photos
/// are copied into a `record_photos/` subfolder so they survive the picker's
/// temporary cache. No backend — everything stays on device.
class RecordRepository extends ChangeNotifier {
  RecordRepository._();
  static final RecordRepository instance = RecordRepository._();

  static const _uuid = Uuid();
  static const String _fileName = 'calibration_records.json';
  static const String _photoDir = 'record_photos';

  final List<CalibrationRecord> _records = [];
  bool _loaded = false;

  /// Records, most recently updated first.
  List<CalibrationRecord> get records {
    final list = [..._records];
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  int get count => _records.length;

  /// Every distinct tag across all records, sorted.
  List<String> get allTags {
    final set = <String>{for (final r in _records) ...r.tags};
    final list = set.toList()..sort();
    return list;
  }

  Future<File> get _file async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<Directory> get _photosDirectory async {
    final dir = await getApplicationDocumentsDirectory();
    final d = Directory('${dir.path}/$_photoDir');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final f = await _file;
      if (await f.exists()) {
        final raw = jsonDecode(await f.readAsString()) as List;
        _records
          ..clear()
          ..addAll(
            raw.map((e) =>
                CalibrationRecord.fromJson(e as Map<String, dynamic>)),
          );
      }
    } catch (e) {
      debugPrint('RecordRepository.load failed: $e');
    }
    _loaded = true;
    notifyListeners();
  }

  CalibrationRecord? byId(String id) {
    for (final r in _records) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Builds a fresh record (not yet persisted).
  CalibrationRecord create() => CalibrationRecord(id: _uuid.v4());

  Future<void> upsert(CalibrationRecord record) async {
    record.touch();
    final i = _records.indexWhere((r) => r.id == record.id);
    if (i >= 0) {
      _records[i] = record;
    } else {
      _records.add(record);
    }
    await _persist();
    notifyListeners();
  }

  Future<void> delete(String id) async {
    final r = byId(id);
    if (r == null) return;
    for (final p in r.photos) {
      try {
        final f = File(p.path);
        if (await f.exists()) await f.delete();
      } catch (_) {/* best effort */}
    }
    _records.removeWhere((r) => r.id == id);
    await _persist();
    notifyListeners();
  }

  /// Copies a picked image into managed storage and returns the new path.
  Future<String> importPhoto(String sourcePath) async {
    final dir = await _photosDirectory;
    final ext = sourcePath.contains('.')
        ? sourcePath.substring(sourcePath.lastIndexOf('.'))
        : '.jpg';
    final dest = '${dir.path}/${_uuid.v4()}$ext';
    await File(sourcePath).copy(dest);
    return dest;
  }

  Future<void> _persist() async {
    try {
      final f = await _file;
      final data = _records.map((r) => r.toJson()).toList();
      await f.writeAsString(jsonEncode(data));
    } catch (e) {
      debugPrint('RecordRepository._persist failed: $e');
    }
  }
}
