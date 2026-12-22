# PakPOS & Pak Khata — Review Notes (Internal Owner Review Only)

> **Do NOT upload this file to the sales-assistant app.** This document contains repository file paths, internal notes, and evidence mappings for the owner's verification.

## 1. Claims and Evidence

| Claim | Label | Evidence | Confidence | Note |
| :--- | :--- | :--- | :--- | :--- |
| Two products from one codebase: PakPOS (Windows) & Pak Khata (Android) | [AVAILABLE] | `docs/ARCHITECTURE.md` L3-6, `lib/core/brand/app_brand.dart` L42-59, `windows/CMakeLists.txt` L7, `android/app/build.gradle.kts` L27-46 | High | `APP_BRAND=pakkhata` switches brand; `main.dart` (desktop) and `main_mobile.dart` (mobile) |
| iOS, macOS, Linux, Web not configured as shipping products | [PLANNED] / [NOT SUPPORTED] | `docs/ARCHITECTURE.md` L79-82, `docs/MOBILE_APP.md` L11 | High | Default Flutter template folders exist but unbranded |
| Offline-first SQLite (Drift) + transactional outbox sync | [AVAILABLE] | `docs/ARCHITECTURE.md` L160-360, `lib/core/database/app_database.dart` L25-50, `lib/core/sync/sync_config.dart` | High | `entities`, `stock_levels`, `outbox`, `local_sales`, `local_shifts`, `sync_meta` |
| Offline POS, held orders, returns, voids, shifts, customers, customer payments, expenses (desktop) | [AVAILABLE] | `docs/ARCHITECTURE.md` L248-262 ("What works offline"), `lib/core/offline/` | High | Online-only: supplier payments, reversals, POs, GRN, Quick Add save, exports, reports |
| Demo mode with 8 business types | [AVAILABLE] | `docs/MOBILE_APP.md` L114-116, `lib/core/constants/api_constants.dart` L22-23, `lib/features/auth/presentation/pages/demo_types_page.dart` | High | Daily reset; demo read-only error mapped in `SyncErrorText` |
| 4-step Business Registration Wizard (Desktop) | [AVAILABLE] | `lib/core/router/app_router.dart` L141-162, `lib/features/auth/presentation/pages/register/` | High | 8 business types in `kBusinessTypes` (`register_entity.dart` L165-218) |
| Online & offline sign-in (phone/password + 4-6 digit PIN, 5 attempts lock, PBKDF2-HMAC-SHA256) | [AVAILABLE] | `docs/ARCHITECTURE.md` L122-139, `lib/features/auth/domain/offline/offline_credential_verifier.dart` L38, L46 | High | Stored in `FlutterSecureKeyStore` (DPAPI on Windows, Keystore on Android) |
| Idle screen lock (0, 1, 5, 10, 15, 30, 60 min) | [AVAILABLE] | `lib/core/security/idle_lock_service.dart` L40-41, `lib/app.dart` L49, `lib/mobile/mobile_app.dart` | High | Preserves cart/screen state on lock |
| POS counter billing, split payments, credit limit override, held orders | [AVAILABLE] | `lib/features/pos/presentation/pages/pos_page.dart` L78-91, L155 (F2/F4/F8/ESC), `lib/features/pos/data/models/payment_line_model.dart` L46-54 | High | Held orders stored in `held_orders_table` locally per device/branch/cashier |
| Barcode scanning: keyboard wedge (Desktop) & camera (Mobile) | [AVAILABLE] | `lib/core/platform/barcode_scanner_service.dart` L23-56 (`minLength = 4`), `lib/mobile/features/pos/camera_barcode_scanner_service.dart` | High | Uses `mobile_scanner` on Android |
| Receipts: 57/58 mm & 80 mm thermal, A4 Tax/Elegant, English/Urdu/Both, QR/public link | [AVAILABLE] | `lib/features/receipts/domain/receipt_layout.dart` L4-97, `docs/ARCHITECTURE.md` L428-445, `docs/receipt_samples/` | High | Urdu rendered as images via bundled `NotoNastaliqUrdu` and `NotoNaskhArabic` |
| Receipt layout editor & branch assignments (Desktop) | [AVAILABLE] | `lib/core/router/route_names.dart` L103-106, `lib/features/receipts/presentation/pages/receipt_layout_editor_page.dart` | High | Online-only; not on Mobile |
| Bluetooth thermal printing (Mobile) | [PLANNED] | `docs/MOBILE_APP.md` L57 (Phase M7: "not started"), `lib/mobile/shell/mobile_coming_soon.dart` L14 | High | Mobile shares PDFs via `MobileFileShareService` (`share_plus`) |
| Khata Hub, aging (0-30, 31-60, 61-90, 90+), customer/supplier ledgers, reversals, statements | [AVAILABLE] | `lib/features/khata/presentation/pages/`, `lib/mobile/features/khata/mobile_khata_hub_view.dart` L665-668, `lib/features/khata/domain/payment_source.dart` | High | Customer payments offline-capable; supplier payments & reversals online-only |
| WhatsApp reminders (`wa.me`) & PDF share | [AVAILABLE] | `lib/features/khata/domain/whatsapp_link.dart`, `lib/features/khata/domain/payment_receipt_service.dart` L78-84, `lib/core/platform/file_share_service.dart` | High | Windows saves PDF to folder for manual attach; Android attaches via share sheet |
| Quick Add by Scan & CSV/Excel Product Import (24h undo) | [AVAILABLE] | `lib/core/constants/api_constants.dart` L59-64, `lib/features/product_import/presentation/pages/product_import_dialog.dart`, `lib/mobile/features/products/mobile_quick_add_page.dart` | High | Online-only to save/import; drafts kept offline |
| Price lists with quantity tiers (`min_qty`) & bulk adjust | [AVAILABLE] | `lib/core/constants/api_constants.dart` L51-58, `docs/ARCHITECTURE.md` L315-318 | High | Evaluated locally in POS offline |
| Inventory, batch/expiry (FEFO), stock adjustments, Purchase Orders & GRN | [AVAILABLE] | `lib/features/inventory/`, `lib/features/purchases/`, `lib/mobile/features/inventory/`, `lib/mobile/features/purchases/` | High | PO & GRN online-only; PO PDF printable offline if already loaded |
| Cash Register & Shifts (open, close, cash movements, shift report PDF/WhatsApp) | [AVAILABLE] | `lib/features/cash_register/`, `lib/mobile/features/cash_register/`, `docs/MOBILE_APP.md` L103-106 | High | Offline-capable via outbox |
| Expenses (Desktop) | [AVAILABLE] | `lib/features/expenses/`, `lib/core/router/route_names.dart` L73-77 | High | Offline-capable via outbox |
| Expenses (Mobile) | [IN TESTING] | `docs/MOBILE_APP.md` L99-101 (`M6-2`: "Built... NOT finished: tests not run... live server does not have expense backend yet (BLK-M6-02)") | High | Explicitly flagged unverified in `MOBILE_APP.md` Part B |
| Dashboard & Analytics | [AVAILABLE] | `lib/features/dashboard/`, `lib/mobile/features/dashboard/` | High | Shows "as of" label offline |
| Reports Hub (5 tabs) & Exports (`.xlsx`, `.csv`, `.pdf`) (Desktop) | [AVAILABLE] | `lib/features/reports/presentation/pages/reports_page.dart` L89-96, `lib/shared/widgets/dialogs/export_dialog.dart` L75-118 | High | Gated as `ComingSoon` on Mobile (`mobile_coming_soon.dart` L12) |
| Staff, Roles & Permissions, Audit Logs (Desktop) | [AVAILABLE] | `lib/features/users/`, `lib/features/roles/`, `lib/features/audit/`, `lib/core/permissions/permission_keys.dart` | High | Staff & Roles gated as `ComingSoon` on Mobile (`mobile_coming_soon.dart` L13) |
| Settings: Business, Tax/Prices/Rounding, Offline, Devices (6-char short code) (Desktop) | [AVAILABLE] | `lib/features/settings/presentation/pages/settings_page.dart`, `tax_prices_page.dart` L66-70, `devices_page.dart` L62-75 | High | Printer & Settings gated as `ComingSoon` on Mobile (`mobile_coming_soon.dart` L14) |
| Restaurant (Tables, Floor Plans, Modifiers, KOT) (Desktop) | [AVAILABLE] | `lib/features/restaurant/domain/entities/business_feature_flags.dart` L26-30, `lib/core/router/app_router.dart` L170-171 | High | Feature-flagged; Desktop only |
| Manufacturing (BOM, Production Orders) (Desktop) | [AVAILABLE] | `lib/features/manufacturing/presentation/pages/`, `business_feature_flags.dart` L32 | High | Feature-flagged; Desktop only |
| Accounting (COA, Journal Entries) (Desktop) | [AVAILABLE] | `lib/features/accounting/presentation/pages/`, `business_feature_flags.dart` L35 | High | Feature-flagged; Desktop only |
| Subscription offline lease (Ed25519, 3-day default grace, monotonic clock guard) | [AVAILABLE] | `docs/ARCHITECTURE.md` L325-334, `lib/features/subscription/data/subscription_status.dart` | High | Configurable via `--dart-define=LEASE_PUBLIC_KEY` & `GRACE_DAYS` |
| Sync timings (probe 30s/2-60s, sync 30s busy / 5m idle, max 200 ops, max 10 attempts) | [AVAILABLE] | `docs/ARCHITECTURE.md` L103-112, L294-305, `lib/core/sync/sync_config.dart` L9-17 | High | 413 halves batch size |
| Urdu UI translations (138 of 170 keys) | [IN TESTING] | `lib/core/localization/locale_cubit.dart` L10-13, `lib/core/localization/l10n/app_en.arb` (170 keys) vs `app_ur.arb` (138 keys), `docs/MOBILE_APP.md` L16 | High | Partial Urdu UI; full Urdu/RTL mobile planned for M8 |
| FBR POS integration | [NOT SUPPORTED] | Repo-wide search for `FBR`/`fbr` in `lib/` returned 0 matches | High | Can be added as custom work (`[CUSTOMIZABLE]`) |
| Hijri calendar dates | [NOT SUPPORTED] | Repo-wide search for `hijri` in `lib/` returned 0 matches | High | Gregorian only |
| Direct live payment gateway (Card/Easypaisa/JazzCash API) | [NOT SUPPORTED] | `lib/features/khata/domain/payment_source.dart` & `payment_line_model.dart` record source/reference only | High | Manual reference entry only |
| Biometric / RFID / SMS gateway | [NOT SUPPORTED] | No packages or services in `pubspec.yaml` or `lib/` | High | None found |
| Manual local SQLite backup/restore UI | [NOT SUPPORTED] | `lib/core/database/app_database.dart`, `lib/features/settings/` | High | Only "Resync all data" exists in Settings > Offline |
| Maximum branch/user limits | [UNKNOWN] | Enforced on backend; client `register_entity.dart` has display strings only | High | Needs confirmation by Amanah |
| Windows desktop update delivery mechanism | [UNKNOWN] | Not present in `windows/` or `lib/` | High | Needs confirmation by Amanah |

