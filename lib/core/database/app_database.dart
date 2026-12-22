import 'package:drift/drift.dart';
import 'package:frantend/core/database/connection/open_connection.dart';
import 'package:frantend/core/database/daos/held_orders_dao.dart';
import 'package:frantend/core/database/daos/master_data_cache_dao.dart';
import 'package:frantend/core/database/tables/held_orders_table.dart';
import 'package:frantend/core/database/tables/master_data_cache_table.dart';
import 'package:frantend/core/database/tables/users_table.dart';
import 'package:frantend/core/sync/sync_schema.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

part 'app_database.g.dart';

/// Local schema (v7). Deliberately small: only data that is *local by nature*
/// lives here until the sync engine (Phase 4b) adds its own tables.
///
/// - [UsersTable]: the signed-in user's profile + permissions (offline gate).
/// - [MasterDataCacheTable]: read-through JSON cache (barcode lookups, lists).
/// - [HeldOrdersTable]: parked carts of one cashier / branch / business.
/// - Offline data layer (v7, hand-written SQL in [SyncSchema]): `entities`,
///   `stock_levels`, `outbox`, `local_sales`, `local_shifts`, `sync_meta`.
///
/// Every table is tenant-scoped data: [wipeTenantData] clears all of them on
/// logout and on tenant switch.
@DriftDatabase(
  tables: [MasterDataCacheTable, HeldOrdersTable, UsersTable],
  daos: [MasterDataCacheDao, HeldOrdersDao],
)
@lazySingleton
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(openAppConnection());

  /// In-memory database for unit tests (migration + cache tests).
  @visibleForTesting
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await SyncSchema.create(this);
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(masterDataCacheTable);
      }
      if (from < 4) {
        await m.createTable(heldOrdersTable);
      }
      if (from < 5) {
        await m.addColumn(usersTable, usersTable.businessSlug);
        await m.addColumn(usersTable, usersTable.rolesJson);
        await m.addColumn(usersTable, usersTable.permissionKeysJson);
      }
      if (from < 6) {
        // Phase 4a: the fake-offline paths are gone. These tables only ever
        // held unsent "pending" mutations and optimistic stock numbers, none
        // of which the server ever received, so they are dropped, not moved.
        for (final legacy in legacyTables) {
          await customStatement('DROP TABLE IF EXISTS $legacy');
        }
      }
      if (from < 7) {
        // Phase 4b: offline data layer (hand-written SQL, no codegen). Purely
        // additive: held_orders, users and master_data_cache are untouched.
        await SyncSchema.create(this);
      }
      if (from < 8) {
        // Tax and price settings: every local sale keeps the mode it was made
        // in. Old rows get safe defaults (exclusive, no rounding).
        await SyncSchema.addTaxSnapshotColumns(this);
      }
    },
  );

  /// Tables removed in schema v6 (kept only so upgrades can drop them).
  static const legacyTables = <String>[
    'sync_queue_table',
    'pending_sales_table',
    'sales_table',
    'products_table',
    'customers_table',
  ];

  /// Deletes every row of every tenant-scoped table.
  Future<void> wipeTenantData() async {
    await transaction(() async {
      for (final table in allTables) {
        await delete(table).go();
      }
      await SyncSchema.wipe(this);
    });
  }
}
