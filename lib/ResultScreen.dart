import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'dart:io';
import 'dart:ui';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';

class ResultScreen extends StatefulWidget {
  final File image;
  final String result;
  final double confidence;


  const ResultScreen({
    super.key,
    required this.image,
    required this.result,
    required this.confidence,

  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  Map<String, String> _dataPasien = {};

  @override
  void initState() {
    super.initState();
    _loadDataPasien();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadDataPasien() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _dataPasien = {
        "Nama": prefs.getString('nama') ?? '',
        "Umur": prefs.getInt('umur')?.toString() ?? '',
        "Alamat": prefs.getString('alamat') ?? '',
        "No HP": prefs.getString('nohp') ?? '',  // ✅ ambil gabungan langsung
        "Jenis Pasien": prefs.getString('jenis') ?? '',
      };
    });
  }


  Future<bool> isAndroid11OrAbove() async {
    if (Platform.isAndroid) {
      final deviceInfo = DeviceInfoPlugin();
      final androidInfo = await deviceInfo.androidInfo;
      return androidInfo.version.sdkInt >= 30;
    }
    return false;
  }

  Future<void> _resetSharedPreferences(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  Future<void> _generateAndSavePdf(BuildContext context) async {
    final isAndroid11Plus = await isAndroid11OrAbove();
    bool storageGranted = false;

    if (Platform.isAndroid) {
      if (isAndroid11Plus) {
        final status = await Permission.manageExternalStorage.request();
        storageGranted = status.isGranted;
      } else {
        final status = await Permission.storage.request();
        storageGranted = status.isGranted;
      }
    } else if (Platform.isIOS) {
      final status = await Permission.photos.request();
      storageGranted = status.isGranted;
    }

    if (!storageGranted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("❌ Izin penyimpanan ditolak. Tidak dapat menyimpan PDF.")),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final pdf = pw.Document();
    try {
      final imageBytes = widget.image.readAsBytesSync();

      pdf.addPage(
        pw.Page(
          build: (pw.Context context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text("Laporan Diagnosa", style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              pw.Text("Data Pasien:", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              ..._dataPasien.entries.map((e) => pw.Text("${e.key}: ${e.value}")),
              pw.SizedBox(height: 10),
              pw.Text("Hasil Diagnosa: ${widget.result}"),
              pw.Text("Tingkat Kepercayaan: ${(widget.confidence * 100).toStringAsFixed(2)}%"),

              pw.SizedBox(height: 10),
              pw.Text("Gambar Hasil Diagnosa:", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 5),
              pw.Image(pw.MemoryImage(imageBytes), width: 250),
            ],
          ),
        ),
      );
    } catch (_) {
      pdf.addPage(
        pw.Page(
          build: (pw.Context context) => pw.Center(
            child: pw.Text("Gagal memuat gambar diagnosa."),
          ),
        ),
      );
    }

    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      String filePath;

      if (Platform.isAndroid) {
        final directory = Directory("/storage/emulated/0/Download");
        if (!directory.existsSync()) directory.createSync(recursive: true);
        filePath = "${directory.path}/Hasil_Diagnosa_$timestamp.pdf";
      } else {
        final dir = await getApplicationDocumentsDirectory();
        filePath = "${dir.path}/Hasil_Diagnosa_$timestamp.pdf";
      }

      final file = File(filePath);
      await file.writeAsBytes(await pdf.save());

      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("✅ PDF berhasil disimpan di: $filePath")),
      );
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("❌ Gagal menyimpan PDF.")),
      );
    }
  }

  Widget _buildButton(String text, VoidCallback onPressed, {Color color = Colors.green}) {
    return GestureDetector(
      onTapDown: (_) => setState(() {}),
      onTapUp: (_) => setState(() {}),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              offset: const Offset(2, 2),
              blurRadius: 4,
            ),
          ],
          borderRadius: BorderRadius.circular(8),
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            elevation: 8,
          ),
          child: Text(text, style: const TextStyle(color: Colors.white)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Hasil Diagnosa!"), centerTitle: true, backgroundColor: Colors.green),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: Image.asset('asetModel/get_started.png', fit: BoxFit.cover),
          ),
          FadeTransition(
            opacity: _fadeAnimation,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.file(widget.image, width: 250, height: 250),
                  Card(
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          Text("Hasil: ${widget.result}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text("Skor Kepercayaan: ${(widget.confidence * 100).toStringAsFixed(2)}%"),
                          const SizedBox(height: 8),

                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildButton("Kembali", () => _resetSharedPreferences(context), color: Colors.red),
                      const SizedBox(width: 10),
                      _buildButton("Download PDF", () => _generateAndSavePdf(context)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
