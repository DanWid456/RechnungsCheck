import 'package:flutter_test/flutter_test.dart';
import 'package:rechnungs_check/models/payment_qr_data.dart';
import 'package:rechnungs_check/services/demo_qr_samples.dart';
import 'package:rechnungs_check/services/qr_bill_parser.dart';

void main() {
  group('QrBillParser', () {
    test('parses structured Swiss QR-Bill (SPC 0200, type S)', () {
      final res = QrBillParser.parse(DemoQrSamples.samples[0].payload);
      expect(res.isSuccess, isTrue);
      final data = res.data!;
      expect(data.format, PaymentQrFormat.swissQrBill);
      expect(data.creditorName, 'Swisscom (Schweiz) AG');
      expect(data.iban, 'CH9300762011623852957');
      expect(data.streetLine, 'Alte Tiefenaustrasse 6');
      expect(data.creditorPostalCode, '3048');
      expect(data.creditorCity, 'Worblaufen');
      expect(data.creditorCountry, 'CH');
      expect(data.amount, 89.90);
      expect(data.currency, 'CHF');
      expect(data.formattedAmount, 'CHF 89.90');
      expect(data.isIbanChecksumValid, isTrue);
    });

    test('parses combined Swiss QR-Bill (SPC 0200, type K) with open amount', () {
      const payload = 'SPC\n'
          '0200\n'
          '1\n'
          'CH4431999123000889012\n'
          'K\n'
          'Gemeinde Musterdorf\n'
          'Dorfplatz 1\n'
          '8000 Zürich\n'
          '\n'
          '\n'
          'CH\n'
          '\n\n\n\n\n\n\n'
          '\n'
          'CHF\n'
          '\n\n\n\n\n\n\n'
          'QRR\n'
          '210000000003139471430009017\n'
          'Steuerrechnung\n'
          'EPD';

      final res = QrBillParser.parse(payload);
      expect(res.isSuccess, isTrue);
      final data = res.data!;
      expect(data.isQrIban, isTrue);
      expect(data.creditorStreet, 'Dorfplatz 1');
      expect(data.creditorPostalCode, '8000');
      expect(data.creditorCity, 'Zürich');
      expect(data.amount, isNull);
      expect(data.formattedAmount, 'Offener Betrag (CHF)');
    });

    test('parses European SEPA GiroCode (BCD 002)', () {
      final res = QrBillParser.parse(DemoQrSamples.samples[3].payload);
      expect(res.isSuccess, isTrue);
      final data = res.data!;
      expect(data.format, PaymentQrFormat.sepaGiroCode);
      expect(data.creditorName, 'Stadtwerke Konstanz GmbH');
      expect(data.iban, 'DE89370400440532013000');
      expect(data.amount, 64.50);
      expect(data.currency, 'EUR');
      expect(data.bic, 'COBADEFFXXX');
      expect(data.isIbanChecksumValid, isTrue);
    });

    test('rejects regular website URL QR codes with helpful German hint', () {
      final res = QrBillParser.parse('https://www.example.ch');
      expect(res.isSuccess, isFalse);
      expect(res.errorMessage, contains('Internet-Link'));
    });
  });
}
