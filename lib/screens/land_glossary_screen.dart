/// Offline searchable Hindi Land Records Glossary (भूमि शब्दकोश).
/// Port of Android LandGlossary.kt + LandGlossaryScreen.kt, including
/// मिन्जुमला, वरासत, दाख़िल-ख़ारिज, अंश, बंधक and UP Revenue Code sections.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';

enum GlossaryCategory {
  all('सभी'),
  record('अभिलेख'),
  measure('माप व हिस्सा'),
  process('प्रक्रिया'),
  section('कानूनी धारा');

  final String titleHi;
  const GlossaryCategory(this.titleHi);
}

class GlossaryTerm {
  final String id;
  final String titleHi;
  final String subtitleEn;
  final GlossaryCategory category;
  final String simpleMeaningHi;
  final String keywords;

  const GlossaryTerm({
    required this.id,
    required this.titleHi,
    required this.subtitleEn,
    required this.category,
    required this.simpleMeaningHi,
    required this.keywords,
  });
}

class LandGlossary {
  LandGlossary._();

  static const List<GlossaryTerm> terms = [
    GlossaryTerm(
      id: 'khata',
      titleHi: 'खाता (खाता संख्या)',
      subtitleEn: 'Khata / Account Number',
      category: GlossaryCategory.record,
      simpleMeaningHi:
          'किसी परिवार या खातेदारों के समूह के नाम दर्ज सभी खेतों (गाटों) का एक साझा खाता नंबर। एक खाते में एक या कई खेत हो सकते हैं।',
      keywords: 'khata sankhya account number land account',
    ),
    GlossaryTerm(
      id: 'khasra',
      titleHi: 'खसरा',
      subtitleEn: 'Khasra Register',
      category: GlossaryCategory.record,
      simpleMeaningHi:
          'खेत से जुड़ा वह सालाना रिकॉर्ड जिसमें फसल, सिंचाई का साधन, पेड़ और खेती की स्थिति दर्ज होती है। इसे लेखपाल तैयार करता है।',
      keywords: 'khasra crop irrigation lekhpal field record',
    ),
    GlossaryTerm(
      id: 'gata',
      titleHi: 'गाटा (गाटा संख्या)',
      subtitleEn: 'Gata / Plot Number',
      category: GlossaryCategory.record,
      simpleMeaningHi:
          'गांव के भू-नक्शे पर हर अलग खेत या ज़मीन के टुकड़े को दिया गया खास पहचान नंबर। इसे खसरा नंबर या प्लॉट नंबर भी कहते हैं।',
      keywords: 'gata plot number bhu naksha zameen',
    ),
    GlossaryTerm(
      id: 'minjumla',
      titleHi: 'मिन्जुमला (मिं./मिन्जु.)',
      subtitleEn: 'Minjumla / Joint Undivided Plot',
      category: GlossaryCategory.record,
      simpleMeaningHi:
          'जब एक ही गाटा संख्या के भीतर कई अलग-अलग खातेदारों या श्रेणियों का हिस्सा संयुक्त रूप से बिना नक्शा बँटवारे के दर्ज हो, तो उसके आगे "मि." या "मिन्जुमला" लिखा होता है।',
      keywords: 'minjumla mi joint undivided plot gata batwara',
    ),
    GlossaryTerm(
      id: 'khatauni',
      titleHi: 'खतौनी',
      subtitleEn: 'Khatauni / ROR (Record of Rights)',
      category: GlossaryCategory.record,
      simpleMeaningHi:
          'मालिकाना हक़ का मुख्य सरकारी कागज़ (अधिकार अभिलेख)। इसमें खातेदार का नाम, पिता/पति का नाम, खेत का क्षेत्रफल, हिस्सा, बैंक लोन और आदेश दर्ज होते हैं।',
      keywords: 'khatauni ror record of rights malikana haq',
    ),
    GlossaryTerm(
      id: 'fasli',
      titleHi: 'फसली वर्ष',
      subtitleEn: 'Fasli / Agricultural Year',
      category: GlossaryCategory.record,
      simpleMeaningHi:
          'खेती और राजस्व का सरकारी साल, जो 1 जुलाई से शुरू होकर अगले साल 30 जून को समाप्त होता है (जैसे 1432फ या 2026-2027)।',
      keywords: 'fasli varsh agricultural year july june',
    ),
    GlossaryTerm(
      id: 'rakba',
      titleHi: 'रकबा (हेक्टेयर / बीघा / बिस्वा)',
      subtitleEn: 'Rakba / Area',
      category: GlossaryCategory.measure,
      simpleMeaningHi:
          'खेत या ज़मीन का कुल क्षेत्रफल। सरकारी खतौनी में यह हेक्टेयर में लिखा होता है। UP में लगभग 1 हेक्टेयर ≈ 3.95 पक्का बीघा (1 बीघा = 20 बिस्वा), पर जिले के अनुसार मान बदलता है।',
      keywords: 'rakba area hectare bigha biswa measurement',
    ),
    GlossaryTerm(
      id: 'hissa',
      titleHi: 'अंश / हिस्सा',
      subtitleEn: 'Ansh / Hissa / Share',
      category: GlossaryCategory.measure,
      simpleMeaningHi:
          'संयुक्त खाते में प्रत्येक सह-खातेदार की हिस्सेदारी (जैसे 1/2, 1/4) और उसी के हिसाब से उसके हिस्से का क्षेत्रफल (हेक्टेयर में)।',
      keywords: 'ansh hissa share co owner saha khatedar',
    ),
    GlossaryTerm(
      id: 'chakbandi',
      titleHi: 'चकबंदी',
      subtitleEn: 'Chakbandi (Land Consolidation)',
      category: GlossaryCategory.process,
      simpleMeaningHi:
          'किसान के दूर-दूर बिखरे छोटे खेतों को मिलाकर एक या दो बड़े सुविधाजनक चक (खेत) बना देने की सरकारी प्रक्रिया, ताकि खेती आसान हो।',
      keywords: 'chakbandi consolidation chak agriculture',
    ),
    GlossaryTerm(
      id: 'dakhil_kharij',
      titleHi: 'दाख़िल-ख़ारिज (म्यूटेशन)',
      subtitleEn: 'Dakhil-Kharij / Mutation',
      category: GlossaryCategory.process,
      simpleMeaningHi:
          'ज़मीन बिकने, दान या वसीयत के बाद पुराने मालिक का नाम खतौनी से हटाकर (ख़ारिज) नए मालिक का नाम जोड़ने (दाख़िल) की प्रक्रिया।',
      keywords: 'dakhil kharij mutation namantaran transfer name',
    ),
    GlossaryTerm(
      id: 'varasat',
      titleHi: 'वरासत',
      subtitleEn: 'Varasat (Succession / Inheritance)',
      category: GlossaryCategory.process,
      simpleMeaningHi:
          'खातेदार की मृत्यु के बाद उसकी ज़मीन को उसके कानूनी वारिसों (पुत्र, पुत्री, पत्नी आदि) के नाम बिना मुकदमे के दर्ज कराने की प्रक्रिया।',
      keywords: 'varasat warasat succession inheritance legal heir',
    ),
    GlossaryTerm(
      id: 'bainama',
      titleHi: 'बैनामा',
      subtitleEn: 'Bainama (Sale Deed)',
      category: GlossaryCategory.process,
      simpleMeaningHi:
          'रजिस्ट्री दफ़्तर (सदर/SRO) में पैसे देकर ज़मीन खरीदने-बेचने का पक्का पंजीकृत दस्तावेज़। इसके बाद दाख़िल-ख़ारिज कराना ज़रूरी है।',
      keywords: 'bainama sale deed registry purchase',
    ),
    GlossaryTerm(
      id: 'danpatra',
      titleHi: 'दानपत्र',
      subtitleEn: 'Danpatra (Gift Deed)',
      category: GlossaryCategory.process,
      simpleMeaningHi:
          'बिना पैसे लिए स्वेच्छा से (आमतौर पर परिवार के सदस्य को) ज़मीन देने का पंजीकृत दस्तावेज़।',
      keywords: 'danpatra daan patra gift deed',
    ),
    GlossaryTerm(
      id: 'circle_rate',
      titleHi: 'सर्कल रेट',
      subtitleEn: 'Circle Rate (Minimum Govt Rate)',
      category: GlossaryCategory.measure,
      simpleMeaningHi:
          'जिला प्रशासन (DM) द्वारा तय ज़मीन की न्यूनतम सरकारी दर। रजिस्ट्री पर स्टाम्प ड्यूटी इसी दर या वास्तविक सौदे की कीमत (जो ज़्यादा हो) पर लगती है।',
      keywords: 'circle rate sarkari rate dm rate mulyankan',
    ),
    GlossaryTerm(
      id: 'stamp_duty',
      titleHi: 'स्टाम्प ड्यूटी',
      subtitleEn: 'Stamp Duty',
      category: GlossaryCategory.process,
      simpleMeaningHi:
          'ज़मीन या मकान की रजिस्ट्री के समय सरकार को दिया जाने वाला कर। UP में सामान्यतः पुरुष के लिए 7% और महिला के लिए 6% + 1% पंजीकरण शुल्क लगता है।',
      keywords: 'stamp duty fee registration tax shulk',
    ),
    GlossaryTerm(
      id: 'rin_bhar',
      titleHi: 'ऋण / भार (मॉर्गेज)',
      subtitleEn: 'Rin / Bhar (Mortgage Charge)',
      category: GlossaryCategory.record,
      simpleMeaningHi:
          'ज़मीन को गिरवी रखकर बैंक या समिति से लिया गया कर्ज़ (जैसे KCC)। खतौनी के कॉलम 18 में इसका ब्योरा दर्ज रहता है।',
      keywords: 'rin bhar loan mortgage kcc bank charge',
    ),
    GlossaryTerm(
      id: 'bandhak',
      titleHi: 'बंधक / बंधक-मुक्त',
      subtitleEn: 'Bandhak (Encumbrance / Discharge)',
      category: GlossaryCategory.record,
      simpleMeaningHi:
          'कर्ज़ के कारण ज़मीन पर बैंक का अधिकार "बंधक" कहलाता है। पूरा कर्ज़ चुका देने पर बैंक NOC देता है और खतौनी में "बंधक-मुक्त" दर्ज होता है।',
      keywords: 'bandhak mukt mortgage release noc encumbrance',
    ),
    GlossaryTerm(
      id: 'amaldaramad',
      titleHi: 'आदेश / परवाना अमलदरामद',
      subtitleEn: 'Parwana Amaldaramad (Order Implementation)',
      category: GlossaryCategory.process,
      simpleMeaningHi:
          'तहसीलदार या न्यायालय का वह लिखित आदेश जिसके बाद बदला हुआ नाम या फैसला असली खतौनी के अभिलेख में चढ़ाया जाता है।',
      keywords: 'parwana amaldaramad aadesh order implementation',
    ),
    GlossaryTerm(
      id: 'vaad',
      titleHi: 'वाद (राजस्व वाद)',
      subtitleEn: 'Vaad (Revenue Court Case)',
      category: GlossaryCategory.record,
      simpleMeaningHi:
          'ज़मीन के मालिकाना हक़, बंटवारा, पैमाइश या नाम सुधार को लेकर तहसील/SDM/कमिश्नर कोर्ट में चल रहा मुकदमा।',
      keywords: 'vaad case lawsuit rccms court mukadma',
    ),
    GlossaryTerm(
      id: 'dhara_24',
      titleHi: 'धारा 24 (पैमाइश / मेड़बंदी)',
      subtitleEn: 'Section 24 — UP Revenue Code',
      category: GlossaryCategory.section,
      simpleMeaningHi:
          'खेत की सही सीमा नापने (पैमाइश) और पड़ोसियों के साथ मेड़ तय करने (मेड़बंदी) के लिए SDM के यहाँ दिया जाने वाला आवेदन।',
      keywords: 'dhara 24 section 24 paimaish medbandi demarcation',
    ),
    GlossaryTerm(
      id: 'dhara_34',
      titleHi: 'धारा 34 (नाम सुधार / म्यूटेशन)',
      subtitleEn: 'Section 34 — UP Revenue Code',
      category: GlossaryCategory.section,
      simpleMeaningHi:
          'बैनामा, दान या वसीयत से ज़मीन मिलने पर खतौनी में नया नाम चढ़ाने (दाख़िल-ख़ारिज / नामान्तरण) की कानूनी धारा।',
      keywords: 'dhara 34 section 34 mutation naam sudhar dakhil kharij',
    ),
    GlossaryTerm(
      id: 'dhara_38',
      titleHi: 'धारा 38 (खतौनी त्रुटि सुधार)',
      subtitleEn: 'Section 38 — UP Revenue Code',
      category: GlossaryCategory.section,
      simpleMeaningHi:
          'खतौनी में नाम, पिता के नाम, क्षेत्रफल या गाटा संख्या की लिपिकीय गलती को दुरुस्त कराने की कानूनी धारा।',
      keywords: 'dhara 38 section 38 khatauni truti sudhar correction',
    ),
    GlossaryTerm(
      id: 'dhara_80',
      titleHi: 'धारा 80 (अकृषिक / आबादी घोषित)',
      subtitleEn: 'Section 80 — UP Revenue Code',
      category: GlossaryCategory.section,
      simpleMeaningHi:
          'खेती की ज़मीन को मकान, दुकान या फैक्ट्री के लिए गैर-कृषि (अकृषिक / आबादी) घोषित कराने की कानूनी प्रक्रिया।',
      keywords: 'dhara 80 section 80 akrishik abadi commercial conversion',
    ),
    GlossaryTerm(
      id: 'dhara_116',
      titleHi: 'धारा 116 (बंटवारा / कुरा बंटवारा)',
      subtitleEn: 'Section 116 — UP Revenue Code',
      category: GlossaryCategory.section,
      simpleMeaningHi:
          'कई हिस्सेदारों के साझा खेत को कानूनी तौर पर अलग-अलग हिस्सों (कुरों) में बाँटकर नक्शा व खतौनी अलग कराने की धारा।',
      keywords: 'dhara 116 section 116 batwara kura partition',
    ),
  ];

