<p align="center">
  <img src="assets/icon.png" width="88" alt="UP Info Hub icon" />
</p>

# UP Info Hub (UP Bhulekh) — Windows Desktop (Unofficial)

Unofficial Windows 10/11 desktop app for Uttar Pradesh land records and citizen services — **Khatauni, Bhu-Naksha, Vaad (RCCMS), Varasat (RCCMS), Jansunwai (IGRS), Mandi Rate, Registry, Circle Rate, Area Calculator, and an In-App UP Govt Portal Hub** — built with Flutter (Dart).

This is a 1:1 live-API port of the Android companion app **[Vrbx84/up-bhulekh](https://github.com/Vrbx84/up-bhulekh)**, featuring **8 Liquid Glass themes** (`FROST_DARK` blur glass default), Hindi-safe PDF generation, and an embedded Microsoft Edge WebView2 browser.

---

## Screenshots

| Home — भूमि रिकॉर्ड (`v22`) | Home — सरकारी पोर्टल (`v22`) |
|:---:|:---:|
| <img src="assets/screenshot-home-land.jpg" width="440" alt="UP Info Hub Windows Home - Land Records" /> | <img src="assets/screenshot-home-portals.jpg" width="440" alt="UP Info Hub Windows Home - Govt Portals" /> |

---

## Download & Install (Windows 10/11 — 64-bit)

Visit **[Latest Release](https://github.com/Vrbx84/up-bhulekh-windows/releases/latest)** and pick either option:

- **Installer (Recommended):** Download **`UP-Bhulekh-Setup.exe`** and run it. Installs cleanly with a Start Menu shortcut, optional Desktop shortcut, and Windows Uninstaller (supports per-user install without admin rights and **in-place upgrades** over older versions).
- **Portable ZIP:** Download **`up-bhulekh-windows.zip`**, right-click → **Extract All**, and run **`up_bhulekh_windows.exe`** inside the extracted folder. *(Keep `data/` and DLLs in the same folder as the `.exe`.)*

---

## Features

| Module | Mode | Details |
|---|---|---|
| **Khatauni (`PublicBhuApi/api`)** | Native | All 75 hardcoded UP districts, AES-256-CBC `/edata` guest JWT login + AES-128-CBC per-field encryption, search by Gata / Khata / Name / Full Village Owner List, recent village shortcut, opened-owner tick tracking, memory + disk cache, instant phone-style Owner & ROR popups, and **2 real Hindi-safe PDF formats**: Easy Combined Owner PDF (A4 portrait with Bigha/Acre conversions) & Official Portal-Format PDF (A4 landscape, columns 1–19). |
| **Bhu-Naksha (`upbhunaksha.gov.in`)** | Native | Session cookie priming, District → Tehsil → Village cascade, live plot info, base64 PNG map rendering, and Save PNG to Downloads. |
| **Vaad / Revenue Court (`vaad.up.gov.in`)** | Native | ASP.NET WebForms client (`__VIEWSTATE`, `__EVENTTARGET`, cookie jar, 10× truncation retry) supporting **Case Number**, **Gata**, and **Party Name (Petitioner / Respondent)** modes plus full case-detail dialog. |
| **Varasat (`rccms.up.gov.in`)** | Native | Live JSON lookup for application status, Gata list, and Waris details (no captcha; strict TLS via bundled `assets/isrg_root_yr.pem`). |
| **Jansunwai / IGRS (`jansunwai.up.nic.in`)** | Native | Live complaint tracker using `IGRSSESSIONID` + `randomkey` + in-app `/getCaptcha` JPEG verification and native Glass Card results. |
| **Property Registry (`igrsup.gov.in`)** | Native + Fallback | Pinned `JSESSIONID` session lottery retries, in-app portal captcha image, local cache fallback, and in-app WebView2 fallback button. |
| **Circle Rate (`igrsup.gov.in`)** | Native | Captcha-backed SRO rate list lookup, local cache, and one-click PDF download & open in Downloads. |
| **Saved PDFs & Maps** | Native | Browse, open (`explorer.exe`), and reveal-in-folder for downloaded `Khatauni`, `RateList`, and `Naksha` files in Downloads. |
| **UP Govt Portal Hub** | In-App WebView2 | Embedded **Microsoft Edge WebView2** browser (back/forward/reload + URL bar) for PM-Kisan, UP Ration Card (FCS), UPPCL (`uppcl.org`), eGramSwaraj, Voter Portal (ECI), Family ID, UP Scholarship, SSPY Pension, Sewayojan, eDistrict/eSathi, Officer Contacts, and UP Bhulekh Web. |
| **Area Calculator** | Offline | Instant converter: Hectare ↔ Sq. Meter / Sq. Feet / Acre / Bigha / Biswa. |
| **Settings & 8 Themes** | Local | `FROST_DARK` (blur glass default), `OBSIDIAN_DARK`, `CRYSTAL_LIGHT`, `EMERALD`, `OCEAN`, `SUNSET`, `AMETHYST`, `MIDNIGHT`, plus one-click API cache clearing. |

---

## Known Portal Notes

- **IGRSUP Registry Search:** The government portal intermittently returns `"Sorry for inconvenience"` server-side. Use the built-in **Website** button on that screen to verify inside the in-app WebView2 browser.
- **Geo-Restricted Portals:** `PM-Kisan`, `UP Ration Card (FCS/NFSA)`, `eDistrict`, `eGramSwaraj`, `Family ID`, `SSPY Pension`, and `UPPCL` may time out or require OTP/login outside India; they open inside the in-app WebView2 browser on Windows.
- **Portal Latency:** Official UP portals can be slow (1.5–7 seconds per request); caching and automatic retries are built in.
- **WebView2 Runtime:** Windows 11 includes Edge WebView2 by default. Clean Windows 10 machines fall back gracefully with an external-browser button if the runtime is missing.

---

## Build from Source (Windows 10/11)

**Requirements:** Flutter `3.22.0` (stable), Dart `3.2+`, **Visual Studio 2022** (*Desktop development with C++*), **NuGet** (for WebView2), and optionally **Inno Setup 6** (for `.exe` setup installer).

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

- Release bundle output: `build/windows/x64/runner/Release/`
- Optional installer build: `iscc /DMyAppVersion=1.1.0 installer\up_bhulekh.iss` → `UP-Bhulekh-Setup.exe`

> **GitHub Actions CI:** `.github/workflows/windows.yml` runs on the `windows-2022` runner for every push to `main` — executing `flutter analyze`, `flutter test`, NuGet setup, Windows release build, portable ZIP packaging, Inno Setup `.exe` compilation, and automatic GitHub Release publishing.

---

## Disclaimer & License

- This is an **unofficial** application and is not affiliated with any government department.
- Data sources: `upbhulekh.gov.in`, `igrsup.gov.in`, `vaad.up.gov.in`, `rccms.up.gov.in`, `jansunwai.up.nic.in`, and `upbhunaksha.gov.in`.
- Khatauni records shown are **uncertified extracts** for informational use only. Obtain certified copies from a Tehsil / CSC for court, bank, or official use.
- Android companion repo: [Vrbx84/up-bhulekh](https://github.com/Vrbx84/up-bhulekh)
- Licensed under the **MIT License** — see [LICENSE](LICENSE).
