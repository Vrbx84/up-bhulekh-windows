/// होम स्क्रीन — जिला, तहसील, ग्राम पिकर और मुख्य मेनू
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/screens/khatauni_screen.dart';
import 'package:up_bhulekh_windows/screens/registry_screen.dart';
import 'package:up_bhulekh_windows/screens/vaad_screen.dart';
import 'package:up_bhulekh_windows/screens/naksha_screen.dart';
import 'package:up_bhulekh_windows/screens/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BhulekhApi _api = BhulekhApi();
  List<District> _districts = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDistricts();
  }

  Future<void> _loadDistricts() async {
    setState(() => _loading = true);
    try {
      final data = await _api.fetchDistricts();
      setState(() => _districts = data.map((e) => District.fromJson(e)).toList());
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('UP भूलेख (विंडोज़)'),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: _loading
              ? const CircularProgressIndicator()
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                  : Column(
                      children: [
                        const SizedBox(height: 24),
                        const Text(
                          'उत्तर प्रदेश जमीन रिकॉर्ड',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'खतौनी • रजिस्ट्री • वाद • नक्शा • सर्कल रेट',
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                        const SizedBox(height: 32),
                        _buildMenuGrid(),
                        const SizedBox(height: 24),
                        if (_districts.isNotEmpty) ...[
                          const Text('जिला चुनें:', style: TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            items: _districts
                                .map((d) => DropdownMenuItem(
                                      value: d.id,
                                      child: Text(d.name),
                                    ))
                                .toList(),
                            onChanged: (val) {},
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              hintText: 'जिला चुनें',
                            ),
                          ),
                        ],
                      ],
                    ),
        ),
      ),
    );
  }

  Widget _buildMenuGrid() {
    final items = [
      _menuItem('खतौनी', Icons.receipt, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KhatauniScreen()))),
      _menuItem('रजिस्ट्री', Icons.description, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegistryScreen()))),
      _menuItem('वाद', Icons.gavel, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VaadScreen()))),
      _menuItem('नक्शा', Icons.map, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NakshaScreen()))),
      _menuItem('सेटिंग्स', Icons.settings, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()))),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 1.6,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) => items[i],
    );
  }

  Widget _menuItem(String title, IconData icon, VoidCallback onTap) {
    return Card(
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
