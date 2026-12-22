# PakPOS & Pak Khata — Knowledge document

Product: PakPOS (Windows Desktop) and Pak Khata (Android Mobile)
Components covered: PakPOS Windows Desktop Application, Pak Khata Android Mobile Application, Shared Offline-First Data & Sync Layer
Document version: 2026-12-19
Source: frantend repository, commit 34400f4
Audience: Amanah sales-assistant app and Amanah team (English, Urdu and Roman Urdu client support)
Status: Draft for owner review

Pricing, delivery time and support terms are agreed with Amanah for each client and are not stated in this document.

## PakPOS & Pak Khata — 1. Summary

PakPOS and Pak Khata form a multi-tenant, offline-first point-of-sale (POS) and business management system built from a single codebase for Pakistani shops and businesses. PakPOS is the Windows desktop application for counter billing, back-office management, reporting, and thermal or A4 printing. Pak Khata is the Android-first mobile companion application designed for one-handed use by shop owners, managers, and cashiers on smartphones, sharing the same account, data, and backend as PakPOS. The system solves the problem of unreliable internet in shops by storing catalog, stock, customer balances, sales, and shifts locally on the device and syncing automatically with the central server when connected. It supports eight business types out of the box: Mart and Grocery, Pharmacy, Restaurant, Bakery and Sweets, Retail, Hardware, Wholesale, and Other. Alongside billing and inventory, PakPOS and Pak Khata include a dedicated Udhaar Khata (credit ledger) for customers and suppliers, cash register shift reconciliation, expense tracking, and optional modules for restaurant table/kitchen management, manufacturing bills of materials, and double-entry accounting on desktop.

## PakPOS & Pak Khata — 2. Quick facts

- [AVAILABLE] PakPOS runs on Windows desktop computers (`pakpos.exe`).
- [AVAILABLE] Pak Khata runs on Android mobile devices (minimum Android 7.0 / API 24).
- [PLANNED] iOS, macOS, Linux, and Web are not configured as shipping products; desktop targets Windows and mobile targets Android.
- [AVAILABLE] Deployment is hybrid: client apps install locally on Windows PCs or Android phones and sync with a cloud backend server.
- [AVAILABLE] Offline mode supports POS billing, held orders, receipts, returns, voids, cash register shifts, adding customers, recording customer payments, and reading synced catalog and stock.
- [AVAILABLE] Data is stored locally in an on-device SQLite database with a transactional outbox that syncs when connectivity returns.
- [AVAILABLE] English is the main UI language; Urdu UI has 138 of 170 keys translated on desktop, while full Urdu/RTL mobile UI is planned.
- [AVAILABLE] Receipts, shift reports, and purchase orders support English, Urdu (right-to-left), and bilingual (English plus Urdu) printing and PDFs.
- [AVAILABLE] Access control uses permission-based roles (Owner, Cashier, and custom roles) rather than fixed hard-coded role limits.
- [UNKNOWN] Backend branch and user count limits are not defined in this client repository (needs confirmation by Amanah).
- [AVAILABLE] PakPOS Desktop supports Windows printers (57/58 mm and 80 mm thermal, A4) and USB/Bluetooth keyboard-wedge barcode scanners.
- [AVAILABLE] Pak Khata Mobile supports smartphone camera barcode scanning and shares PDFs and messages via Android share sheet and WhatsApp links.
- [PLANNED] Direct Bluetooth ESC/POS thermal printing from Pak Khata Mobile is planned and not yet built.
- [AVAILABLE] WhatsApp integration works via `wa.me` links and Android system sharing for receipts, Khata reminders, and statements.
- [NOT SUPPORTED] FBR (Federal Board of Revenue) POS fiscal integration is not implemented.

## PakPOS & Pak Khata — 3. Best fit and poor fit

- [AVAILABLE] Strong fit for Pakistani retail shops, marts, grocery stores, pharmacies, bakeries, hardware stores, wholesalers, and restaurants that need fast offline billing.
- [AVAILABLE] Strong fit for businesses selling on credit (udhaar) that need customer and supplier Khata ledgers, aging buckets, payment promises, and WhatsApp reminders.
- [AVAILABLE] Strong fit for pharmacies and marts needing batch and expiry tracking, FEFO alerts, and barcode scanning.
- [AVAILABLE] Strong fit for multi-branch businesses monitoring sales, stock, and cash shifts across branches from Windows PCs or Android phones.
- [AVAILABLE] Strong fit for restaurants on Windows desktop needing floor plans, table status, modifiers, and Kitchen Order Tickets (KOT).
- [NOT SUPPORTED] Poor fit for businesses legally requiring live FBR POS invoice fiscalisation, because FBR integration is not implemented.
- [NOT SUPPORTED] Poor fit for clients wanting a pure offline standalone app with zero cloud server or initial internet setup, because registration, initial sync, purchases, supplier payments, and reports require server connectivity.
- [NOT SUPPORTED] Poor fit for clients needing iOS (iPhone/iPad) or web-browser access today, because PakPOS targets Windows and Pak Khata targets Android.
- [PLANNED] Currently a poor fit for mobile-only businesses needing direct Bluetooth thermal receipt printing from Android without a Windows PC, because mobile Bluetooth printing is not yet built.
- [NOT SUPPORTED] Poor fit for businesses requiring Hijri (Islamic) calendar dates, because only Gregorian dates are supported.

## PakPOS & Pak Khata — 4. Features by module

### PakPOS & Pak Khata — Authentication & Onboarding — Business Registration Wizard (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Allows a new business owner to create a business account in four steps: business profile (name, city, currency, optional logo), business type and tax pricing choice, main branch details, and owner account credentials.
Who uses it: New business owners setting up PakPOS for the first time.
Conditions or limits: Requires an active internet connection; business type must be one of the eight supported niches.

### PakPOS & Pak Khata — Authentication & Onboarding — Demo Mode (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Provides a "Try demo" option on the login screen where prospective users can pick from eight pre-configured business types and explore the app immediately with sample data.
Who uses it: Prospective clients, evaluators, and sales demonstrations.
Conditions or limits: Demo data resets daily and demo write actions that are restricted by the server return a read-only demo notice.

