# Pulse Log Product & Technical Design

## 1. Overview
Pulse Log is a privacy-first mobile journal that helps adults capture sexual activity alongside emotional and physiological context. The application supports all genders, orientations, and relationship structures, focusing on self-awareness, health tracking, and reflection. It never distributes, recommends, or socializes data.

### Goals
- Deliver an MVP for fast, secure logging and reflective analytics.
- Maintain zero-knowledge, offline-first data handling with rigorous encryption.
- Provide inclusive language, configurable partner labels, and nonjudgmental tone.

## 2. Target Users & Personas
| Persona | Needs | Notes |
| --- | --- | --- |
| **Introspective Individual** | Quick capture of interactions, mood tracking, reminders for health review. | Could be any gender/orientation; values privacy, uses Face/Touch ID. |
| **Non-monogamous Planner** | Track multiple partners and relationship types, analyze frequency ratios. | Needs alias system, multi-partner events. |
| **Wellness-Oriented User** | Monitor pain/satisfaction trends, weekly health summaries. | Interested in alerting thresholds and resources. |

## 3. Functional Requirements

### 3.1 Logging (U1, U2)
- Rapid entry form ≤6 mandatory fields (timestamp, partner label, protection, satisfaction, mood before, mood after).
- Optional switches/inputs: partner gender, relationship type, orgasm, ejaculation, pain, notes, location type.
- Voice dictation integration (leveraging iOS Speech, Android SpeechRecognizer) for notes.
- Copy-last-entry and quick templates per partner.

### 3.2 Analysis (U3, U5)
- Dashboard cards: 30-day frequency line chart, partner ratio pie chart, mood delta histogram, protection usage bar chart, pain vs. satisfaction scatter with colored thresholds.
- Filter scopes: time range (7d, 30d, 90d, custom), partner filter, self-only events.
- Weekly auto-generated "Health Report Card" summarizing trends and highlighting alerts.

### 3.3 Privacy & Data Control (U4)
- App launch requires biometric authentication (Face ID/Touch ID / Android BiometricPrompt).
- Local encrypted storage (SQLCipher/Room on Android, Core Data with SQLCipher on iOS) with per-install key stored in Secure Enclave/Keychain.
- Export package: encrypted JSON (AES-GCM) zipped, password derived via PBKDF2 from user passphrase.
- Full data deletion triggers key rotation and secure wipe (application data + keychain item).
- Optional camouflage icon/title set in settings.

### 3.4 Personalization (U5)
- Partner alias management with color/icon selection.
- Configurable enumeration values (protection methods, relationship types, genders) persisted in `user_preferences` table.
- Option to mark events as self-pleasure (`partner_label = self`).

### 3.5 Health & Reflection
- Weekly digest contains: frequency trend, average satisfaction, mood deltas, pain alerts, textual tips referencing public health resources (non-diagnostic).
- Static resource library with internationalized content and emergency helplines.

## 4. Data Model

### 4.1 Event Table (`sexual_event`)
| Field | Type | Notes |
| --- | --- | --- |
| id | UUID | Primary key. |
| timestamp | DateTime | Default `now`, timezone-aware. |
| partner_label | Text | Free-form alias. |
| partner_gender | Enum (customizable) | Defaults include `male`, `female`, `nonbinary`, `multiple`, `unknown`. |
| relationship_type | Enum | Default set `steady`, `casual`, `one-time`, `poly`, `other`. |
| protection | Enum | Default `condom`, `pill`, `none`, `other`. |
| ejaculation | Boolean? | Nullable. |
| orgasm | Boolean? | Nullable. |
| pain | Integer? (-5..5) | Nullable. |
| mood_before | Integer (-5..5) | Required. |
| mood_after | Integer (-5..5) | Required. |
| satisfaction | Integer (1..10) | Required. |
| notes | Text (≤200) | Optional. |
| location_type | Enum | Default `home`, `hotel`, `outdoors`, `other`. |
| schema_version | Int | For migrations. |

### 4.2 Partner Table (`partner_profile`)
- `label` (PK), `color_hex`, `icon_name`, `custom_gender`, `relationship_default`.
- Supports alias metadata and default template values.

### 4.3 Preferences Table (`user_preferences`)
- Stores custom enumeration entries, biometric toggles, report schedule, disguise settings.

### 4.4 Weekly Reports (`weekly_report`)
- Persisted summaries for offline history with fields: `week_start`, `frequency`, `avg_satisfaction`, `avg_pain`, `mood_delta_avg`, `alerts` (JSON array), `generated_at`.

## 5. System Architecture

