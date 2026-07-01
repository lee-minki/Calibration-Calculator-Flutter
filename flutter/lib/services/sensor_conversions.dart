/// Pure sensor-conversion math for the Pro "Sensor tools" module.
///
/// * RTD: IEC 60751 Callendar–Van Dusen (Pt100 / Pt1000, α = 0.00385).
/// * Thermocouple: NIST ITS-90 polynomials (Type K & J), with cold-junction
///   compensation.
/// * Hysteresis: difference between up-scale and down-scale readings.
library;

import 'dart:math' as math;

// ---------------------------------------------------------------- RTD

class RtdConverter {
  // IEC 60751 coefficients (α = 0.00385055).
  static const double a = 3.9083e-3;
  static const double b = -5.775e-7;
  static const double c = -4.183e-12; // applies only for t < 0 °C

  /// Resistance (Ω) at temperature [t] (°C) for a sensor of nominal [r0].
  static double tempToResistance(double t, {double r0 = 100}) {
    if (t >= 0) {
      return r0 * (1 + a * t + b * t * t);
    }
    return r0 * (1 + a * t + b * t * t + c * (t - 100) * t * t * t);
  }

  /// Temperature (°C) for a measured resistance [r] (Ω), nominal [r0].
  static double resistanceToTemp(double r, {double r0 = 100}) {
    if (r >= r0) {
      // t ≥ 0: closed-form inverse of the quadratic.
      final disc = a * a - 4 * b * (1 - r / r0);
      return (-a + math.sqrt(disc)) / (2 * b);
    }
    // t < 0: Newton–Raphson on the full CVD equation.
    double t = (r / r0 - 1) / a; // linear seed
    for (var i = 0; i < 100; i++) {
      final f = tempToResistance(t, r0: r0) - r;
      final dfdt =
          r0 * (a + 2 * b * t + c * (4 * t * t * t - 300 * t * t));
      final step = f / dfdt;
      t -= step;
      if (step.abs() < 1e-6) break;
    }
    return t;
  }
}

// ---------------------------------------------------------------- Thermocouple

enum ThermocoupleType { k, j }

extension ThermocoupleLabel on ThermocoupleType {
  String get label => switch (this) {
        ThermocoupleType.k => 'Type K',
        ThermocoupleType.j => 'Type J',
      };
}

/// One polynomial segment valid over a [min]..[max] domain.
class _Segment {
  const _Segment(this.min, this.max, this.coeffs, [this.exp]);
  final double min;
  final double max;
  final List<double> coeffs;

  /// Optional Gaussian term a0·exp(a1·(t − a2)²) (Type K direct only).
  final List<double>? exp;

  bool contains(double x) => x >= min - 1e-9 && x <= max + 1e-9;

  double eval(double x) {
    var sum = 0.0;
    for (var i = 0; i < coeffs.length; i++) {
      sum += coeffs[i] * math.pow(x, i);
    }
    if (exp != null) {
      sum += exp![0] * math.exp(exp![1] * math.pow(x - exp![2], 2));
    }
    return sum;
  }
}

class Thermocouple {
  // NIST ITS-90 direct (°C → mV) coefficients.
  static final Map<ThermocoupleType, List<_Segment>> _direct = {
    ThermocoupleType.k: [
      _Segment(-270, 0, [
        0.0,
        0.394501280250e-1,
        0.236223735980e-4,
        -0.328589067840e-6,
        -0.499048287770e-8,
        -0.675090591730e-10,
        -0.574103274280e-12,
        -0.310888728940e-14,
        -0.104516093650e-16,
        -0.198892668780e-19,
        -0.163226974860e-22,
      ]),
      _Segment(0, 1372, [
        -0.176004136860e-1,
        0.389212049750e-1,
        0.185587700320e-4,
        -0.994575928740e-7,
        0.318409457190e-9,
        -0.560728448890e-12,
        0.560750590590e-15,
        -0.320207200030e-18,
        0.971511471520e-22,
        -0.121047212750e-25,
      ], [
        0.118597600000e0,
        -0.118343200000e-3,
        0.126968600000e3,
      ]),
    ],
    ThermocoupleType.j: [
      _Segment(-210, 760, [
        0.0,
        0.503811878150e-1,
        0.304758369300e-4,
        -0.856810657200e-7,
        0.132281952950e-9,
        -0.170529583370e-12,
        0.209480906970e-15,
        -0.125383953360e-18,
        0.156317256970e-22,
      ]),
      _Segment(760, 1200, [
        0.296456256810e3,
        -0.149761277860e1,
        0.317871039240e-2,
        -0.318476867010e-5,
        0.157208190040e-8,
        -0.306913690560e-12,
      ]),
    ],
  };