### PakPOS & Pak Khata — Authentication & Onboarding — Online & Offline Sign-In (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Lets staff sign in with phone number and password (plus optional business code) or a 4-to-6-digit staff PIN. When the server is unreachable, the app verifies the password or PIN locally against a salted hash stored on the device during the last online login.
Who uses it: Owners, managers, and cashiers.
Conditions or limits: Offline sign-in requires a prior online login on that device with active tokens still present; 5 wrong offline attempts lock the offline credential until an online sign-in succeeds.

### PakPOS & Pak Khata — Authentication & Onboarding — Idle Screen Lock (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Automatically locks the screen after a configurable period of inactivity (off, 1, 5, 10, 15, 30, or 60 minutes) or immediately on demand, requiring the staff member's PIN to unlock without losing open carts or screen state.
Who uses it: Cashiers, managers, and owners sharing a counter device.
Conditions or limits: Requires a staff PIN to be configured for the user.

### PakPOS & Pak Khata — Point of Sale (POS) — Counter Billing & Cart (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Lets cashiers search products, filter by category, scan barcodes, adjust quantities (including fractional quantities via a quantity calculator on mobile), apply discounts, and complete cash, card, bank transfer, mobile wallet, cheque, or credit sales.
Who uses it: Cashiers, managers, and owners with sales creation permission.
Conditions or limits: Works offline using the local catalog and outbox; desktop also supports F2 (Search), F4 (Customer), F8 (Payment), and ESC (Cancel) keyboard shortcuts.

### PakPOS & Pak Khata — Point of Sale (POS) — Split Payments & Udhaar Credit Override (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Supports splitting a single bill across multiple payment methods (such as cash plus Easypaisa, JazzCash, bank, card, or credit) and warns when a credit sale exceeds the customer's credit limit, allowing an authorized owner or manager to override.
Who uses it: Cashiers (for standard payments) and owners or managers (for credit limit overrides).
Conditions or limits: Credit payments require a customer to be selected on the sale.

### PakPOS & Pak Khata — Point of Sale (POS) — Held (Parked) Orders (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Allows a cashier to park an unfinished cart with an optional note and resume or discard it later while serving other customers; on resume, item prices are refreshed from the current catalog.
Who uses it: Cashiers and counter staff.
Conditions or limits: Held orders are stored locally on the specific device and branch for that cashier and do not sync across devices.

### PakPOS & Pak Khata — Point of Sale (POS) — Barcode Scanning (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Resolves scanned barcodes from memory, local barcode cache, or the server. PakPOS Desktop listens to USB/Bluetooth keyboard-wedge barcode scanners, while Pak Khata Mobile uses the phone camera with continuous scan cooldown and audio/haptic feedback.
Who uses it: Cashiers and inventory staff.
Conditions or limits: Keyboard-wedge scanning on desktop requires a minimum of 4 characters per scan burst.

### PakPOS & Pak Khata — Sales & Returns — Sales History, Void & Returns (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Displays completed sales with sync status indicators, itemised lines, payments, taxes, and receipt re-printing or sharing. Authorized staff can void a sale or process a full or partial customer return.
Who uses it: Cashiers, managers, and owners with sales view, void, or return permissions.
Conditions or limits: Voiding a sale and processing returns require an open cash register shift belonging to the user; voiding is blocked if the shift is already closed.

### PakPOS & Pak Khata — Receipts — Receipt Printing, PDF & Public Link (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Generates receipts in thermal (57/58 mm and 80 mm) and A4 formats using four built-in designs (Thermal Classic, Thermal Compact, A4 Tax Invoice, A4 Elegant). Supports English, Urdu, and bilingual captions, business logo, QR/public receipt link, and plain-text WhatsApp summary.
Who uses it: Cashiers, managers, and owners.
Conditions or limits: Direct printer output works on PakPOS Desktop; Pak Khata Mobile shares receipts as PDF or text via the system share sheet (direct Bluetooth thermal printing on mobile is planned).

### PakPOS & Pak Khata — Receipts — Receipt Layout Editor & Branch Assignments (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Lets owners customize receipt layouts (header, footer, columns, language, paper size) and assign different layouts per channel (print, WhatsApp, public link) and per branch.
Who uses it: Owners and managers with settings permission.
Conditions or limits: Creating and editing receipt layouts requires an internet connection and is available on PakPOS Desktop; mobile layout editing is planned.

### PakPOS & Pak Khata — Khata (Credit Accounts) — Khata Hub & Aging Summary (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Shows total receivables ("To receive" from customers) and payables ("To pay" to suppliers) with 0–30, 31–60, 61–90, and 90+ day aging bars, oldest unpaid bill indicator, search, and sorting.
Who uses it: Owners, managers, and authorized staff.
Conditions or limits: Shows an "as of" timestamp when offline based on the last synced balances.

### PakPOS & Pak Khata — Khata (Credit Accounts) — Customer & Supplier Ledgers (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Displays full account history with plain-language direction labels (Credit sale, Received, Goods received, Paid), pending bills, payment promises, opening balances, manual ledger entries, and payment reversals with reason.
Who uses it: Owners, managers, and authorized staff.
Conditions or limits: Customer payments can be recorded offline (queued in the outbox), whereas supplier payments and payment reversals are online-only. Payments from the cash drawer require an open shift.

### PakPOS & Pak Khata — Khata (Credit Accounts) — WhatsApp Reminders & Account Statements (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Generates customizable WhatsApp reminder messages from templates with placeholders and opens a pre-filled WhatsApp chat (`wa.me`), logging whether the reminder was sent. Generates summary or detailed account statements as PDF, WhatsApp text, or shareable link.
Who uses it: Owners and managers.
Conditions or limits: On Windows Desktop, PDF files are saved to disk for manual attachment in WhatsApp because Windows cannot attach files directly to `wa.me` links; on Android Mobile, PDFs attach directly via the system share sheet.

