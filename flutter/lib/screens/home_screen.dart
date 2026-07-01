import 'package:flutter/material.dart';
import 'loop_calculator_screen.dart';
import 'positioner_calculator_screen.dart';
import 'records_list_screen.dart';
import 'sensor_tools_screen.dart';
import '../widgets/about_dialog.dart';
import '../widgets/pro_upgrade_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const LoopCalculatorScreen(),
    const PositionerCalculatorScreen(),
  ];

  Future<void> _openSensorTools() async {
    final ok = await requirePro(context);
    if (!ok || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SensorToolsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Header with tabs
            Container(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Title
                  Flexible(
                    child: ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [Color(0xFF00D4FF), Color(0xFF7C3AED)],
                      ).createShader(bounds),
                      child: const Text(
                        '⚙️ Calibration Calculator',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Tab buttons + info
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF12121A),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.all(3),
                        child: Row(
                          children: [
                            _buildTabButton('Loop', 0),
                            const SizedBox(width: 4),
                            _buildTabButton('Positioner', 1),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.sensors,
                          size: 18,
                          color: Color(0xFF7C3AED),
                        ),
                        tooltip: 'Sensor Tools (Pro)',
                        onPressed: _openSensorTools,
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.only(left: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.assignment_outlined,
                          size: 18,
                          color: Color(0xFF00D4FF),
                        ),
                        tooltip: 'Calibration Records',
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RecordsListScreen(),
                          ),
                        ),
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.only(left: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.info_outline,
                          size: 18,
                          color: Colors.white38,
                        ),
                        tooltip: 'About & Privacy',
                        onPressed: () => showAppAboutDialog(context),
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.only(left: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child: IndexedStack(index: _currentIndex, children: _screens),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton(String label, int index) {
    final isActive = _currentIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF00D4FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isActive ? const Color(0xFF0A0A0F) : Colors.white38,
          ),
        ),
      ),
    );
  }
}
