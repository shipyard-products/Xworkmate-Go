import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

Future<String?> scanMobileQrCode(BuildContext context) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(builder: (_) => const _MobileQrScannerPage()),
  );
}

class _MobileQrScannerPage extends StatefulWidget {
  const _MobileQrScannerPage();

  @override
  State<_MobileQrScannerPage> createState() => _MobileQrScannerState();
}

class _MobileQrScannerState extends State<_MobileQrScannerPage> {
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _finished = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_finished || !mounted) return;
    final values = capture.barcodes
        .map((barcode) => barcode.rawValue?.trim())
        .whereType<String>()
        .where((value) => value.isNotEmpty && value.length <= 8192)
        .toSet();
    if (values.length != 1) return;
    _finished = true;
    Navigator.of(context).pop(values.single);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('扫描二维码')),
      body: MobileScanner(
        controller: _camera,
        onDetect: _onDetect,
        errorBuilder: (context, error) => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('无法使用相机，请检查权限或返回手动输入。'),
          ),
        ),
      ),
    );
  }
}
