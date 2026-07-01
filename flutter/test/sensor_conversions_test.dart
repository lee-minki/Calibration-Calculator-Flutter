import 'package:flutter_test/flutter_test.dart';
import 'package:calibration_calculator/services/sensor_conversions.dart';

void main() {
  group('RTD Pt100 (IEC 60751)', () {
    test('reference resistances', () {
      expect(RtdConverter.tempToResistance(0), closeTo(100.0, 0.01));
      // IEC 60751 table: 100 °C -> 138.5055 Ω
      expect(RtdConverter.tempToResistance(100), closeTo(138.5055, 0.01));
      // -50 °C -> 80.3063 Ω
      expect(RtdConverter.tempToResistance(-50), closeTo(80.3063, 0.01));
    });

    test('round-trips Ω -> °C -> Ω', () {
      for (final t in <double>[-100, -20, 0, 75, 200, 400]) {
        final r = RtdConverter.tempToResistance(t);
        expect(RtdConverter.resistanceToTemp(r), closeTo(t, 0.05),
            reason: 't=$t');
      }
    });

    test('Pt1000 scales with r0', () {
      expect(RtdConverter.tempToResistance(100, r0: 1000),
          closeTo(1385.055, 0.1));
    });
  });

  group('Thermocouple ITS-90', () {
    test('Type K reference EMF', () {
      expect(Thermocouple.tempToMv(ThermocoupleType.k, 0), closeTo(0.0, 0.001));
      // NIST: 100 °C -> 4.096 mV ; 1000 °C -> 41.276 mV
      expect(Thermocouple.tempToMv(ThermocoupleType.k, 100),
          closeTo(4.096, 0.01));
      expect(Thermocouple.tempToMv(ThermocoupleType.k, 1000),
          closeTo(41.276, 0.02));
    });

    test('Type J reference EMF', () {
      // NIST: 100 °C -> 5.269 mV
      expect(Thermocouple.tempToMv(ThermocoupleType.j, 100),
          closeTo(5.269, 0.01));
    });

    test('mV -> °C round-trips (reference 0 °C)', () {
      for (final type in ThermocoupleType.values) {
        for (final t in <double>[50, 250, 600]) {
          final mv = Thermocouple.tempToMv(type, t);
          expect(Thermocouple.mvToTemp(type, mv), closeTo(t, 0.5),
              reason: '$type t=$t');
        }
      }
    });

    test('cold-junction compensation', () {
      // Junction at 100 °C, reference at 25 °C: instrument sees the EMF
      // difference; compensated reading must recover ~100 °C.
      final emf100 = Thermocouple.tempToMv(ThermocoupleType.k, 100);
      final emf25 = Thermocouple.tempToMv(ThermocoupleType.k, 25);
      final measured = emf100 - emf25; // what the meter reads
      expect(
        Thermocouple.mvToTempCompensated(ThermocoupleType.k, measured, 25),
        closeTo(100.0, 0.5),
      );
    });
  });

  group('Hysteresis', () {
    test('max % of span', () {
      final r = hysteresis([4, 8, 12, 16, 20], [4, 8.16, 12, 16, 20], 16);
      // 0.16 / 16 * 100 = 1.0 %
      expect(r.maxPctSpan, closeTo(1.0, 0.001));
    });
  });
}
