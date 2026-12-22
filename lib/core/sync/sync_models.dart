import 'package:frantend/core/utils/json_num.dart';
import 'package:equatable/equatable.dart';

/// Wire shapes of the offline sync API (backend README, "Offline sync").

class SyncChange extends Equatable {
  const SyncChange({
    required this.entity,
    required this.id,
    required this.op,
    required this.seq,
    this.data,
  });

  factory SyncChange.fromJson(Map<String, dynamic> json) => SyncChange(
        entity: json['entity'] as String,
        id: json['id'].toString(),
        op: json['op'] as String,
        seq: JsonNum.intOr(json['seq']),
        data: json['data'] == null
            ? null
            : Map<String, dynamic>.from(json['data'] as Map),
      );

  final String entity;
  final String id;

  /// `upsert` or `delete`.
  final String op;
  final int seq;
  final Map<String, dynamic>? data;

  bool get isDelete => op == 'delete';

  Map<String, dynamic> toJson() =>
      {'entity': entity, 'id': id, 'op': op, 'seq': seq, 'data': data};

  @override
  List<Object?> get props => [entity, id, op, seq, data];
}

List<SyncChange> _changes(dynamic raw) => [
      for (final c in (raw as List? ?? const []))
        SyncChange.fromJson(Map<String, dynamic>.from(c as Map)),
    ];

class PullPage {
  const PullPage({
    required this.changes,
    required this.nextCursor,
    required this.hasMore,
    required this.permissionsVersion,
    this.fullResyncRequired = false,
    this.fullResyncReason,
    this.restricted = false,
    this.entities = const [],
    this.serverTime,
    this.deviceShortCode,
    this.numberPrefix,
  });

  factory PullPage.fromJson(Map<String, dynamic> json) => PullPage(
        changes: _changes(json['changes']),
        nextCursor: json['next_cursor'] as String?,
        hasMore: json['has_more'] == true,
        permissionsVersion: json['permissions_version']?.toString() ?? '',
        fullResyncRequired: json['full_resync_required'] == true,
        fullResyncReason: json['full_resync_reason'] as String?,
        restricted: json['restricted'] == true,
        entities: [for (final e in (json['entities'] as List? ?? const [])) '$e'],
        serverTime: DateTime.tryParse('${json['server_time']}'),
        deviceShortCode: json['device_short_code'] as String?,
        numberPrefix: json['number_prefix'] as String?,
      );

  /// This device's register code (`C1`), the start of its receipt numbers.
  final String? deviceShortCode;

  /// Optional business-wide prefix (`receipt.number_prefix` setting).
  final String? numberPrefix;
  final List<SyncChange> changes;
  final String? nextCursor;
  final bool hasMore;
  final String permissionsVersion;
  final bool fullResyncRequired;
  final String? fullResyncReason;
  final bool restricted;
  final List<String> entities;
  final DateTime? serverTime;
}

class SnapshotPage {
  const SnapshotPage({
    required this.changes,
    required this.nextPageToken,
    required this.hasMore,
    required this.cursor,
    required this.permissionsVersion,
    this.restricted = false,
    this.entities = const [],
    this.serverTime,
    this.deviceShortCode,
    this.numberPrefix,
  });

  factory SnapshotPage.fromJson(Map<String, dynamic> json) => SnapshotPage(
        changes: _changes(json['changes']),
        nextPageToken: json['next_page_token'] as String?,
        hasMore: json['has_more'] == true,
        cursor: json['cursor'] as String? ?? '',
        permissionsVersion: json['permissions_version']?.toString() ?? '',
        restricted: json['restricted'] == true,
        entities: [for (final e in (json['entities'] as List? ?? const [])) '$e'],
        serverTime: DateTime.tryParse('${json['server_time']}'),
        deviceShortCode: json['device_short_code'] as String?,
        numberPrefix: json['number_prefix'] as String?,
      );

  final DateTime? serverTime;
  final String? deviceShortCode;
  final String? numberPrefix;
  final List<SyncChange> changes;
  final String? nextPageToken;
  final bool hasMore;
  final String cursor;
  final String permissionsVersion;
  final bool restricted;
  final List<String> entities;
}

class OpError extends Equatable {
  const OpError({
    required this.code,
    required this.message,
    this.retryable = false,
    this.details = const {},
  });

  factory OpError.fromJson(Map<String, dynamic> json) => OpError(
        code: '${json['code']}',
        message: '${json['message'] ?? ''}',
        retryable: json['retryable'] == true,
        details: json['details'] is Map
            ? Map<String, dynamic>.from(json['details'] as Map)
            : const {},
      );

  final String code;
  final String message;
  final bool retryable;

  /// What some refusals add, such as `existing_supplier_id`.
  final Map<String, dynamic> details;

  @override
  List<Object?> get props => [code, message, retryable, details];
}

class OpResult {
  const OpResult({
    required this.opId,
    required this.status,
    this.serverId,
    this.officialNumber,
    this.flags = const [],
    this.error,
    this.originalStatus,
  });

  factory OpResult.fromJson(Map<String, dynamic> json) => OpResult(
        opId: '${json['op_id']}',
        status: '${json['status']}',
        serverId: json['server_id']?.toString(),
        officialNumber: json['official_number'] as String?,
        flags: [for (final f in (json['flags'] as List? ?? const [])) '$f'],
        error: json['error'] == null
            ? null
            : OpError.fromJson(Map<String, dynamic>.from(json['error'] as Map)),
        originalStatus: json['original_status'] as String?,
      );

