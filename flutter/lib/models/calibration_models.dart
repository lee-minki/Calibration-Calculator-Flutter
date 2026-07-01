import 'dart:math' as math;

/// How the instrument's output relates to its input across the span.
enum TransferFunction {
  /// Output is proportional to input (e.g. pressure, level, temperature).
  linear,

  /// Output is proportional to the square root of input (e.g. DP flow).
  squareRoot,
}

extension TransferFunctionLabel on TransferFunction {
  String get label => switch (this) {
        TransferFunction.linear => 'Linear',
        TransferFunction.squareRoot => 'Square root (√)',
      };
}

/// A single test point in a calibration run.
///
/// Stores only the raw inputs (target [percent] of span and the measured
/// as-found / as-left readings). Ideal values and errors are derived by the
/// owning [CalibrationRecord] so they never go stale.
class CalibrationPoint {
  CalibrationPoint({
    required this.percent,
    this.asFound,
    this.asLeft,
  });

  /// Target point as a percentage of span (0, 25, 50, 75, 100, ...).
  final double percent;

  /// Reading before adjustment, in output units.
  double? asFound;

  /// Reading after adjustment, in output units.
  double? asLeft;

  CalibrationPoint copyWith({double? asFound, double? asLeft}) =>
      CalibrationPoint(
        percent: percent,
        asFound: asFound ?? this.asFound,
        asLeft: asLeft ?? this.asLeft,
      );

  Map<String, dynamic> toJson() => {
        'percent': percent,
        'asFound': asFound,
        'asLeft': asLeft,
      };

  factory CalibrationPoint.fromJson(Map<String, dynamic> j) => CalibrationPoint(
        percent: (j['percent'] as num).toDouble(),
        asFound: (j['asFound'] as num?)?.toDouble(),
        asLeft: (j['asLeft'] as num?)?.toDouble(),
      );
}

/// A photo attached to a record (before/after, nameplate, installation, ...).
class RecordPhoto {
  RecordPhoto({required this.path, this.caption = ''});

  /// Absolute path to the image file in the app documents directory.
  final String path;

  /// Free-form label, e.g. "As-Found", "As-Left", "Nameplate".
  String caption;

  Map<String, dynamic> toJson() => {'path': path, 'caption': caption};

  factory RecordPhoto.fromJson(Map<String, dynamic> j) => RecordPhoto(
        path: j['path'] as String,
        caption: (j['caption'] as String?) ?? '',
      );
}