## 2. Looks available but may be incomplete

- **Mobile Expenses (`lib/mobile/features/expenses/`)**: Built and wired into `MobileShellPage`, but `docs/MOBILE_APP.md` Part B explicitly states tests were not run due to C: disk space and the live server lacked the expense backend (`BLK-M6-02`). Marked `[IN TESTING]`.
- **Urdu UI Localization (`lib/core/localization/l10n/app_ur.arb`)**: `LocaleCubit` exposes `Locale('ur')`, and `app_ur.arb` has 138 keys compared to 170 keys in `app_en.arb`, meaning ~32 keys fall back to English, and `docs/MOBILE_APP.md` states mobile is English now with Urdu/RTL later. Marked `[IN TESTING]`.
- **Mobile `ComingSoon` Screens (`lib/mobile/shell/mobile_coming_soon.dart`)**: Code for Reports, Staff & Roles, Printer & Settings, and Help & Support may exist in `lib/features/` or `lib/mobile/`, but `MobileComingSoon.actions` gates those 4 menu items to a "Coming soon" screen on mobile. Marked `[PLANNED]` on Mobile.
- **Desktop Dynamic Window Title (`lib/core/platform/app_window_service.dart`)**: `docs/ARCHITECTURE.md` notes `WindowsAppWindowService` calls an `app/window` method channel that the Windows runner does not implement yet (title stays static "PakPOS").
- **Landing Page Demo Video (`lib/features/auth/presentation/pages/landing_page.dart` L15)**: Shows a snackbar `"Demo video coming soon!"`.

