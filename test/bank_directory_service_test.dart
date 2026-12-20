import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rechnungs_check/models/bank_info.dart';
import 'package:rechnungs_check/services/bank_directory_service.dart';
import 'package:rechnungs_check/services/iban_validator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BankDirectoryService (Offline Asset + Anonymous Online)', () {
    test('loads real bundled bank_directory.json.gz and resolves CH, LI, AT, DE, LT, BE',
        () async {
      final service = BankDirectoryService();
      await service.ensureLoaded();

      // 1. Schweizer QR-IBAN (PostFinance QR-IID 30000) inkl. Strasse, PLZ, Ort, BIC
      final chQr = service.lookupOffline('CH58 3000 0001 1234 5678 9');
      expect(chQr.source, BankInfoSource.offlineDirectory);
      expect(chQr.isQrIban, isTrue);
      expect(chQr.name, contains('PostFinance'));
      expect(chQr.postalCode, '3030');
      expect(chQr.city, 'Bern');
      expect(chQr.street, isNotEmpty);
      expect(chQr.bic, 'POFICHBEXXX');

      // 2. Liechtenstein (LLB IID 08800)
      final li = service.lookupOffline('LI21 0880 0552 6395 6789 0');
      expect(li.source, BankInfoSource.offlineDirectory);
      expect(li.name, contains('Liechtensteinische Landesbank'));
      expect(li.city, 'Vaduz');
      expect(li.street, isNotEmpty);

      // 3. Österreich (OeNB BLZ 34000) inkl. Adresse
      final at = service.lookupOffline('AT61 3400 0000 0123 4567');
      expect(at.source, BankInfoSource.offlineDirectory);
      expect(at.name, contains('Raiffeisenlandesbank'));
      expect(at.postalCode, '4020');
      expect(at.city, 'Linz');
      expect(at.street, isNotEmpty);

      // 4. Deutschland (Commerzbank BLZ 37040044)
      final de = service.lookupOffline('DE89 3704 0044 0532 0130 00');
      expect(de.source, BankInfoSource.offlineDirectory);
      expect(de.name, contains('Commerzbank'));
      expect(de.bic, startsWith('COBADE'));

      // 5. Litauen Revolut (Cross-Border Fintech Flag + Vilnius)
      final lt = service.lookupOffline('LT12 3250 0987 6543 2109');
      expect(lt.source, BankInfoSource.offlineDirectory);
      expect(lt.name, contains('Revolut'));
      expect(lt.city, 'Vilnius');
      expect(lt.isCrossBorderFintech, isTrue);

      // 6. Belgien Wise Europe (Cross-Border Fintech Flag + Brüssel)
      final be = service.lookupOffline('BE68 9670 1234 5678');
      expect(be.source, BankInfoSource.offlineDirectory);
      expect(be.name, contains('Wise'));
      expect(be.city, 'Brüssel');
      expect(be.isCrossBorderFintech, isTrue);
    });

    test('extracts ISO-13616 bank codes accurately including IT ABI after CIN', () {
      expect(
        BankDirectoryService.extractBankCode('CH9300762011623852957'),
        '00762',
      );
      expect(
        BankDirectoryService.extractBankCode('DE89370400440532013000'),
        '37040044',
      );
      expect(
        BankDirectoryService.extractBankCode('IT60X0542811101000000123456'),
        '05428',
      );
      expect(
        BankDirectoryService.extractBankCode('NL91ABNA0417164300'),
        'ABNA',
      );
    });

    test('anonymizes account number completely while preserving valid Mod-97 IBAN',
        () {
      const realIban = 'DE89370400440532013000';
      final anon = BankDirectoryService.buildAnonymizedIbanForBankLookup(realIban);
      expect(anon, isNotNull);
      // Kontonummer "0532013000" darf NICHT mehr vorkommen, nur noch Nullen!
      expect(anon!.endsWith('0000000000'), isTrue);
      expect(anon.contains('532013'), isFalse);
      // Bankcode bleibt erhalten und Prüfziffer ist gültig!
      expect(anon.substring(4, 12), '37040044');
      expect(IbanValidator.isValid(anon), isTrue);
    });

    test('online anonymous fallback sends masked IBAN and enriches ZIP & city',
        () async {
      String? requestedPath;
      final client = MockClient((request) async {
        requestedPath = request.url.path;
        return http.Response(
          jsonEncode({
            'valid': true,
            'bankData': {
              'bankCode': '37040044',
              'name': 'Commerzbank',
              'zip': '50447',
              'city': 'Köln',
              'bic': 'COBADEFFXXX',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = BankDirectoryService(client: client);
      service.loadFromMap({
        'DE': {
          '37040044': ['Commerzbank', '', '', '', 'COBADEFFXXX'],
        },
      });

      final res = await service.lookupOnlineAnonymous('DE89370400440532013000');
      expect(res.error, isNull);
      expect(res.bankInfo, isNotNull);
      expect(requestedPath, isNotNull);
      // Datenschutz-Prüfung: Echte Kontonummer wurde NIE übertragen!
      expect(requestedPath!.contains('0532013000'), isFalse);
      expect(requestedPath!.contains('370400440000000000'), isTrue);
      expect(res.bankInfo!.postalCode, '50447');
      expect(res.bankInfo!.city, 'Köln');
      expect(res.bankInfo!.formattedAddress, '50447 Köln');
      expect(res.bankInfo!.source, BankInfoSource.onlineAnonymous);
    });
  });
}
