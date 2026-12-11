import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/neuro_client.dart';
import '../theme/neuro_theme.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Scan NeuroDesk QR'),
      ),
      body: Stack(
        children: [
          MobileScanner(
            onDetect: (capture) {
              if (_handled) return;
              for (final barcode in capture.barcodes) {
                final raw = barcode.rawValue;
                if (raw != null && raw.isNotEmpty) {
                  _handled = true;
                  Navigator.of(context).pop(raw);
                  return;
                }
              }
            },
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: NeuroColors.cyan, width: 2.5),
              ),
            ),
          ),
          const Positioned(
            bottom: 40,
            left: 24,
            right: 24,
            child: Text(
              'Point camera at another NeuroDesk QR code to connect from any Wi-Fi or mobile network.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

void showMyQrSheet(BuildContext context, NeuroClient client) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: NeuroColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: NeuroColors.borderHighlight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'NeuroDesk Quick Invite QR',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: NeuroColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Includes Device ID & Active Relay Endpoint',
              style: TextStyle(
                fontSize: 12.5,
                color: NeuroColors.textSecondary.withValues(alpha: 0.9),
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: QrImageView(
                data: client.qrPayload,
                version: QrVersions.auto,
                size: 200,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              client.formattedDeviceId,
              style: NeuroTheme.mono(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: NeuroColors.cyan,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              client.serverUrl,
              style: NeuroTheme.mono(
                fontSize: 11,
                color: NeuroColors.textMuted,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      );
    },
  );
}