### PakPOS & Pak Khata — Catalog & Products — Product Management & Variations (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Lets staff browse, search, create, and edit products with categories, brands, units of measure, pack sizes, barcodes, cost and sale prices, tax rates, variations, product photos, and pharmacy batch/expiry flags.
Who uses it: Owners, managers, and inventory staff.
Conditions or limits: Product images are uploaded to the backend when online; offline product edits queue in the outbox on mobile and show a "Not synced yet" badge.

### PakPOS & Pak Khata — Catalog & Products — Quick Add by Scan (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Enables rapid product onboarding by scanning barcodes continuously, looking up known product details, entering stock quantities, selecting an optional supplier and "Paid now" amount, and saving all drafted items in one batch.
Who uses it: Owners and inventory staff.
Conditions or limits: Saving Quick Add items requires an internet connection, though drafts are preserved on the device if offline.

### PakPOS & Pak Khata — Catalog & Products — CSV & Excel Product Import (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Imports product catalogs from CSV or Excel files with a downloadable template, column mapping, import batch history, and a 24-hour undo option for imported batches.
Who uses it: Owners and managers.
Conditions or limits: Requires an internet connection to upload and process the import file.

### PakPOS & Pak Khata — Catalog & Products — Price Lists (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Manages multiple price lists with quantity-tier pricing (`min_qty`), bulk percentage or fixed adjustments, copying price lists, and importing price list items.
Who uses it: Owners and managers with price management permission.
Conditions or limits: POS automatically applies the default price list and variation/tier rules locally offline.

### PakPOS & Pak Khata — Inventory & Purchases — Stock Levels, Expiry & Adjustments (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Tracks stock balances per branch and variation, highlights low-stock and expiring/expired FEFO batches, logs stock movements, and allows stock adjustments (such as damage, waste, or physical count corrections).
Who uses it: Owners, managers, and inventory staff.
Conditions or limits: Local POS stock subtracts unsynced local sales from synced server balances; expiry reports require an internet connection.

### PakPOS & Pak Khata — Inventory & Purchases — Purchase Orders & Goods Receipt (GRN) (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Manages supplier purchase orders, receives incoming stock into inventory with batch numbers, expiry dates, and cost prices, and optionally records an immediate "Paid now" supplier payment from a chosen payment source.
Who uses it: Owners, managers, and purchasing staff.
Conditions or limits: Loading, creating, and receiving purchase orders require an internet connection; an already-loaded purchase order can be exported to an A4 PDF offline on desktop.

### PakPOS & Pak Khata — Cash Register & Shifts — Shift Open, Cash Movements & Close (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Tracks cash drawer sessions per register: cashiers open a shift with an opening float, record cash-in and cash-out drawer movements, and close the shift by entering counted cash to calculate expected vs actual cash variance.
Who uses it: Cashiers (for their own shift) and managers or owners (for all shifts and shift reports).
Conditions or limits: Opening a shift, closing a shift, and cash movements work offline and sync via the outbox; shift reports can be exported as PDF or WhatsApp text.

### PakPOS & Pak Khata — Expenses — Expense Tracking & Categories (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Records shop expenses by category and payment source (cash drawer, cash outside till, owner's pocket, bank, Easypaisa, JazzCash), deducting drawer expenses from the active shift's cash balance.
Who uses it: Owners, managers, and authorized staff.
Conditions or limits: Adding expenses works offline via the outbox; drawer-paid expenses require an open shift.

### PakPOS & Pak Khata — Expenses — Expense Tracking (Pak Khata Mobile)
Status: [IN TESTING]
What it does: Provides mobile expense listing, category management, and expense creation with payment source selection and shift drawer integration.
Who uses it: Owners, managers, and authorized staff on Android.
Conditions or limits: Marked in testing in Pak Khata Mobile because the new mobile expense tests and live backend expense verification were pending at the last recorded status.

### PakPOS & Pak Khata — Dashboard, Analytics & Reports — Dashboard & Analytics (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Displays summary cards (today's revenue, profit, average order, expenses, receivables, payables, cash in drawer), sales trend charts, payment method breakdowns, top products, and low-stock or expiry alerts filtered by branch and date range.
Who uses it: Owners and managers with reporting permission.
Conditions or limits: Requires an internet connection for live server figures; shows an "as of" label when offline.

### PakPOS & Pak Khata — Dashboard, Analytics & Reports — Reports Hub & Dataset Exports (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Provides five tabbed report views (Sales, Products, Financial, Time, and Security/Fraud Alerts) and server-generated exports in Excel (`.xlsx`), CSV (`.csv`), and PDF (`.pdf`) formats.
Who uses it: Owners and managers with report and export permissions.
Conditions or limits: Requires an internet connection; on Pak Khata Mobile, the Reports Hub is currently gated as [PLANNED] ("Coming soon"), though individual sales exports and Khata statements are available.

### PakPOS & Pak Khata — Staff, Roles & Audit — Staff Management, Roles & Permissions (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Lets owners create staff accounts, assign one or more roles, set or reset passwords and 4-to-6-digit PINs, and configure custom roles using granular permission keys across every module.
Who uses it: Owners and administrators with user and role management permissions.
Conditions or limits: Requires an internet connection; on Pak Khata Mobile, Staff & Roles management is currently [PLANNED] ("Coming soon").

### PakPOS & Pak Khata — Staff, Roles & Audit — Audit Logs (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Displays system audit logs and per-record change history for accountability and fraud review.
Who uses it: Business owners.
Conditions or limits: Guarded for owners on the backend; online-only and available on PakPOS Desktop.

### PakPOS & Pak Khata — Settings & Devices — Business, Tax, Offline & Device Settings (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Configures business profile, currency label, tax rates, tax-inclusive vs tax-exclusive pricing, bill rounding (exact, nearest 1, 5, or 10), branch overrides, offline negative-stock rules, full data resync, and per-counter receipt short codes (up to 6 alphanumeric characters).
Who uses it: Owners and managers with settings permission.
Conditions or limits: On Pak Khata Mobile, Printer & Settings is currently [PLANNED] ("Coming soon"), while branch switching and Sync Center are [AVAILABLE].

