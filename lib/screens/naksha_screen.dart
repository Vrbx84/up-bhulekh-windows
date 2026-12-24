/// भू-नक्शा स्क्रीन
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';

class NakshaScreen extends StatefulWidget {
  const NakshaScreen({super.key});

  @override
  State<NakshaScreen> createState() => _NakshaScreenState();
}

class _NakshaScreenState extends State<NakshaScreen> {
  final BhulekhApi _api = BhulekhApi();
  List<District> _districts = [];
  List<Tehsil> _tehsils = [];
  List<Village> _villages = [];
  String? _districtId, _tehsilId, _villageId;
  final _gataController = TextEditingController();
  Map<String, dynamic>? _nakshaData;
  bool _loading = false;
  String? _error;

  Future<void> _loadDistricts() async {
    final data = await _api.fetchDistricts();
    setState(() => _districts = data.map((e) => District.fromJson(e)).toList());
  }

  Future<void> _fetch() async {
    if (_districtId == null || _tehsilId == null || _villageId == null || _gataController.text.isEmpty) {
      setState(() => _error = 'जिला, तहसील, ग्राम और गाटा संख्या ज़रूरी है');
      return;
    }
    setState(() { _loading = true; _error = null; _nakshaData = null; });
    try {
      final data = await _api.fetchNaksha(
        district: _districtId!,
        tehsil: _tehsilId!,
        village: _villageId!,
        gataNumber: _gataController.text,
      );
      setState(() => _nakshaData = data);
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
      appBar: AppBar(title: const Text('भू-नक्शा')),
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
                  controller: _gataController,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'गाटा संख्या',
                    hintText: 'गाटा नंबर डालें',
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: _loading ? null : _fetch,
                    icon: const Icon(Icons.map),
                    label: const Text('नक्शा देखें'),
                  ),
                ),
                const SizedBox(height: 24),
                if (_error != null)
                  Container(padding: const EdgeInsets.all(12), color: Colors.red.shade50, child: Text(_error!, style: const TextStyle(color: Colors.red))),
                if (_nakshaData != null) ...[
                  const Text('नक्शा विवरण', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('गाटा: ${_nakshaData!['gata_number'] ?? '-'}', style: const TextStyle(fontSize: 14)),
                  Text('मालिक: ${_nakshaData!['owner_name'] ?? '-'}', style: const TextStyle(fontSize: 14)),
                  Text('क्षेत्रफल: ${_nakshaData!['area_hectare'] ?? '-'} हेक्टेयर', style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 16),
                  if (_nakshaData!['image_url'] != null)
                    Image.network(_nakshaData!['image_url'], height: 200, fit: BoxFit.cover),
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
      decoration: InputDecoration(border: const OutlineInputBorder(), labelText: label),
    );
  }
}
