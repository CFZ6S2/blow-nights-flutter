import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../i18n/i18n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// feedbackValid / feedbackInvalid (web: 880Hz beep + 120ms vibration / 220Hz + double vibration).
Future<void> scanFeedback(bool valid) async {
  if (valid) {
    await SystemSound.play(SystemSoundType.click);
    await HapticFeedback.heavyImpact();
  } else {
    await SystemSound.play(SystemSoundType.alert);
    await HapticFeedback.vibrate();
    await Future.delayed(const Duration(milliseconds: 160));
    await HapticFeedback.vibrate();
  }
}

/// A phone tapped on the scanner that isn't showing a ticket (or a drink, at the bar).
void nfcPassEmpty(BuildContext context, {bool drink = false}) {
  if (!context.mounted) return;
  unawaited(scanFeedback(false));
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(drink
        ? context.t('nfc_pass.empty_drink', fallback: 'Ese móvil no está mostrando ninguna consumición. Que la abra y vuelva a acercarlo.')
        : context.t('nfc_pass.empty_ticket', fallback: 'Ese móvil no está mostrando ninguna entrada. Que la abra y vuelva a acercarlo.')),
  ));
}

/// Camera QR reader (jsQR loop equivalent). [onCode] fires once per detection while [paused] is false.
class QrCamera extends StatefulWidget {
  final ValueChanged<String> onCode;
  final bool paused;
  final double frameSize;
  /// Replaces the default "no camera" panel (DoorScreen offers the app settings there).
  final Widget Function(BuildContext context, MobileScannerException error)? errorBuilder;
  const QrCamera({super.key, required this.onCode, this.paused = false, this.frameSize = 208, this.errorBuilder});

  @override
  State<QrCamera> createState() => _QrCameraState();
}

class _QrCameraState extends State<QrCamera> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.normal);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            if (widget.paused) return;
            final value = capture.barcodes.firstOrNull?.rawValue;
            if (value != null && value.isNotEmpty) widget.onCode(value);
          },
          errorBuilder: (context, error) => widget.errorBuilder?.call(context, error) ?? Container(
            color: Colors.black.withValues(alpha: 0.8),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.videocam_off, size: 40, color: Tw.red500),
              const SizedBox(height: 12),
              Text(error.errorDetails?.message ?? context.t('scanner_camera_error', fallback: 'No se pudo acceder a la cámara'),
                  textAlign: TextAlign.center, style: tw(12, color: Tw.inkSoft)),
            ]),
          ),
        ),
        IgnorePointer(
          child: Center(
            child: PulseBox(size: widget.frameSize),
          ),
        ),
      ]);
}

/// `w-52 h-52 border-2 border-dashed border-fuchsia-500/60 rounded-2xl animate-pulse` frame.
class PulseBox extends StatefulWidget {
  final double size;
  const PulseBox({super.key, required this.size});

  @override
  State<PulseBox> createState() => _PulseBoxState();
}

class _PulseBoxState extends State<PulseBox> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 1.0, end: 0.5).animate(_c),
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: Tw.party.withValues(alpha: 0.6), width: 2)),
        ),
      );
}
