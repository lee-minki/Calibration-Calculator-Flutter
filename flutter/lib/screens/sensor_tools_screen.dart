import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/sensor_conversions.dart';

const _accent = Color(0xFF00D4FF);
const _surface = Color(0xFF12121A);
const _card = Color(0xFF19192A);

/// Pro "Sensor tools": RTD, thermocouple and hysteresis calculators.
class SensorToolsScreen extends StatefulWidget {
  const SensorToolsScreen({super.key});

  @override
  State<SensorToolsScreen> createState() => _SensorToolsScreenState();
}

class _SensorToolsScreenState extends State<SensorToolsScreen> {
  int _tool = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _surface,
        title: const Text('Sensor Tools'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('RTD')),
                ButtonSegment(value: 1, label: Text('Thermocouple')),
                ButtonSegment(value: 2, label: Text('Hysteresis')),
              ],
              selected: {_tool},
              onSelectionChanged: (s) => setState(() => _tool = s.first),
              showSelectedIcon: false,
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tool,
              children: const [
                _RtdTool(),
                _ThermocoupleTool(),
                _HysteresisTool(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Shared bits -----------------------------------------------------------------

InputDecoration _dec(String label, {String? suffix}) => InputDecoration(
      labelText: label,
      suffixText: suffix,
      isDense: true,
      filled: true,
      fillColor: _card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    );

const _numKeyboard =
    TextInputType.numberWithOptions(decimal: true, signed: true);
final _numFormatters = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))];

class _ResultBox extends StatelessWidget {
  const _ResultBox(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(
                  color: Colors.white38, fontSize: 11, letterSpacing: 1)),
          const SizedBox(height: 6),
          Text(value,
              style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  color: _accent)),
        ],
      ),
    );
  }
}

String _fmt(double v) =>
    v.isNaN || v.isInfinite ? '—' : v.toStringAsFixed(3);

// RTD -------------------------------------------------------------------------

class _RtdTool extends StatefulWidget {
  const _RtdTool();
  @override
  State<_RtdTool> createState() => _RtdToolState();
}

class _RtdToolState extends State<_RtdTool> {
  final _input = TextEditingController(text: '100');
  bool _resToTemp = true; // true: Ω→°C, false: °C→Ω
  double _r0 = 100; // Pt100 / Pt1000

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final x = double.tryParse(_input.text) ?? 0;
    final out = _resToTemp
        ? RtdConverter.resistanceToTemp(x, r0: _r0)
        : RtdConverter.tempToResistance(x, r0: _r0);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Ω → °C')),
            ButtonSegment(value: false, label: Text('°C → Ω')),
          ],
          selected: {_resToTemp},
          onSelectionChanged: (s) => setState(() => _resToTemp = s.first),
          showSelectedIcon: false,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Text('Sensor', style: TextStyle(color: Colors.white54)),
            const SizedBox(width: 12),
            ChoiceChip(
              label: const Text('Pt100'),
              selected: _r0 == 100,
              onSelected: (_) => setState(() => _r0 = 100),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Pt1000'),
              selected: _r0 == 1000,
              onSelected: (_) => setState(() => _r0 = 1000),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _input,
          keyboardType: _numKeyboard,
          inputFormatters: _numFormatters,
          onChanged: (_) => setState(() {}),
          decoration: _dec(_resToTemp ? 'Resistance' : 'Temperature',
              suffix: _resToTemp ? 'Ω' : '°C'),
        ),
        _ResultBox(
          _resToTemp ? 'TEMPERATURE' : 'RESISTANCE',
          _resToTemp ? '${_fmt(out)} °C' : '${_fmt(out)} Ω',
        ),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text('IEC 60751 Callendar–Van Dusen (α = 0.00385)',
              style: TextStyle(color: Colors.white24, fontSize: 11)),
        ),
      ],
    );
  }
}

// Thermocouple ----------------------------------------------------------------

class _ThermocoupleTool extends StatefulWidget {
  const _ThermocoupleTool();
  @override
  State<_ThermocoupleTool> createState() => _ThermocoupleToolState();
}

class _ThermocoupleToolState extends State<_ThermocoupleTool> {
  final _input = TextEditingController(text: '10');
  final _cj = TextEditingController(text: '25');
  ThermocoupleType _type = ThermocoupleType.k;
  bool _mvToTemp = true;

