/// Native Kisan Weather (Open-Meteo, 75 UP districts, 7-day forecast).
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/citizen_apis.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:up_bhulekh_windows/widgets/charts.dart';

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  WeatherDistrict? _selected;
  WeatherResult? _result;
  bool _loading = false;
  String? _error;

  Future<void> _pickDistrict() async {
    final picked = await showSearchablePicker<WeatherDistrict>(
      context: context,
      title: 'जिला चुनें (UP)',
      items: WeatherApi.districts,
      labelOf: (d) => '${d.hindi} (${d.english})',
    );
    if (picked == null) return;
    setState(() => _selected = picked);
    await _load(picked);
  }

  Future<void> _load(WeatherDistrict d) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await WeatherApi.fetchForecast(d);
      if (!mounted) return;
      setState(() => _result = res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'मौसम लोड नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'किसान मौसम (7-दिन)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    SelectField(
                      label: 'जिला (UP के 75 जिले)',
                      valueText: _selected != null
                          ? '${_selected!.hindi} (${_selected!.english})'
                          : 'जिला चुनें',
                      onTap: _pickDistrict,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _selected != null && !_loading ? () => _load(_selected!) : null,
                        icon: _loading
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.wb_sunny_rounded, size: 18),
                        label: Text(_loading ? 'लोड हो रहा है...' : 'मौसम देखें'),
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
              ],
              if (_result != null) ...[
                const SizedBox(height: 14),
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_result!.district.hindi} • अभी का मौसम',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: p.accent),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_result!.temp}°C  •  ${WeatherApi.weatherLabelHi(_result!.code)}',
                              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.textPrimary),
                            ),
                          ),
                          IconButton.filledTonal(
                            tooltip: 'वॉल्ट में सेव करें',
                            icon: const Icon(Icons.bookmark_add_rounded, size: 19),
                            onPressed: () async {
                              final r = _result!;
                              await RecordsVault.add(
                                category: 'weather',
                                title: '${r.district.hindi} मौसम (${r.temp}°C)',
                                subtitle: '${WeatherApi.weatherLabelHi(r.code)} • ${r.observedTime}',
                                details:
                                    'महसूस: ${r.feelsLike}°C • नमी: ${r.humidity}% • हवा: ${r.windKmh} km/h • वर्षा: ${r.precipitation} mm',
                              );
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('मौसम स्नैपशॉट वॉल्ट में सेव हुआ।')),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'महसूस: ${_result!.feelsLike}°C  •  नमी: ${_result!.humidity}%  •  हवा: ${_result!.windKmh} km/h  •  वर्षा: ${_result!.precipitation} mm',
                        style: TextStyle(fontSize: 13.5, color: p.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'स्रोत: Open-Meteo (Asia/Kolkata) • ${_result!.observedTime}',
                        style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'अगले 7 दिनों का तापमान व बारिश ग्राफ़',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: p.accent),
                ),
                const SizedBox(height: 8),
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: WeatherForecastChart(
                    days: _result!.days,
                    accent: p.accent,
                    textColor: p.textPrimary,
                    subTextColor: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                ..._result!.days.map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(d.date, style: TextStyle(fontWeight: FontWeight.w700, color: p.textPrimary)),
                                Text(
                                  WeatherApi.weatherLabelHi(d.code),
                                  style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${d.maxTemp}° / ${d.minTemp}°C',
                                style: TextStyle(fontWeight: FontWeight.w700, color: p.textPrimary),
                              ),
                              Text(
                                'बारिश संभावना: ${d.rainProb}%',
                                style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