  // NIST ITS-90 inverse (mV → °C) coefficients.
  static final Map<ThermocoupleType, List<_Segment>> _inverse = {
    ThermocoupleType.k: [
      _Segment(-5.891, 0, [
        0.0,
        2.5173462e1,
        -1.1662878e0,
        -1.0833638e0,
        -8.9773540e-1,
        -3.7342377e-1,
        -8.6632643e-2,
        -1.0450598e-2,
        -5.1920577e-4,
      ]),
      _Segment(0, 20.644, [
        0.0,
        2.508355e1,
        7.860106e-2,
        -2.503131e-1,
        8.315270e-2,
        -1.228034e-2,
        9.804036e-4,
        -4.413030e-5,
        1.057734e-6,
        -1.052755e-8,
      ]),
      _Segment(20.644, 54.886, [
        -1.318058e2,
        4.830222e1,
        -1.646031e0,
        5.464731e-2,
        -9.650715e-4,
        8.802193e-6,
        -3.110810e-8,
      ]),
    ],
    ThermocoupleType.j: [
      _Segment(-8.095, 0, [
        0.0,
        1.9528268e1,
        -1.2286185e0,
        -1.0752178e0,
        -5.9086933e-1,
        -1.7256713e-1,
        -2.8131513e-2,
        -2.3963370e-3,
        -8.3823321e-5,
      ]),
      _Segment(0, 42.919, [
        0.0,
        1.978425e1,
        -2.001204e-1,
        1.036969e-2,
        -2.549687e-4,
        3.585153e-6,
        -5.344285e-8,
        5.099890e-10,
      ]),
      _Segment(42.919, 69.553, [
        -3.11358187e3,
        3.00543684e2,
        -9.94773230e0,
        1.70276630e-1,
        -1.43033468e-3,
        4.73886084e-6,
      ]),
    ],
  };

  static _Segment _pick(List<_Segment> segs, double x) =>
      segs.firstWhere((s) => s.contains(x), orElse: () => segs.last);

  /// Thermoelectric voltage (mV) at temperature [t] (°C), reference 0 °C.
  static double tempToMv(ThermocoupleType type, double t) =>
      _pick(_direct[type]!, t).eval(t);

  /// Temperature (°C) for voltage [mv] (mV), reference 0 °C.
  static double mvToTemp(ThermocoupleType type, double mv) =>
      _pick(_inverse[type]!, mv).eval(mv);

  /// Temperature (°C) for a junction reading of [measuredMv] when the cold
  /// (reference) junction is at [coldJunctionC] rather than 0 °C.
  static double mvToTempCompensated(
    ThermocoupleType type,
    double measuredMv,
    double coldJunctionC,
  ) {
    final total = measuredMv + tempToMv(type, coldJunctionC);
    return mvToTemp(type, total);
  }
}

// ---------------------------------------------------------------- Hysteresis

class HysteresisResult {
  HysteresisResult(this.perPoint, this.maxPctSpan);
  final List<double> perPoint; // |up − down| as % of span, per point
  final double maxPctSpan;
}

/// Hysteresis between up-scale and down-scale readings at matching points,
/// expressed as percent of [span].
HysteresisResult hysteresis(
  List<double> up,
  List<double> down,
  double span,
) {
  final n = math.min(up.length, down.length);
  final per = <double>[];
  for (var i = 0; i < n; i++) {
    per.add(span == 0 ? 0 : ((up[i] - down[i]).abs() / span) * 100);
  }
  final maxV = per.isEmpty ? 0.0 : per.reduce(math.max);
  return HysteresisResult(per, maxV);
}