### PakPOS & Pak Khata — Restaurant Module — Floor Plans, Tables, Modifiers & Kitchen KOT (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Provides visual floor plans, table status tracking, dine-in open tabs (add lines, fire to kitchen, request bill, complete tab), product modifier groups, and a dedicated Kitchen Display System (KDS) for Kitchen Order Tickets (KOT).
Who uses it: Restaurant cashiers, waiters, managers, and kitchen staff.
Conditions or limits: Active only when the business has restaurant, table management, or KOT feature flags enabled; available on PakPOS Desktop only, not on Pak Khata Mobile.

### PakPOS & Pak Khata — Manufacturing Module — Bills of Materials (BOM) & Production Orders (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Lets businesses define Bills of Materials (ingredient/component recipes) for finished products and create, start, complete, or cancel production orders.
Who uses it: Production managers and owners.
Conditions or limits: Active only when the business has the manufacturing feature flag enabled; available on PakPOS Desktop only, not on Pak Khata Mobile.

### PakPOS & Pak Khata — Accounting Module — Chart of Accounts & Journal Entries (PakPOS Desktop)
Status: [AVAILABLE]
What it does: Provides a Chart of Accounts (COA) list and form, plus manual journal entry creation, editing, and posting.
Who uses it: Owners and accountants.
Conditions or limits: Active only when the business has the accounting feature flag enabled; available on PakPOS Desktop only, not on Pak Khata Mobile.

### PakPOS & Pak Khata — Notifications & Sync — Notifications & Sync Center (PakPOS Desktop & Pak Khata Mobile)
Status: [AVAILABLE]
What it does: Displays business alerts and unread notification counts, alongside a Sync Center showing connectivity status, last synced time, pending outbox items, failed items (with Retry or owner/manager Discard), and server-flagged sales for review.
Who uses it: All staff (notifications and basic sync status); owners and managers (discarding failed items and reviewing sync flags).
Conditions or limits: Alert checks and notifications sync when connected; flagged sales are never silently dropped by the server.

## PakPOS & Pak Khata — 5. Main workflows

### PakPOS & Pak Khata — Workflow — Make a Sale (Counter POS)
1. The cashier signs in with phone/password or a 4-to-6-digit PIN and opens or confirms an active cash register shift.
2. The cashier adds items by scanning a barcode (USB/Bluetooth scanner on Windows or camera on Android), tapping a product, or searching by name/SKU.
3. The cashier adjusts quantity (with a quantity calculator on mobile), applies permitted discounts, or selects a customer.
4. On the payment screen, the cashier picks one or more methods (Cash, Card, Bank transfer, Easypaisa/JazzCash, Cheque, or Credit/Udhaar) and enters tendered cash to see change due.
5. If credit exceeds the customer's credit limit, the app warns and allows an authorized owner or manager to override.
6. Confirming saves the sale and outbox operation in one local transaction, assigns a device receipt number (for example `C1-0042`), and offers receipt printing (Windows) or PDF/WhatsApp sharing (Android/Windows).
7. When online, the sync engine pushes the sale to the server, which assigns the official invoice number.

### PakPOS & Pak Khata — Workflow — Open and Close a Cash Register Shift
1. At shift start, the cashier opens Cash Register, picks a register, enters the opening float, and confirms.
2. Cash sales, cash customer receipts, drawer supplier payments, and drawer expenses update the expected cash balance; manual cash-in/cash-out movements require a reason.
3. At shift end, the cashier opens Close Shift, counts physical cash, enters the actual amount, and submits.
4. The app saves the closing totals and variance in the outbox (working offline) and generates a shift summary as PDF or WhatsApp text.

### PakPOS & Pak Khata — Workflow — Collect Udhaar (Customer Khata Payment)
1. An authorized user opens Khata Hub (or the Customers tab on mobile) and selects a customer with an owed (negative) balance.
2. The user taps Receive Payment, enters the amount, selects a payment source (Cash drawer, Bank, Easypaisa, JazzCash, Cheque, or Card), and adds a reference number for non-cash payments.
3. Selecting Cash drawer requires an open shift.
4. The payment saves locally in the outbox (working offline) and updates the displayed balance immediately; a receipt can be printed or shared on WhatsApp.

### PakPOS & Pak Khata — Workflow — Send a Khata WhatsApp Reminder or Statement
1. In a customer's Khata ledger, the owner or manager taps Remind on WhatsApp or Statement.
2. For a reminder, a customizable template fills in customer name, owed amount, and shop details; tapping Send opens WhatsApp (`wa.me`), and returning prompts "Did you send it?" to log the follow-up.
3. For a statement, the user picks a period and Summary or Detailed view, then shares or saves it as PDF, WhatsApp text, or a public link.

### PakPOS & Pak Khata — Workflow — Receive Stock from a Supplier (Purchase & GRN)
1. While online, an authorized user creates or opens a Purchase Order for a supplier.
2. When goods arrive, the user opens Receive Goods (GRN), checks quantities, and enters batch numbers, expiry dates, and unit cost prices.
3. If paying immediately, the user enters a "Paid now" amount and selects a payment source.
4. Submitting updates server inventory and the supplier's Khata ledger immediately.

### PakPOS & Pak Khata — Workflow — Quick Add Products by Barcode Scan
1. While online, the user opens Quick Add by Scan and scans barcodes continuously with the desktop scanner or mobile camera.
2. Known barcodes pre-fill details; unknown barcodes let the user enter name, sale price, cost price, and opening stock.
3. The user can attach a supplier and "Paid now" payment, then tap Save All to create all items in one batch.

### PakPOS & Pak Khata — Workflow — Offline-to-Online Sync and Failure Handling
1. When offline, the Connectivity Probe shows an offline banner and queues supported POS, shift, customer, and expense writes in the local outbox.
2. When online, the Sync Engine pushes queued operations in dependency order and pulls updated server records.
3. Rejected items appear under "N need attention" in Sync Center with a plain-language reason to Retry or Discard (owner/manager).

