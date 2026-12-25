# UP Bhulekh — Windows Desktop Version (Unofficial)

उत्तर प्रदेश की जमीन का रिकॉर्ड — **खतौनी, भू-नक्शा, वाद (RCCMS), रजिस्ट्री, सर्कल रेट, क्षेत्रफल कैलकुलेटर** — विंडोज 10/11 डेस्कटॉप के लिए Flutter (Dart) में बना ऐप।

यह **`Vrbx84/up-bhulekh`** Android ऐप का 1:1 लाइव-API पोर्ट है, जिसमें **8 Liquid Glass थीम्स** (`OBSIDIAN_DARK` डिफ़ॉल्ट) और ऑफिशियल यूपी सरकारी पोर्टल्स का असली प्रोटोकॉल शामिल है।

---

## डाउनलोड और इंस्टॉल करें (Windows 10/11 — 64-bit)

1. **[Latest Release (`Releases`)](https://github.com/Vrbx84/up-bhulekh-windows/releases/latest)** से `up-bhulekh-windows.zip` डाउनलोड करें।
2. ZIP फ़ाइल को किसी भी फ़ोल्डर में **Extract All** करें।
3. अंदर मौजूद **`up_bhulekh_windows.exe`** चलाएँ।

> **सीधे अकेली `.exe` क्यों नहीं?** Flutter Windows रिलीज़ को चलने के लिए साथ में `data/` फ़ोल्डर, `flutter_windows.dll`, और प्लगइन DLLs की ज़रूरत होती है। इसलिए पूरा बंडल `.zip` में दिया जाता है — `.exe` को फ़ोल्डर से बाहर अकेला कॉपी न करें।

---

## मुख्य फीचर्स

| फीचर | विवरण |
|---|---|
| **खतौनी (`PublicBhuApi/api`)** | 75 हार्डकोडेड यूपी जिले, AES-256-CBC `/edata` गेस्ट JWT + AES-128-CBC per-field एन्क्रिप्शन, गाटा / खाता / नाम / पूरा ग्राम खातेदार सर्च, पिछली देखी गई खतौनी, टिक-मार्क ट्रैकिंग, मेमोरी + डिस्क कैश, और Downloads में `.txt` ROR एक्सपोर्ट। |
| **भू-नक्शा (`upbhunaksha.gov.in`)** | सेशन कुकी प्राइमिंग, जिला → तहसील → ग्राम कास्केड, प्लॉट जानकारी, live base64 PNG नक्शा और PNG सेव। |
| **वाद / राजस्व न्यायालय (`vaad.up.gov.in`)** | ASP.NET WebForms (`__VIEWSTATE`, `__EVENTTARGET`, कुकी जार, 10× ट्रंकेशन रीट्राई) — **वाद संख्या**, **गाटा**, और **वादी/प्रतिवादी नाम** तीनों मोड + पूरा केस डिटेल डायलॉग। |
| **जमीन की रजिस्ट्री (`igrsup.gov.in`)** | पिन्ड `JSESSIONID` सेशन रीट्राई, ऐप के अंदर पोर्टल कैप्चा इमेज, लोकल कैश और वेबसाइट फ़ॉलबैक बटन। |
| **मूल्यांकन सूची / सर्कल रेट (`igrsup.gov.in`)** | कैप्चा सहित SRO सर्कल रेट लिस्ट, लोकल कैश, और एक क्लिक में Downloads में PDF डाउनलोड व ओपन। |
| **अन्य सेवाएं** | eDistrict (`आय/जाति/निवास`) SRN स्थिति लॉन्चर और जिलावार NIC राजस्व अधिकारी संपर्क सूची + राज्य हेल्पलाइन। |
| **क्षेत्रफल कैलकुलेटर** | ऑफलाइन हेक्टेयर ↔ वर्ग मीटर / वर्ग फुट / एकड़ / बीघा / बिस्वा कनवर्टर। |
| **सेटिंग्स / 8 थीम्स** | `OBSIDIAN_DARK` (डिफ़ॉल्ट), `CRYSTAL_LIGHT`, `FROST_DARK`, `EMERALD`, `OCEAN`, `SUNSET`, `AMETHYST`, `MIDNIGHT` + API कैश क्लियर। |

---

## ज्ञात पोर्टल सीमाएं (Known Notes)

- **IGRSUP रजिस्ट्री सर्च:** कभी-कभी सरकारी पोर्टल सर्वर-साइड से `"Sorry for inconvenience"` लौटाता है। ऐसे में स्क्रीन पर **वेबसाइट** बटन दिया गया है।
- **eDistrict Status:** मानव कैप्चा के कारण ब्राउज़र में SRN प्री-फ़िल्ड होकर खुलता है।
- **डेटा गति:** यूपी सरकारी पोर्टल्स धीमे हैं (प्रत्येक रिक्वेस्ट 1.5–7 सेकंड ले सकती है); इसलिए ऐप में कैशिंग और ऑटो-रीट्राई जोड़ा गया है।

---

## खुद बिल्ड कैसे करें (Windows 10/11)

**जरूरतें:** Flutter `3.22.0` (stable), Dart `3.2+`, **Visual Studio 2022** (*Desktop development with C++* workload सहित)।

```bash
git clone https://github.com/Vrbx84/up-bhulekh-windows.git
cd up-bhulekh-windows
flutter config --enable-windows-desktop
flutter create --project-name up_bhulekh_windows --platforms windows .
flutter pub get
flutter analyze --no-fatal-warnings --no-fatal-infos
flutter test
flutter build windows --release
```

रिलीज़ बंडल आउटपुट: `build/windows/x64/runner/Release/`

> **GitHub Actions CI:** `.github/workflows/windows.yml` हर `main` पुश पर `windows-2022` रनर पर ऑटोमैटिक `analyze`, `test`, Windows release build और GitHub Release (`up-bhulekh-windows.zip`) बनाता है।

---

## डिस्क्लेमर और लाइसेंस

- यह **अनऑफिशियल** ऐप है और किसी सरकारी विभाग से संबंधित नहीं है।
- डेटा स्रोत: `upbhulekh.gov.in`, `igrsup.gov.in`, `vaad.up.gov.in`, `upbhunaksha.gov.in`।
- खतौनी केवल **अप्रमाणित प्रति** (जानकारी हेतु) है — कोर्ट, बैंक या सरकारी काम के लिए तहसील/CSC से प्रमाणित प्रति लें।
- Android साथी ऐप: [Vrbx84/up-bhulekh](https://github.com/Vrbx84/up-bhulekh)
- MIT License — देखें [LICENSE](LICENSE)