/// A full calibration record for one instrument — the unit the PDF
/// certificate and CSV export are built from.
class CalibrationRecord {
  CalibrationRecord({
    required this.id,
    this.tag = '',
    this.description = '',
    this.location = '',
    this.manufacturer = '',
    this.model = '',
    this.serialNumber = '',
    this.inputLow = 0,
    this.inputHigh = 100,
    this.inputUnit = '%',
    this.outputLow = 4,
    this.outputHigh = 20,
    this.outputUnit = 'mA',
    this.transferFunction = TransferFunction.linear,
    this.tolerancePctSpan = 0.5,
    List<CalibrationPoint>? points,
    List<String>? tags,
    this.technician = '',
    this.calDate,
    this.nextDueDate,
    this.referenceStandard = '',
    this.environment = '',
    this.notes = '',
    List<RecordPhoto>? photos,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : points = points ?? defaultPoints(),
        tags = tags ?? <String>[],
        photos = photos ?? <RecordPhoto>[],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String tag;
  String description;
  String location;
  String manufacturer;
  String model;
  String serialNumber;

  double inputLow;
  double inputHigh;
  String inputUnit;
  double outputLow;
  double outputHigh;
  String outputUnit;
  TransferFunction transferFunction;

  /// Acceptance band as ± percent of output span.
  double tolerancePctSpan;

  List<CalibrationPoint> points;
  List<String> tags;
  String technician;
  DateTime? calDate;
  DateTime? nextDueDate;
  String referenceStandard;
  String environment;
  String notes;
  List<RecordPhoto> photos;
  final DateTime createdAt;
  DateTime updatedAt;

  /// Standard 5-point set: 0 / 25 / 50 / 75 / 100 %.
  static List<CalibrationPoint> defaultPoints() => const [0.0, 25, 50, 75, 100]
      .map((p) => CalibrationPoint(percent: p.toDouble()))
      .toList();

  double get outputSpan => outputHigh - outputLow;
  double get inputSpan => inputHigh - inputLow;

  /// Ideal output value at [percent] of span, honoring the transfer function.
  double idealOutputAt(double percent) {
    final frac = (percent / 100).clamp(0.0, 1.0);
    final shaped =
        transferFunction == TransferFunction.squareRoot ? math.sqrt(frac) : frac;
    return outputLow + shaped * outputSpan;
  }

  /// Input value applied at [percent] of span (for the report table).
  double inputAt(double percent) => inputLow + (percent / 100) * inputSpan;

  /// Error of [reading] versus ideal, as percent of output span.
  double? errorPctSpan(double percent, double? reading) {
    if (reading == null || outputSpan == 0) return null;
    return ((reading - idealOutputAt(percent)) / outputSpan) * 100;
  }

  bool _withinTolerance(double? err) =>
      err != null && err.abs() <= tolerancePctSpan + 1e-9;

  /// Overall as-left pass/fail. Null when no as-left readings are entered.
  bool? get passed {
    final errs = points
        .map((p) => errorPctSpan(p.percent, p.asLeft))
        .whereType<double>()
        .toList();
    if (errs.isEmpty) return null;
    return errs.every((e) => e.abs() <= tolerancePctSpan + 1e-9);
  }

  /// Largest absolute as-found error (% span), for "found out of tolerance".
  double? get maxAsFoundErrorPctSpan {
    final errs = points
        .map((p) => errorPctSpan(p.percent, p.asFound))
        .whereType<double>()
        .map((e) => e.abs())
        .toList();
    return errs.isEmpty ? null : errs.reduce(math.max);
  }

  bool asLeftPassedAt(double percent, double? reading) =>
      _withinTolerance(errorPctSpan(percent, reading));

  CalibrationRecord touch() {
    updatedAt = DateTime.now();
    return this;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tag': tag,
        'description': description,
        'location': location,
        'manufacturer': manufacturer,
        'model': model,
        'serialNumber': serialNumber,
        'inputLow': inputLow,
        'inputHigh': inputHigh,
        'inputUnit': inputUnit,
        'outputLow': outputLow,
        'outputHigh': outputHigh,
        'outputUnit': outputUnit,
        'transferFunction': transferFunction.name,
        'tolerancePctSpan': tolerancePctSpan,
        'points': points.map((p) => p.toJson()).toList(),
        'tags': tags,
        'technician': technician,
        'calDate': calDate?.toIso8601String(),
        'nextDueDate': nextDueDate?.toIso8601String(),
        'referenceStandard': referenceStandard,
        'environment': environment,
        'notes': notes,
        'photos': photos.map((p) => p.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory CalibrationRecord.fromJson(Map<String, dynamic> j) {
    DateTime? parseDate(Object? v) =>
        v == null ? null : DateTime.tryParse(v as String);
    return CalibrationRecord(
      id: j['id'] as String,
      tag: (j['tag'] as String?) ?? '',
      description: (j['description'] as String?) ?? '',
      location: (j['location'] as String?) ?? '',
      manufacturer: (j['manufacturer'] as String?) ?? '',
      model: (j['model'] as String?) ?? '',
      serialNumber: (j['serialNumber'] as String?) ?? '',
      inputLow: (j['inputLow'] as num?)?.toDouble() ?? 0,
      inputHigh: (j['inputHigh'] as num?)?.toDouble() ?? 100,
      inputUnit: (j['inputUnit'] as String?) ?? '%',
      outputLow: (j['outputLow'] as num?)?.toDouble() ?? 4,
      outputHigh: (j['outputHigh'] as num?)?.toDouble() ?? 20,
      outputUnit: (j['outputUnit'] as String?) ?? 'mA',
      transferFunction: TransferFunction.values.firstWhere(
        (t) => t.name == j['transferFunction'],
        orElse: () => TransferFunction.linear,
      ),
      tolerancePctSpan: (j['tolerancePctSpan'] as num?)?.toDouble() ?? 0.5,
      points: (j['points'] as List?)
          ?.map((e) => CalibrationPoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      tags: (j['tags'] as List?)?.map((e) => e as String).toList(),
      technician: (j['technician'] as String?) ?? '',
      calDate: parseDate(j['calDate']),
      nextDueDate: parseDate(j['nextDueDate']),
      referenceStandard: (j['referenceStandard'] as String?) ?? '',
      environment: (j['environment'] as String?) ?? '',
      notes: (j['notes'] as String?) ?? '',
      photos: (j['photos'] as List?)
          ?.map((e) => RecordPhoto.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdAt: parseDate(j['createdAt']),
      updatedAt: parseDate(j['updatedAt']),
    );
  }
}