## PakPOS & Pak Khata — 6. Users, roles and permissions

- [AVAILABLE] PakPOS & Pak Khata enforce access control using granular permission keys rather than hard-coding screens to role names.
- [AVAILABLE] The Owner role bypasses individual permission checks and has full access to all modules, settings, audit logs, and subscription controls.
- [AVAILABLE] Custom roles can be created and edited on PakPOS Desktop by combining permissions across Catalog, Inventory, Purchases, Transfers, Waste, Sales, Returns, Tax, Customers, Suppliers, Khata, Expenses, Cash Register/Shifts, Reports/Exports, Settings, Staff/Roles, Notifications, Branches, Restaurant, Manufacturing, and Accounting.
- [AVAILABLE] A user can be assigned multiple roles, and permissions are derived from the user's synced role records.
- [AVAILABLE] On PakPOS Desktop, route guards block unauthorized navigation and redirect to a "No Access" page if a user lacks the required permission.
- [AVAILABLE] On Pak Khata Mobile, the bottom navigation bar (Home, Khata, Dashboard, Sales, More), the Home segmented tabs (Sale, Purchase, Customers), and the More menu items dynamically hide sections the signed-in user does not have permission to use.
- [AVAILABLE] Cashiers without full shift-viewing permission can still open and close their own cash register shifts.
- [AVAILABLE] Special high-risk actions require specific permissions: overriding a customer's credit limit at the till, applying discounts or overriding prices/tax, voiding sales, reversing Khata payments, discarding failed sync items, and forcing sign-out while offline work is unsent.

## PakPOS & Pak Khata — 7. Installation, hosting and requirements

- [AVAILABLE] PakPOS is a Windows desktop application distributed as an executable (`pakpos.exe`) that connects to the cloud backend API over HTTPS.
- [AVAILABLE] Pak Khata is an Android mobile application (`com.amanahtech.pakkhata`) requiring Android 7.0 (minSdk 24) or higher.
- [AVAILABLE] PakPOS & Pak Khata use a local SQLite database (managed via Drift) on each client device to store synced catalog entities, stock levels, local sales, local shifts, held orders, and the transactional outbox.
- [AVAILABLE] Sensitive tokens and offline PBKDF2-HMAC-SHA256 credential hashes are stored in platform secure storage (Windows DPAPI on desktop; Android Keystore on mobile).
- [AVAILABLE] Internet is required for initial business registration, first login and initial data snapshot download, supplier payments, payment reversals, purchase orders, Quick Add saves, CSV/Excel imports, dataset exports, reports, and user/role management.
- [AVAILABLE] Once signed in and synced, PakPOS & Pak Khata operate offline; a background Connectivity Probe checks server reachability every 30 seconds while online (with exponential backoff from 2 to 60 seconds while offline) and triggers automatic sync as soon as connectivity returns.
- [AVAILABLE] Automatic sync runs every 30 seconds when operations are waiting in the outbox and every 5 minutes when idle, or immediately on app start, resume, enqueue, or manual "Sync now".
- [AVAILABLE] An offline subscription lease (Ed25519-signed) allows offline operation until the lease expiry date plus a configurable grace period (default 3 days) before locking the app to the Subscription Expired screen; a monotonic clock guard prevents backdating the device clock to extend offline access.
- [UNKNOWN] How software updates are delivered and installed for Windows desktop clients (for example installer vs auto-updater) is not defined in the repository (needs confirmation by Amanah).
- [PLANNED] An in-app update-check mechanism for Pak Khata Android mobile is listed in the mobile release plan (Phase M9) and not yet implemented.

## PakPOS & Pak Khata — 8. Data, security and backup

- [AVAILABLE] All business data is tenant-scoped; switching tenants or logging out wipes local SQLite tables, cached reads, and offline credential hashes (while keeping the device ID and per-device receipt counter).
- [AVAILABLE] Logout and tenant switching are blocked by a Pending Work Guard if there are unsent, sending, failed, or rejected outbox operations or parked held orders; only an owner can force sign-out after a second confirmation.
- [AVAILABLE] Every device generates a persistent device ID and registers with the server; if the server revokes a device, the app wipes local tenant data and forces sign-out.
- [AVAILABLE] Offline passwords and PINs are never stored in plain text or reversible form; they are stored as a random 16-byte salt and a 100,000-iteration PBKDF2-HMAC-SHA256 hash, locking after 5 failed offline attempts.
- [AVAILABLE] Idle lock automatically locks the app after a configured timeout (1 to 60 minutes) and requires a PIN to resume.
- [AVAILABLE] Money-related online requests (supplier payments, reversals, Quick Add) carry an `Idempotency-Key` so retries never double-post transactions.
- [AVAILABLE] Data export is available on PakPOS Desktop for supported datasets in Excel (`.xlsx`), CSV (`.csv`), and PDF (`.pdf`) formats, generated by the server when online.
- [AVAILABLE] Soft-deletion and deactivation are used for catalog/customer records synced from the server, and failed sync items discarded by an owner/manager are recorded in a local discard log.
- [NOT SUPPORTED] Built-in manual database backup or local file restore buttons for the on-device SQLite file are not present in the application UI; data durability relies on server sync.

## PakPOS & Pak Khata — 9. Integrations

