import 'payment_qr_data.dart';
import 'scan_history_entry.dart';
import 'trusted_recipient.dart';

enum VerificationStatus {
  /// IBAN und Empfängername stimmen mit einem gespeicherten Empfänger überein.
  verifiedMatch,

  /// KRITISCHER ALARM: Firma ist bekannt, aber die IBAN wurde geändert!
  ibanMismatchAlarm,

  /// WARNUNG: IBAN ist bekannt, aber der Empfängername weicht deutlich ab.
  nameMismatchWarning,

  /// Neuer, noch nicht gespeicherter Empfänger.
  newRecipient,
}

enum SecurityNoticeSeverity {
  critical,
  warning,
  info,
}

class SecurityNotice {
  const SecurityNotice({
    required this.severity,
    required this.title,
    required this.description,
  });

  final SecurityNoticeSeverity severity;
  final String title;
  final String description;
}

enum DuplicateBillMatchType {
  /// Exakter Treffer (gleiche IBAN + gleiche Referenznummer) -> Rot/Hellrot.
  exactSameBill,

  /// Rechnung ohne Referenznummer mit gleicher IBAN, Betrag & Mitteilung
  /// innert der letzten 25 Tage -> Gelb/Hellgelb.
  possibleRecentDuplicate,
}

class DuplicateBillInfo {
  const DuplicateBillInfo({
    required this.type,
    required this.previousEntry,
  });

  final DuplicateBillMatchType type;
  final ScanHistoryEntry previousEntry;

  DateTime get previousDate =>
      previousEntry.confirmedAt ?? previousEntry.scannedAt;
}

class VerificationResult {
  const VerificationResult({
    required this.scannedData,
    required this.status,
    this.matchedRecipient,
    this.addressChanged = false,
    this.notices = const [],
    this.duplicateBill,
    this.historyEntryId,
    this.isViewingConfirmedEntry = false,
    this.viewingConfirmedAt,
  });

  final PaymentQrData scannedData;
  final VerificationStatus status;
  final TrustedRecipient? matchedRecipient;
  final bool addressChanged;
  final List<SecurityNotice> notices;
  final DuplicateBillInfo? duplicateBill;
  final int? historyEntryId;
  final bool isViewingConfirmedEntry;
  final DateTime? viewingConfirmedAt;

  bool get isExactDuplicate =>
      duplicateBill?.type == DuplicateBillMatchType.exactSameBill;

  bool get isPossibleRecentDuplicate =>
      duplicateBill?.type == DuplicateBillMatchType.possibleRecentDuplicate;

  bool get hasCriticalWarning =>
      status == VerificationStatus.ibanMismatchAlarm ||
      isExactDuplicate ||
      notices.any((n) => n.severity == SecurityNoticeSeverity.critical);

  VerificationResult copyWith({
    PaymentQrData? scannedData,
    VerificationStatus? status,
    TrustedRecipient? matchedRecipient,
    bool? addressChanged,
    List<SecurityNotice>? notices,
    DuplicateBillInfo? duplicateBill,
    int? historyEntryId,
    bool? isViewingConfirmedEntry,
    DateTime? viewingConfirmedAt,
  }) {
    return VerificationResult(
      scannedData: scannedData ?? this.scannedData,
      status: status ?? this.status,
      matchedRecipient: matchedRecipient ?? this.matchedRecipient,
      addressChanged: addressChanged ?? this.addressChanged,
      notices: notices ?? this.notices,
      duplicateBill: duplicateBill ?? this.duplicateBill,
      historyEntryId: historyEntryId ?? this.historyEntryId,
      isViewingConfirmedEntry:
          isViewingConfirmedEntry ?? this.isViewingConfirmedEntry,
      viewingConfirmedAt: viewingConfirmedAt ?? this.viewingConfirmedAt,
    );
  }
}
