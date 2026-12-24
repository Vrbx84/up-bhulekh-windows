/// रजिस्ट्री स्क्रीन (IGRS पोर्टल)
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';

class RegistryScreen extends StatefulWidget {
  const RegistryScreen({super.key});

  @override
  State<RegistryScreen> createState() => _RegistryScreenState();
}

class _RegistryScreenState extends State<RegistryScreen> {
  final BhulekhApi _api = BhulekhApi();
  List<District> _districts = [];
  String? _districtId;
  String _sro = '', _village = '';
  int _year = DateTime.now().year;
  List<RegistryRecord> _records = [];
  bool _loading = false;
  String? _error;

  Future<void> _loadDistricts() async {
    final data = await _api.fetchDistricts();
    setState(() => _districts = data.map((e) => District.fromJson(e)).toList());
  }

  Future<void> _search() async {
    setState(() { _loading = true; _error = null; _records = []; });
    try {
      final data = await _api.searchRegistry(
        district: _districtId ?? '',
        sro: _sro,
        village: _village,
        year: _year,
      );
      final list = (data['records'] as List? ?? [])
          .map((e) => RegistryRecord.fromJson(e))
          .toList();
      setState(() => _records = list);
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
      appBar: AppBar(title: const Text('रजिस्ट्री खोज')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDropdown('जिला', _districts.map((d) => d.name).toList(), (v) {
                  setState(() => _districtId = _districts.firstWhere((x) => x.name == v).id);
                }),
                const SizedBox(height: 16),
                TextField(
                  decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'SRO कार्यालय'),
                  onChanged: (v) => _sro = v,
                ),
                const SizedBox(height: 16),
                TextField(
                  decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'ग्राम'),
                  onChanged: (v) => _village = v,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  items: List.generate(15, (i) => DateTime.now().year - i)
                      .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                      .toList(),
                  value: _year,
                  onChanged: (v) => setState(() => _year = v!),
                  decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'वर्ष'),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: _loading ? null : _search,
                    icon: const Icon(Icons.search),
                    label: const Text('खोजें'),
                  ),
                ),
                const SizedBox(height: 24),
                if (_error != null)
                  Container(padding: const EdgeInsets.all(12), color: Colors.red.shade50, child: Text(_error!, style: const TextStyle(color: Colors.red))),
                if (_records.isNotEmpty) ...[
                  const Text('रजिस्ट्री रिकॉर्ड', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ..._records.map((r) => Card(
                    child: ListTile(
                      title: Text('पंजीकरण: ${r.registrationNumber}'),
                      subtitle: Text('क्रेता: ${r.buyerName} • विक्रेता: ${r.sellerName}'),
                      trailing: Text('${r.area.toStringAsFixed(2)} एकड़'),
                    ),
                  )),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDropdown(String label, List<String> items, ValueChanged<String> onChanged) {
    return DropdownButtonFormField<String>(
      items: items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: items.isEmpty ? null : (v) => onChanged(v ?? ''),
      decoration: InputDecoration(border: const OutlineInputBorder(), labelText: label),
    );
  }
}