- [AVAILABLE] Windows Printing System (PakPOS Desktop): Prints thermal receipts (57/58 mm and 80 mm) and A4 invoices/reports via the Windows print spooler.
- [PLANNED] Bluetooth ESC/POS Thermal Printers (Pak Khata Mobile): Direct Bluetooth printing from Android phones is planned for Phase M7 and not yet implemented.
- [AVAILABLE] USB and Bluetooth Keyboard-Wedge Barcode Scanners (PakPOS Desktop): Supported out of the box via fast keystroke burst decoding.
- [AVAILABLE] Smartphone Camera Barcode Scanner (Pak Khata Mobile): Built-in continuous camera barcode scanning for POS, product forms, and Quick Add.
- [AVAILABLE] WhatsApp (`wa.me` & Android Share Sheet): Sends formatted receipt text, Khata payment reminders, and account statements via WhatsApp links; Android also attaches PDF files directly via the share sheet.
- [AVAILABLE] Public Receipt Links & QR Codes: Generates shareable web links and QR codes for customer receipts and Khata statements hosted by the backend.
- [AVAILABLE] Payment Channel Tracking: Records payments across Cash, Card, Bank Transfer, Easypaisa, JazzCash, Cheque, Wallet, and Credit with reference/transaction numbers. (Note: these record payment methods in the ledger; no live payment gateway API integration is present in the client.)
- [NOT SUPPORTED] Direct live payment gateway processing (such as automated card terminal, Easypaisa, or JazzCash merchant API checkout) is not implemented in PakPOS & Pak Khata.
- [NOT SUPPORTED] FBR (Federal Board of Revenue) POS integration is not implemented in PakPOS & Pak Khata.
- [NOT SUPPORTED] Biometric attendance, RFID cards, and SMS gateway providers are not implemented in PakPOS & Pak Khata.
- [UNKNOWN] Whether the backend server connects to external SMS or WhatsApp Business APIs is not visible in this frontend repository (needs confirmation by Amanah).

## PakPOS & Pak Khata — 10. Reports and printouts

- [AVAILABLE] Thermal Sales Receipts (57/58 mm and 80 mm): Classic and Compact layouts with shop logo, branch details, device/official receipt number, item lines, tax, discounts, payment breakdown, customer Khata balance summary, and QR/public link.
- [AVAILABLE] A4 Sales Invoices: A4 Tax Invoice (structured table, tax summary, signature line) and A4 Elegant Invoice (banner header).
- [AVAILABLE] Shift Summary Reports: Opening float, cash sales, credit sales, other tenders, cash movements, drawer expenses, expected cash, actual counted cash, and variance, available as PDF or WhatsApp text.
- [AVAILABLE] Purchase Order PDF: A4 purchase order printout with supplier details, line items, and totals, printable or shareable as WhatsApp text.
- [AVAILABLE] Khata Account Statements & Payment Receipts: Summary or detailed customer/supplier statements and individual payment receipts in PDF, WhatsApp text, or shareable link.
- [AVAILABLE] Reports Hub (PakPOS Desktop): Sales summary and trend, Product performance and movement, Financial (Profit & Loss, Expense summary, Tax summary, Stock valuation), Time (Peak hours and peak days), and Security (Fraud alerts).
- [AVAILABLE] Dataset Exports (PakPOS Desktop): Server-generated exports in `.xlsx` (Excel), `.csv`, and `.pdf` formats.
- [AVAILABLE] Sales & Statement Exports (Pak Khata Mobile): Sales list exports and Khata statement PDFs shared via the Android share sheet.

## PakPOS & Pak Khata — 11. Languages and localisation

- [AVAILABLE] English is the primary language across both PakPOS Desktop and Pak Khata Mobile.
- [IN TESTING] Urdu UI language switching exists in settings (`LocaleCubit` supports English and Urdu), with 138 of 170 translation keys translated in the Urdu language file on desktop; full Urdu and right-to-left (RTL) mobile UI is planned for a later phase.
- [AVAILABLE] Receipts, shift reports, and purchase orders fully support English, Urdu (with bundled Noto Nastaliq Urdu and Noto Naskh Arabic fonts rendered with RTL direction), and Bilingual (English + Urdu) modes.
- [AVAILABLE] Currency defaults to Pakistani Rupees (`Rs.` / `PKR`) and uses the business's configured currency label with standard Western digits and comma formatting.
- [AVAILABLE] Local business localisation includes Pakistani city presets (Karachi, Lahore, Islamabad, Rawalpindi, Faisalabad, Multan, Peshawar, Quetta, Sialkot, Gujranwala, Hyderabad, Abbottabad), Pakistan (`+92`) phone number formatting, and local wallet labels (Easypaisa, JazzCash).
- [AVAILABLE] Tax and rounding localisation supports tax-inclusive pricing, tax-exclusive pricing, no-tax mode, custom tax rates, and bill rounding to exact amount or nearest 1, 5, or 10.
- [NOT SUPPORTED] Hijri (Islamic) calendar dates are not supported; dates use the standard Gregorian calendar.

## PakPOS & Pak Khata — 12. Customisation and what is not supported

### PakPOS & Pak Khata — Can be customised
- [CUSTOMIZABLE] Business-specific branding and theme: The codebase isolates branding in a single `AppBrand` configuration, so custom white-label names or receipt footers can be added by defining a new brand entry and build flag.
- [CUSTOMIZABLE] Additional business niches or feature flags: New vertical modules can be gated using `BusinessFeatureFlags` from the business configuration without changing core POS workflows.
- [CUSTOMIZABLE] Additional receipt designs or templates: The receipt pipeline separates data models from renderers, so new thermal or A4 layouts can be added by implementing a new renderer/layout config.
- [CUSTOMIZABLE] Additional UI languages: Localization uses standard Flutter ARB files, so complete Urdu or additional regional translations can be added by completing the ARB translation keys.
- [CUSTOMIZABLE] FBR or external tax/accounting integrations: Because the sync and network layer is modular, FBR fiscalisation or external accounting exports could be added as custom backend-plus-client work.

### PakPOS & Pak Khata — Not supported
- [NOT SUPPORTED] Live FBR POS invoice reporting.
- [NOT SUPPORTED] Hijri calendar dates.
- [NOT SUPPORTED] Direct integrated card-machine, Easypaisa, or JazzCash API checkout (only manual payment recording with reference numbers is supported).
- [NOT SUPPORTED] Biometric or RFID hardware integration.
- [NOT SUPPORTED] Pure standalone local-only mode with zero backend server.
- [NOT SUPPORTED] Manual SQLite database backup/restore UI inside the client app.
- [NOT SUPPORTED] iOS, macOS, Linux, or production Web app builds (currently only Windows desktop and Android mobile are configured and built).

