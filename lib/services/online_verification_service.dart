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
/// und nur dann, wenn der Benutzer aktiv auf «Online-Gegenprüfung» tippt.
class OnlineVerificationService {
  OnlineVerificationService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 10);

  static const Map<String, String> _defaultHeaders = {
    'Accept': 'application/json',
    'User-Agent': 'RechnungsCheck/1.0 (Android; Flutter)',
  };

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
            'Abfrage über ZEFIX und geo.admin.ch nicht zur Verfügung. '
            'Bitte prüfen Sie Firma und Adresse sorgfältig anhand des Briefkopfs.',
        checkedAt: DateTime.now(),
      );
    }

    try {
      final results = await Future.wait<Object?>([
        _checkZefixCompany(
          creditorName: creditorName,
          street: street,
          postalCode: postalCode,
          city: city,
        ),
        _checkSwissAddress(
          street: street,
          postalCode: postalCode,
          city: city,
        ),
      ]);

      final companyFinding = results[0] as CompanyCheckFinding?;
      final addressFinding = results[1] as AddressCheckFinding?;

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
    } catch (e) {
      return OnlineCheckResult(
        state: OnlineCheckState.error,
        headline: 'Online-Gegenprüfung momentan nicht möglich',
        details:
            'Technischer Fehler bei der Abfrage ($e). Ihre Daten bleiben lokal und geschützt.',
        checkedAt: DateTime.now(),
      );
    }
  }

  /// Normalisiert typische Schweizer Strassenabkürzungen für Suche und Vergleich.
  static String normalizeSwissStreet(String raw) {
    var s = raw.trim();
    s = s.replaceAllMapped(
      RegExp(r'([A-Za-zÄÖÜäöü]+)str\.(?=\s|$|\d)', caseSensitive: false),
      (m) => '${m.group(1)}strasse',
    );
    s = s.replaceAllMapped(
      RegExp(r'\bstr\.(?=\s|$|\d)', caseSensitive: false),
      (_) => 'strasse',
    );
    s = s.replaceAllMapped(
      RegExp(r'([A-Za-zÄÖÜäöü]+)pl\.(?=\s|$|\d)', caseSensitive: false),
      (m) => '${m.group(1)}platz',
    );
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool isPostfachAddress(String street) {
    final lower = street.toLowerCase();
    return lower.contains('postfach') ||
        lower.contains('case postale') ||
        lower.contains('casella postale') ||
        lower.contains('p.o. box') ||
        lower.contains('po box');
  }

  /// Prüft die Adresse im amtlichen Schweizer Adressregister (swisstopo / geo.admin.ch)
  /// und zeigt transparent Suchbegriff und gefundene Register-Einträge an.
  Future<AddressCheckFinding?> _checkSwissAddress({
    required String street,
    required String postalCode,
    required String city,
  }) async {
    final trimmedStreet = street.trim();
    final trimmedPostal = postalCode.trim();
    final trimmedCity = city.trim();

    final postfach = isPostfachAddress(trimmedStreet);

    // Bei Postfach-Adressen (oder fehlender Strasse): Gebäude-Adressverzeichnis kennt keine Postfächer!
    // Statt falsch "nicht gefunden" zu melden, prüfen wir PLZ/Ortschaft.
    if (postfach || trimmedStreet.isEmpty) {
      final placeQuery =
          [trimmedPostal, trimmedCity].where((s) => s.isNotEmpty).join(' ');
      if (placeQuery.isEmpty) {
        return const AddressCheckFinding(
          existsInRegister: false,
          summary: 'Im QR-Code ist keine prüfbare Schweizer Adresse enthalten.',
        );
      }

      final labels = await _queryGeoAdmin(
        searchText: placeQuery,
        origins: 'zipcode,gg25',
      );

      // Postfach-PLZ (z. B. 3001 Bern, 8021 Zürich) sind in swisstopo zipcode oft nicht als Fläche enthalten;
      // deshalb Fallback auf Ortsname in Gemeinden (gg25).
      List<String> effectiveLabels = labels.labels;
      String effectiveQuery = placeQuery;
      if (effectiveLabels.isEmpty &&
          trimmedCity.isNotEmpty &&
          labels.error == null) {
        final cityRes = await _queryGeoAdmin(
          searchText: trimmedCity,
          origins: 'gg25,zipcode',
        );
        effectiveLabels = cityRes.labels;
        effectiveQuery = trimmedCity;
      }

      if (labels.error != null) {
        return AddressCheckFinding(
          existsInRegister: false,
          isPostfach: postfach,
          searchQuery: placeQuery,
          errorDetail: labels.error,
          summary: 'Adressregister (geo.admin.ch) nicht erreichbar (${labels.error}).',
        );
      }

      final normCity = RecipientMatcher.normalizeName(trimmedCity);
      final cityFound = effectiveLabels.any((label) {
        final normLabel = RecipientMatcher.normalizeName(label);
        return normCity.isEmpty ||
            normLabel.contains(normCity) ||
            (trimmedPostal.isNotEmpty && label.contains(trimmedPostal));
      });

      return AddressCheckFinding(
        existsInRegister: false,
        isPostfach: postfach,
        plzOrCityVerified: cityFound,
        searchQuery: effectiveQuery,
        matchedLabel: effectiveLabels.isNotEmpty ? effectiveLabels.first : null,
        returnedLabels: effectiveLabels.take(3).toList(),
        summary: postfach
            ? (cityFound
                ? 'Postfach-Adresse erkannt (Postfächer stehen nicht im Gebäude-Register). Ortschaft bestätigt: ${effectiveLabels.first}'
                : 'Postfach-Adresse erkannt – Postfächer sind im amtlichen Gebäude-Register nicht enthalten.')
            : (cityFound
                ? 'Nur Ort/PLZ im QR-Code (keine Strasse). Ortschaft bestätigt: ${effectiveLabels.first}'
                : 'Nur Ort/PLZ im QR-Code; 0 Treffer für «$effectiveQuery».'),
      );
    }

    final normalizedStreet = normalizeSwissStreet(trimmedStreet);
    final query = [normalizedStreet, trimmedPostal, trimmedCity]
        .where((s) => s.isNotEmpty)
        .join(' ');

    var geoRes = await _queryGeoAdmin(
      searchText: query,
      origins: 'address',
    );

    if (geoRes.error != null) {
      return AddressCheckFinding(
        existsInRegister: false,
        searchQuery: query,
        errorDetail: geoRes.error,
        summary: 'Adressregister (geo.admin.ch) nicht erreichbar (${geoRes.error}).',
      );
    }

    // Fallback: Manche Firmen-PLZ (z. B. 3050 Bern, 8098 Zürich) passen nicht zur Gebäude-PLZ.
    // Dann suchen wir zusätzlich nach Strasse + Ort ohne PLZ!
    var effectiveQuery = query;
    var usedWithoutPostalFallback = false;
    if (geoRes.labels.isEmpty &&
        trimmedPostal.isNotEmpty &&
        trimmedCity.isNotEmpty) {
      final fallbackQuery = '$normalizedStreet $trimmedCity';
      final fallbackRes = await _queryGeoAdmin(
        searchText: fallbackQuery,
        origins: 'address',
      );
      if (fallbackRes.labels.isNotEmpty) {
        geoRes = fallbackRes;
        effectiveQuery = fallbackQuery;
        usedWithoutPostalFallback = true;
      }
    }

    if (geoRes.labels.isEmpty) {
      return AddressCheckFinding(
        existsInRegister: false,
        searchQuery: effectiveQuery,
        returnedLabels: const [],
        summary:
            '0 Treffer im amtlichen Gebäudeadressverzeichnis (geo.admin.ch) für «$effectiveQuery».',
      );
    }

    final normPostal = trimmedPostal;
    final normCity = RecipientMatcher.normalizeName(trimmedCity);
    final normStreet = RecipientMatcher.normalizeName(normalizedStreet);
    final streetTokens =
        normStreet.split(' ').where((t) => t.length >= 3 && !RegExp(r'^\d+$').hasMatch(t)).toList();

    for (final label in geoRes.labels) {
      final normLabel = RecipientMatcher.normalizeName(label);
      final postalOk = usedWithoutPostalFallback ||
          normPostal.isEmpty ||
          label.contains(normPostal);
      final cityOk = normCity.isEmpty || normLabel.contains(normCity);
      final streetOk = streetTokens.isEmpty ||
          streetTokens.any((tok) => normLabel.contains(tok));

      if (postalOk && cityOk && streetOk) {
        final suffix = usedWithoutPostalFallback
            ? ' (Hinweis: Firmen-/Postfach-PLZ $trimmedPostal weicht von Gebäude-PLZ ab)'
            : '';
        return AddressCheckFinding(
          existsInRegister: true,
          plzOrCityVerified: true,
          searchQuery: effectiveQuery,
          matchedLabel: label,
          returnedLabels: geoRes.labels.take(3).toList(),
          summary: 'Adresse im amtlichen Register gefunden: $label$suffix',
        );
      }
    }

    return AddressCheckFinding(
      existsInRegister: false,
      searchQuery: effectiveQuery,
      matchedLabel: geoRes.labels.first,
      returnedLabels: geoRes.labels.take(3).toList(),
      summary:
          'Keine exakte Übereinstimmung mit «$effectiveQuery». '
          'Siehe gefundene Register-Einträge unten.',
    );
  }

  Future<({List<String> labels, String? error})> _queryGeoAdmin({
    required String searchText,
    required String origins,
  }) async {
    try {
      final uri = Uri.https(
        'api3.geo.admin.ch',
        '/rest/services/api/SearchServer',
        {
          'searchText': searchText,
          'type': 'locations',
          'origins': origins,
          'limit': '5',
        },
      );

      final response =
          await _client.get(uri, headers: _defaultHeaders).timeout(_timeout);
      if (response.statusCode != 200) {
        return (
          labels: const <String>[],
          error: 'HTTP ${response.statusCode}',
        );
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final list = (decoded['results'] as List<dynamic>?) ?? const [];
      final labels = <String>[];
      for (final item in list) {
        final attrs =
            (item as Map<String, dynamic>)['attrs'] as Map<String, dynamic>?;
        final rawLabel = (attrs?['label'] as String?) ?? '';
        final cleanLabel =
            rawLabel.replaceAll(RegExp(r'<[^>]*>'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
        if (cleanLabel.isNotEmpty) {
          labels.add(cleanLabel);
        }
      }
      return (labels: labels, error: null);
    } on SocketException {
      rethrow;
    } on TimeoutException {
      rethrow;
    } catch (e) {
      return (labels: const <String>[], error: e.toString());
    }
  }

  /// Prüft den Firmennamen im Schweizer Handelsregister (ZEFIX) inkl. Detail-Adresse (`/{ehraid}.json`).
  Future<CompanyCheckFinding?> _checkZefixCompany({
    required String creditorName,
    required String street,
    required String postalCode,
    required String city,
  }) async {
    final cleanName = creditorName.trim();
    if (cleanName.isEmpty) return null;

    var searchQuery = cleanName;
    var searchRes = await _searchZefixRaw(searchQuery);

    // Fallback: Falls voller Name (z. B. mit Zusatz/Abteilung/Bindestrich) 0 Treffer liefert,
    // mit den ersten 2 aussagekräftigen Kernwörtern erneut suchen.
    if (searchRes.error == null && searchRes.rawFirms.isEmpty) {
      final fallbackQuery = _buildZefixFallbackQuery(cleanName);
      if (fallbackQuery != null &&
          fallbackQuery.toLowerCase() != cleanName.toLowerCase()) {
        final fallbackRes = await _searchZefixRaw(fallbackQuery);
        if (fallbackRes.error == null && fallbackRes.rawFirms.isNotEmpty) {
          searchRes = fallbackRes;
          searchQuery = fallbackQuery;
        }
      }
    }

    if (searchRes.error != null) {
      return CompanyCheckFinding(
        foundInRegister: false,
        isActive: false,
        cityMatches: false,
        searchQuery: searchQuery,
        errorDetail: searchRes.error,
        summary:
            'Handelsregister (ZEFIX) antwortete mit Fehler (${searchRes.error}). '
            'Sie können ZEFIX direkt im Browser öffnen.',
      );
    }

    if (searchRes.rawFirms.isEmpty) {
      return CompanyCheckFinding(
        foundInRegister: false,
        isActive: false,
        cityMatches: false,
        searchQuery: searchQuery,
        candidates: const [],
        summary:
            '0 Treffer im Schweizer Handelsregister (ZEFIX) für «$searchQuery». '
            'Hinweis: Privatpersonen, Gemeinden, Behörden oder manche Vereine stehen nicht im Handelsregister.',
      );
    }

    // Roh-Treffer parsen und nach Ähnlichkeit + Aktiv-Status sortieren
    final parsed = searchRes.rawFirms.map(_parseZefixSearchItem).toList();
    parsed.sort((a, b) {
      final scoreB = _scoreCandidate(b, cleanName, city);
      final scoreA = _scoreCandidate(a, cleanName, city);
      return scoreB.compareTo(scoreA);
    });

    final topCandidates = parsed.take(3).toList();
    var best = topCandidates.first;
    final nameClose = RecipientMatcher.namesLikelyMatch(cleanName, best.name);

    // Für den besten Treffer offizielle Domizil-Adresse über Detail-Endpoint laden!
    if (best.ehraid != null) {
      final enriched = await _enrichZefixCandidateWithDetails(best);
      best = enriched;
      topCandidates[0] = enriched;
    }

    final normCity = RecipientMatcher.normalizeName(city);
    final normSeat = RecipientMatcher.normalizeName(best.legalSeat);
    final normRegCity = RecipientMatcher.normalizeName(best.registeredCity);
    final cityMatches = normCity.isEmpty ||
        (normSeat.isNotEmpty &&
            (normCity.contains(normSeat) || normSeat.contains(normCity))) ||
        (normRegCity.isNotEmpty &&
            (normCity.contains(normRegCity) ||
                normRegCity.contains(normCity)));

    final addressMatches = _compareInvoiceWithRegisteredAddress(
      invoiceStreet: street,
      invoicePostalCode: postalCode,
      invoiceCity: city,
      candidate: best,
    );

    if (!nameClose) {
      return CompanyCheckFinding(
        foundInRegister: false,
        isActive: best.isActive,
        isInactiveWarning: false,
        cityMatches: false,
        addressMatches: null,
        searchQuery: searchQuery,
        matchedCandidate: null,
        candidates: topCandidates,
        summary:
            '${searchRes.rawFirms.length} Treffer gefunden, aber keiner passt eindeutig zu «$cleanName». '
            'Prüfen Sie die gefundenen Einträge unten.',
      );
    }

    if (best.isInactiveWarning) {
      return CompanyCheckFinding(
        foundInRegister: true,
        isActive: false,
        isInactiveWarning: true,
        cityMatches: cityMatches,
        addressMatches: addressMatches,
        searchQuery: searchQuery,
        matchedCandidate: best,
        candidates: topCandidates,
        summary:
            'ACHTUNG: «${best.name}» (${best.uid}) hat im Handelsregister den Status «${best.statusLabel}»!',
      );
    }

    final seatInfo = best.legalSeat.isNotEmpty ? 'Sitz: ${best.legalSeat}' : '';
    final uidInfo = best.uid.isNotEmpty ? 'UID: ${best.uid}' : '';
    final meta = [seatInfo, uidInfo].where((s) => s.isNotEmpty).join(' · ');

    return CompanyCheckFinding(
      foundInRegister: true,
      isActive: best.isActive,
      isInactiveWarning: false,
      cityMatches: cityMatches,
      addressMatches: addressMatches,
      searchQuery: searchQuery,
      matchedCandidate: best,
      candidates: topCandidates,
      summary:
          'Im Handelsregister aktiv gefunden: «${best.name}»${meta.isNotEmpty ? ' ($meta)' : ''}.',
    );
  }

  Future<({List<Map<String, dynamic>> rawFirms, String? error})>
      _searchZefixRaw(String query) async {
    final uri = Uri.https('www.zefix.ch', '/ZefixREST/api/v1/firm/search.json');
    try {
      final response = await _client
          .post(
            uri,
            headers: {
              ..._defaultHeaders,
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode({
              'name': query,
              'languageKey': 'de',
              'activeOnly': false,
              'maxEntries': 15,
              'offset': 0,
            }),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        return (
          rawFirms: const <Map<String, dynamic>>[],
          error: 'HTTP ${response.statusCode}',
        );
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final list = (decoded['list'] as List<dynamic>?) ?? const [];
      return (
        rawFirms: list.whereType<Map<String, dynamic>>().toList(),
        error: null,
      );
    } on SocketException {
      rethrow;
    } on TimeoutException {
      rethrow;
    } catch (e) {
      return (rawFirms: const <Map<String, dynamic>>[], error: e.toString());
    }
  }

  Future<ZefixCandidate> _enrichZefixCandidateWithDetails(
    ZefixCandidate candidate,
  ) async {
    final ehraid = candidate.ehraid;
    if (ehraid == null) return candidate;

    try {
      final uri =
          Uri.https('www.zefix.ch', '/ZefixREST/api/v1/firm/$ehraid.json');
      final response =
          await _client.get(uri, headers: _defaultHeaders).timeout(_timeout);
      if (response.statusCode != 200) return candidate;

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final address = decoded['address'] as Map<String, dynamic>?;
      if (address == null) return candidate;

      final street = ((address['street'] as String?) ?? '').trim();
      final houseNumber = ((address['houseNumber'] as String?) ?? '').trim();
      final poBox = ((address['poBox'] as String?) ?? '').trim();
      final zip = ((address['swissZipCode'] as String?) ?? '').trim();
      final town = ((address['town'] as String?) ??
              (address['city'] as String?) ??
              '')
          .trim();

      final streetFull = [street, houseNumber]
          .where((s) => s.isNotEmpty)
          .join(' ');
      final parts = <String>[];
      if (streetFull.isNotEmpty) parts.add(streetFull);
      if (poBox.isNotEmpty) {
        parts.add(
          poBox.toLowerCase().contains('postfach') ? poBox : 'Postfach $poBox',
        );
      }
      final cityLine = [zip, town].where((s) => s.isNotEmpty).join(' ');
      if (cityLine.isNotEmpty) parts.add(cityLine);

      final uidFormatted = (decoded['uidFormatted'] as String?) ??
          (decoded['uid'] as String?) ??
          candidate.uid;

      return ZefixCandidate(
        name: (decoded['name'] as String?) ?? candidate.name,
        statusRaw: candidate.statusRaw,
        statusLabel: candidate.statusLabel,
        isActive: candidate.isActive,
        isInactiveWarning: candidate.isInactiveWarning,
        ehraid: ehraid,
        legalSeat: (decoded['legalSeat'] as String?) ?? candidate.legalSeat,
        uid: uidFormatted,
        registeredAddress: parts.join(', '),
        registeredStreet: streetFull,
        registeredPostalCode: zip,
        registeredCity: town,
        registeredPoBox: poBox,
      );
    } catch (_) {
      return candidate;
    }
  }

  ZefixCandidate _parseZefixSearchItem(Map<String, dynamic> firm) {
    final name = ((firm['name'] as String?) ?? '').trim();
    final rawStatus = ((firm['status'] as String?) ?? '').trim().toUpperCase();
    final seat = ((firm['legalSeat'] as String?) ?? '').trim();
    final uid = ((firm['uidFormatted'] as String?) ??
            (firm['uid'] as String?) ??
            '')
        .trim();
    final ehraidVal = firm['ehraid'];
    final ehraid = ehraidVal is int ? ehraidVal : int.tryParse('$ehraidVal');

    // WICHTIG: ZefixREST liefert deutsche Statuswerte (EXISTIEREND, IN_AUFLOESUNG, GELOESCHT),
    // ZefixPublicREST englische (ACTIVE, BEING_CANCELLED, CANCELLED). Beide korrekt behandeln!
    final isCancelled = rawStatus.contains('GELOESCHT') ||
        rawStatus.contains('CANCELLED') ||
        rawStatus.contains('DELETED');
    final isLiquidation = rawStatus.contains('AUFLOESUNG') ||
        rawStatus.contains('LIQUID') ||
        rawStatus.contains('BEING_CANCELLED');
    final isActive = !isCancelled &&
        !isLiquidation &&
        (rawStatus == 'EXISTIEREND' ||
            rawStatus == 'ACTIVE' ||
            rawStatus.isEmpty);

    final statusLabel = isCancelled
        ? 'Gelöscht'
        : isLiquidation
            ? 'In Liquidation / Auflösung'
            : isActive
                ? 'Aktiv im Handelsregister'
                : rawStatus;

    return ZefixCandidate(
      name: name,
      statusRaw: rawStatus,
      statusLabel: statusLabel,
      isActive: isActive,
      isInactiveWarning: isCancelled || isLiquidation,
      ehraid: ehraid,
      legalSeat: seat,
      uid: uid,
    );
  }

  int _scoreCandidate(
    ZefixCandidate candidate,
    String queryName,
    String queryCity,
  ) {
    var score = 0;
    final normQ = RecipientMatcher.normalizeName(queryName);
    final normC = RecipientMatcher.normalizeName(candidate.name);

    if (normQ == normC) {
      score += 100;
    } else if (RecipientMatcher.namesLikelyMatch(queryName, candidate.name)) {
      score += 60;
    }
    if (candidate.isActive) score += 25;
    final normCity = RecipientMatcher.normalizeName(queryCity);
    final normSeat = RecipientMatcher.normalizeName(candidate.legalSeat);
    if (normCity.isNotEmpty &&
        normSeat.isNotEmpty &&
        (normCity.contains(normSeat) || normSeat.contains(normCity))) {
      score += 20;
    }
    return score;
  }

  String? _buildZefixFallbackQuery(String rawName) {
    // Klammern & Zusätze wie "(Schweiz)" oder nach Komma entfernen, dann Kernwörter nehmen
    final withoutParens = rawName.replaceAll(RegExp(r'\([^)]*\)'), ' ');
    final beforeComma = withoutParens.split(',').first;
    final cleaned = beforeComma
        .replaceAll(
          RegExp(
            r'\b(AG|GmbH|SA|Sàrl|Sagl|Co\.?|KG|Inc\.?|Ltd\.?|Schweiz|Suisse|Svizzera|Switzerland)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length < 3) return null;
    final words = cleaned.split(' ').where((w) => w.length >= 2).toList();
    if (words.isEmpty) return null;
    return words.take(2).join(' ');
  }

  bool? _compareInvoiceWithRegisteredAddress({
    required String invoiceStreet,
    required String invoicePostalCode,
    required String invoiceCity,
    required ZefixCandidate candidate,
  }) {
    if (candidate.registeredAddress.isEmpty) return null;

    final invZip = invoicePostalCode.trim();
    final regZip = candidate.registeredPostalCode.trim();
    final invCity = RecipientMatcher.normalizeName(invoiceCity);
    final regCity = RecipientMatcher.normalizeName(candidate.registeredCity);

    final invStreet =
        RecipientMatcher.normalizeName(normalizeSwissStreet(invoiceStreet));
    final regStreet = RecipientMatcher.normalizeName(
      normalizeSwissStreet(candidate.registeredStreet),
    );

    final cityOk = invCity.isNotEmpty &&
        regCity.isNotEmpty &&
        (invCity.contains(regCity) || regCity.contains(invCity));
    final zipOk = invZip.isNotEmpty && regZip.isNotEmpty && invZip == regZip;

    if (invStreet.isNotEmpty &&
        regStreet.isNotEmpty &&
        !isPostfachAddress(invoiceStreet)) {
      final invWord = invStreet
          .split(' ')
          .firstWhere((w) => w.length >= 3, orElse: () => invStreet);
      final streetOk = regStreet.contains(invWord) || invStreet.contains(regStreet);
      return streetOk && (zipOk || cityOk);
    }

    return zipOk || cityOk;
  }

  OnlineCheckResult _combineFindings({
    required AddressCheckFinding? addressFinding,
    required CompanyCheckFinding? companyFinding,
  }) {
    final now = DateTime.now();

    // Kritischste Warnung: Firma ist im Handelsregister gelöscht oder in Liquidation!
    if (companyFinding != null && companyFinding.isInactiveWarning) {
      return OnlineCheckResult(
        state: OnlineCheckState.warning,
        headline: 'Warnung aus dem Handelsregister!',
        details:
            'Die gefundene Firma ist im Schweizer Handelsregister nicht mehr aktiv '
            '(${companyFinding.statusText}). Bezahlen Sie diese Rechnung nicht ungeprüft.',
        addressFinding: addressFinding,
        companyFinding: companyFinding,
        checkedAt: now,
      );
    }

    final companyOk =
        (companyFinding?.foundInRegister ?? false) && companyFinding!.isActive;
    final addressOk = (addressFinding?.existsInRegister ?? false) ||
        (companyFinding?.addressMatches == true);
    final postfachCityOk =
        (addressFinding?.isPostfach ?? false) &&
        (addressFinding?.plzOrCityVerified ?? false);

    if (companyOk && (addressOk || postfachCityOk)) {
      return OnlineCheckResult(
        state: OnlineCheckState.verified,
        headline: 'Firma & Adresse im Register gefunden',
        details:
            'Prüfen Sie unten die gefundenen Register-Angaben im Vergleich zu Ihrer Papierrechnung. '
            'Wichtig: Die IBAN kann online nicht geprüft werden – vergleichen Sie diese immer mit dem Briefkopf.',
        addressFinding: addressFinding,
        companyFinding: companyFinding,
        checkedAt: now,
      );
    }

    if (companyOk || addressOk || postfachCityOk) {
      return OnlineCheckResult(
        state: OnlineCheckState.partialOrUncertain,
        headline: 'Teilweise im Register gefunden – Details prüfen',
        details:
            'Unten sehen Sie genau, was in den Schweizer Registern gefunden wurde und was abweicht '
            '(bei Filialen, Postfächern oder Verrechnungsstellen normal).',
        addressFinding: addressFinding,
        companyFinding: companyFinding,
        checkedAt: now,
      );
    }

    final bothErrored = addressFinding?.errorDetail != null &&
        companyFinding?.errorDetail != null;
    if (bothErrored) {
      return OnlineCheckResult(
        state: OnlineCheckState.error,
        headline: 'Register momentan nicht erreichbar',
        details:
            'Beide öffentlichen Register haben nicht geantwortet. '
            'Nutzen Sie die Links unten oder vergleichen Sie direkt mit dem Briefkopf.',
        addressFinding: addressFinding,
        companyFinding: companyFinding,
        checkedAt: now,
      );
    }

    return OnlineCheckResult(
      state: OnlineCheckState.warning,
      headline: 'Kein eindeutiger Register-Treffer',
      details:
          'Unten sehen Sie genau, wonach gesucht wurde und welche Treffer (falls vorhanden) zurückkamen. '
          'Prüfen Sie die Rechnung sorgfältig anhand des Briefkopfs.',
      addressFinding: addressFinding,
      companyFinding: companyFinding,
      checkedAt: now,
    );
  }
}
