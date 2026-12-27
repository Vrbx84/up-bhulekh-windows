<p align="center">
  <img src="assets/icon.png" width="88" alt="UP Info Hub icon" />
</p>

# UP Info Hub (UP Bhulekh) — Windows Desktop (Unofficial)

[![Windows Build](https://github.com/Vrbx84/up-bhulekh-windows/actions/workflows/windows.yml/badge.svg)](https://github.com/Vrbx84/up-bhulekh-windows/actions/workflows/windows.yml)
[![Latest Release](https://img.shields.io/github/v/release/Vrbx84/up-bhulekh-windows?label=Release)](https://github.com/Vrbx84/up-bhulekh-windows/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Unofficial Windows 10/11 desktop app for Uttar Pradesh land records and citizen services — **Khatauni, Bhu-Naksha, Vaad (RCCMS), Varasat (RCCMS), Jansunwai (IGRS), Mandi Rate, Kisan Weather, Registry, Circle Rate, PIN Code, Bank IFSC, UP Police, eCourts, Area Calculator, and an In-App Edge WebView2 Portal Hub** — built with Flutter (Dart).

Full feature parity with the Android companion app **[Vrbx84/up-bhulekh](https://github.com/Vrbx84/up-bhulekh)**, featuring **4 Category Folder Tabs**, **`Native` / `Hybrid` / `Web` / `Offline`** badges, **Global Bilingual Pop-up Search (`Ctrl+K`)**, **8 Liquid Glass themes** (`FROST_DARK` blur glass default), Hindi-safe PDF generation, and an embedded Microsoft Edge WebView2 browser.

---

## Screenshots

| Home — भूमि रिकॉर्ड | Home — सरकारी पोर्टल |
|:---:|:---:|
| <img src="assets/screenshot-home-land.jpg" width="440" alt="UP Info Hub Windows Home - Land Records" /> | <img src="assets/screenshot-home-portals.jpg" width="440" alt="UP Info Hub Windows Home - Govt Portals" /> |

---

## Download & Install (Windows 10/11 — 64-bit)

Visit **[Latest Release](https://github.com/Vrbx84/up-bhulekh-windows/releases/latest)** and pick either option:

- **Installer (Recommended):** Download **`UP-Bhulekh-Setup.exe`** and run it. Installs cleanly with a Start Menu shortcut, optional Desktop shortcut, new **UP Info Hub** icon, and Windows Uninstaller (supports per-user install without admin rights and **in-place upgrades** over older versions).
- **Portable ZIP:** Download **`up-bhulekh-windows.zip`**, right-click → **Extract All**, and run **`up_bhulekh_windows.exe`** inside the extracted folder. *(Keep `data/` and DLLs in the same folder as the `.exe`.)*

---

## Features (4 Category Folder Tabs)

| Tab | Module | Mode | Details |
|---|---|---|---|
| **भूमि रिकॉर्ड (13)** | **Khatauni / Khasra (`PublicBhuApi/api`)** | `Native` | All 75 UP districts, AES-256/128 JWT API, Gata/Khata/Name/Full Village search, recent village shortcut, opened-owner ticks, offline disk cache (`2h/30d`), instant Owner & ROR popups, and **2 real Hindi-safe PDF formats** (Combined Owner A4 portrait & Official Landscape columns 1–19). |
| **भूमि रिकॉर्ड** | **Khatauni Monitor & Favorites** | `Native` | Pin favorite villages/owners, save khata snapshots, and run live change diff checks. |
| **भूमि रिकॉर्ड** | **Bhu-Naksha (`upbhunaksha.gov.in`)** | `Native` | Live plot info, base64 PNG cadastral map, and Save PNG to Downloads. |
| **भूमि रिकॉर्ड** | **Vaad / Revenue Court (`vaad.up.gov.in`)** | `Native` | ASP.NET WebForms lookup by Case No, Gata, or Party Name + full case detail popup. |
| **भूमि रिकॉर्ड** | **Varasat (`rccms.up.gov.in`)** | `Native` | Captcha-free JSON lookup for status, Gata & Waris details (`assets/isrg_root_yr.pem` strict TLS). |
| **भूमि रिकॉर्ड** | **Property Registry (`igrsup.gov.in`)** | `Hybrid` | Pinned `JSESSIONID` session, in-app captcha, local cache, and WebView2 fallback button. |
| **भूमि रिकॉर्ड** | **Circle Rate (`igrsup.gov.in`)** | `Native` | Captcha-backed SRO rate list lookup, cache, and PDF download/open. |
| **भूमि रिकॉर्ड** | **Saved PDFs & Area Calculator** | `Offline` | Browse/open/reveal downloaded PDFs & maps + Hectare ↔ Sq.m / Acre / Bigha / Biswa converter. |
| **मंडी व मौसम (2)** | **Mandi Rate (`data.gov.in`)** | `Native` | Daily Agmarknet wholesale prices across 28 states, district/crop filters, offline cache & optional API key dialog. |
| **मंडी व मौसम** | **Kisan Weather (`open-meteo.com`)** | `Native` | Live temp, feels-like, humidity, wind, rain chance + 7-day forecast for all 75 UP districts. |
| **सरकारी पोर्टल (17)** | **Jansunwai / IGRS (`jansunwai.up.nic.in`)** | `Native` | Live complaint tracker with JPEG captcha verification (`assets/sectigo_r46.pem` strict TLS). |
| **सरकारी पोर्टल** | **UP Police Citizen Services** | `Hybrid` | Copyable emergency helplines (`112`, `1090`, `1930`, `1076`, `181`, `1098`, `108`) + in-app WebView2 links (`uppolice.gov.in`, `e-FIR`, `View FIR`, `Character`, `Tenant/PG`, `Employee`). |
| **सरकारी पोर्टल** | **eCourts District Courts** | `Web` | In-app WebView2 (`services.ecourts.gov.in/ecourtindia_v6/`, CNR/Case status). |
| **सरकारी पोर्टल** | **UP Govt Portal Hub (WebView2)** | `Web` | eDistrict/eSathi, Officer Contacts, PM-Kisan, UP Ration Card (FCS), eGramSwaraj, Family ID, UP Scholarship, SSPY Pension, Sewayojan, UPPCL (`uppcl.org`), Voter Portal (ECI), Jansunwai Web, UP Bhulekh Web. |
| **टूल्स व सेटिंग (4)** | **Postal PIN / Post Office (`postalpincode.in`)** | `Native` | Search by 6-digit PIN or post office name (Block, District, Division, Branch Type). |
| **टूल्स व सेटिंग** | **Bank IFSC Lookup (`ifsc.razorpay.com`)** | `Native` | Bank, Branch, Address, MICR, Contact & `UPI`/`IMPS`/`NEFT`/`RTGS` support. |
| **टूल्स व सेटिंग** | **Area Calculator & Settings** | `Offline` | 8 Liquid Glass themes, API cache clear, and in-app GitHub Release update checker. |

### Desktop Power Features
- **Global Bilingual Pop-up Search (`Ctrl+K` / `Cmd+K`)** — Plain **`नाम खोजें`** bar, blank default District/Tehsil/Village (except pins/Monitor jumps), Roman↔Devanagari fuzzy matching (`HindiMatcher`), inline full ROR, land summary, Print, UTF-8 BOM Excel CSV export, and pre-filled `नक्शा` / `वाद` / `रजिस्ट्री` jumps.
- **Scroll & Tab Persistence** — Returning from any screen keeps your exact active tab and scroll position (resets to top only on explicit tab change).
- **WebView2 Print / Save PDF** — Built-in `window.print()` button and back/forward/reload/URL bar in `PortalBrowserScreen`.

---

## Known Portal Notes

- **IGRSUP Registry Search:** The government portal intermittently returns `"Sorry for inconvenience"` server-side. Use the built-in **Website** button on that screen to verify inside WebView2.
- **Geo-Restricted Portals:** `PM-Kisan`, `UP Ration Card (FCS/NFSA)`, `eDistrict`, `eGramSwaraj`, `Family ID`, `SSPY Pension`, `UP Scholarship`, and `UPPCL` may time out or return `403` outside India; they open inside the in-app WebView2 browser.
- **WebView2 Runtime:** Windows 11 includes Edge WebView2 by default; clean Windows 10 systems fall back gracefully to the external browser if missing.

---

## Build from Source (Windows 10/11)

**Requirements:** Flutter `3.22.0` (stable), Dart `3.2+`, **Visual Studio 2022** (*Desktop development with C++*), **NuGet** (for WebView2), and optionally **Inno Setup 6** (for `.exe` installer).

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
- **GitHub Actions CI (`.github/workflows/windows.yml`):** Automatically generates multi-size `app_icon.ico` from `assets/icon.png`, runs `flutter analyze`, `flutter test`, NuGet setup, Windows release build, portable ZIP packaging, Inno Setup `.exe` compilation, and publishes to [Releases](https://github.com/Vrbx84/up-bhulekh-windows/releases).

---

## Disclaimer & License

- This is an **unofficial** application and is not affiliated with any government department.
- Live sources: `upbhulekh.gov.in`, `igrsup.gov.in`, `vaad.up.gov.in`, `rccms.up.gov.in`, `jansunwai.up.nic.in`, `upbhunaksha.gov.in`, `data.gov.in`, `api.open-meteo.com`, `api.postalpincode.in`, `ifsc.razorpay.com`, `uppolice.gov.in`, `services.ecourts.gov.in`.
- Khatauni records shown are **uncertified extracts** for informational use only. Obtain certified copies from a Tehsil / CSC for court, bank, or official use.
- Android companion repo: [Vrbx84/up-bhulekh](https://github.com/Vrbx84/up-bhulekh)
- Licensed under the **MIT License** — see [LICENSE](LICENSE).