## PakPOS & Pak Khata — 13. Known limitations and planned work

- [PLANNED] Direct Bluetooth ESC/POS thermal printing (58 mm and 80 mm) on Pak Khata Android Mobile is not yet built (Phase M7).
- [PLANNED] Reports Hub, Staff & Roles management, Printer & Settings, and Help & Support screens on Pak Khata Mobile currently open a "Coming soon" screen and are only available on PakPOS Desktop.
- [IN TESTING] Expenses management on Pak Khata Mobile is built in code but marked unverified pending disk-space test runs and live backend deployment.
- [PLANNED] Full Urdu and RTL mobile interface, dark theme polish, and low-end device performance hardening on Pak Khata Mobile are planned (Phase M8).
- [PLANNED] Play Store release listing completion and in-app update checks for Pak Khata Mobile are planned (Phase M9).
- [AVAILABLE] Restaurant (tables/KOT), Manufacturing (BOM/production), and Accounting (COA/journal entries) modules are available only on PakPOS Desktop, not on Pak Khata Mobile.
- [AVAILABLE] Held (parked) orders are local to the single device and branch where they were parked and do not sync to other counters.
- [AVAILABLE] Purchase orders, supplier payments, payment reversals, Quick Add saves, product imports, dataset exports, and reports require an active internet connection and cannot be completed offline.
- [AVAILABLE] On Windows Desktop, sharing a PDF on WhatsApp saves the file to a folder for manual attachment rather than attaching it automatically to the WhatsApp chat.

## PakPOS & Pak Khata — 14. Onboarding and rollout

- [AVAILABLE] New businesses can self-register on PakPOS Desktop through a 4-step registration wizard (business info, business type and tax choice, branch setup, owner account).
- [AVAILABLE] Businesses can test the system before committing using the built-in "Try demo" flow covering eight business types.
- [AVAILABLE] Existing product catalogs can be imported from CSV or Excel files using the built-in Product Import tool with a template and 24-hour undo.
- [AVAILABLE] A comprehensive Roman Urdu user and testing guide exists in the repository covering step-by-step setup from business registration to daily shift closing.
- [UNKNOWN] Amanah's standard client onboarding timeline, data migration service from legacy POS/Excel systems, and live support channels/hours are not defined in the codebase (needs confirmation by Amanah).

## PakPOS & Pak Khata — 15. Frequently asked questions

Q: Does PakPOS or Pak Khata work without internet?
A: [AVAILABLE] Yes. POS sales, held orders, receipts, returns, voids, cash register shifts, adding customers, and customer payments work offline and sync automatically when internet returns.

Q: What happens if the internet goes down during a busy day?
A: [AVAILABLE] Cashiers keep selling without interruption. The app shows an Offline indicator, saves sales locally with a device receipt number, and syncs them automatically when online.

Q: Which features require an active internet connection?
A: [AVAILABLE] Purchase orders, receiving goods (GRN), supplier payments, payment reversals, Quick Add saves, CSV/Excel imports, dataset exports, reports, and staff/role/settings management require internet.

Q: Is my data safe if the computer or phone turns off or crashes?
A: [AVAILABLE] Yes. Offline sales and shift actions write to the local SQLite database in a single atomic transaction, and synced data is stored on the cloud server.

Q: Can I manually back up the local database to a USB drive?
A: [NOT SUPPORTED] There is no manual local database backup or restore button inside PakPOS or Pak Khata; backup relies on cloud server sync.

Q: Can I use PakPOS on multiple branches?
A: [AVAILABLE] Yes. Both apps support multi-branch businesses with branch switching, branch-level stock and sales, and branch-specific receipt layouts.

Q: Is there a limit on branches or users?
A: [UNKNOWN] Needs confirmation by Amanah. The client supports multiple branches and custom roles, while subscription plan limits are enforced by the backend.

Q: Can I use PakPOS on Windows and Pak Khata on Android together?
A: [AVAILABLE] Yes. Both share the same business account, subscription, and cloud data, so updates on one device sync to the other.

Q: Does Pak Khata work on iPhone (iOS)?
A: [NOT SUPPORTED] No. Pak Khata is built for Android (7.0+) only, and PakPOS is built for Windows.

Q: Can I run PakPOS in a web browser?
A: [NOT SUPPORTED] No. PakPOS is a Windows desktop app and Pak Khata is an Android mobile app; web builds are not configured for production.

Q: Does it support thermal receipt printers?
A: [AVAILABLE] PakPOS Desktop supports 57/58 mm and 80 mm thermal printers plus A4 printers via Windows. On Pak Khata Mobile, Bluetooth thermal printing is [PLANNED], and receipts share as PDFs.

Q: Does it work with barcode scanners?
A: [AVAILABLE] Yes. PakPOS Desktop uses USB/Bluetooth keyboard-wedge scanners, and Pak Khata Mobile scans barcodes with the phone camera.

Q: Can I print receipts in Urdu?
A: [AVAILABLE] Yes. Receipts, shift reports, and purchase orders support English, Urdu (right-to-left with Nastaliq/Naskh fonts), and bilingual layouts.

Q: Is the whole app available in Urdu?
A: [IN TESTING] PakPOS Desktop has partial Urdu UI translations (138 of 170 keys), while Pak Khata Mobile is currently in English with Urdu/RTL UI planned.

Q: Can I send Khata reminders and bills on WhatsApp?
A: [AVAILABLE] Yes. Both apps open WhatsApp (`wa.me`) with pre-filled reminders or receipt summaries, and Android can attach PDF receipts and statements via the share sheet.

Q: Does it support Easypaisa and JazzCash?
A: [AVAILABLE] Yes, as built-in payment sources with transaction reference tracking. Automated live API checkout with Easypaisa or JazzCash is [NOT SUPPORTED].

Q: Does it integrate with FBR (Federal Board of Revenue)?
A: [NOT SUPPORTED] No. FBR POS fiscal integration is not implemented.