  static List<GlossaryTerm> search(
    String query, {
    GlossaryCategory category = GlossaryCategory.all,
  }) {
    final base = category == GlossaryCategory.all
        ? terms
        : terms.where((t) => t.category == category).toList();
    final q = query.trim();
    if (q.isEmpty) return base;
    final scored = <({GlossaryTerm term, int score})>[];
    for (final term in base) {
      final score = HindiMatcher.matchScore(
        q,
        '${term.titleHi} ${term.subtitleEn}',
        secondary: '${term.keywords} ${term.simpleMeaningHi}',
      );
      if (score > 0) {
        scored.add((term: term, score: score));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((e) => e.term).toList();
  }
}

class LandGlossaryScreen extends StatefulWidget {
  const LandGlossaryScreen({super.key});

  @override
  State<LandGlossaryScreen> createState() => _LandGlossaryScreenState();
}

class _LandGlossaryScreenState extends State<LandGlossaryScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  GlossaryCategory _category = GlossaryCategory.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final filtered = LandGlossary.search(_searchCtrl.text, category: _category);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _searchFocus.requestFocus(),
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          appBar: const GlassAppBar(title: 'भूमि शब्दकोश (ऑफ़लाइन)'),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                children: [
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _searchCtrl,
                          focusNode: _searchFocus,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: 'हिंदी या अंग्रेज़ी में शब्द खोजें (Ctrl+F)',
                            hintText: 'जैसे: varasat, minjumla, धारा 24',
                            prefixIcon: Icon(Icons.search_rounded, color: p.accent),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () => setState(() => _searchCtrl.clear()),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: GlossaryCategory.values.map((cat) {
                            return ChoiceChip(
                              label: Text(cat.titleHi),
                              selected: _category == cat,
                              onSelected: (_) => setState(() => _category = cat),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'कुल ${filtered.length} सरल हिंदी परिभाषाएँ (100% ऑफ़लाइन)',
                          style: TextStyle(fontSize: 12, color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    GlassCard(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'कोई मेल खाने वाला शब्द नहीं मिला।',
                        style: TextStyle(color: p.textSecondary, fontSize: 14),
                      ),
                    )
                  else
                    ...filtered.map(
                      (term) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          term.titleHi,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                            color: p.accent,
                                          ),
                                        ),
                                        Text(
                                          '${term.subtitleEn} • ${term.category.titleHi}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'परिभाषा कॉपी करें',
                                    icon: Icon(
                                      Icons.copy_rounded,
                                      size: 18,
                                      color: p.textSecondary,
                                    ),
                                    onPressed: () {
                                      Clipboard.setData(
                                        ClipboardData(
                                          text: '${term.titleHi}: ${term.simpleMeaningHi}',
                                        ),
                                      );
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('परिभाषा कॉपी हुई।')),
                                      );
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              SelectableText(
                                term.simpleMeaningHi,
                                style: TextStyle(fontSize: 13.8, color: p.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
