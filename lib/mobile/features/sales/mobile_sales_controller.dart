import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:frantend/core/constants/api_constants.dart';
import 'package:frantend/core/offline/local_history.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/services/export_service.dart';
import 'package:frantend/features/sales/data/models/sale_list_item_model.dart';
import 'package:intl/intl.dart';

enum MobileSaleStatusChip {
  all,
  paid,
  partial,
  credit,
  returned,
  voided,
  notSynced,
}

class MobileSalesFilter {
  const MobileSalesFilter({
    this.statusChip = MobileSaleStatusChip.all,
    this.customerQuery = '',
    this.cashierQuery = '',
    this.paymentMethod = '',
    this.dateFrom,
    this.dateTo,
  });

  final MobileSaleStatusChip statusChip;
  final String customerQuery;
  final String cashierQuery;
  final String paymentMethod;
  final DateTime? dateFrom;
  final DateTime? dateTo;

  bool get hasExtraFilters =>
      customerQuery.trim().isNotEmpty ||
      cashierQuery.trim().isNotEmpty ||
      paymentMethod.trim().isNotEmpty ||
      dateFrom != null ||
      dateTo != null;

  MobileSalesFilter copyWith({
    MobileSaleStatusChip? statusChip,
    String? customerQuery,
    String? cashierQuery,
    String? paymentMethod,
    DateTime? dateFrom,
    DateTime? dateTo,
    bool clearDates = false,
  }) => MobileSalesFilter(
    statusChip: statusChip ?? this.statusChip,
    customerQuery: customerQuery ?? this.customerQuery,
    cashierQuery: cashierQuery ?? this.cashierQuery,
    paymentMethod: paymentMethod ?? this.paymentMethod,
    dateFrom: clearDates ? null : (dateFrom ?? this.dateFrom),
    dateTo: clearDates ? null : (dateTo ?? this.dateTo),
  );
}

sealed class MobileSalesListEntry {
  const MobileSalesListEntry();
}

class MobileSalesDayHeader extends MobileSalesListEntry {
  const MobileSalesDayHeader(this.label);
  final String label;
}

class MobileSalesItemEntry extends MobileSalesListEntry {
  const MobileSalesItemEntry(this.item);
  final SaleListItemModel item;
}

abstract final class MobileSalesLogic {
  static String? serverStatusForChip(MobileSaleStatusChip chip) => switch (chip) {
    MobileSaleStatusChip.all => null,
    MobileSaleStatusChip.paid => null,
    MobileSaleStatusChip.partial => 'partially_paid',
    MobileSaleStatusChip.credit => null,
    MobileSaleStatusChip.returned => 'returned',
    MobileSaleStatusChip.voided => 'voided',
    MobileSaleStatusChip.notSynced => null,
  };

  static bool matchesFilter(SaleListItemModel item, MobileSalesFilter filter) {
    final badge = SaleSyncBadges.of(item.id);
    final due = Decimal.tryParse(item.balanceDue ?? '0') ?? Decimal.zero;
    final st = item.status.toLowerCase();

    final matchesChip = switch (filter.statusChip) {
      MobileSaleStatusChip.all => true,
      MobileSaleStatusChip.paid =>
        st == 'completed' && due <= Decimal.zero && badge == SaleSyncBadge.none,
      MobileSaleStatusChip.partial => st == 'partially_paid',
      MobileSaleStatusChip.credit =>
        (item.saleType.toLowerCase() == 'credit' || due > Decimal.zero) &&
            st != 'voided' &&
            st != 'cancelled',
      MobileSaleStatusChip.returned => st == 'returned',
      MobileSaleStatusChip.voided => st == 'voided' || st == 'cancelled',
      MobileSaleStatusChip.notSynced => badge != SaleSyncBadge.none,
    };
    if (!matchesChip) return false;

    final custQ = filter.customerQuery.trim().toLowerCase();
    if (custQ.isNotEmpty) {
      final name = (item.customerName ?? 'walk-in').toLowerCase();
      if (!name.contains(custQ)) return false;
    }

    final cashQ = filter.cashierQuery.trim().toLowerCase();
    if (cashQ.isNotEmpty) {
      final cashier = (item.cashierName ?? '').toLowerCase();
      if (!cashier.contains(cashQ)) return false;
    }

    final payQ = filter.paymentMethod.trim().toLowerCase();
    if (payQ.isNotEmpty) {
      final methods = item.paymentMethods.map((e) => e.toLowerCase()).toList();
      if (!methods.any((m) => m.contains(payQ))) return false;
    }

    return true;
  }

  /// Flattens sales into day-grouped headers and rows in O(n) for fast
  /// `SliverList.builder` scrolling even with 10,000+ rows.
  static List<MobileSalesListEntry> groupByDay(
    List<SaleListItemModel> items, {
    DateTime? now,
  }) {
    if (items.isEmpty) return const [];
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateFmt = DateFormat('EEE, d MMM yyyy');

    final entries = <MobileSalesListEntry>[];
    String? lastKey;
    for (final item in items) {
      final dt = DateTime.tryParse(item.soldAt)?.toLocal();
      final String label;
      final String key;
      if (dt == null) {
        key = 'unknown';
        label = 'Other dates';
      } else {
        final day = DateTime(dt.year, dt.month, dt.day);
        key = '${day.year}-${day.month}-${day.day}';
        if (day == today) {
          label = 'Today';
        } else if (day == yesterday) {
          label = 'Yesterday';
        } else {
          label = dateFmt.format(day);
        }
      }
      if (key != lastKey) {
        lastKey = key;
        entries.add(MobileSalesDayHeader(label));
      }
      entries.add(MobileSalesItemEntry(item));
    }
    return entries;
  }

  static Future<SharedFile> exportAndShare({
    required Dio dio,
    required FileShareService share,
    required String format,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? branchId,
    Map<String, String>? filters,
  }) async {
    final norm = format.toLowerCase().trim();
    final query = ExportService.buildQuery(
      format: norm,
      dateFrom: dateFrom,
      dateTo: dateTo,
      branchId: branchId,
      filters: filters,
    );
    final response = await dio.get<List<int>>(
      ApiConstants.exportDataset('sales'),
      queryParameters: query,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = Uint8List.fromList(response.data ?? const <int>[]);
    final stamp = DateFormat('yyyyMMdd').format(dateTo ?? DateTime.now());
    final fileName = 'sales_$stamp.$norm';
    return share.share(fileName, bytes, text: 'Sales export ($norm)');
  }
}
