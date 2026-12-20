import 'payment_qr_data.dart';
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

class VerificationResult {
  const VerificationResult({
    required this.scannedData,
    required this.status,
    this.matchedRecipient,
    this.addressChanged = false,
    this.notices = const [],
  });

  final PaymentQrData scannedData;
  final VerificationStatus status;
  final TrustedRecipient? matchedRecipient;
  final bool addressChanged;
  final List<SecurityNotice> notices;

  bool get hasCriticalWarning =>
      status == VerificationStatus.ibanMismatchAlarm ||
      notices.any((n) => n.severity == SecurityNoticeSeverity.critical);
}
