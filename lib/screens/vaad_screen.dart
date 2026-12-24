/// वाद / राजस्व न्यायालय स्क्रीन
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';

class VaadScreen extends StatefulWidget {
  const VaadScreen({super.key});

  @override
  State<VaadScreen> createState() => _VaadScreenState();
}

class _VaadScreenState extends State<VaadScreen> {
  final BhulekhApi _api = BhulekhApi();
  List<District> _districts = [];
  String? _districtId;
  String _query = '';
  List<VaadRecord> _records = [];
  bool _loading = false;
  String? _error;

  Future<void> _loadDistricts() async {
    final data = await _api.fetchDistricts();
    setState(() => _districts = data.map((e) => District.fromJson(e)).toList());
  }

  Future<void> _search() async {
    if (_districtId == null || _query.isEmpty) {
      setState(() => _error = 'जिला और सर्च टर्म ज़रूरी है');
      return;
    }
    setState(() { _loading = true; _error = null; _records = []; });
    try {
      final data = await _api.searchVaad(district: _districtId!, query: _query);
      final list = (data['records'] as List? ?? [])
          .map((e) => VaadRecord.fromJson(e))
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
      appBar: AppBar(title: const Text('वाद / राजस्व न्यायालय')),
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
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'वाद संख्या / गाटा / वादी-प्रतिवादी नाम',
                  ),
                  onChanged: (v) => _query = v,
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
                  const Text('वाद रिकॉर्ड', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ..._records.map((r) => Card(
                    child: ListTile(
                      title: Text('वाद संख्या: ${r.caseNumber}'),
                      subtitle: Text('वादी: ${r.petitioner} • प्रतिवादी: ${r.respondent}'),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(r.status, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(r.court, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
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
