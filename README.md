# UP Bhulekh — Windows Desktop Version (Unofficial)

उत्तर प्रदेश की जमीन का रिकॉर्ड — **खतौनी, भू-नक्शा, वाद (RCCMS), रजिस्ट्री, सर्कल रेट, क्षेत्रफल कैलकुलेटर** — विंडोज डेस्कटॉप के लिए Flutter (Dart) में बनाया गया ऐप।

यह **`Vrbx84/up-bhulekh`** Android ऐप का 1:1 लाइव-API पोर्ट है:
- **Khatauni (`PublicBhuApi/api`):** 75 हार्डकोडेड जिले, AES-256-CBC `/edata` गेस्ट JWT लॉगिन + AES-128-CBC per-field एन्क्रिप्शन, मेमोरी + डिस्क कैश, पिछली देखी गई खतौनी, पूरा ग्राम खातेदार लिस्ट, और ROR एक्सपोर्ट।
- **Bhu-Naksha (`upbhunaksha.gov.in`):** सेशन कुकी प्राइमिंग, जिला→तहसील→ग्राम कास्केड, प्लॉट विवरण और base64 PNG नक्शा।
- **Vaad (`vaad.up.gov.in` RCCMS):** ASP.NET WebForms (`__VIEWSTATE`, `__EVENTTARGET`, कुकी जार, 10x ट्रंकेशन रीट्राई) — वाद संख्या, गाटा और वादी/प्रतिवादी नाम तीनों मोड + केस डिटेल पॉपअप।
- **Registry & Circle Rate (`igrsup.gov.in`):** पिन्ड `JSESSIONID` सेशन, पोर्टल कैप्चा इमेज, लोकल कैश, वेबसाइट फ़ॉलबैक और सर्कल रेट PDF डाउनलोड।
- **UI:** 8 Liquid Glass थीम्स (`OBSIDIAN_DARK` डिफ़ॉल्ट)।

## बिल्ड (Windows 10/11, Flutter 3.22+)

```bash
flutter config --enable-windows-desktop
flutter create --project-name up_bhulekh_windows --platforms windows .
flutter pub get
flutter analyze --no-fatal-warnings --no-fatal-infos
flutter test
flutter build windows --release
```

बिल्ड आउटपुट: `build/windows/x64/runner/Release/`

## डिस्क्लेमर
- यह **अनऑफिशियल** ऐप है। कोर्ट/बैंक/सरकारी काम के लिए तहसील/CSC से प्रमाणित प्रति लें।
- MIT License — देखें [LICENSE](LICENSE)