Q: Can it handle pharmacy batch numbers and expiry dates?
A: [AVAILABLE] Yes. Pharmacy and Mart modes support batch numbers, expiry dates during goods receiving, expiry alerts, and FEFO tracking.

Q: Can it handle restaurant tables and Kitchen Order Tickets (KOT)?
A: [AVAILABLE] Yes, on PakPOS Desktop when restaurant features are enabled, including floor plans, modifiers, open tabs, and a Kitchen Display screen.

Q: Does it support manufacturing or bakery recipes?
A: [AVAILABLE] Yes, on PakPOS Desktop when manufacturing is enabled, supporting Bills of Materials (BOM) and production orders.

Q: Does it include double-entry accounting?
A: [AVAILABLE] Yes, on PakPOS Desktop when accounting is enabled, providing a Chart of Accounts and Journal Entries.

Q: Can I import existing products from Excel?
A: [AVAILABLE] Yes. Product Import supports `.csv` and `.xlsx` files with a template and a 24-hour undo option.

Q: Can I restrict what my cashier can see or do?
A: [AVAILABLE] Yes. Role permissions are customizable so cashiers can sell and manage their own shift while hiding reports, cost prices, voids, or settings.

Q: What happens if a cashier leaves the screen unattended?
A: [AVAILABLE] Idle Lock automatically locks the screen after 1 to 60 minutes and requires the staff PIN to resume without losing the cart.

Q: Can I try the software before buying?
A: [AVAILABLE] Yes. Both apps include a "Try demo" mode on the login screen with eight sample business types.

Q: What happens if my subscription expires while offline?
A: [AVAILABLE] An offline grace period (default 3 days) shows a read-only warning banner, after which the app locks until renewed.

Q: How much does PakPOS or Pak Khata cost?
A: Agreed with Amanah per client.

Q: How long does setup and delivery take?
A: Agreed with Amanah per client.

Q: What uptime or support SLA do you guarantee?
A: Agreed with Amanah per client.

Q: How many shops are currently using PakPOS?
A: Agreed with Amanah per client.

## PakPOS & Pak Khata — 16. Glossary

- Udhaar (ادھار / Udhaar): Credit given to a customer when they buy goods without paying the full amount immediately.
- Khata (کھاتہ / Khata): The credit ledger tracking how much customers owe the shop ("To receive") and how much the shop owes suppliers ("To pay").
- Galla / Cash Register (گلہ / Galla): The physical cash drawer at a billing counter, tracked per shift.
- Shift (شفٹ / Shift): A cashier's working session from opening the cash drawer with a float until counting and closing it.
- Opening Float (ابتدائی کیش / Opening Float): Starting cash placed in the drawer at the beginning of a shift to give change.
- Cash Movement (کیش ان / آؤٹ / Cash In-Out): Manual cash added to or removed from the drawer outside of sales (with a reason).
- Supplier (سپلائر / Supplier): A distributor, dealer, or wholesaler from whom the shop buys inventory.
- Purchase Order / PO (پرچیز آرڈر / PO): An order sent to a supplier for stock; creating a PO does not increase stock until goods are received.
- Goods Receipt / GRN (مال کی وصولی / GRN): Recording physical stock received from a supplier along with batch numbers, expiry dates, and cost.
- Batch & Expiry (بیچ اور ایکسپائری / Batch & Expiry): Lot number and expiration date on medicines or perishable goods, tracked using FEFO (First Expired, First Out).
- POS / Point of Sale (پوائنٹ آف سیل / POS): The counter billing screen used to scan items, apply discounts, take payments, and issue receipts.
- Held Order (ہولڈ آرڈر / Parked Bill): A customer's cart temporarily paused so the cashier can serve the next customer and resume it later.
- Void Sale (بل منسوخ / Void): Cancelling a completed sale within an open shift so it no longer counts toward totals.
- Return / Refund (واپسی / Return): Taking back sold items from a customer and refunding or crediting the amount.
- KOT / Kitchen Order Ticket (کچن آرڈر ٹکٹ / KOT): An order slip sent from the restaurant billing screen to the kitchen display for preparation.
- BOM / Bill of Materials (تیاری کا نسخہ / BOM): A recipe or list of raw ingredients needed to manufacture or bake a finished product.
- Aging (مدت کے حساب سے بقایا / Aging): Grouping unpaid Khata balances by how old they are (0–30, 31–60, 61–90, and 90+ days).
- Payment Source (ادائیگی کا ذریعہ / Payment Source): Where money comes from or goes to (Cash drawer, Owner's pocket, Cash outside till, Bank, Easypaisa, JazzCash, Cheque, Card).
- Outbox / Offline Sync (آف لائن سنک / Outbox): The local queue that holds offline sales, shifts, and payments until they are sent to the server.
- Receipt Short Code (رسید کوڈ / Short Code): A 1-to-6 character code assigned to each counter (such as C1) that prefixes its receipt numbers.

## PakPOS & Pak Khata — 17. Open questions for Amanah

1. What are the exact branch and user limits for each subscription plan on the backend, and are plan names/tiers configurable per client?
2. How are software updates delivered and installed for PakPOS Windows desktop clients (manual installer download vs automatic updater)?
3. What is Amanah's standard onboarding, data migration (from Excel or older POS systems), and staff training process for new clients?
4. What support channels, support hours, and escalation procedures should the assistant share with prospective clients?
5. Does the backend server integrate with any external SMS gateway or automated WhatsApp Business API, or are all WhatsApp messages sent via `wa.me` links from the client device?
6. When is Bluetooth ESC/POS thermal printing (Phase M7) expected to be completed for Pak Khata Android Mobile?
7. When will the Reports Hub, Staff & Roles, and Settings screens be enabled on Pak Khata Android Mobile (currently gated behind "Coming soon")?
8. Is the mobile Expenses feature (Phase M6-2) now verified against the live backend server?
9. Should the Urdu UI translation on PakPOS Desktop (currently 138 of 170 keys) be promoted as available or kept in testing until 100% complete?
10. Are there any plans to add FBR POS integration or iOS/Web builds, or should the assistant state they are not on the current roadmap?
