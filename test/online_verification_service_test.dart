import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rechnungs_check/models/online_check_result.dart';
import 'package:rechnungs_check/services/online_verification_service.dart';

void main() {
  group('OnlineVerificationService', () {
    test('recognizes active Swiss company (EXISTIEREND) and loads detail address',
        () async {
      final client = MockClient((request) async {
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/search.json')) {
          return http.Response(
            jsonEncode({
              'list': [
                {
                  'name': 'Swisscom (Schweiz) AG',
                  'ehraid': 123456,
                  'uid': 'CHE101654423',
                  'uidFormatted': 'CHE-101.654.423',
                  'legalSeat': 'Ittigen',
                  'status': 'EXISTIEREND',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/123456.json')) {
          return http.Response(
            jsonEncode({
              'name': 'Swisscom (Schweiz) AG',
              'ehraid': 123456,
              'uidFormatted': 'CHE-101.654.423',
              'legalSeat': 'Ittigen',
              'status': 'EXISTIEREND',
              'address': {
                'street': 'Alte Tiefenaustrasse',
                'houseNumber': '6',
                'poBox': '',
                'swissZipCode': '3048',
                'town': 'Worblaufen',
                'country': 'CH',
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'api3.geo.admin.ch') {
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'attrs': {
                    'label': 'Alte Tiefenaustrasse 6 <b>3048 Worblaufen</b>',
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('Not found', 404);
      });

      final service = OnlineVerificationService(client: client);
      final result = await service.verifyNameAndAddress(
        creditorName: 'Swisscom (Schweiz) AG',
        street: 'Alte Tiefenaustr. 6',
        postalCode: '3048',
        city: 'Worblaufen',
        country: 'CH',
      );

      expect(result.state, OnlineCheckState.verified);
      expect(result.companyFinding?.foundInRegister, isTrue);
      expect(result.companyFinding?.isActive, isTrue);
      expect(result.companyFinding?.isInactiveWarning, isFalse);
      expect(
        result.companyFinding?.registeredAddress,
        'Alte Tiefenaustrasse 6, 3048 Worblaufen',
      );
      expect(result.addressFinding?.existsInRegister, isTrue);
      expect(result.addressFinding?.returnedLabels, isNotEmpty);
    });

    test('handles Postfach addresses gracefully without false negative',
        () async {
      final client = MockClient((request) async {
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/search.json')) {
          return http.Response(
            jsonEncode({
              'list': [
                {
                  'name': 'PostFinance AG',
                  'ehraid': 777,
                  'uidFormatted': 'CHE-114.583.749',
                  'legalSeat': 'Bern',
                  'status': 'EXISTIEREND',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/777.json')) {
          return http.Response(
            jsonEncode({
              'name': 'PostFinance AG',
              'uidFormatted': 'CHE-114.583.749',
              'legalSeat': 'Bern',
              'status': 'EXISTIEREND',
              'address': {
                'street': 'Mingerstrasse',
                'houseNumber': '20',
                'swissZipCode': '3030',
                'town': 'Bern',
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'api3.geo.admin.ch') {
          final q = request.url.queryParameters['searchText'] ?? '';
          if (q.contains('3030')) {
            // Postfach-PLZ liefert bei zipcode oft 0 Treffer -> Fallback auf Stadt
            return http.Response(jsonEncode({'results': []}), 200);
          }
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'attrs': {'label': 'Bern (BE)'},
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('Not found', 404);
      });

      final service = OnlineVerificationService(client: client);
      final result = await service.verifyNameAndAddress(
        creditorName: 'PostFinance AG',
        street: 'Postfach',
        postalCode: '3030',
        city: 'Bern',
        country: 'CH',
      );

      expect(result.state, OnlineCheckState.verified);
      expect(result.addressFinding?.isPostfach, isTrue);
      expect(result.addressFinding?.plzOrCityVerified, isTrue);
      expect(result.addressFinding?.returnedLabels, contains('Bern (BE)'));
    });

    test('warns when ZEFIX company is GELOESCHT', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/search.json')) {
          return http.Response(
            jsonEncode({
              'list': [
                {
                  'name': 'Muster Firma AG',
                  'ehraid': 999,
                  'uidFormatted': 'CHE-111.222.333',
                  'legalSeat': 'Zürich',
                  'status': 'GELOESCHT',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/999.json')) {
          return http.Response(jsonEncode({}), 200);
        }
        return http.Response(jsonEncode({'results': []}), 200);
      });

      final service = OnlineVerificationService(client: client);
      final result = await service.verifyNameAndAddress(
        creditorName: 'Muster Firma AG',
        street: 'Bahnhofstrasse 1',
        postalCode: '8001',
        city: 'Zürich',
        country: 'CH',
      );

      expect(result.state, OnlineCheckState.warning);
      expect(result.companyFinding?.isInactiveWarning, isTrue);
      expect(result.companyFinding?.statusText, 'Gelöscht');
    });

    test('normalizes Swiss street abbreviations', () {
      expect(
        OnlineVerificationService.normalizeSwissStreet('Bahnhofstr. 12'),
        'Bahnhofstrasse 12',
      );
      expect(
        OnlineVerificationService.normalizeSwissStreet('Bundespl. 1'),
        'Bundesplatz 1',
      );
    });

    test(
        'matches building address when invoice uses Swiss Postfach/Grosskunden PLZ (e.g. CSS 6002 vs 6005 Luzern)',
        () async {
      final client = MockClient((request) async {
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/search.json')) {
          return http.Response(
            jsonEncode({
              'list': [
                {
                  'name': 'CSS Kranken-Versicherung AG',
                  'ehraid': 709967,
                  'uidFormatted': 'CHE-110.130.047',
                  'legalSeat': 'Luzern',
                  'status': 'EXISTIEREND',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/709967.json')) {
          return http.Response(
            jsonEncode({
              'name': 'CSS Kranken-Versicherung AG',
              'ehraid': 709967,
              'uidFormatted': 'CHE-110.130.047',
              'legalSeat': 'Luzern',
              'status': 'EXISTIEREND',
              'address': {
                'street': 'Tribschenstrasse',
                'houseNumber': '21',
                'poBox': '',
                'swissZipCode': '6005',
                'town': 'Luzern',
                'country': 'CH',
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'api3.geo.admin.ch') {
          // Exakte Live-Antwort von geo.admin.ch auf "Tribschenstrasse 21 6002 Luzern":
          return http.Response(
            jsonEncode({
              'fuzzy': 'true',
              'results': [
                {
                  'attrs': {
                    'label': 'Tribschenstrasse 21 <b>6005 Luzern</b>',
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('Not found', 404);
      });

      final service = OnlineVerificationService(client: client);
      final result = await service.verifyNameAndAddress(
        creditorName: 'CSS Kranken-Versicherung AG',
        street: 'Tribschenstrasse 21, Postfach 2568',
        postalCode: '6002',
        city: 'Luzern',
        country: 'CH',
      );

      expect(result.state, OnlineCheckState.verified);
      expect(result.addressFinding?.existsInRegister, isTrue);
      expect(result.addressFinding?.summary, contains('6002'));
      expect(result.addressFinding?.summary, contains('6005'));
      expect(result.companyFinding?.foundInRegister, isTrue);
      expect(result.companyFinding?.addressMatches, isTrue);
    });

    test(
        'treats ZEFIX HTTP 400 API.ZFR.SEARCH.NORESULT as 0 hits and falls back to brand word',
        () async {
      final client = MockClient((request) async {
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/search.json')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final name = body['name'] as String;
          if (name == 'CSS') {
            return http.Response(
              jsonEncode({
                'list': [
                  {
                    'name': 'CSS Holding AG',
                    'ehraid': 747329,
                    'uidFormatted': 'CHE-105.000.001',
                    'legalSeat': 'Luzern',
                    'status': 'EXISTIEREND',
                  },
                  {
                    'name': 'CSS Kranken-Versicherung AG',
                    'ehraid': 709967,
                    'uidFormatted': 'CHE-110.130.047',
                    'legalSeat': 'Luzern',
                    'status': 'EXISTIEREND',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          // Live-Verhalten von ZEFIX bei fehlendem Bindestrich: HTTP 400 + NORESULT
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'API.ZFR.SEARCH.NORESULT',
                'title': 'API.SEARCH.TITLE.NORESULT',
              },
            }),
            400,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'www.zefix.ch' &&
            request.url.path.endsWith('/709967.json')) {
          return http.Response(
            jsonEncode({
              'name': 'CSS Kranken-Versicherung AG',
              'ehraid': 709967,
              'uidFormatted': 'CHE-110.130.047',
              'legalSeat': 'Luzern',
              'status': 'EXISTIEREND',
              'address': {
                'street': 'Tribschenstrasse',
                'houseNumber': '21',
                'swissZipCode': '6005',
                'town': 'Luzern',
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'api3.geo.admin.ch') {
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'attrs': {'label': 'Tribschenstrasse 21 <b>6005 Luzern</b>'},
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('Not found', 404);
      });

      final service = OnlineVerificationService(client: client);
      final result = await service.verifyNameAndAddress(
        creditorName: 'CSS Krankenversicherung AG',
        street: 'Tribschenstrasse 21',
        postalCode: '6002',
        city: 'Luzern',
        country: 'CH',
      );

      expect(result.state, OnlineCheckState.verified);
      expect(result.companyFinding?.foundInRegister, isTrue);
      expect(result.companyFinding?.errorDetail, isNull);
      expect(
        result.companyFinding?.matchedCandidate?.name,
        'CSS Kranken-Versicherung AG',
      );
      expect(result.addressFinding?.existsInRegister, isTrue);
    });
  });
}
