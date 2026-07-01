import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/pro_service.dart';

const _accent = Color(0xFF00D4FF);
const _accent2 = Color(0xFF7C3AED);

/// The Pro benefits shown on the paywall.
const List<({IconData icon, String title, String subtitle})> kProFeatures = [
  (
    icon: Icons.assignment_outlined,
    title: 'Calibration Records',
    subtitle: 'Tag, description, photos & before/after per instrument',
  ),
  (
    icon: Icons.table_chart_outlined,
    title: '5-point As-Found / As-Left',
    subtitle: 'Error % of span with automatic pass/fail',
  ),
  (
    icon: Icons.picture_as_pdf_outlined,
    title: 'PDF certificate & CSV export',
    subtitle: 'Share a print-ready calibration certificate',
  ),
  (
    icon: Icons.thermostat_outlined,
    title: 'RTD / thermocouple & hysteresis',
    subtitle: 'Pt100 and Type K/J/T/E conversion',
  ),
  (
    icon: Icons.all_inclusive,
    title: 'Unlimited saved records',
    subtitle: 'Keep your whole instrument history on device',
  ),
];

/// Returns true if the user is Pro. Otherwise shows the paywall and returns
/// whatever the entitlement is after it closes.
Future<bool> requirePro(BuildContext context) async {
  if (ProService.instance.isPro) return true;
  await showProUpgradeSheet(context);
  return ProService.instance.isPro;
}

Future<void> showProUpgradeSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF12121A),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _ProUpgradeSheet(),
  );
}

class _ProUpgradeSheet extends StatelessWidget {
  const _ProUpgradeSheet();

  @override
  Widget build(BuildContext context) {
    final pro = ProService.instance;
    return ListenableBuilder(
      listenable: pro,
      builder: (context, _) {
        if (pro.isPro) {
          return _Padded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.verified, color: _accent, size: 48),
                const SizedBox(height: 12),
                const Text('Pro unlocked',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ],
            ),
          );
        }

        return _Padded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ShaderMask(
                  shaderCallback: (b) => const LinearGradient(
                          colors: [_accent, _accent2])
                      .createShader(b),
                  child: const Text(
                    'Calibration Calculator Pro',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Center(
                child: Text('One-time purchase. Yours forever.',
                    style: TextStyle(color: Colors.white54, fontSize: 12)),
              ),
              const SizedBox(height: 20),
              ...kProFeatures.map((f) => _FeatureRow(f)),
              const SizedBox(height: 20),
              if (!pro.storeAvailable)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Store unavailable. Sign in to the App Store and try again.',
                    style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (pro.lastError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(pro.lastError!,
                      style: const TextStyle(
                          color: Colors.redAccent, fontSize: 12),
                      textAlign: TextAlign.center),
                ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: const Color(0xFF0A0A0F),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: (pro.purchasePending || pro.product == null)
                    ? null
                    : pro.buyPro,
                child: pro.purchasePending
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        pro.priceLabel.isEmpty
                            ? 'Unlock Pro'
                            : 'Unlock Pro — ${pro.priceLabel}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
              ),
              TextButton(
                onPressed: pro.purchasePending ? null : pro.restorePurchases,
                child: const Text('Restore Purchases',
                    style: TextStyle(color: Colors.white70)),
              ),
              if (kDebugMode)
                TextButton(
                  onPressed: () => pro.debugSetPro(true),
                  child: const Text('[debug] unlock without buying',
                      style: TextStyle(color: Colors.white24, fontSize: 11)),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Padded extends StatelessWidget {
  const _Padded({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottom),
        child: child,
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow(this.feature);
  final ({IconData icon, String title, String subtitle}) feature;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(feature.icon, color: _accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(feature.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14)),
                Text(feature.subtitle,
                    style:
                        const TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
