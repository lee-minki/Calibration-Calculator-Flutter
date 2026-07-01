import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:calibration_calculator/main.dart' as app;
import 'package:calibration_calculator/models/calibration_models.dart';
import 'package:calibration_calculator/services/record_repository.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App Store screenshots', (tester) async {
    await _seedSamples();

    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // iOS requires the Flutter surface be converted to an image before
    // takeScreenshot. Done once; later frames re-render into it.
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();

    // 1 — Loop (home)
    await binding.takeScreenshot('01_loop');

    // 2 — Positioner tab
    await tester.tap(find.text('Positioner'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('02_positioner');
    await tester.tap(find.text('Loop'));
    await tester.pumpAndSettle();

    // 3 — Records list (seeded PT-101 / TT-220)
    await tester.tap(find.byTooltip('Calibration Records'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('03_records');

    // 4 — Record detail, scrolled to the As-Found / As-Left table
    await tester.tap(find.text('PT-101'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('AS-FOUND / AS-LEFT'),
      280,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('04_record');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 5 — Sensor Tools (Pro features unlocked while kIapEnabled is false)
    await tester.tap(find.byTooltip('Sensor Tools (Pro)'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('05_sensor');
  });
}

Future<void> _seedSamples() async {
  final repo = RecordRepository.instance;
  await repo.load();

  final pt101 = CalibrationRecord(
    id: 'sample-pt101',
    tag: 'PT-101',
    description: 'Boiler drum pressure transmitter',
    location: 'Unit 1 / Boiler',
    manufacturer: 'Rosemount',
    model: '3051S',
    serialNumber: 'SN-22841',
    inputLow: 0, inputHigh: 100, inputUnit: 'bar',
    outputLow: 4, outputHigh: 20, outputUnit: 'mA',
    tolerancePctSpan: 0.5,
    points: [
      CalibrationPoint(percent: 0, asFound: 4.02, asLeft: 4.00),
      CalibrationPoint(percent: 25, asFound: 8.07, asLeft: 8.01),
      CalibrationPoint(percent: 50, asFound: 12.10, asLeft: 12.00),
      CalibrationPoint(percent: 75, asFound: 16.06, asLeft: 16.01),
      CalibrationPoint(percent: 100, asFound: 20.05, asLeft: 20.00),
    ],
    tags: ['pressure', 'unit-1', 'critical'],
    technician: 'M. Lee',
    calDate: DateTime(2026, 5, 27),
    nextDueDate: DateTime(2027, 5, 27),
    referenceStandard: 'Fluke 754 (S/N 9921)',
    environment: '23 C, 45 %RH',
    notes: 'As-found within tolerance; minor zero trim applied.',
  );

  final tt220 = CalibrationRecord(
    id: 'sample-tt220',
    tag: 'TT-220',
    description: 'Feedwater temperature (RTD)',
    location: 'Unit 1 / Feedwater',
    manufacturer: 'Yokogawa',
    model: 'YTA610',
    serialNumber: 'SN-55012',
    inputLow: 0, inputHigh: 200, inputUnit: 'C',
    outputLow: 4, outputHigh: 20, outputUnit: 'mA',
    tolerancePctSpan: 0.5,
    points: [
      CalibrationPoint(percent: 0, asFound: 4.01, asLeft: 4.00),
      CalibrationPoint(percent: 50, asFound: 12.03, asLeft: 12.00),
      CalibrationPoint(percent: 100, asFound: 19.98, asLeft: 20.00),
    ],
    tags: ['temperature', 'unit-1'],
    technician: 'M. Lee',
    calDate: DateTime(2026, 5, 26),
    nextDueDate: DateTime(2027, 5, 26),
    referenceStandard: 'Fluke 754',
  );

  if (repo.byId('sample-pt101') == null) await repo.upsert(pt101);
  if (repo.byId('sample-tt220') == null) await repo.upsert(tt220);
}
