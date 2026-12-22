// M6-2 Expenses screens: permissions, adding with and without an open shift,
// editing, deleting, categories, and no overflow at 355/360/390/412 dp x
// 1.0/1.3.

import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/expenses/domain/expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_text.dart';
import 'package:frantend/mobile/features/expenses/mobile_expenses_cubit.dart';
import 'package:frantend/mobile/features/expenses/mobile_expenses_page.dart';

Decimal _d(String v) => Decimal.parse(v);

ExpenseEntry _entry(
  String id, {
  String amount = '1250',
  String source = 'drawer',
  ExpenseSync sync = ExpenseSync.synced,
  String? note,
}) =>
    ExpenseEntry(
      id: id,
      branchId: 'b',
      categoryId: 'power',
      date: '2026-12-08',
      amount: _d(amount),
      tax: Decimal.zero,
      number: 'EXP-$id',
      note: note,
      sync: sync,
      parts: [ExpensePart(source: source, amount: _d(amount))],
    );

class _Book implements ExpenseBook {
  List<ExpenseEntry> entries = [];
  List<ExpenseShift> drawers = [];
  Failure? refuse;
  final added = <NewExpense>[];
  final changes = <ExpenseChange>[];
  final deletes = <String?>[];
  final categoryCalls = <String>[];

  @override
  int get historyDays => 30;

  @override
  Future<List<ExpenseEntry>> expenses({
    required String? branchId,
    required String from,
    required String to,
  }) async =>
      entries;

  @override
  Future<List<ExpenseCategoryEntry>> categories() async => const [
        ExpenseCategoryEntry(id: 'util', name: 'Utilities and building rent'),
        ExpenseCategoryEntry(id: 'power', name: 'Electricity', parentId: 'util'),
        ExpenseCategoryEntry(id: 'tea', name: 'Staff tea'),
        ExpenseCategoryEntry(id: 'old', name: 'Old things', active: false),
      ];

  @override
  Future<List<ExpenseShift>> openShifts({
    required String branchId,
    required String userId,
    required bool others,
  }) async =>
      drawers;

  Either<Failure, void> get _answer =>
      refuse == null ? const Right(null) : Left(refuse!);

  @override
  Future<Either<Failure, void>> add(NewExpense expense) async {
    added.add(expense);
    return _answer;
  }

  @override
  Future<Either<Failure, void>> update(String id, ExpenseChange change) async {
    changes.add(change);
    return _answer;
  }

  @override
  Future<Either<Failure, void>> delete(String id, {String? shiftId}) async {
    deletes.add(shiftId);
    return shiftId == null ? _answer : const Right(null);
  }

  @override
  Future<void> discard(ExpenseEntry entry) async {}

  @override
  Future<Either<Failure, void>> addCategory(
    String name, {
    String? parentId,
  }) async {
    categoryCalls.add('add $name');
    return _answer;
  }

  @override
  Future<Either<Failure, void>> renameCategory(String id, String name) async {
    categoryCalls.add('rename $id $name');
    return _answer;
  }

  @override
  Future<Either<Failure, void>> setCategoryActive(
    String id,
    bool active,
  ) async {
    categoryCalls.add('active $id $active');
    return _answer;
  }

  @override
  void refresh() {}
}

const _owner = UserAccess(role: 'owner');
const _cashier = UserAccess(
  role: 'cashier',
  permissionKeys: [Perm.salesCreate],
);
const _viewer = UserAccess(
  role: 'x',
  permissionKeys: [Perm.expensesView],
);
const _clerk = UserAccess(
  role: 'x',
  permissionKeys: [Perm.expensesView, Perm.expensesDelete],
);

MobileExpensesCubit _cubit(_Book book, UserAccess access) =>
    MobileExpensesCubit(
      book: book,
      access: access,
      userId: 'me',
      branchId: 'b',
      clock: () => DateTime(2026, 12, 8, 14),
      dataChanges: DataChangeBus(),
    );

Future<void> _pump(
  WidgetTester tester,
  MobileExpensesCubit cubit, {
  double width = 360,
  double scale = 1.0,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 780);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: MobileExpensesPage(cubit: cubit, onOpenShift: (_) async {}),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(TextField),
    ),
    text,
  );
  await tester.pumpAndSettle();
}

