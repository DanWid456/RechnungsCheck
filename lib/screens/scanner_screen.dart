import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/qr_bill_parser.dart';
import '../theme/app_theme.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    formats: const [BarcodeFormat.qrCode],
  );

  bool _hasCompleted = false;
  bool _torchEnabled = false;
  String? _inlineError;
  DateTime? _lastInvalidNotice;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  void _handleBarcodeCapture(BarcodeCapture capture) {
    if (_hasCompleted) return;

    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.trim().isEmpty) continue;

      final parsed = QrBillParser.parse(raw);
      if (parsed.isSuccess) {
        _hasCompleted = true;
        HapticFeedback.mediumImpact();
        _scannerController.stop();
        if (mounted) {
          Navigator.of(context).pop(raw);
        }
        return;
      } else {
        final now = DateTime.now();
        if (_lastInvalidNotice == null ||
            now.difference(_lastInvalidNotice!).inSeconds >= 2) {
          _lastInvalidNotice = now;
          if (mounted) {
            setState(() {
              _inlineError = parsed.errorMessage;
            });
          }
        }
      }
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _scannerController.toggleTorch();
      if (mounted) {
        setState(() {
          _torchEnabled = !_torchEnabled;
        });
      }
    } catch (_) {
      // Gerät hat möglicherweise keine Taschenlampe
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('QR-Rechnung scannen'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: _handleBarcodeCapture,
            errorBuilder: (context, error) {
              return _CameraErrorView(error: error);
            },
          ),

          // Abdunklung mit hellem Scan-Rahmen in der Mitte
          IgnorePointer(
            child: CustomPaint(
              painter: _ScannerOverlayPainter(),
            ),
          ),

          // Obere Anleitung
          Positioned(
            top: 20,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white30),
              ),
              child: const Text(
                'Halten Sie den QR-Code der Rechnung ruhig in den weissen Rahmen.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
            ),
          ),

          // Hinweis bei ungültigem QR-Code (z. B. Website-Link)
          if (_inlineError != null)
            Positioned(
              left: 20,
              right: 20,
              bottom: 120,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warningAmberBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.warningAmberBorder,
                    width: 2,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warningAmber,
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _inlineError!,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Unteres Licht-Bedienelement
          Positioned(
            left: 18,
            right: 18,
            bottom: 24,
            child: SafeArea(
              top: false,
              child: FilledButton.icon(
                onPressed: _toggleTorch,
                style: FilledButton.styleFrom(
                  backgroundColor: _torchEnabled
                      ? Colors.amber.shade700
                      : Colors.white,
                  foregroundColor: _torchEnabled
                      ? Colors.white
                      : AppColors.primary,
                  minimumSize: const Size(double.infinity, 58),
                ),
                icon: Icon(
                  _torchEnabled ? Icons.flashlight_off : Icons.flashlight_on,
                ),
                label: Text(
                  _torchEnabled ? 'Taschenlampe aus' : 'Taschenlampe an',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraErrorView extends StatelessWidget {
  const _CameraErrorView({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final isPermission =
        error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.videocam_off_rounded,
                  size: 56,
                  color: AppColors.alarmRed,
                ),
                const SizedBox(height: 16),
                Text(
                  isPermission
                      ? 'Kamerazugriff erforderlich'
                      : 'Kamera konnte nicht gestartet werden',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 10),
                Text(
                  isPermission
                      ? 'Bitte erlauben Sie den Kamerazugriff in den Smartphone-Einstellungen, '
                          'damit Rechnungs-Check den QR-Code auf Ihrer Rechnung lesen kann.'
                      : 'Auf diesem Gerät steht momentan keine Kamera zur Verfügung.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Zurück'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cutoutSize = (size.shortestSide * 0.68).clamp(210.0, 310.0);
    final left = (size.width - cutoutSize) / 2;
    final top = (size.height - cutoutSize) / 2 - 20;
    final rect = Rect.fromLTWH(left, top, cutoutSize, cutoutSize);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(20));

    final overlayPath = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(rrect)
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      overlayPath,
      Paint()..color = Colors.black.withValues(alpha: 0.52),
    );

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
