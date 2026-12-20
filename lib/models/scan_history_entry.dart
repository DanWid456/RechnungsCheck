import 'verification_result.dart';

class ScanHistoryEntry {
  const ScanHistoryEntry({
    this.id,
    required this.recipientName,
    required this.iban,
    required this.formattedAmount,
    required this.status,
    required this.scannedAt,
    this.rawPayload = '',
    this.confirmedAt,
    this.reference = '',
    this.message = '',
  });

  final int? id;
  final String recipientName;
  final String iban;
  final String formattedAmount;
  final VerificationStatus status;
  final DateTime scannedAt;
  final String rawPayload;
  final DateTime? confirmedAt;
  final String reference;
  final String message;

  bool get canReopen => rawPayload.trim().isNotEmpty;
  bool get isConfirmed => confirmedAt != null;

  String get normalizedReference =>
      reference.replaceAll(RegExp(r'\s+'), '').toUpperCase();

  String get normalizedMessage =>
      message.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  ScanHistoryEntry copyWith({
    int? id,
    String? recipientName,
    String? iban,
    String? formattedAmount,
    VerificationStatus? status,
    DateTime? scannedAt,
    String? rawPayload,
    DateTime? confirmedAt,
    bool clearConfirmedAt = false,
    String? reference,
    String? message,
  }) {
    return ScanHistoryEntry(
      id: id ?? this.id,
      recipientName: recipientName ?? this.recipientName,
      iban: iban ?? this.iban,
      formattedAmount: formattedAmount ?? this.formattedAmount,
      status: status ?? this.status,
      scannedAt: scannedAt ?? this.scannedAt,
      rawPayload: rawPayload ?? this.rawPayload,
      confirmedAt:
          clearConfirmedAt ? null : (confirmedAt ?? this.confirmedAt),
      reference: reference ?? this.reference,
      message: message ?? this.message,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'recipient_name': recipientName,
      'iban': iban,
      'formatted_amount': formattedAmount,
      'status': status.name,
      'scanned_at': scannedAt.millisecondsSinceEpoch,
      'raw_payload': rawPayload,
      'confirmed_at': confirmedAt?.millisecondsSinceEpoch,
      'reference': reference,
      'message': message,
    };
  }

  factory ScanHistoryEntry.fromMap(Map<String, Object?> map) {
    final statusName = (map['status'] as String?) ?? '';
    final status = VerificationStatus.values.firstWhere(
      (v) => v.name == statusName,
      orElse: () => VerificationStatus.newRecipient,
    );
    final confirmedMs = map['confirmed_at'] as int?;
    return ScanHistoryEntry(
      id: map['id'] as int?,
      recipientName: (map['recipient_name'] as String?) ?? '',
      iban: (map['iban'] as String?) ?? '',
      formattedAmount: (map['formatted_amount'] as String?) ?? '',
      status: status,
      scannedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['scanned_at'] as int?) ?? 0,
      ),
      rawPayload: (map['raw_payload'] as String?) ?? '',
      confirmedAt: confirmedMs != null
          ? DateTime.fromMillisecondsSinceEpoch(confirmedMs)
          : null,
      reference: (map['reference'] as String?) ?? '',
      message: (map['message'] as String?) ?? '',
    );
  }
}
