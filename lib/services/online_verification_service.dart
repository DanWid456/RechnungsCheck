import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/online_check_result.dart';
import 'recipient_matcher.dart';

/// Optionale Online-Gegenprüfung von Name und Adresse über öffentliche Schweizer Register.
///
/// DATENSCHUTZ-GARANTIE:
/// Diese Klasse nimmt bewusst KEINE IBAN, KEINEN Betrag und KEINE Referenz entgegen.
/// Es werden ausschliesslich Empfängername und öffentliche Adressdaten abgefragt –
/// und nur dann, wenn der Benutzer aktiv auf «Online-Gegenprüfung starten» tippt.
class OnlineVerificationService {
  OnlineVerificationService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 8);

  Future<OnlineCheckResult> verifyNameAndAddress({
    required String creditorName,
    required String street,
    required String postalCode,
    required String city,
    required String country,
  }) async {
    final cleanCountry = country.trim().toUpperCase();
    final isSwiss = cleanCountry.isEmpty || cleanCountry == 'CH';

    if (!isSwiss) {
      return OnlineCheckResult(
        state: OnlineCheckState.partialOrUncertain,
        headline: 'Automatische Registerprüfung nur für die Schweiz (CH)',
        details:
            'Für Empfänger ausserhalb der Schweiz ($cleanCountry) steht die automatische '
            'Abfrage über geo.admin.ch und ZEFIX nicht zur Verfügung. '
            'Bitte prüfen Sie Firma und Adresse sorgfältig anhand des Briefkopfs.',
        checkedAt: DateTime.now(),
      );
    }

    try {
      final results = await Future.wait<Object?>([
        _checkSwissAddress(
          street: street,
          postalCode: postalCode,
          city: city,
        ),
        _checkZefixCompany(
          creditorName: creditorName,
          city: city,
        ),
      ]);

      final addressFinding = results[0] as AddressCheckFinding?;
      final companyFinding = results[1] as CompanyCheckFinding?;

      return _combineFindings(
        addressFinding: addressFinding,
        companyFinding: companyFinding,
      );
    } on SocketException {
      return OnlineCheckResult(
        state: OnlineCheckState.error,
        headline: 'Keine Internetverbindung',
        details:
            'Die Online-Gegenprüfung konnte nicht durchgeführt werden. '
            'Sie können die Rechnung weiterhin vollständig offline prüfen.',
        checkedAt: DateTime.now(),
      );
    } on TimeoutException {
      return OnlineCheckResult(
        state: OnlineCheckState.error,
        headline: 'Zeitüberschreitung bei der Abfrage',
        details:
            'Die öffentlichen Register antworten momentan zu langsam. '
            'Bitte versuchen Sie es später erneut oder prüfen Sie anhand des Briefkopfs.',
        checkedAt: DateTime.now(),
      );
    } catch (_) {
      return OnlineCheckResult(
        state: OnlineCheckState.error,
        headline: 'Online-Gegenprüfung momentan nicht möglich',
        details:
            'Es ist ein technischer Fehler aufgetreten. Ihre Daten bleiben lokal und geschützt.',
        checkedAt: DateTime.now(),
      );
    }
  }

  /// Prüft die Adresse im amtlichen Schweizer Gebäude- und Wohnungsregister (swisstopo / geo.admin.ch).
  Future<AddressCheckFinding?> _checkSwissAddress({
    required String street,
    required String postalCode,
    required String city,
  }) async {
    final query = [street.trim(), postalCode.trim(), city.trim()]
        .where((s) => s.isNotEmpty)
        .join(' ');
    if (query.isEmpty) {
      return const AddressCheckFinding(
        existsInRegister: false,
        summary: 'Im QR-Code ist keine prüfbare Schweizer Adresse enthalten.',
      );
    }

    final uri = Uri.https(
      'api3.geo.admin.ch',
      '/rest/services/api/SearchServer',
      {
        'searchText': query,
        'type': 'locations',
        'origins': 'address',
        'limit': '5',
      },
    );

    final response = await _client.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      return const AddressCheckFinding(
        existsInRegister: false,
        summary: 'Adressregister (geo.admin.ch) derzeit nicht erreichbar.',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final list = (decoded['results'] as List<dynamic>?) ?? const [];

    if (list.isEmpty) {
      return AddressCheckFinding(
        existsInRegister: false,
        summary:
            'Adresse «$query» wurde im amtlichen Schweizer Adressregister (geo.admin.ch) nicht gefunden.',
      );
    }

    final normPostal = postalCode.trim();
    final normCity = RecipientMatcher.normalizeName(city);
    final normStreet = RecipientMatcher.normalizeName(street);

    for (final item in list) {
      final attrs =
          (item as Map<String, dynamic>)['attrs'] as Map<String, dynamic>?;
      final rawLabel = (attrs?['label'] as String?) ?? '';
      final cleanLabel = rawLabel.replaceAll(RegExp(r'<[^>]*>'), '');
      final normLabel = RecipientMatcher.normalizeName(cleanLabel);

      final postalOk = normPostal.isEmpty || cleanLabel.contains(normPostal);
      final cityOk = normCity.isEmpty || normLabel.contains(normCity);
      final streetFirstWord = normStreet.split(' ').first;
      final streetOk =
          streetFirstWord.length < 3 || normLabel.contains(streetFirstWord);

      if (postalOk && cityOk && streetOk) {
        return AddressCheckFinding(
          existsInRegister: true,
          matchedLabel: cleanLabel,
          summary:
              'Adresse im amtlichen Schweizer Adressregister bestätigt: $cleanLabel',
        );
      }
    }

    final firstAttrs =
        (list.first as Map<String, dynamic>)['attrs'] as Map<String, dynamic>?;
    final firstLabel = ((firstAttrs?['label'] as String?) ?? '')
        .replaceAll(RegExp(r'<[^>]*>'), '');

    return AddressCheckFinding(
      existsInRegister: false,
      matchedLabel: firstLabel.isEmpty ? null : firstLabel,
      summary:
          'Adresse weicht vom amtlichen Register ab (nächster Treffer: $firstLabel).',
    );
  }

  /// Prüft Firmennamen im Schweizer Handelsregister (ZEFIX).
  Future<CompanyCheckFinding?> _checkZefixCompany({
    required String creditorName,
    required String city,
  }) async {
    final cleanName = creditorName.trim();
    if (cleanName.isEmpty) return null;

    final uri = Uri.https('www.zefix.ch', '/ZefixREST/api/v1/firm/search.json');
    try {
      final response = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'name': cleanName,
              'activeOnly': false,
              'maxEntries': 10,
            }),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        return const CompanyCheckFinding(
          foundInRegister: false,
          isActive: false,
          cityMatches: false,
          summary:
              'Handelsregister (ZEFIX) konnte nicht direkt abgefragt werden. Nutzen Sie bei Bedarf den Link unten.',
        );
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final firms = (decoded['list'] as List<dynamic>?) ?? const [];

      if (firms.isEmpty) {
        return const CompanyCheckFinding(
          foundInRegister: false,
          isActive: false,
          cityMatches: false,
          summary:
              'Kein direkter Eintrag im Handelsregister (ZEFIX) gefunden. '
              'Hinweis: Privatpersonen, Vereine, Gemeinden oder Behörden stehen oft nicht im Handelsregister.',
        );
      }

      Map<String, dynamic>? bestMatch;
      for (final item in firms) {
        final firm = item as Map<String, dynamic>;
        final name = (firm['name'] as String?) ?? '';
        if (RecipientMatcher.namesLikelyMatch(cleanName, name)) {
          bestMatch = firm;
          break;
        }
      }
      bestMatch ??= firms.first as Map<String, dynamic>;

      final officialName = (bestMatch['name'] as String?) ?? '';
      final status = ((bestMatch['status'] as String?) ?? '').toUpperCase();
      final seat = (bestMatch['legalSeat'] as String?) ?? '';
      final uid = (bestMatch['uid'] as String?) ?? '';

      final isActive = status == 'ACTIVE' || status.isEmpty;
      final isCancelled =
          status.contains('CANCELLED') || status.contains('LIQUID');
      final normCity = RecipientMatcher.normalizeName(city);
      final normSeat = RecipientMatcher.normalizeName(seat);
      final cityMatches = normCity.isEmpty ||
          normSeat.isEmpty ||
          normCity.contains(normSeat) ||
          normSeat.contains(normCity);

      final nameClose =
          RecipientMatcher.namesLikelyMatch(cleanName, officialName);

      if (!nameClose) {
        return CompanyCheckFinding(
          foundInRegister: false,
          isActive: isActive,
          cityMatches: false,
          officialName: officialName,
          officialSeat: seat,
          uid: uid,
          statusText: status,
          summary:
              'Kein genau passender Handelsregister-Eintrag (ähnlichster Treffer: $officialName, Sitz $seat).',
        );
      }

      if (isCancelled) {
        return CompanyCheckFinding(
          foundInRegister: true,
          isActive: false,
          cityMatches: cityMatches,
          officialName: officialName,
          officialSeat: seat,
          uid: uid,
          statusText: 'Gelöscht / in Liquidation',
          summary:
              'ACHTUNG: «$officialName» (Sitz: $seat) ist im Handelsregister als GELÖSCHT oder in Liquidation eingetragen!',
        );
      }

      final seatNote = cityMatches
          ? 'Sitz stimmt mit Ort überein ($seat).'
          : 'Eingetragener Firmensitz: $seat (Rechnung zeigt: $city – bei Filialen/Postfach möglich).';

      return CompanyCheckFinding(
        foundInRegister: true,
        isActive: true,
        cityMatches: cityMatches,
        officialName: officialName,
        officialSeat: seat,
        uid: uid,
        statusText: 'Aktiv im Handelsregister',
        summary: 'Firma «$officialName» ist aktiv im Schweizer Handelsregister. $seatNote',
      );
    } catch (_) {
      return const CompanyCheckFinding(
        foundInRegister: false,
        isActive: false,
        cityMatches: false,
        summary:
            'Handelsregister (ZEFIX) antwortet derzeit nicht direkt. Über den Button unten können Sie ZEFIX im Browser öffnen.',
      );
    }
  }

  OnlineCheckResult _combineFindings({
    required AddressCheckFinding? addressFinding,
    required CompanyCheckFinding? companyFinding,
  }) {
    final now = DateTime.now();

    // Wenn Firma im Handelsregister gelöscht/in Liquidation ist -> klare Warnung!
    if (companyFinding != null &&
        companyFinding.foundInRegister &&
        !companyFinding.isActive) {
      return OnlineCheckResult(
        state: OnlineCheckState.warning,
        headline: 'Warnung aus dem Handelsregister!',
        details:
            'Die Firma ist im Schweizer Handelsregister nicht mehr aktiv. '
            'Bezahlen Sie diese Rechnung nicht ungeprüft.',
        addressFinding: addressFinding,
        companyFinding: companyFinding,
        checkedAt: now,
      );
    }

    final addressOk = addressFinding?.existsInRegister ?? false;
    final companyOk =
        (companyFinding?.foundInRegister ?? false) && companyFinding!.isActive;

    if (addressOk && companyOk) {
      return OnlineCheckResult(
        state: OnlineCheckState.verified,
        headline: 'Name & Adresse plausibel bestätigt',
        details:
            'Sowohl die Adresse (geo.admin.ch) als auch der Firmenname (ZEFIX) '
            'wurden in offiziellen Schweizer Registern gefunden. '
            'Wichtig: Vergleichen Sie trotzdem immer die IBAN mit dem Briefkopf!',
        addressFinding: addressFinding,
        companyFinding: companyFinding,
        checkedAt: now,
      );
    }

    if (addressOk || companyOk) {
      return OnlineCheckResult(
        state: OnlineCheckState.partialOrUncertain,
        headline: 'Teilweise bestätigt – bitte Briefkopf vergleichen',
        details:
            'Ein Teil der Angaben wurde in offiziellen Registern gefunden. '
            'Prüfen Sie die Details unten und vergleichen Sie die Daten mit Ihrer Papierrechnung.',
        addressFinding: addressFinding,
        companyFinding: companyFinding,
        checkedAt: now,
      );
    }

    return OnlineCheckResult(
      state: OnlineCheckState.warning,
      headline: 'Angaben konnten online nicht bestätigt werden',
      details:
          'Weder Adresse noch Firmenname konnten eindeutig in den Schweizer Registern bestätigt werden. '
          'Bitte prüfen Sie die Rechnung besonders sorgfältig (bei Privatpersonen oder Postfächern normal).',
      addressFinding: addressFinding,
      companyFinding: companyFinding,
      checkedAt: now,
    );
  }
}
