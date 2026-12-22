// Sale lines are named: by `GET /sales/{id}` online, by the pulled
// `sale_summary.lines` offline, in the list and on the sale itself.

import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/offline/repos/offline_decorators.dart';
import 'package:frantend/features/sales/data/datasources/sales_remote_datasource.dart';
import 'package:frantend/features/sales/data/models/paginated_sales_model.dart';
import 'package:frantend/features/sales/data/models/sale_list_item_model.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/sales/presentation/utils/sale_line_display.dart';

import '../sync/sync_rig.dart';

class _Remote extends Fake implements SalesRemoteDataSource {
  int sales = 0;

  @override
  Future<SaleResponseModel> getSaleById(String id) async {
    sales++;
    throw Exception('not needed');
  }

  @override
  Future<PaginatedSalesModel> getSales({
    String? branchId,
    String? customerId,
    String? status,
    String? saleType,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? search,
    int skip = 0,
    int limit = 50,
  }) async =>
      PaginatedSalesModel(
        total: 1,
        skip: 0,
        limit: limit,
        // The server's list has no product names.
        items: [
          SaleListItemModel.fromJson(const {
            'id': 'sale-9',
            'business_id': 'biz-1',
            'branch_id': kBranch,
            'sale_number': 'INV-20261029-0009',
            'sale_type': 'pos',
            'status': 'completed',
            'sold_at': '2026-10-29T08:00:00Z',
            'total_amount': '300.00',
          }),
        ],
      );
}

void main() {
  late SyncRig rig;
  late _Remote remote;
  var online = false;

  OfflineSalesRepository repo() => OfflineSalesRepository(
        remoteDataSource: remote,
        errorHandler: const ErrorHandler(),
        writer: rig.writer,
        store: rig.store,
        isReachable: () => online,
      );

  setUp(() async {
    online = false;
    remote = _Remote();
    rig = SyncRig();
    rig.seedServer();
    rig.server.put('sale_summary', 'sale-9', {
      'id': 'sale-9',
      'sale_number': 'INV-20261029-0009',
      'status': 'completed',
      'sold_at': '2026-10-29T08:00:00Z',
      'branch_id': kBranch,
      'total_amount': '300.00',
      'payments': [
        {'payment_method': 'cash', 'amount': '300.00'},
      ],
      'product_names': ['Rice 5kg', 'Shirt (Large)'],
      'product_names_more': 0,
      'lines': [
        {
          'id': 'l1',
          'product_id': 'p1',
          'variation_id': null,
          'product_name': 'Rice 5kg',
          'variation_name': null,
          'qty': '2.0000',
          'unit_price': '100.00',
          'line_total': '200.00',
          'line_order': 0,
        },
        {
          'id': 'l2',
          'product_id': 'p-shirt',
          'variation_id': 'v-large',
          'product_name': 'Shirt',
          'variation_name': 'Large',
          'qty': '1.0000',
          'unit_price': '100.00',
          'line_total': '100.00',
          'line_order': 1,
        },
      ],
    });
    await rig.sync();
  });

  tearDown(() => rig.dispose());

  test('offline: the list and the sale name every line', () async {
    final list = (await repo().getSales()).getOrElse(() => throw 'no list');
    expect(list.items.single.productNames, ['Rice 5kg', 'Shirt (Large)']);

    final sale =
        (await repo().getSaleById('sale-9')).getOrElse(() => throw 'no sale');
    expect(
      SaleLineDisplay.namesFromLines(sale.lines),
      ['Rice 5kg', 'Shirt (Large)'],
    );
    // What was returned is not in a summary, so it cannot be returned from it.
    expect(sale.fromSummary, isTrue);
    expect(remote.sales, 0);
  });

  test('online list: names from the pulled summaries, no sale fetched',
      () async {
    online = true;
    final list = (await repo().getSales()).getOrElse(() => throw 'no list');
    expect(list.items.single.productNames, ['Rice 5kg', 'Shirt (Large)']);
    expect(remote.sales, 0);
  });

  test("this phone's own sale names the product and its variation", () async {
    rig.server.put('product_variation', 'v-default', {
      'id': 'v-default',
      'product_id': 'p1',
      'name': 'Default',
    });
    await rig.sync();
    await rig.writer.saveSale({
      ...rig.cartBody(),
      'id': 'sale-own',
      'lines': [
        {
          'product_id': 'p1',
          'variation_id': 'v-default',
          'qty': '1',
          'unit_price': '100.00',
        },
      ],
    });

    final sale = (await repo().getSaleById('sale-own'))
        .getOrElse(() => throw 'no sale');
    expect(sale.lines.single.productName, 'Rice 5kg');
    expect(sale.lines.single.variationName, isNull);
  });
}
