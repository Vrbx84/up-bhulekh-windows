<p align="center">
  <img src="assets/brand_logo.png" width="240" alt="UP Info Hub Logo" />
</p>

# UP Info Hub — Windows Desktop (Full Offline Pro, Unofficial)

[![Windows Build](https://github.com/Vrbx84/up-info-hub-windows/actions/workflows/windows.yml/badge.svg)](https://github.com/Vrbx84/up-info-hub-windows/actions/workflows/windows.yml)
[![Latest Release](https://img.shields.io/github/v/release/Vrbx84/up-info-hub-windows?label=Release)](https://github.com/Vrbx84/up-info-hub-windows/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Unofficial Windows 10/11 desktop app for Uttar Pradesh land records & citizen services — **Khatauni, Bhu-Naksha, Vaad (RCCMS), Varasat, Jansunwai (IGRS), Mandi Rate (with Price Bars), Kisan Weather (with 7-Day Charts), Offline 1.54L+ India Post PIN DB, Offline 1.83L+ Bank IFSC DB, 8 Hindi Govt Guides + Fillable PDF Drafts, 75-District Land Units & Stamp Duty Calculator, Saved Records Vault (JSON/CSV Backup), Registry, Circle Rate, UP Police, eCourts, and In-App WebView2 Portal Hub**.

Built with Flutter (Dart), featuring a **persistent Desktop Navigation Rail (`>= 1020px`)**, **`Ctrl+1..4` / `Ctrl+K` / `Ctrl+R` / `Esc` shortcuts**, **bundled `Noto Sans` & `Noto Serif Devanagari` fonts**, **automatic 24h background sync for offline databases**, and **8 Liquid Glass themes**.

---

## Screenshots

| Home — भूमि रिकॉर्ड | Home — सरकारी पोर्टल |
|:---:|:---:|
| <img src="assets/screenshot-home-land.jpg" width="440" alt="UP Info Hub Windows Home - Land Records" /> | <img src="assets/screenshot-home-portals.jpg" width="440" alt="UP Info Hub Windows Home - Govt Portals" /> |

---

## Download & Install (Windows 10/11 — 64-bit)

Visit **[Latest Release](https://github.com/Vrbx84/up-info-hub-windows/releases/latest)** and pick either option:

- **Installer (Recommended):** Download **`UP-Bhulekh-Setup.exe`** and run it. Installs cleanly with a Start Menu shortcut, optional Desktop shortcut, **UP Info Hub** logo/icon, **automatic WebView2 Runtime check/install**, and Windows Uninstaller (clean in-place upgrades over older versions).
- **Portable ZIP:** Download **`up-info-hub-windows.zip`**, right-click → **Extract All**, and run **`up_bhulekh_windows.exe`** inside the extracted folder. *(Keep `data/` and DLLs in the same folder as the `.exe`.)*

---

## Major Pro Features

| Category | Module | Mode | Details |
|---|---|---|---|
| **भूमि रिकॉर्ड** | **Khatauni / Khasra** | `Native` | All 75 UP districts, AES-256/128 JWT API, offline disk cache (`2h/30d`), **1-click Save to Vault**, and 2 Hindi-safe PDF formats. |
| **भूमि रिकॉर्ड** | **Bhu-Naksha, Vaad & Varasat** | `Native` | Live plot PNG, RCCMS case/gata/party lookup (+ Save to Vault), and captcha-free Varasat JSON status. |
| **भूमि रिकॉर्ड** | **Registry & Circle Rate** | `Hybrid` / `Native` | Pinned session IGRSUP search, WebView2 fallback, and SRO circle rate PDF cache. |
| **मंडी व मौसम** | **Mandi Rate (`data.gov.in`)** | `Native` | 28 states, visual **Min / Modal / Max price bars**, offline cache, Vault save & custom API key. |
| **मंडी व मौसम** | **Kisan Weather (`open-meteo.com`)** | `Native` | 75 UP districts, **7-day Temp & Rain visual chart**, and 1-click Vault snapshot save. |
| **ऑफ़लाइन DB** | **India Post PIN Code DB** | `Hybrid` | **1,54,797 post offices** bundled locally (`pincode_in.tsv.gz`), Hindi↔English fuzzy search, 24h auto-sync & live fallback. |
| **ऑफ़लाइन DB** | **All-India Bank IFSC DB** | `Hybrid` | **1,83,214 bank branches** bundled locally (`ifsc_in.tsv.gz`), search by IFSC **or** bank/district/branch name (Hindi↔English), 24h auto-sync & live fallback. |
| **ऑफ़लाइन टूल्स** | **8 Hindi Govt Guides + PDF Drafts** | `Offline` | धारा 38 खतौनी सुधार, दाख़िल-ख़ारिज, वरासत, पैमाइश, जनसुनवाई, RTI, आय/जाति/निवास, साइबर ठगी (1930)/e-FIR with **fillable form → printable Hindi A4 PDF**. |
| **ऑफ़लाइन टूल्स** | **75-District Land Units & Stamp Duty** | `Offline` | District-accurate Pucca/Kachcha Bigha, Biswa/Kattha, Dismil + Male (`7%`), Joint (`6.5%`), Female (`6%`) + `1%` registration fee estimator. |
| **ऑफ़लाइन टूल्स** | **Saved Records Vault** | `Offline` | Cross-app 1-click bookmark archive with bilingual search, category filters, custom notes, and **JSON / Excel CSV backup & restore**. |
| **सरकारी पोर्टल** | **Jansunwai, UP Police, eCourts & Hub** | `Native` / `Hybrid` / `Web` | Native IGRS tracker, copyable Police helplines, eCourts, PM-Kisan, FCS Ration, eDistrict, Family ID, Scholarship, SSPY Pension, Sewayojan, UPPCL, Voter ECI in WebView2. |
| **शिक्षा व नौकरी (17)** | **Official Exam, Job & Scholarship Portals** | `Web` | 100% official `.gov.in` / `.nic.in` portals: `UPPRPB`, `UPSSSC`, `UPPSC`, `JEECUP`, `UPMSP`, `Sewayojan`, `SSC`, `UPSC`, `RRB Apply`, `NTA`, `IBPS`, `NCS`, `CBSE`, `UP Scholarship`, `NSP`, `NCERT`, `DIKSHA`. |
| **रिज़ल्ट व यूनिवर्सिटी (42)** | **All-India Results & University Hub** | `Web` | 100% official: `upresults.nic.in`, `DigiLocker`, `boardresults.education.gov.in`, `CBSE Results`, `Employment News`, **7 UP Universities**, **6 Central Universities**, and **24 CISCE + State Board portals**. |

---

## Build from Source (Windows 10/11)

```bash
git clone https://github.com/Vrbx84/up-info-hub-windows.git
cd up-info-hub-windows
flutter config --enable-windows-desktop
flutter create --project-name up_bhulekh_windows --platforms windows .
flutter pub get
flutter analyze --no-fatal-warnings --no-fatal-infos
flutter test
flutter build windows --release
```

---

## Disclaimer & License

- Unofficial app — not affiliated with any government department.
- Android companion repo: [Vrbx84/up-info-hub](https://github.com/Vrbx84/up-info-hub)
- Licensed under the **MIT License** — see [LICENSE](LICENSE).
