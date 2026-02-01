import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ScanScreen.dart';

class DataPasienScreen extends StatefulWidget {
  @override
  _DataPasienScreenState createState() => _DataPasienScreenState();
}

class _DataPasienScreenState extends State<DataPasienScreen> {
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _alamatController = TextEditingController();
  final TextEditingController _jenisPasienController = TextEditingController();
  final TextEditingController _noHpController = TextEditingController();

  String? _selectedUmur;
  String _selectedKodeNegara = "+62"; // Default kode negara Indonesia

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        await _clearSharedPreferences();
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Data Pasien', style: TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () async {
              await _clearSharedPreferences();
              if (mounted) {
                Navigator.pop(context);
              }
            },
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              _buildTextField(controller: _namaController, label: "Nama", hintText: "Atun"),
              _buildDropdownUmur(),
              _buildTextField(controller: _alamatController, label: "Alamat", hintText: "Jl. Patria Sari II"),
              _buildDropdownNoHp(),
              _buildTextField(controller: _jenisPasienController, label: "Jenis Pasien", hintText: "BPJS"),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _saveData,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 5,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Text(
                    'Simpan',
                    style: TextStyle(fontSize: 16, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _clearSharedPreferences() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  Widget _buildTextField({required TextEditingController controller, required String label, required String hintText}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hintText,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildDropdownUmur() {
    List<String> umurOptions = List.generate(100, (index) => (index + 1).toString());

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: DropdownButtonFormField<String>(
        decoration: InputDecoration(
          labelText: "Umur",
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        value: _selectedUmur,
        items: umurOptions
            .map((umur) => DropdownMenuItem<String>(value: umur, child: Text("$umur Tahun")))
            .toList(),
        onChanged: (value) {
          setState(() {
            _selectedUmur = value;
          });
        },
      ),
    );
  }

  Widget _buildDropdownNoHp() {
    List<String> kodeNegaraOptions = List.generate(100, (index) => "+${index + 1}");

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: "Kode",
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
              ),
              value: _selectedKodeNegara,
              items: kodeNegaraOptions.map((kode) {
                return DropdownMenuItem<String>(
                  value: kode,
                  child: Text(kode),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedKodeNegara = value!;
                });
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 5,
            child: TextField(
              controller: _noHpController,
              keyboardType: TextInputType.number,
              maxLength: 11,
              decoration: InputDecoration(
                labelText: "No. HP",
                hintText: "81234567890",
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _saveData() async {
    if (_namaController.text.isEmpty ||
        _selectedUmur == null ||
        _alamatController.text.isEmpty ||
        _jenisPasienController.text.isEmpty ||
        _noHpController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("⚠️ Semua field wajib diisi!")),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();

    String formattedNoHp = "$_selectedKodeNegara${_noHpController.text}";

    await prefs.setString('nama', _namaController.text);
    await prefs.setString('alamat', _alamatController.text);
    await prefs.setString('jenis', _jenisPasienController.text);
    await prefs.setInt('umur', int.parse(_selectedUmur!));
    await prefs.setString('nohp', formattedNoHp);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('✅ Data disimpan! No HP: $formattedNoHp')),
    );

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const ScanScreen()),
    );
  }
}
