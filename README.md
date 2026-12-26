# UP Bhulekh — Windows Desktop (Unofficial)

Unofficial Windows 10/11 desktop app for Uttar Pradesh land records — **Khatauni, Bhu-Naksha, Vaad (RCCMS), Registry, Circle Rate, and Area Calculator** — built with Flutter (Dart).

This is a 1:1 live-API port of the Android companion app **[Vrbx84/up-bhulekh](https://github.com/Vrbx84/up-bhulekh)**, featuring **8 Liquid Glass themes** (`FROST_DARK` blur glass default) and direct integration with official UP government portals.

---

## Download & Install (Windows 10/11 — 64-bit)

Visit **[Latest Release](https://github.com/Vrbx84/up-bhulekh-windows/releases/latest)** and pick either option:

- **Installer (Recommended):** Download **`UP-Bhulekh-Setup.exe`** and run it. It installs the app cleanly with a Start Menu shortcut, optional Desktop shortcut, and a proper Windows Uninstaller (no admin rights required for per-user install).
- **Portable ZIP:** Download **`up-bhulekh-windows.zip`**, right-click → **Extract All**, and run **`up_bhulekh_windows.exe`** inside the extracted folder. *(Keep `data/` and DLLs in the same folder as the `.exe`.)*

---

## Features

| Feature | Details |
|---|---|
| **Khatauni (`PublicBhuApi/api`)** | All 75 hardcoded UP districts, AES-256-CBC `/edata` guest JWT login + AES-128-CBC per-field encryption, search by Gata / Khata / Name / Full Village Owner List, instant phone-style owner & ROR popups, and **2 real Hindi-safe PDF formats**: Easy Combined Owner PDF (with Bigha/Acre conversions) & Official Landscape Portal-Format PDF, plus Saved PDFs screen. |
| **Bhu-Naksha (`upbhunaksha.gov.in`)** | Session cookie priming, District → Tehsil → Village cascade, live plot info, base64 PNG map rendering, and Save PNG to Downloads. |
| **Vaad / Revenue Court (`vaad.up.gov.in`)** | ASP.NET WebForms client (`__VIEWSTATE`, `__EVENTTARGET`, cookie jar, 10× truncation retry) supporting **Case Number**, **Gata**, and **Party Name (Petitioner / Respondent)** modes plus full case-detail dialog. |
| **Property Registry (`igrsup.gov.in`)** | Pinned `JSESSIONID` session lottery retries, in-app portal captcha image, local cache fallback, and direct website fallback button. |
| **Circle Rate (`igrsup.gov.in`)** | Captcha-backed SRO rate list lookup, local cache, and one-click PDF download & open in Downloads. |
| **Other Services** | **Native Varasat (`rccms.up.gov.in`)** status & Gata/Waris lookup (no captcha), **Native Jansunwai / IGRS (`jansunwai.up.nic.in`)** complaint tracker (with in-app `/getCaptcha`), plus an **In-App UP Govt Portal Hub (Edge WebView2)** running PM-Kisan, UP Ration Card (FCS), UPPCL Electricity Bill, eGramSwaraj, Voter Portal (ECI), Family ID, Scholarship, SSPY Pension, Sewayojan, eDistrict, and Officer Contacts inside the app window. |
| **Area Calculator** | Offline converter: Hectare ↔ Sq. Meter / Sq. Feet / Acre / Bigha / Biswa. |
| **Settings & 8 Themes** | `FROST_DARK` (blur glass default), `OBSIDIAN_DARK`, `CRYSTAL_LIGHT`, `EMERALD`, `OCEAN`, `SUNSET`, `AMETHYST`, `MIDNIGHT`, plus one-click API cache clearing. |

---

## Known Portal Notes

- **IGRSUP Registry Search:** The government portal intermittently returns `"Sorry for inconvenience"` server-side. Use the built-in **Website** button on that screen to verify directly in your browser.
- **eDistrict Status:** Opens in your browser with the SRN pre-filled because the portal requires a human captcha.
- **Portal Latency:** Official UP portals can be slow (1.5–7 seconds per request); caching and automatic retries are built in to smooth this out.

---

## Build from Source (Windows 10/11)

**Requirements:** Flutter `3.22.0` (stable), Dart `3.2+`, and **Visual Studio 2022** with the *Desktop development with C++* workload.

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

Release bundle output: `build/windows/x64/runner/Release/`

> **GitHub Actions CI:** `.github/workflows/windows.yml` runs on the `windows-2022` runner for every push to `main`, executing `flutter analyze`, `flutter test`, Windows release build, zipping the output, and publishing a GitHub Release automatically.

---

## Disclaimer & License

- This is an **unofficial** application and is not affiliated with any government department.
- Data sources: `upbhulekh.gov.in`, `igrsup.gov.in`, `vaad.up.gov.in`, and `upbhunaksha.gov.in`.
- Khatauni records shown are **uncertified extracts** for informational use only. Obtain certified copies from a Tehsil / CSC for court, bank, or official use.
- Android companion repo: [Vrbx84/up-bhulekh](https://github.com/Vrbx84/up-bhulekh)
- Licensed under the **MIT License** — see [LICENSE](LICENSE).