## 3. Could not determine

- **Backend-enforced branch and user limits**: Client registration UI (`register_entity.dart`) displays plan tier strings, but actual enforcement and current commercial plan limits live on the backend.
- **Backend SMS or WhatsApp Business API integrations**: Client sends WhatsApp messages via `wa.me` links and Android share sheet; whether the backend sends automated SMS or WhatsApp notifications server-side cannot be seen in this frontend repository.
- **Windows desktop installer / auto-update mechanism**: No installer script (e.g. Inno Setup / MSIX) or auto-updater package is present in `pubspec.yaml` or `windows/`.
- **Amanah's commercial onboarding, data migration, and support SLA**: Process and support hours are business operations not stored in the repository (except the Roman Urdu testing guide in `docs/register_business.md`).

## 4. Left out on purpose

- **Plan prices and tier numbers**: `lib/features/register/domain/entities/register_entity.dart` (`RegisterPlanX`: monthly PKR amounts, branch counts, user counts) — excluded per Rule 4 (no prices or commercial terms).
- **Internal / production backend URL**: `lib/core/constants/api_constants.dart` (`liveBaseUrl` and `debugDefaultBaseUrl`) — excluded per Rule 4 (no internal URLs).
- **Release signing & keystore references**: `android/app/build.gradle.kts` references `android/key.properties` (not committed in repo); no actual keystore or secret values were found in `android/`, `windows/`, or `lib/`. (Note: `ios/Flutter/ephemeral/flutter_native_integration.env` and `macos/Flutter/ephemeral/flutter_native_integration.env` are Flutter ephemeral build files, not secrets.)
- **Developer/tester device & personal names**: `docs/MOBILE_APP.md` mentions tester/device identifiers (`TECNO_KL7`, etc.) — excluded from the client-facing knowledge document.

## 5. Suggested documents to add

1. **Commercial Pricing & Plan Limits Sheet**: Exact branch, user, and device limits per plan, plus pricing and renewal terms.
2. **Onboarding & Data Migration Playbook**: How Amanah imports client data from Excel or legacy POS systems, average rollout steps, and staff training schedule.
3. **Support & SLA Guide**: Official WhatsApp/phone/email support channels, support hours, and hardware compatibility recommendations (tested thermal printer and barcode scanner models in Pakistan).
4. **Backend Integration Note**: Confirmation of whether the backend sends automated SMS/WhatsApp alerts or plans FBR POS integration.
