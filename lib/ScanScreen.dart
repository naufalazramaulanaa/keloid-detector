import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'DataPasienScreen.dart';
import 'ResultScreen.dart';
import 'package:image/image.dart' as img;
import 'dart:math' as math;

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  _ScanScreenState createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  File? _image;
  bool _showScanButton = false;
  bool _isLoading = false;
  Interpreter? _interpreter;

  // --- Konstanta Threshold ---
  static const double REJECT_CONFIDENCE = 0.70; // Minimal keyakinan 70%
  static const double MIN_SKIN_RATIO   = 0.15; // Minimal 15% area kulit

  @override
  void initState() {
    super.initState();
    _loadModel();
  }

  Future<void> _loadModel() async {
    try {
      // Pastikan nama file sesuai dengan hasil konversi TFLite Anda
      final itp = await Interpreter.fromAsset('asetModel/mobilenetv2940_tuned_bayesiann.tflite');
      if (mounted) {
        setState(() => _interpreter = itp);
      }
      debugPrint("✅ Model berhasil dimuat");
    } catch (e) {
      debugPrint("❌ Gagal memuat model: $e");
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source, imageQuality: 85);

    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
        _showScanButton = true;
      });
    }
  }

  // Deteksi piksel kulit (YCrCb)
  bool _isSkinRGB(num r, num g, num b) {
    final double rd = r.toDouble();
    final double gd = g.toDouble();
    final double bd = b.toDouble();
    final double y  =  0.299 * rd + 0.587 * gd + 0.114 * bd;
    final double cb = 128 - 0.168736 * rd - 0.331264 * gd + 0.5 * bd;
    final double cr = 128 + 0.5 * rd - 0.418688 * gd - 0.081312 * bd;
    return (cr >= 135 && cr <= 180) && (cb >= 85 && cb <= 135) && (y > 30);
  }

  double _estimateSkinRatio(img.Image image) {
    int skinCount = 0;
    int totalPixels = image.width * image.height;
    for (var pixel in image) {
      if (_isSkinRGB(pixel.r, pixel.g, pixel.b)) skinCount++;
    }
    return skinCount / totalPixels;
  }

  Future<void> _scanImage() async {
    if (_image == null || _interpreter == null) return;
    setState(() => _isLoading = true);

    try {
      final bytes = await _image!.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) throw Exception("Gagal decode gambar");

      // 1. Validasi Rasio Kulit
      final skinRatio = _estimateSkinRatio(img.copyResize(decoded, width: 150));
      if (skinRatio < MIN_SKIN_RATIO) {
        _showRejectDialog(
          reason: "Gambar tidak terdeteksi sebagai area kulit. Ambil foto jarak dekat.",
          detail: "Skin ratio: ${(skinRatio * 100).toStringAsFixed(1)}%",
        );
        return;
      }

      // 2. Pre-processing (224x224, Normalisasi 1/255)
      final resized = img.copyResize(decoded, width: 224, height: 224);
      var input = List.filled(1 * 224 * 224 * 3, 0.0).reshape([1, 224, 224, 3]);

      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          final p = resized.getPixel(x, y);
          input[0][y][x][0] = p.r / 255.0;
          input[0][y][x][1] = p.g / 255.0;
          input[0][y][x][2] = p.b / 255.0;
        }
      }

      // 3. Jalankan Inferensi
      var output = List.filled(1, 0.0).reshape([1, 1]);
      _interpreter!.run(input, output);

      // --- LOGIKA INDEKS MODEL (Keras: Keloid = 1) ---
      final double score = output[0][0];
      final bool isKeloid = score >= 0.5;
      final double confidence = isKeloid ? score : (1.0 - score);

      // 4. Validasi Confidence
      if (confidence < REJECT_CONFIDENCE) {
        _showRejectDialog(
          reason: "Model kurang yakin. Pastikan gambar fokus dan pencahayaan cukup.",
          detail: "Confidence: ${(confidence * 100).toStringAsFixed(1)}%",
        );
        return;
      }

      final String label = isKeloid ? "Keloid Scars" : "Non-Keloid Scars";

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ResultScreen(
            image: _image!,
            result: label,
            confidence: confidence,
          ),
        ),
      );
    } catch (e) {
      debugPrint("Error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showRejectDialog({required String reason, String? detail}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Hasil Tidak Valid"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reason),
            if (detail != null) Text(detail, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("OK")),
        ],
      ),
    );
  }

  void _handleBack() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    // Hapus 'const' agar tidak ada error constructor
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => DataPasienScreen()));
  }

  @override
  void dispose() {
    _interpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Menggunakan WillPopScope untuk kompatibilitas luas
    return WillPopScope(
      onWillPop: () async {
        _handleBack();
        return false;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Diagnosa Bekas Luka"),
          leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _handleBack),
        ),
        body: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: _image != null
                          ? Image.file(_image!, fit: BoxFit.cover)
                          : Image.asset('lib/assets/scan_placeholder.png', fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 30),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildButton("Upload", Icons.photo_library, () => _pickImage(ImageSource.gallery)),
                      const SizedBox(width: 15),
                      _buildButton("Kamera", Icons.camera_alt, () => _pickImage(ImageSource.camera)),
                    ],
                  ),
                  if (_showScanButton && !_isLoading) ...[
                    const SizedBox(height: 20),
                    SizedBox(
                      width: 220,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _scanImage,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                        ),
                        child: const Text("MULAI SCAN", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_isLoading)
              Container(
                color: Colors.black54,
                child: const Center(child: CircularProgressIndicator(color: Colors.white)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildButton(String text, IconData icon, VoidCallback onPressed) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(text),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
    );
  }
}
