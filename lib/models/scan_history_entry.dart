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
  });

  final int? id;
  final String recipientName;
  final String iban;
  final String formattedAmount;
  final VerificationStatus status;
  final DateTime scannedAt;
  final String rawPayload;

  bool get canReopen => rawPayload.trim().isNotEmpty;

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'recipient_name': recipientName,
      'iban': iban,
      'formatted_amount': formattedAmount,
      'status': status.name,
      'scanned_at': scannedAt.millisecondsSinceEpoch,
      'raw_payload': rawPayload,
    };
  }

  factory ScanHistoryEntry.fromMap(Map<String, Object?> map) {
    final statusName = (map['status'] as String?) ?? '';
    final status = VerificationStatus.values.firstWhere(
      (v) => v.name == statusName,
      orElse: () => VerificationStatus.newRecipient,
    );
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
    );
  }
}
