import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../app/app_router.dart';
import '../../../data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import '../../core/duo_theme.dart';

/// 跨平台二维码扫码配对页（支持 `hsbremote://pair` 与 `hsbremote://desktop`）
class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  final MobileScannerController _scannerController = MobileScannerController();
  bool _handled = false;

  Future<void> _handleRawCode(String raw) async {
    if (_handled) return;
    final l10n = context.l10n;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'hsbremote') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.scannerInvalidQr(raw))),
      );
      return;
    }

    _handled = true;
    final coordinator = context.read<DualModeRemoteCoordinator>();
    final ok = await coordinator.handleScannedPairingUrl(uri);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.remote);
    } else {
      _handled = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.scannerPairFailed)),
      );
    }
  }

  Future<void> _showManualPasteDialog() async {
    final l10n = context.l10n;
    final ctrl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.scannerPasteTitle),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: l10n.scannerPasteHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(l10n.commonConnect),
          ),
        ],
      ),
    );
    if (res != null && res.trim().isNotEmpty) {
      await _handleRawCode(res);
    }
  }

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.6),
        title: Text(l10n.scannerTitle),
        actions: [
          IconButton(
            tooltip: l10n.scannerPasteTooltip,
            icon: const Icon(Icons.paste_rounded),
            onPressed: _showManualPasteDialog,
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: (capture) {
              for (final barcode in capture.barcodes) {
                final raw = barcode.rawValue;
                if (raw != null && raw.isNotEmpty) {
                  _handleRawCode(raw);
                  break;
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
                border: Border.all(
                  color: DuoPalette.hawthornRed.withValues(alpha: 0.9),
                  width: 3,
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 48,
            child: DuoCard(
              cornerRadius: 16,
              fill: Colors.black.withValues(alpha: 0.65),
              padding: const EdgeInsets.all(14),
              child: Text(
                l10n.scannerHint,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: DuoPalette.textPrimary,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
