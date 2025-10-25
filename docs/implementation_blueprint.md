# Pulse Log Implementation Blueprint

This blueprint translates the Pulse Log MVP design into concrete engineering deliverables so that native iOS and Android builds can be produced with minimal additional planning. It captures project structure, key components, lifecycle flows, and implementation checklists for the first public release (v1.0).

## 1. Platform deliverables

| Platform | Minimum OS | Language stack | Build system | Key dependencies |
| --- | --- | --- | --- | --- |
| iOS | iOS 16 | Swift 5.9, SwiftUI, Combine | Xcode 15.x | SQLCipher via CocoaPods, Keychain Services, Charts, LocalAuthentication |
| Android | Android 9 (API 28) | Kotlin, Jetpack Compose, Coroutines | Gradle (KTS) | SQLCipher for Android, Room, Hilt, Accompanist, Jetpack Biometric |

Both platforms share the encrypted SQLite schema defined in `docs/data_schema.sql`. Enum values are user-extensible via the `custom_enums` table; defaults ship in a JSON seed file loaded at first run.

## 2. Repository layout

```
root
├── apps
│   ├── ios
│   │   ├── PulseLog.xcodeproj
│   │   └── Sources
│   └── android
│       ├── settings.gradle.kts
│       └── app
├── packages
│   ├── shared-models (Swift Package + Kotlin Multiplatform schema definitions)
│   └── seed-data
├── docs
│   ├── product_design.md
│   ├── implementation_blueprint.md
│   └── data_schema.sql
└── tools (linting scripts, export verifiers)
```

### Tasks

1. Scaffold native projects within the `apps` directory.
2. Implement shared JSON schema definitions for export/import compatibility.
3. Add CI workflows for formatting (SwiftFormat, ktlint) and security linting.

## 3. Core modules

### 3.1 Data security

* **Key management**: Generate a 256-bit random key at first launch, store in Keychain (iOS) or EncryptedSharedPreferences + Android Keystore (Android). Rotate on data purge.
* **Database**: Initialize SQLCipher with `PRAGMA cipher_default_kdf_iter = 256000` and `PRAGMA cipher_memory_security = ON`. Auto-migrate using schema version in the `metadata` table.
* **Biometrics**: Wrap LocalAuthentication (Face/Touch ID) and BiometricPrompt with fallback to device passcode. Enforce lock after three failed attempts with 30-second cool down.
* **Screenshots**: Blur snapshot using SwiftUI `background(Material.ultraThin)` and Android `setShowWhenLocked(false)` + secure flag on sensitive screens.

### 3.2 Data layer

* **Repositories**: `SessionRepository`, `PartnerRepository`, `EnumRepository`, `ReportRepository` with suspendable APIs.
* **Caching**: Use `NSCache`/`LruCache` for recent reports. Prefetch last 20 sessions for quick duplication.
* **Export**: Generate password-protected ZIP (AES-256) containing JSON export + schema version. Store temp files in app sandbox, auto-purge after share sheet completes.
* **Import**: Validate checksum, prompt biometrics, decrypt using user-supplied passphrase, and merge while preventing ID collisions via UUIDv4 regeneration.

### 3.3 Domain services

* **Quick record engine**: Provides defaults (current timestamp, last partner) and handles “copy last” logic. Validates mandatory fields (timestamp, partner label, protection, mood_before, mood_after, satisfaction).
* **Trend analytics**: Compute 30-day frequency, partner ratios, contraception usage. Use a shared statistics utility with identical formulas across platforms.
* **Health scoring**: Run weekly job to detect `pain >= 3` or `satisfaction <= 3` across last three entries and produce guidance copy.
* **Localization**: All strings stored in `.strings`/`strings.xml`; pronouns default to they/them. Use CLDR plural rules.

## 4. iOS application

### 4.1 Project structure

```
apps/ios/Sources
├── PulseLogApp.swift
├── Modules
│   ├── Authentication
│   ├── Dashboard
│   ├── Entries
│   ├── Partners
│   ├── Reports
│   └── Settings
├── Services
│   ├── Database
│   ├── Export
│   ├── Analytics
│   └── Localization
├── Resources
│   ├── Assets.xcassets
│   └── Localizable.strings (zh-Hans, en, fr)
└── Tests
    ├── Unit
    └── Snapshot
```

Use MVVM with `@StateObject` view models. Charts rely on the Swift Charts framework.

### 4.2 Key flows

1. **App launch**
    * Display splash, trigger biometric challenge.
    * On success, initialize SQLCipher, load preferences, refresh analytics caches.
