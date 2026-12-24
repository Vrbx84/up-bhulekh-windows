/// सेटिंग्स स्क्रीन
import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('सेटिंग्स')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ऐप सेटिंग्स', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 20),
                  const ListTile(
                    title: Text('डेटा स्रोत'),
                    subtitle: Text('upbhulekh.gov.in, igrsup.gov.in, vaad.up.gov.in, upbhunaksha.gov.in'),
                    leading: Icon(Icons.cloud_download),
                  ),
                  const ListTile(
                    title: Text('वर्ज़न'),
                    subtitle: Text('1.0.0'),
                    leading: Icon(Icons.info),
                  ),
                  const ListTile(
                    title: Text('डिस्क्लेमर'),
                    subtitle: Text('अनऑफिशियल ऐप। कोर्ट/बैंक/सरकारी काम के लिए प्रमाणित प्रति लें।'),
                    leading: Icon(Icons.warning),
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const Text('UP भूलेख (विंडोज़) — अनऑफिशियल ऐप', style: TextStyle(fontSize: 14, color: Colors.grey)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
