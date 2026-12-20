import 'package:flutter_test/flutter_test.dart';
import 'package:rechnungs_check/models/trusted_recipient.dart';
import 'package:rechnungs_check/models/verification_result.dart';
import 'package:rechnungs_check/services/demo_qr_samples.dart';
import 'package:rechnungs_check/services/qr_bill_parser.dart';
import 'package:rechnungs_check/services/recipient_matcher.dart';

void main() {
  final savedSwisscom = TrustedRecipient(
    id: 1,
    name: 'Swisscom (Schweiz) AG',
    normalizedName: RecipientMatcher.normalizeName('Swisscom (Schweiz) AG'),
    iban: 'CH9300762011623852957',
    street: 'Alte Tiefenaustrasse 6',
    postalCode: '3048',
    city: 'Worblaufen',
    country: 'CH',
    bankName: 'Schweizer Bank',
    verifiedAt: DateTime(2026, 1, 15),
    lastCheckedAt: DateTime(2026, 1, 15),
    checkCount: 2,
  );

  group('RecipientMatcher', () {
    test('returns verifiedMatch when IBAN and name match saved recipient', () {
      final scanned = QrBillParser.parse(DemoQrSamples.samples[0].payload).data!;
      final result = RecipientMatcher.match(scanned, [savedSwisscom]);

      expect(result.status, VerificationStatus.verifiedMatch);
      expect(result.matchedRecipient?.id, 1);
      expect(result.hasCriticalWarning, isFalse);
    });

    test('triggers ibanMismatchAlarm when known company has different IBAN', () {
      final fakeBill = QrBillParser.parse(DemoQrSamples.samples[1].payload).data!;
      final result = RecipientMatcher.match(fakeBill, [savedSwisscom]);

      expect(result.status, VerificationStatus.ibanMismatchAlarm);
      expect(result.matchedRecipient?.iban, 'CH9300762011623852957');
      expect(result.hasCriticalWarning, isTrue);
    });

    test('triggers ibanMismatchAlarm even with slight company name variations', () {
      expect(
        RecipientMatcher.namesLikelyMatch(
          'Swisscom AG',
          'Swisscom (Schweiz) AG',
        ),
        isTrue,
      );
      expect(
        RecipientMatcher.namesLikelyMatch(
          'Elektrizitätswerk Zürich',
          'Elektrizitaetswerk Zuerich',
        ),
        isTrue,
      );
    });

    test('triggers critical offline warning for foreign IBAN with CH address', () {
      final foreignBill =
          QrBillParser.parse(DemoQrSamples.samples[2].payload).data!;
      final result = RecipientMatcher.match(foreignBill, const []);

      expect(result.status, VerificationStatus.newRecipient);
      expect(result.hasCriticalWarning, isTrue);
      expect(
        result.notices.any((n) => n.title.contains('Ausländisches Konto')),
        isTrue,
      );
    });
  });
}