2. **Quick log sheet**
    * Present modal with segmented control for partner selection, sliders for mood/satisfaction, toggles for ejaculation/orgasm, optional voice dictation for notes.
    * Provide `Copy Last Entry` button that prepopulates form using last `Session`.
3. **Dashboard**
    * Top: 30-day activity line chart.
    * Middle: Grid of cards (Partner mix pie chart, Emotion histogram, Contraception usage, Pain vs Satisfaction scatter plot with red dot threshold at `pain >= 3`).
    * Bottom: Weekly report CTA and quick tips.
4. **Settings**
    * Manage partner aliases, export/delete data, configure disguise icon/theme, view sexual health resources.

### 4.3 Background tasks

* Schedule `BGAppRefreshTask` weekly to generate report JSON and store in `weekly_reports` table.
* Monitor `UIApplication.protectedDataDidBecomeAvailableNotification` to re-lock UI on keychain resets.

### 4.4 Unit & UI testing

* Use XCTest for repositories (with in-memory SQLCipher using `cipher_memory_security`).
* Snapshot testing via Pointfreeco’s SnapshotTesting library for key screens.
* UI automation with XCUITest covering onboarding, logging, exporting, and deletion flows.

## 5. Android application

### 5.1 Project structure

```
apps/android/app/src
├── main
│   ├── java/com/pulselog
│   │   ├── PulseLogApp.kt
│   │   ├── di
│   │   ├── ui
│   │   │   ├── dashboard
│   │   │   ├── entries
│   │   │   ├── partners
│   │   │   ├── reports
│   │   │   └── settings
│   │   ├── data
│   │   │   ├── dao
│   │   │   ├── entity
│   │   │   └── repository
│   │   └── domain
│   └── res
│       ├── values
│       └── xml
└── androidTest
    └── ...
```

Use Hilt for dependency injection, Room for ORM with SQLCipher hook, and Jetpack Compose for UI. Navigation handled by `Navigation Compose` with a single-activity architecture.

### 5.2 Key flows

1. **Secure onboarding**
    * Check device biometric availability via `BiometricManager`.
    * Prompt for passphrase fallback; store hashed with Argon2id.
2. **Quick log**
    * Compose `ModalBottomSheet` with `LazyColumn` of fields, `Slider` for mood and satisfaction, `AssistChip` for pain quick tags, `DropdownMenu` for contraception.
    * Provide speech-to-text notes via `RecognizerIntent` behind runtime permission.
3. **Analytics dashboard**
    * `LineChart` using MPAndroidChart (wrapped Compose component) or Compose Charts.
    * `PieChart` for partner breakdown, `BarChart` for mood change, `ScatterPlot` for pain vs satisfaction.
4. **Weekly reports**
    * WorkManager periodic task to generate report JSON, show notification with summary snippet, and deep link to detailed report screen.

### 5.3 Testing strategy

* Unit tests with JUnit + Turbine for repository flows.
* Instrumented tests using Espresso for logging, deletion, export flows.
* Benchmark tests for chart rendering with Macrobenchmark harness.

## 6. Weekly report specification

* **Trigger**: Sunday 08:00 local time.
* **Metrics**:
    * Total sessions and average per day.
    * Satisfaction average and delta vs previous week.
    * Mood delta distribution (after-before).
    * Pain occurrences with severity histogram.
* **Guidance copy**:
    * Map flagged conditions to localized suggestions stored in `report_copy.json`.
* **Delivery**:
    * iOS: In-app card with share sheet option.
    * Android: Notification + in-app card.

## 7. Internationalization

* Maintain translation spreadsheets for zh-Hans, en, fr. Use ICU message syntax for dynamic fields.
* Provide inclusive language guidelines (avoid gendered pronouns, use partner-neutral nouns).
* Validate using pseudo-localization builds.

## 8. Release readiness checklist

1. Pass App Store and Play Store privacy questionnaires (no data collection, offline only).
2. Provide support URL linking to privacy policy (static HTML in app bundle).
3. Configure disguise icon options (three neutral icons) and ensure metadata matches store policies.
4. Run penetration test focusing on SQLCipher key leakage and data export surfaces.
5. Prepare onboarding tutorial slides emphasizing consent and health disclaimers.

## 9. Future extensions

* v1.1: Multi-partner comparative analytics (stacked bar for satisfaction by partner, shared partner profiles).
* v1.2: Optional cycle tracking integration with HealthKit and Health Connect.
* v2.0: Private iCloud/Drive sync using end-to-end encryption with user-managed keys.