void main() {
  late _Book book;

  setUp(() => book = _Book()..entries = [_entry('1', note: 'November bill')]);

  testWidgets('a cashier without expense rights sees no list', (tester) async {
    await _pump(tester, _cubit(book, _cashier));

    expect(find.text(ExpenseText.noAccess), findsOneWidget);
    expect(find.byKey(const Key('expense-add')), findsNothing);
    expect(find.byKey(const Key('expense-categories')), findsNothing);
  });

  testWidgets('view only: no add, edit, delete or categories', (tester) async {
    await _pump(tester, _cubit(book, _viewer));
    expect(find.byKey(const Key('expense-add')), findsNothing);
    expect(find.byKey(const Key('expense-categories')), findsNothing);

    await _tap(tester, 'expense-row-1');
    expect(find.byKey(const Key('expense-edit')), findsNothing);
    expect(find.byKey(const Key('expense-delete')), findsNothing);
  });

  testWidgets('the total and its source are shown', (tester) async {
    await _pump(tester, _cubit(book, _owner));

    expect(find.text('Utilities and building rent › Electricity'),
        findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('expense-totals')),
        matching: find.text('Cash drawer'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('no open shift: says so and offers outside till', (tester) async {
    await _pump(tester, _cubit(book, _owner));
    await _tap(tester, 'expense-add');

    expect(find.text(ExpenseText.noOpenShift), findsOneWidget);
    expect(find.byKey(const Key('expense-open-shift')), findsOneWidget);

    await _type(tester, 'expense-amount', '90');
    await _tap(tester, 'expense-category-tea');
    await _tap(tester, 'expense-save');
    // Never silent: the same reason is repeated and nothing is saved.
    expect(find.byKey(const Key('expense-error')), findsOneWidget);
    expect(book.added, isEmpty);

    await _tap(tester, 'expense-use-outside');
    await _tap(tester, 'expense-save');
    expect(book.added.single.source, 'outside_till');
    expect(book.added.single.shiftId, isNull);
    expect(find.text(ExpenseText.saved), findsOneWidget);
  });

  testWidgets('drawer: own shift is chosen, subcategory is used',
      (tester) async {
    book.drawers = const [
      ExpenseShift(id: 's1', label: 'My shift · Front', mine: true),
      ExpenseShift(id: 's2', label: "Ali's shift", mine: false),
    ];
    await _pump(tester, _cubit(book, _owner));
    await _tap(tester, 'expense-add');
    await _type(tester, 'expense-amount', '90.50');
    await _tap(tester, 'expense-category-util');
    await _tap(tester, 'expense-category-power');
    await _tap(tester, 'expense-save');

    final saved = book.added.single;
    expect(saved.source, 'drawer');
    expect(saved.shiftId, 's1');
    expect(saved.categoryId, 'power');
    expect(saved.amount, _d('90.5'));
    expect(saved.date, DateTime(2026, 12, 8));
  });

  testWidgets('editing the amount sends neither source nor shift',
      (tester) async {
    await _pump(tester, _cubit(book, _owner));
    await _tap(tester, 'expense-row-1');
    await _tap(tester, 'expense-edit');
    await _type(tester, 'expense-amount', '1300');
    await _tap(tester, 'expense-save');

    final change = book.changes.single;
    expect(change.amount, _d('1300'));
    expect(change.source, isNull);
    expect(change.shiftId, isNull);
    expect(change.date, isNull);
    expect(change.note, isNull);
  });

  testWidgets('delete asks first, then explains the 409', (tester) async {
    book.refuse = const ConflictFailure(
      'server text',
      'open_shift_required_to_reverse',
    );
    await _pump(tester, _cubit(book, _clerk));
    await _tap(tester, 'expense-row-1');
    await _tap(tester, 'expense-delete');
    expect(book.deletes, isEmpty);

    await _tap(tester, 'expense-confirm');

    expect(find.text(ExpenseText.openShiftToReverse), findsOneWidget);
    expect(book.deletes, [null]);
  });

  testWidgets('a manager picks the drawer the correction goes into',
      (tester) async {
    book
      ..refuse = const ConflictFailure('x', 'open_shift_required_to_reverse')
      ..drawers = const [
        ExpenseShift(id: 's2', label: "Ali's shift", mine: false),
      ];
    await _pump(tester, _cubit(book, _owner));
    await _tap(tester, 'expense-row-1');
    await _tap(tester, 'expense-delete');
    await _tap(tester, 'expense-confirm');
    await _tap(tester, 'expense-option-s2');

    expect(book.deletes, [null, 's2']);
    expect(find.text(ExpenseText.deleted), findsOneWidget);
  });

  testWidgets('categories: add, rename, hide, and the demo message',
      (tester) async {
    await _pump(tester, _cubit(book, _owner));
    await _tap(tester, 'expense-categories');
    expect(find.text(ExpenseText.hidden), findsOneWidget);

    await _tap(tester, 'expense-add-category');
    await _type(tester, 'category-name', 'Repairs');
    await _tap(tester, 'category-save');
    await _tap(tester, 'category-rename-tea');
    await _type(tester, 'category-name', 'Tea and snacks');
    await _tap(tester, 'category-save');
    await _tap(tester, 'category-toggle-tea');
    expect(book.categoryCalls, [
      'add Repairs',
      'rename tea Tea and snacks',
      'active tea false',
    ]);

    book.refuse = const PermissionDeniedFailure(
      'This is a demo, this action is disabled',
      'demo_read_only',
    );
    await _tap(tester, 'category-toggle-tea');
    expect(
      find.text('This is a demo, this action is disabled'),
      findsOneWidget,
    );
  });

  for (final width in [355.0, 360.0, 390.0, 412.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('no overflow at $width dp x $scale', (tester) async {
        book.entries = [
          _entry('1', amount: '123456789.99', note: 'A very long note ' * 6),
          _entry('2', source: 'outside_till', sync: ExpenseSync.waiting),
          _entry('3', source: 'owner_pocket', sync: ExpenseSync.refused),
        ];
        await _pump(
          tester,
          _cubit(book, _owner),
          width: width,
          scale: scale,
        );
        expect(tester.takeException(), isNull);

        await _tap(tester, 'expense-row-1');
        expect(tester.takeException(), isNull);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await _tap(tester, 'expense-add');
        expect(tester.takeException(), isNull);
        await tester.pageBack();
        await tester.pumpAndSettle();
      });

      testWidgets('categories fit $width dp x $scale', (tester) async {
        await _pump(
          tester,
          _cubit(book, _owner),
          width: width,
          scale: scale,
        );
        await _tap(tester, 'expense-categories');
        await _tap(tester, 'expense-add-category');
        expect(tester.takeException(), isNull);
      });
    }
  }
}
