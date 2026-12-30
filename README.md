<p align="center">
  <img src="assets/brand_logo.png" width="240" alt="UP Info Hub Logo" />
</p>

# UP Info Hub — Windows Desktop (Full Offline Pro, Unofficial)

[![Windows Build](https://github.com/Vrbx84/up-info-hub-windows/actions/workflows/windows.yml/badge.svg)](https://github.com/Vrbx84/up-info-hub-windows/actions/workflows/windows.yml)
[![Latest Release](https://img.shields.io/github/v/release/Vrbx84/up-info-hub-windows?label=Release)](https://github.com/Vrbx84/up-info-hub-windows/releases/latest)
[![Total Downloads](https://img.shields.io/github/downloads/Vrbx84/up-info-hub-windows/total?label=Total%20Downloads&color=3DDC84)](https://github.com/Vrbx84/up-info-hub-windows/releases)
[![Latest Downloads](https://img.shields.io/github/downloads/Vrbx84/up-info-hub-windows/latest/total?label=Latest%20Downloads&color=0EA5E9)](https://github.com/Vrbx84/up-info-hub-windows/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

<p align="center">
  <a href="https://t.me/up_info_hub">
    <img src="https://img.shields.io/badge/Join%20Telegram%20Channel-%40up__info__hub-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" height="42" alt="Join Telegram Channel @up_info_hub" />
  </a>
</p>

Unofficial Windows 10/11 desktop app for Uttar Pradesh land records & citizen services — **Khatauni, Bhu-Naksha, Vaad (RCCMS), Varasat, Jansunwai (IGRS), Mandi Rate (with Price Bars), Kisan Weather (with 7-Day Charts), Offline 1.54L+ India Post PIN DB, Offline 1.83L+ Bank IFSC DB, 8 Hindi Govt Guides + Fillable PDF Drafts, 75-District Land Units & Stamp Duty Calculator, Saved Records Vault (JSON/CSV Backup), Registry, Circle Rate, UP Police, eCourts, and In-App WebView2 Portal Hub**.

Built with Flutter (Dart), featuring a **persistent Desktop Navigation Rail (`>= 1020px`)**, **`Ctrl+1..6` / `Ctrl+K` / `Ctrl+Shift+S` / `Ctrl+R` / `Ctrl+F` / `Ctrl+P` / `Esc` shortcuts**, **bundled `Noto Sans` & `Noto Serif Devanagari` fonts**, **Offline-First 50 MB LRU Cache + Stale-While-Revalidate + Background Live Sync Engine**, optional **closed-app `--sync-only` Windows Task Scheduler mode**, and **8 Liquid Glass themes**.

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
| **भूमि रिकॉर्ड** | **Khatauni / Khasra** | `Native` | All 75 UP districts, AES-256/128 JWT API, Offline-First cache (stale fallback), **1-click Save to Vault**, `Ctrl+P`, and 2 Hindi-safe PDF formats. |
| **भूमि रिकॉर्ड** | **Bhu-Naksha, Vaad & Varasat** | `Native` | Live plot PNG + offline cache, RCCMS case/gata/party lookup, captcha-free Varasat JSON status, and "हाल ही में देखे गए" offline history. |
| **भूमि रिकॉर्ड** | **Registry & Circle Rate** | `Hybrid` / `Native` | Pinned session IGRSUP search, persisted SRO/village catalogs, WebView2 fallback, and cached circle rate PDF lists. |
| **मंडी व मौसम** | **Mandi Rate (`data.gov.in`)** | `Native` | 28 states, district-keyed offline cache + state fallback, visual **Min / Modal / Max price bars**, Vault save & custom API key. |
| **मंडी व मौसम** | **Kisan Weather (`open-meteo.com`)** | `Native` | 75 UP districts (remembers last district), instant offline cache + background refresh, and **7-day Temp & Rain visual chart**. |
| **सरकारी पोर्टल** | **eCourts District Courts (CNR)** | `Hybrid` | Rotating `app_token` + Securimage captcha (`isrg_root_yr.pem` strict TLS), offline CNR history & WebView2 fallback. |
| **सरकारी पोर्टल** | **Revenue Officer Contacts** | `Hybrid` | Native UP S3WaaS (`*.nic.in`) table parser, searchable list (`Ctrl+F`), copy phone/email, offline cache & WebView2 fallback. |
| **शिक्षा व नौकरी** | **NCERT Textbooks** | `Hybrid` | Dynamic catalog parser from `ncert.nic.in/textbook.php`, direct official chapter PDF / prelims / ZIP links (zero bundled PDFs). |
| **ऑफ़लाइन DB** | **India Post PIN Code DB** | `Hybrid` | **1,54,797 post offices** bundled locally (`pincode_in.tsv.gz`), decoded in background `Isolate.run`, Hindi↔English fuzzy search & live fallback. |
| **ऑफ़लाइन DB** | **All-India Bank IFSC DB** | `Hybrid` | **1,83,214 bank branches** bundled locally (`ifsc_in.tsv.gz`), decoded in background `Isolate.run`, search by IFSC or name & live fallback. |
| **ऑफ़लाइन टूल्स** | **8 Hindi Govt Guides + PDF Drafts** | `Offline` | धारा 38 खतौनी सुधार, दाख़िल-ख़ारिज, वरासत, पैमाइश, जनसुनवाई, RTI, आय/जाति/निवास, साइबर ठगी (1930)/e-FIR with **fillable form → printable Hindi A4 PDF**. |
| **ऑफ़लाइन टूल्स** | **Land Glossary (`भूमि शब्दकोश`)** | `Offline` | Searchable Hindi definitions of खतौनी, खसरा, गाटा, मिन्जुमला, वरासत, दाख़िल-ख़ारिज, अंश, बंधक & UP Revenue Code sections. |
| **ऑफ़लाइन टूल्स** | **75-District Land Units & Stamp Duty** | `Offline` | District-accurate Pucca/Kachcha Bigha, Biswa/Kattha, Dismil + Male (`7%`), Joint (`6.5%`), Female (`6%`) + `1%` registration fee estimator. |
| **ऑफ़लाइन टूल्स** | **Saved Records Vault & Pins** | `Offline` | Cross-app bookmark archive (JSON/CSV backup & restore), plus star/right-click pinning of up to 6 home services. |
| **सरकारी पोर्टल** | **Jansunwai, eDistrict Guide, UP Police** | `Native` / `Hybrid` / `Web` | Native IGRS tracker + offline history, eDistrict Hindi status guide/SLA (`0522-2304706`), copyable Police helplines, PM-Kisan, FCS, UPPCL, ECI in WebView2. |
| **शिक्षा व नौकरी (17)** | **Official Exam, Job & Scholarship Portals** | `Web` | 100% official `.gov.in` / `.nic.in` portals: `UPPRPB`, `UPSSSC`, `UPPSC`, `JEECUP`, `UPMSP`, `Sewayojan`, `SSC`, `UPSC`, `RRB Apply`, `NTA`, `IBPS`, `NCS`, `CBSE`, `UP Scholarship`, `NSP`, `NCERT`, `DIKSHA`. |
| **रिज़ल्ट व यूनिवर्सिटी (42)** | **All-India Results & University Hub** | `Web` | 100% official: `upresults.nic.in`, `DigiLocker`, `boardresults.education.gov.in`, `CBSE Results`, `Employment News`, **7 UP Universities**, **6 Central Universities**, and **24 CISCE + State Board portals**. |

---

## Offline-First & Background Live Sync

- **Unified 50 MB LRU Cache (`lib/utils/offline_cache.dart`):** SHA-256 hashed JSON files with atomic `.tmp` rename writes, per-category stats, and **Stale-While-Revalidate + Offline-Fallback** (even expired cache is served offline instead of failing).
- **Live Sync Engine (`lib/utils/live_sync_engine.dart`):** Automatically syncs on launch and periodically (default `30m`; configurable `15m / 30m / 1h / 6h / Off`) with `<2s` connectivity probe, concurrency guard, and rolling `sync.log` (max 200 KB). Click the Home status pill to inspect per-module status or trigger sync.
- **Optional Closed-App Background Sync (OFF by default):** Toggle in **Settings** registers a per-user Windows Task Scheduler job (`UPInfoHubBackgroundSync`, no Admin needed) running `up_bhulekh_windows.exe --sync-only` headlessly without flashing a window. Removed cleanly during uninstall.
- **Native Windows Desktop Lifecycle (Flutter `3.44.2`):** Single-instance window focusing (`windows_single_instance`), persisted window bounds + optional close-to-tray (`window_manager`), System Tray icon & Hindi menu (`tray_manager`), optional OFF-by-default launch-at-startup (`launch_at_startup`), persistent WebView2 `userDataPath` (`webview_flutter_windows`), and lightweight WinRT toast alerts on background `MonitoredKhata` changes.
- **Release Integrity:** Every GitHub Release uploads `SHA256SUMS.txt` alongside `UP-Bhulekh-Setup.exe` and `up-info-hub-windows.zip`.

## Keyboard Shortcuts

- `Ctrl+1..6`: Switch category tabs (`भूमि रिकॉर्ड` → `टूल्स व सेटिंग`)
- `Ctrl+K`: Open Global Bilingual Name Search popup
- `Ctrl+Shift+S` / `Ctrl+R`: Run Live Sync now
- `Ctrl+F`: Focus filter/search field (Mandi, IFSC, PIN, Vault, Officer Directory, Land Glossary)
- `Ctrl+P`: Print / Save PDF on Khatauni ROR & WebView2 Portal Browser
- `Esc`: Clear Home search bar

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
