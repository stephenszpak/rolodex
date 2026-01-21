import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../../services/scan/card_detector.dart';
import '../../services/scan/perspective_warp.dart';
import '../../services/scan/image_debug_painter.dart';

class ScanResultScreen extends StatefulWidget {
  const ScanResultScreen({super.key, required this.imageBytes});
  final Uint8List imageBytes;

  @override
  State<ScanResultScreen> createState() => _ScanResultScreenState();
}

class _ScanResultScreenState extends State<ScanResultScreen> {
  ui.Image? _uiOriginal;
  img.Image? _decoded;
  Quad? _quad;
  img.Image? _normalized;
  bool _processing = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _runProcessing();
  }

  Future<void> _runProcessing() async {
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      // Decode for CPU processing and for UI painting
      final decoded = img.decodeImage(widget.imageBytes)!;
      final uiOriginal = await _decodeUiImage(widget.imageBytes);
      final result = await CardDetector.detectCardQuad(decoded, returnDebug: false);
      if (result.quad == null) {
        setState(() {
          _uiOriginal = uiOriginal;
          _decoded = decoded;
          _processing = false;
          _error = "Couldn't detect the card. Try again with better lighting and a flat background.";
        });
        return;
      }
      final ordered = PerspectiveWarp.orderQuad(result.quad!);
      final warped = PerspectiveWarp.warp(decoded, ordered);
      setState(() {
        _uiOriginal = uiOriginal;
        _decoded = decoded;
        _quad = ordered;
        _normalized = warped;
        _processing = false;
      });
    } catch (e) {
      setState(() {
        _processing = false;
        _error = 'Processing error: $e';
      });
    }
  }

  Future<ui.Image> _decodeUiImage(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  void _accept() {
    final norm = _normalized;
    if (norm == null) return;
    final png = img.encodePng(norm);
    Navigator.of(context).pop(png);
  }

  @override
  Widget build(BuildContext context) {
    final uiImg = _uiOriginal;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Result')),
      body: _processing
          ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 8), Text('Processing…')]))
          : (uiImg == null)
              ? const Center(child: Text('No image'))
              : Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                color: Colors.black12,
                                child: CustomPaint(
                                  painter: ImageDebugPainter(
                                    image: uiImg,
                                    imageSize: Size(uiImg.width.toDouble(), uiImg.height.toDouble()),
                                    quad: _quad,
                                    fit: BoxFit.contain,
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                color: Colors.black12,
                                alignment: Alignment.center,
                                child: _normalized != null
                                    ? Image.memory(Uint8List.fromList(img.encodeJpg(_normalized!, quality: 90)))
                                    : const Text('No crop'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Retake'),
                          ),
                          FilledButton(
                            onPressed: _normalized != null ? _accept : null,
                            child: const Text('Accept'),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
    );
  }
}

