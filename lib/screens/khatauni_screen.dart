/// खतौनी स्क्रीन — सर्च और रिजल्ट लिस्ट
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';

class KhatauniScreen extends StatefulWidget {
  const KhatauniScreen({super.key});

  @override
  State<KhatauniScreen> createState() => _KhatauniScreenState();
}

class _KhatauniScreenState extends State<KhatauniScreen> {
  final BhulekhApi _api = BhulekhApi();
  final _queryController = TextEditingController();
  List<District> _districts = [];
  List<Tehsil> _tehsils = [];
  List<Village> _villages = [];
  String? _districtId, _tehsilId, _villageId;
  KhatauniRecord? _record;
  bool _loading = false;
  String? _error;

  Future<void> _loadDistricts() async {
    final data = await _api.fetchDistricts();
    setState(() => _districts = data.map((e) => District.fromJson(e)).toList());
  }

  Future<void> _search() async {
    if (_districtId == null || _tehsilId == null || _villageId == null || _queryController.text.isEmpty) {
      setState(() => _error = 'जिला, तहसील, ग्राम और सर्च टर्म ज़रूरी है');
      return;
    }
    setState(() { _loading = true; _error = null; _record = null; });
    try {
      final data = await _api.searchKhatauni(
        district: _districtId!,
        tehsil: _tehsilId!,
        village: _villageId!,
        query: _queryController.text,
      );
      setState(() => _record = KhatauniRecord.fromJson(data));
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadDistricts();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('खतौनी खोज')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDropdown('जिला', _districts.map((d) => d.name).toList(), (v) {
                  final d = _districts.firstWhere((x) => x.name == v);
                  setState(() { _districtId = d.id; _tehsils = []; _villages = []; _tehsilId = null; _villageId = null; });
                  _loadTehsils(d.id);
                }),
                const SizedBox(height: 16),
                _buildDropdown('तहसील', _tehsils.map((t) => t.name).toList(), (v) {
                  final t = _tehsils.firstWhere((x) => x.name == v);
                  setState(() { _tehsilId = t.id; _villages = []; _villageId = null; });
                  _loadVillages(t.id);
                }),
                const SizedBox(height: 16),
                _buildDropdown('ग्राम', _villages.map((v) => v.name).toList(), (v) {
                  final vi = _villages.firstWhere((x) => x.name == v);
                  setState(() => _villageId = vi.id);
                }),
                const SizedBox(height: 16),
                TextField(
                  controller: _queryController,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'गाटा/खसरा/खाता/खातेदार नाम',
                    hintText: 'सर्च टर्म डालें',
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: _loading ? null : _search,
                    icon: _loading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search),
                    label: const Text('खोजें'),
                  ),
                ),
                const SizedBox(height: 24),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    color: Colors.red.shade50,
                    child: Text(_error!, style: const TextStyle(color: Colors.red)),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_record != null) ...[
                  const Text('खतौनी रिकॉर्ड', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('गाँव: ${_record!.villageName}', style: const TextStyle(fontSize: 14)),
                  Text('कुल क्षेत्रफल: ${_record!.totalAreaHectare.toStringAsFixed(2)} हेक्टेयर', style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 8),
                  ..._record!.khatedars.map((k) => ListTile(
                    title: Text(k.name),
                    subtitle: Text('पिता/पति: ${k.fatherName} • खाता: ${k.khataNumber} • गाटा: ${k.gataNumber}'),
                    trailing: Text('${k.areaHectare.toStringAsFixed(2)} हेक्टेयर'),
                  )),
                  if (_record!.pdfUrl != null) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.picture_as_pdf),
                        label: const Text('PDF डाउनलोड करें'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _loadTehsils(String districtId) async {
    try {
      final data = await _api.fetchTehsils(districtId);
      setState(() => _tehsils = data.map((e) => Tehsil.fromJson(e)).toList());
    } catch (_) {}
  }

  Future<void> _loadVillages(String tehsilId) async {
    try {
      final data = await _api.fetchVillages(tehsilId);
      setState(() => _villages = data.map((e) => Village.fromJson(e)).toList());
    } catch (_) {}
  }

  Widget _buildDropdown(String label, List<String> items, ValueChanged<String> onChanged) {
    return DropdownButtonFormField<String>(
      items: items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: items.isEmpty ? null : (v) => onChanged(v ?? ''),
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        labelText: label,
        hintText: items.isEmpty ? 'लोड हो रहा है...' : '$label चुनें',
      ),
    );
  }
}
