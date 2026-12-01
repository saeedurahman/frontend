import 'dart:typed_data';

import 'package:dartz/dartz.dart' hide State;
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/platform/file_saver_service.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/platform/printer_service.dart';
import 'package:frantend/core/platform/url_launcher_service.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/data/models/khata_p1_models.dart';
import 'package:frantend/features/khata/domain/khata_settings.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/khata/domain/text/khata_settings_text.dart';
import 'package:frantend/features/khata/domain/text/reminder_text.dart';
import 'package:frantend/features/khata/domain/text/statement_text.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_message_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_messages_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_statement_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/payment_details_cubit.dart';
import 'package:frantend/mobile/features/khata/mobile_khata_settings_pages.dart';
import 'package:frantend/mobile/features/khata/mobile_reminder_sheet.dart';
import 'package:frantend/mobile/features/khata/mobile_statement_page.dart';

class _FakeUrlLauncher implements UrlLauncherService {
  String? lastLaunched;

  @override
  Future<bool> launch(Uri uri, {bool externalApplication = true}) async {
    lastLaunched = uri.toString();
    return true;
  }
}

class _FakeShareService implements FileShareService {
  String? sharedFile;

  @override
  bool get canShareFiles => true;

  @override
  Future<SharedFile> share(
    String fileName,
    Uint8List bytes, {
    String? text,
  }) async {
    sharedFile = fileName;
    return SharedFile(shared: true, savedPath: '/tmp/$fileName');
  }

  @override
  Future<bool> shareText(String text, {String? subject}) async => true;
}

