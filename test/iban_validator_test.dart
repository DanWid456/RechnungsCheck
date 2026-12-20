import 'package:flutter_test/flutter_test.dart';
import 'package:rechnungs_check/services/iban_validator.dart';

void main() {
  group('IbanValidator', () {
    test('accepts valid Swiss, QR-IBAN and German IBANs', () {
      expect(IbanValidator.isValid('CH93 0076 2011 6238 5295 7'), isTrue);
      expect(IbanValidator.isValid('CH44 3199 9123 0008 8901 2'), isTrue);
      expect(IbanValidator.isValid('CH58 0079 1123 0008 8901 2'), isTrue);
      expect(IbanValidator.isValid('DE89 3704 0044 0532 0130 00'), isTrue);
    });

    test('rejects invalid checksum or wrong length IBANs', () {
      expect(IbanValidator.isValid('CH93 0076 2011 6238 5295 8'), isFalse);
      expect(IbanValidator.isValid('CH930076201162385295'), isFalse);
      expect(IbanValidator.isValid('NOT-AN-IBAN'), isFalse);
    });

    test('formats IBAN in groups of 4 characters', () {
      expect(
        IbanValidator.format('ch9300762011623852957'),
        'CH93 0076 2011 6238 5295 7',
      );
    });

    test('detects Swiss QR-IBAN range 30000..31999', () {
      expect(IbanValidator.isSwissQrIban('CH4431999123000889012'), isTrue);
      expect(IbanValidator.isSwissQrIban('CH9300762011623852957'), isFalse);
      expect(IbanValidator.isSwissQrIban('DE89370400440532013000'), isFalse);
    });

    test('resolves known Swiss banks offline by IID', () {
      expect(
        IbanValidator.lookupSwissBankName('CH9300762011623852957'),
        'Appenzeller Kantonalbank',
      );
      expect(
        IbanValidator.lookupSwissBankName('CH5800791123000889012'),
        'Schweizer Bank',
      );
      expect(
        IbanValidator.lookupSwissBankName('DE89370400440532013000'),
        isNull,
      );
    });
  });
}