  final String opId;

  /// applied | duplicate | rejected | conflict
  final String status;
  final String? serverId;
  final String? officialNumber;
  final List<String> flags;
  final OpError? error;
  final String? originalStatus;

  bool get isDone => status == 'applied' || status == 'duplicate';
}

class PushResponse {
  const PushResponse({
    required this.batchId,
    required this.results,
    this.deviceShortCode,
    this.serverTime,
  });

  factory PushResponse.fromJson(Map<String, dynamic> json) => PushResponse(
        batchId: '${json['batch_id']}',
        serverTime: DateTime.tryParse('${json['server_time']}'),
        deviceShortCode: json['device_short_code'] as String?,
        results: [
          for (final r in (json['results'] as List? ?? const []))
            OpResult.fromJson(Map<String, dynamic>.from(r as Map)),
        ],
      );

  final String batchId;
  final List<OpResult> results;
  final String? deviceShortCode;
  final DateTime? serverTime;
}

/// A customer payment taken on this device that the server accepted but
/// flagged. `GET /sync/flags` lists sales only, so these are remembered from
/// the push result.
class FlaggedPayment extends Equatable {
  const FlaggedPayment({
    required this.opId,
    required this.amount,
    required this.flags,
    this.customerName,
    this.takenAt,
    this.toSupplier = false,
    this.supplierName,
  });

  factory FlaggedPayment.fromJson(Map<String, dynamic> json) => FlaggedPayment(
        opId: '${json['op_id']}',
        amount: '${json['amount'] ?? '0'}',
        flags: [for (final f in (json['flags'] as List? ?? const [])) '$f'],
        customerName: json['customer_name'] as String?,
        takenAt: DateTime.tryParse('${json['taken_at']}'),
        toSupplier: json['to_supplier'] == true,
        supplierName: json['supplier_name'] as String?,
      );

  /// Money paid to a supplier, not received from a customer.
  final bool toSupplier;
  final String? supplierName;
  final String opId;
  final String amount;
  final List<String> flags;
  final String? customerName;
  final DateTime? takenAt;

  Map<String, dynamic> toJson() => {
        'op_id': opId,
        'amount': amount,
        'flags': flags,
        'customer_name': customerName,
        'taken_at': takenAt?.toUtc().toIso8601String(),
        if (toSupplier) 'to_supplier': true,
        if (supplierName != null) 'supplier_name': supplierName,
      };

  @override
  List<Object?> get props => [opId, amount, flags, toSupplier];
}

class FlaggedSale extends Equatable {
  const FlaggedSale({
    required this.id,
    required this.saleNumber,
    required this.flags,
    required this.totalAmount,
    required this.cashierName,
    this.clientReceiptNo,
    this.soldAt,
    this.status = '',
  });

  factory FlaggedSale.fromJson(Map<String, dynamic> json) => FlaggedSale(
        id: '${json['id']}',
        saleNumber: '${json['sale_number'] ?? ''}',
        clientReceiptNo: json['client_receipt_no'] as String?,
        flags: [for (final f in (json['flags'] as List? ?? const [])) '$f'],
        totalAmount: '${json['total_amount'] ?? '0'}',
        cashierName: '${json['cashier_name'] ?? ''}',
        soldAt: DateTime.tryParse('${json['sold_at']}'),
        status: '${json['status'] ?? ''}',
      );

  final String id;
  final String saleNumber;
  final String? clientReceiptNo;
  final List<String> flags;
  final String totalAmount;
  final String cashierName;
  final DateTime? soldAt;
  final String status;

  @override
  List<Object?> get props => [id, saleNumber, flags];
}

// ── whole-request errors ────────────────────────────────────────────────

class SyncApiException implements Exception {
  const SyncApiException(this.message, {this.code, this.statusCode});
  final String message;
  final String? code;
  final int? statusCode;

  @override
  String toString() => 'SyncApiException($statusCode $code: $message)';
}

/// 403 device_revoked.
class DeviceRevokedException extends SyncApiException {
  const DeviceRevokedException(String message)
      : super(message, code: 'device_revoked', statusCode: 403);
}

/// 413 batch_too_large.
class BatchTooLargeException extends SyncApiException {
  const BatchTooLargeException(String message)
      : super(message, code: 'batch_too_large', statusCode: 413);
}

/// 429.
class RateLimitedException extends SyncApiException {
  const RateLimitedException(this.retryAfter)
      : super('Too many requests', statusCode: 429);
  final Duration retryAfter;
}

/// 400 invalid_cursor.
class InvalidCursorException extends SyncApiException {
  const InvalidCursorException(String message)
      : super(message, code: 'invalid_cursor', statusCode: 400);
}

/// No answer from the server at all (offline, timeout, DNS ...).
class SyncUnreachableException extends SyncApiException {
  const SyncUnreachableException(String message) : super(message);
}

/// 5xx or any other unexpected answer: keep everything pending.
class SyncServerException extends SyncApiException {
  const SyncServerException(String message, {int? statusCode})
      : super(message, statusCode: statusCode);
}

/// Transport for the sync endpoints (the real one is [HttpSyncApi]).
abstract class SyncApi {
  Future<PullPage> pull({String? since, int limit = 500, String? branchId});

  Future<SnapshotPage> snapshot({String? pageToken, int limit = 500});

  Future<PushResponse> push({
    required String batchId,
    required List<Map<String, dynamic>> ops,
  });

  Future<List<FlaggedSale>> flags({String? flag, int skip = 0, int limit = 100});
}