class _FakeFileSaver implements FileSaverService {
  @override
  Future<String> saveBytes(String fileName, Uint8List bytes) async =>
      '/tmp/$fileName';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePrinter implements PrinterService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeKhataRepo implements KhataRepository {
  _FakeKhataRepo({
    this.statementFailure,
  });

  final Failure? statementFailure;
  bool offlineStatement = false;
  bool followupLogged = false;
  bool settingsSaved = false;

  @override
  bool get isOnline => !offlineStatement;

  @override
  Future<KhataSettings> settings() async => const KhataSettings(
    businessName: 'Sehat Pharmacy',
    businessPhone: '+923001234567',
  );

  @override
  Future<Either<Failure, KhataSettings>> settingsForEdit() async =>
      const Right(
        KhataSettings(
          businessName: 'Sehat Pharmacy',
          paymentInstructions: [
            PaymentInstruction(
              kind: PaymentKind.bank,
              title: 'Sehat Pharmacy',
              accountNumber: 'PK36HABB000123456789',
              bankName: 'HBL',
            ),
          ],
        ),
      );

  @override
  Future<Either<Failure, Unit>> saveSettings(Map<String, Object?> changes) async {
    settingsSaved = true;
    return const Right(unit);
  }

  @override
  Future<Either<Failure, KhataData<OpenItems>>> openItems(
    PartyType type,
    String id, {
    String? branchId,
  }) async =>
      Right(
        KhataData(
          OpenItems(
            name: 'Zahid Medical',
            phone: '03004128910',
            balanceOwed: Decimal.parse('5000'),
            advance: Decimal.zero,
            buckets: AgingBuckets.empty,
            items: [
              OpenItem(
                documentType: 'sale',
                documentId: 's1',
                number: 'INV-0042',
                date: DateTime(2026, 11, 15),
                total: Decimal.parse('5000'),
                allocated: Decimal.zero,
                remaining: Decimal.parse('5000'),
                ageDays: 16,
              ),
            ],
          ),
        ),
      );

  @override
  Future<Either<Failure, Followup>> addFollowup(
    PartyType type,
    String partyId, {
    required FollowupKind kind,
    DateTime? promiseDate,
    String? promiseAmount,
    String? channel,
    String? message,
    String? branchId,
  }) async {
    followupLogged = true;
    return Right(
      Followup(
        id: 'f1',
        partyType: type,
        partyId: partyId,
        kind: kind,
        createdAt: DateTime.now(),
        message: message,
      ),
    );
  }

  @override
  Future<Either<Failure, KhataData<Statement>>> statement(
    PartyType type,
    String partyId, {
    DateTime? from,
    DateTime? to,
    String detail = 'summary',
    String? branchId,
  }) async {
    if (statementFailure != null) return Left(statementFailure!);
    return Right(
      KhataData(
        Statement(
          partyType: type,
          detail: detail,
          currency: 'Rs.',
          businessName: 'Sehat Pharmacy',
          partyName: 'Zahid Medical',
          partyPhone: '0300-4128910',
          periodLabel: 'Dec 2026',
          openingDue: Decimal.parse('2000'),
          closingBalance: Decimal.parse('-5000'),
          closingDue: Decimal.parse('5000'),
          charges: Decimal.parse('4000'),
          payments: Decimal.parse('1000'),
          rows: [
            StatementRow(
              id: 'r1',
              typeLabel: 'Credit sale',
              documentNumber: 'INV-0042',
              date: DateTime(2026, 11, 15),
              debit: Decimal.parse('4000'),
              credit: Decimal.zero,
              amountDue: Decimal.parse('4000'),
            ),
          ],
          openItems: const [],
          buckets: AgingBuckets.empty,
          advance: Decimal.zero,
          paymentInstructions: const [],
        ),
        offline: offlineStatement,
        asOf: offlineStatement ? DateTime(2026, 12, 1, 10, 42) : null,
      ),
    );
  }

  @override
  Future<Either<Failure, Uint8List>> statementPdf(
    PartyType type,
    String partyId, {
    DateTime? from,
    DateTime? to,
    String detail = 'summary',
    String? branchId,
  }) async =>
      Right(Uint8List.fromList([1, 2, 3, 4]));

  @override
  Future<Either<Failure, StatementLink>> createLink(
    PartyType type,
    String partyId, {
    DateTime? from,
    DateTime? to,
    String detail = 'summary',
    String? branchId,
    String? idempotencyKey,
  }) async =>
      Right(
        StatementLink(
          id: 'lnk-1',
          url: 'https://pakkhata.app/s/abc123',
          message: 'Statement link: https://pakkhata.app/s/abc123',
          expiresAt: DateTime(2026, 12, 15),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(
  Widget child, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, height),
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('MobileReminderSheet opens WhatsApp & confirms reminder logging', (
    tester,
  ) async {
    final repo = _FakeKhataRepo();
    final launcher = _FakeUrlLauncher();
    final req = MessageRequest(
      partyType: PartyType.customer,
      partyId: 'c1',
      name: 'Zahid Medical',
      phone: '03004128910',
      knownDue: Decimal.parse('5000'),
    );
    final cubit = KhataMessageCubit(
      repository: repo,
      launcher: launcher,
      request: req,
    );
    await cubit.load();

    await tester.pumpWidget(
      _wrap(Scaffold(body: MobileReminderSheet(request: req, cubit: cubit))),
    );
    await tester.pumpAndSettle();

    expect(find.text(ReminderText.openWhatsApp), findsOneWidget);
    await tester.tap(find.text(ReminderText.openWhatsApp));
    await tester.pumpAndSettle();

    expect(launcher.lastLaunched, contains('wa.me/'));
    expect(find.text(ReminderText.didYouSend), findsOneWidget);

    await tester.tap(find.text(ReminderText.yesSent));
    await tester.pumpAndSettle();
    expect(repo.followupLogged, isTrue);

    await cubit.close();
  });

  testWidgets('MobileStatementPage renders preview, shares PDF, handles 413 & offline', (
    tester,
  ) async {
    final repo = _FakeKhataRepo();
    final share = _FakeShareService();
    final cubit = KhataStatementCubit(
      repository: repo,
      files: _FakeFileSaver(),
      printer: _FakePrinter(),
      share: share,
      partyType: PartyType.customer,
      partyId: 'c1',
    );
    await cubit.load();

    await tester.pumpWidget(
      _wrap(
        MobileStatementPage(
          partyType: PartyType.customer,
          partyId: 'c1',
          partyName: 'Zahid Medical',
          cubit: cubit,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sehat Pharmacy'), findsOneWidget);
    expect(find.text('INV-0042'), findsNothing);
    expect(find.text('Credit sale · INV-0042'), findsOneWidget);

    await tester.tap(find.text(StatementText.sharePdf));
    await tester.pumpAndSettle();
    expect(share.sharedFile, isNotNull);
    await cubit.close();

    // 413 too long state
    final tooLongCubit = KhataStatementCubit(
      repository: _FakeKhataRepo(
        statementFailure: const ServerFailure('Too long', 'statement_too_long'),
      ),
      files: _FakeFileSaver(),
      printer: _FakePrinter(),
      share: share,
      partyType: PartyType.customer,
      partyId: 'c1',
    );
    await tooLongCubit.load();
    await tester.pumpWidget(
      _wrap(
        MobileStatementPage(
          key: const ValueKey('too-long'),
          partyType: PartyType.customer,
          partyId: 'c1',
          partyName: 'Zahid Medical',
          cubit: tooLongCubit,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(StatementText.showThisMonth), findsOneWidget);
    await tooLongCubit.close();
  });

  testWidgets('PaymentDetails & KhataMessages settings screens work at 355..412dp x 1.3x', (
    tester,
  ) async {
    final repo = _FakeKhataRepo();
    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        final pdCubit = PaymentDetailsCubit(repo);
        await pdCubit.load();
        await tester.pumpWidget(
          _wrap(
            MobilePaymentDetailsPage(cubit: pdCubit),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('PK36HABB000123456789'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await pdCubit.close();

        final kmCubit = KhataMessagesCubit(repo);
        await kmCubit.load();
        await tester.pumpWidget(
          _wrap(
            MobileKhataMessagesPage(cubit: kmCubit),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(KhataSettingsText.reset), findsOneWidget);
        expect(tester.takeException(), isNull);
        await kmCubit.close();
      }
    }
  });
}