  @override
  void dispose() {
    _input.dispose();
    _cj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final x = double.tryParse(_input.text) ?? 0;
    final cj = double.tryParse(_cj.text) ?? 0;
    final out = _mvToTemp
        ? Thermocouple.mvToTempCompensated(_type, x, cj)
        : Thermocouple.tempToMv(_type, x);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<ThermocoupleType>(
                initialValue: _type,
                dropdownColor: _card,
                decoration: _dec('Type'),
                items: ThermocoupleType.values
                    .map((t) =>
                        DropdownMenuItem(value: t, child: Text(t.label)))
                    .toList(),
                onChanged: (v) =>
                    setState(() => _type = v ?? ThermocoupleType.k),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('mV → °C')),
            ButtonSegment(value: false, label: Text('°C → mV')),
          ],
          selected: {_mvToTemp},
          onSelectionChanged: (s) => setState(() => _mvToTemp = s.first),
          showSelectedIcon: false,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _input,
          keyboardType: _numKeyboard,
          inputFormatters: _numFormatters,
          onChanged: (_) => setState(() {}),
          decoration: _dec(_mvToTemp ? 'Measured voltage' : 'Temperature',
              suffix: _mvToTemp ? 'mV' : '°C'),
        ),
        if (_mvToTemp) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _cj,
            keyboardType: _numKeyboard,
            inputFormatters: _numFormatters,
            onChanged: (_) => setState(() {}),
            decoration:
                _dec('Cold-junction temperature', suffix: '°C'),
          ),
        ],
        _ResultBox(
          _mvToTemp ? 'TEMPERATURE' : 'VOLTAGE',
          _mvToTemp ? '${_fmt(out)} °C' : '${_fmt(out)} mV',
        ),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text(
              'NIST ITS-90 polynomials. mV→°C includes cold-junction compensation.',
              style: TextStyle(color: Colors.white24, fontSize: 11)),
        ),
      ],
    );
  }
}

// Hysteresis ------------------------------------------------------------------

class _HysteresisTool extends StatefulWidget {
  const _HysteresisTool();
  @override
  State<_HysteresisTool> createState() => _HysteresisToolState();
}

class _HysteresisToolState extends State<_HysteresisTool> {
  static const _percents = [0.0, 25, 50, 75, 100];
  final _span = TextEditingController(text: '16');
  late final List<TextEditingController> _up =
      List.generate(_percents.length, (_) => TextEditingController());
  late final List<TextEditingController> _down =
      List.generate(_percents.length, (_) => TextEditingController());

  @override
  void dispose() {
    _span.dispose();
    for (final c in [..._up, ..._down]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final span = double.tryParse(_span.text) ?? 0;
    final up = _up.map((c) => double.tryParse(c.text)).toList();
    final down = _down.map((c) => double.tryParse(c.text)).toList();

    double? maxH;
    for (var i = 0; i < _percents.length; i++) {
      if (up[i] != null && down[i] != null && span != 0) {
        final h = (up[i]! - down[i]!).abs() / span * 100;
        maxH = (maxH == null || h > maxH) ? h : maxH;
      }
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        TextField(
          controller: _span,
          keyboardType: _numKeyboard,
          inputFormatters: _numFormatters,
          onChanged: (_) => setState(() {}),
          decoration: _dec('Output span', suffix: 'units'),
        ),
        const SizedBox(height: 12),
        const Row(children: [
          SizedBox(width: 44, child: Text('%', style: TextStyle(color: Colors.white38))),
          Expanded(child: Text('Up-scale', style: TextStyle(color: Colors.white38))),
          SizedBox(width: 8),
          Expanded(child: Text('Down-scale', style: TextStyle(color: Colors.white38))),
        ]),
        const SizedBox(height: 6),
        for (var i = 0; i < _percents.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                    width: 44,
                    child: Text(_percents[i].toStringAsFixed(0),
                        style: const TextStyle(color: Colors.white70))),
                Expanded(child: _miniField(_up[i])),
                const SizedBox(width: 8),
                Expanded(child: _miniField(_down[i])),
              ],
            ),
          ),
        _ResultBox('MAX HYSTERESIS',
            maxH == null ? '—' : '${maxH.toStringAsFixed(3)} % span'),
      ],
    );
  }

  Widget _miniField(TextEditingController c) => TextField(
        controller: c,
        keyboardType: _numKeyboard,
        inputFormatters: _numFormatters,
        textAlign: TextAlign.center,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: _card,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      );
}