### 5.1 Client Platforms
- **iOS**: SwiftUI app using MVVM architecture. Data layer with Core Data + SQLCipher, Combine publishers for reactive UI. Charts via Swift Charts framework.
- **Android**: Jetpack Compose app with MVVM (ViewModel + Repository). Room database with SQLCipher, Kotlin Coroutines/Flow.

Both platforms share logical parity; documentation kept in `docs/` to ensure cross-platform alignment.

### 5.2 Modules
1. **Authentication Module**
   - Handles biometric gate (BiometricPrompt / LAContext) with fallback to passcode.
   - Session timeout (e.g., 2 minutes background) triggers re-auth.

2. **Logging Module**
   - View models manage form state, validation, and persistence via repository.
   - Template manager for copy-last-entry and partner defaults.

3. **Analytics Module**
   - Repository exposes aggregated queries (SQLite views) for charts.
   - Health alert engine checks thresholds (`pain >= 3`, `satisfaction <= 3` repeated x3) and posts notifications.

4. **Report Module**
   - Background scheduler (BGTaskScheduler / WorkManager) generates weekly report, stores summary, and triggers notification.

5. **Export & Deletion Module**
   - Export wizard handles encryption, file share sheet.
   - Deletion sequence wipes DB file, zeroes keys, invalidates caches.

6. **Settings Module**
   - Manage custom enums, partner aliases, disguise mode, resources.

### 5.3 Data Flow
1. User unlocks via biometric; session token stored in-memory.
2. Logging form writes to repository -> encrypted database.
3. Analytics screens subscribe to flows derived from SQL views (e.g., `SELECT COUNT(*) GROUP BY day`).
4. Weekly job reads events for last 7/30 days, compiles report, stores summary, notifies user.
5. Export generates JSON from DB, encrypts with AES-GCM using derived key, writes zipped file.

### 5.4 Encryption Strategy
- Master key generated on first launch using SecureRandom, stored in Keychain (iOS) / Android Keystore.
- SQLCipher database opened with derived key (SHA-256 of master + salt). All tables encrypted at rest.
- Export uses ephemeral random IV, PBKDF2 (100k iterations) with user passphrase to derive AES key.
- Biometric fallback passcode stored hashed (Argon2/SCrypt depending on platform support).

## 6. User Experience Design

### 6.1 Visual Language
- Palette: light neutrals (#F5F5F8), accent purple (#8E77B7), deep blue (#2D3A56).
- Typography: San Francisco (iOS) / Roboto (Android) with inclusive copy (they/them pronouns by default).

### 6.2 Key Screens
1. **Lock Screen**: Biometric prompt, optional disguised app name/icon.
2. **Home Dashboard**: Summary cards, quick log button, upcoming report snippet.
3. **Quick Log Sheet**: 6 required fields, optional expanders, "Copy last" and voice note button.
4. **Analytics**: Tabbed view for frequency, partners, mood, protection, pain vs. satisfaction scatter.
5. **Weekly Report**: Timeline view with insights, alerts, and resource links.
6. **Settings**: Partner aliases, custom enums, export/delete, resources, disguise mode.

### 6.3 Accessibility
- Dynamic type, VoiceOver/TalkBack labels inclusive (gender-neutral language).
- High contrast mode support, haptic feedback for alerts.

## 7. Internationalization
- Localized strings for zh-Hans, en, fr.
- Content guidelines: avoid gendered pronouns unless user-configured.
- Resource links localized per region (configurable JSON).

## 8. Offline & Networking
- No network permissions by default. Export uses OS share sheet; import requires manual file placement.
- Telemetry limited to anonymized performance metrics stored locally; optional opt-in for crash logs (if added later).

## 9. Testing Strategy
- Unit tests for repositories, health alert engine, report generation.
- UI tests for logging flow, biometric guard (mocked), export workflow.
- Security tests: key rotation, wipe confirmation, encrypted export validation.
- Performance: load testing with 10k events to assess chart rendering.
- Localization snapshots verifying pronouns and inclusive copy.

## 10. Roadmap Alignment
- **v1.0**: Logging, analytics, encryption, weekly reports, export/delete, multi-language.
- **v1.1**: Enhanced partner analytics, advanced alert customization, improved accessibility.
- **v1.2**: Optional cycle tracking integration via modular service.
- **v2.0**: Opt-in iCloud/private sync with E2EE (separate doc).

## 11. Compliance & Ethics
- Explicit 18+ affirmation on first launch with local persistence.
- No explicit content, imagery, or gamification. Copy guidelines enforced in localization files.
- Data never leaves device without explicit export; no social features.

## 12. Open Questions
- Determine best cross-platform encryption abstraction for shared logic.
- Evaluate cost/benefit of storing weekly reports vs. regenerating on demand.
- Define user research for tone validation and health resource localization.

