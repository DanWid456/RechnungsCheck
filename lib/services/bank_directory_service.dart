import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/bank_info.dart';
import 'iban_validator.dart';

/// Ermittelt Bankname, Bank-Adresse, Ort und BIC anhand des Bankcodes in der IBAN.
///
/// - **Option A (100 % offline & privat):** Nutzt das lokal mitgelieferte Verzeichnis
///   (`assets/bank_directory.json.gz`) mit offiziellen Bankdaten für CH/LI (SIX inkl. QR-IIDs),
///   AT (OeNB), DE (Bundesbank) und 17 weitere europäische Länder.
/// - **Option B (optionaler anonymer Online-Fallback):** Nur auf ausdrücklichen Tipp für
///   unbekannte oder unvollständige Auslands-Banken. Sendet NIEMALS die echte Kontonummer –
///   alle Stellen nach dem Bankcode werden durch Nullen ersetzt.
class BankDirectoryService {
  BankDirectoryService({http.Client? client})
      : _client = client ?? http.Client();

  static final BankDirectoryService instance = BankDirectoryService();

  static const String _assetPath = 'assets/bank_directory.json.gz';
  static const Duration _timeout = Duration(seconds: 8);

  /// Länderspezifische Position `(start, end)` des Bankcodes in der normalisierten IBAN.
  static const Map<String, ({int start, int end})> _bankCodeSpans = {
    'CH': (start: 4, end: 9), // 5-stellige IID / QR-IID
    'LI': (start: 4, end: 9), // 5-stellige IID
    'DE': (start: 4, end: 12), // 8-stellige BLZ
    'AT': (start: 4, end: 9), // 5-stellige BLZ
    'FR': (start: 4, end: 9), // 5-stelliger Code Banque
    'IT': (start: 5, end: 10), // 5-stelliger ABI (nach 1-stelligem CIN)
    'NL': (start: 4, end: 8), // 4-stelliger Bankcode (Buchstaben)
    'BE': (start: 4, end: 7), // 3-stelliger Bankcode
    'ES': (start: 4, end: 8), // 4-stellige Entidad
    'LT': (start: 4, end: 9), // 5-stelliger Bankcode
    'LU': (start: 4, end: 7), // 3-stelliger Bankcode
    'IE': (start: 4, end: 8), // 4-stelliger Bankcode
    'GB': (start: 4, end: 8), // 4-stelliger Bankcode
    'PT': (start: 4, end: 8), // 4-stelliger Bankcode
    'PL': (start: 4, end: 12), // 8-stelliger Bank/Filialcode
    'CZ': (start: 4, end: 8), // 4-stelliger Bankcode
    'SK': (start: 4, end: 8), // 4-stelliger Bankcode
    'RO': (start: 4, end: 8), // 4-stelliger Bankcode
    'HR': (start: 4, end: 11), // 7-stelliger Bankcode
    'EE': (start: 4, end: 6), // 2-stelliger Bankcode
    'LV': (start: 4, end: 8), // 4-stelliger Bankcode
    'SE': (start: 4, end: 7), // 3-stelliger Bankcode
  };

  static const List<String> _crossBorderFintechKeywords = [
    'revolut',
    'wise ',
    'wise europe',
    'wise payments',
    'transferwise',
    'bunq',
    'n26',
    'monzo',
    'starling bank',
    'vivid money',
    'paysera',
    'monese',
  ];

  final http.Client _client;
  Map<String, Map<String, List<String>>>? _directory;
  Future<void>? _loadingFuture;

  bool get isLoaded => _directory != null;

  /// Lädt das komprimierte Offline-Bankenverzeichnis aus den App-Assets (einmalig gecacht).
  Future<void> ensureLoaded() {
    if (_directory != null) return Future<void>.value();
    _loadingFuture ??= _loadFromAssets();
    return _loadingFuture!;
  }

  /// Erlaubt das direkte Einspeisen einer Test-Map in Unit-Tests.
  void loadFromMap(Map<String, Map<String, List<String>>> data) {
    _directory = data;
  }

  Future<void> _loadFromAssets() async {
    try {
      final byteData = await rootBundle.load(_assetPath);
      final compressed = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      final decodedBytes = gzip.decode(compressed);
      final jsonStr = utf8.decode(decodedBytes);
      final parsed = jsonDecode(jsonStr);
      if (parsed is Map<String, dynamic>) {
        final result = <String, Map<String, List<String>>>{};
        for (final countryEntry in parsed.entries) {
          final countryVal = countryEntry.value;
          if (countryVal is Map<String, dynamic>) {
            final bankMap = <String, List<String>>{};
            for (final bankEntry in countryVal.entries) {
              final rawList = bankEntry.value;
              if (rawList is List) {
                bankMap[bankEntry.key.toUpperCase()] =
                    rawList.map((e) => e?.toString() ?? '').toList();
              }
            }
            result[countryEntry.key.toUpperCase()] = bankMap;
          }
        }
        _directory = result;
      }
    } catch (_) {
      // In Tests ohne Asset-Bundle greift automatisch der Fallback.
      _directory = const {};
    }
  }

  /// Extrahiert den landesspezifischen Bankcode aus einer IBAN.
  static String extractBankCode(String iban) {
    final clean = IbanValidator.normalize(iban);
    if (clean.length < 8) return '';
    final cc = clean.substring(0, 2);
    final span = _bankCodeSpans[cc];
    if (span != null && clean.length >= span.end) {
      return clean.substring(span.start, span.end);
    }
    return clean.substring(4, clean.length >= 8 ? 8 : clean.length);
  }

  /// Erstellt eine vollständig anonymisierte Dummy-IBAN für Online-Bankcode-Abfragen:
  /// Nur Land + Bankcode bleiben erhalten; die gesamte Kontonummer wird durch '0' ersetzt
  /// und eine neue gültige Mod-97-Prüfziffer berechnet.
  static String? buildAnonymizedIbanForBankLookup(String iban) {
    final clean = IbanValidator.normalize(iban);
    if (clean.length < 15 || !RegExp(r'^[A-Z]{2}[0-9]{2}[A-Z0-9]+$').hasMatch(clean)) {
      return null;
    }
    final cc = clean.substring(0, 2);
    final span = _bankCodeSpans[cc];
    final bankEnd = (span != null && clean.length >= span.end)
        ? span.end
        : (clean.length >= 8 ? 8 : clean.length);

    // Bei IT steht an Position 4 der CIN-Buchstabe -> durch 'A' ersetzen, danach Bankcode behalten
    final prefixBeforeBank = span != null && span.start > 4
        ? 'A' * (span.start - 4)
        : '';
    final bankCode = clean.substring(span?.start ?? 4, bankEnd);
    final zeroTail = '0' * (clean.length - bankEnd);
    final bban = '$prefixBeforeBank$bankCode$zeroTail';

    final mod97 = IbanValidator.computeMod97('$bban${cc}00');
    if (mod97 < 0) return null;
    final checkDigits = (98 - mod97).toString().padLeft(2, '0');
    return '$cc$checkDigits$bban';
  }

  static bool isKnownCrossBorderFintech(String bankName) {
    final lower = bankName.toLowerCase();
    return _crossBorderFintechKeywords.any(lower.contains);
  }

  /// Sofortige, 100 % lokale Offline-Suche nach Bankname, Bank-Adresse und BIC.
  BankInfo lookupOffline(String iban) {
    final clean = IbanValidator.normalize(iban);
    if (clean.length < 4) {
      return const BankInfo(
        countryCode: '',
        countryName: 'Unbekannt',
      );
    }

    final cc = clean.substring(0, 2);
    final countryName = IbanValidator.countryName(cc);
    final isQr = IbanValidator.isSwissQrIban(clean);
    final bankCode = extractBankCode(clean);

    final countryMap = _directory?[cc];
    List<String>? entry = countryMap?[bankCode];

    // Für CH/LI auch im jeweils anderen Land suchen (gemeinsamer SIX-Zahlungsraum)
    if (entry == null && (cc == 'CH' || cc == 'LI')) {
      final altCc = cc == 'CH' ? 'LI' : 'CH';
      entry = _directory?[altCc]?[bankCode];
    }

    if (entry != null && entry.isNotEmpty) {
      final name = entry.isNotEmpty ? entry[0] : '';
      final street = entry.length > 1 ? entry[1] : '';
      final zip = entry.length > 2 ? entry[2] : '';
      final city = entry.length > 3 ? entry[3] : '';
      final bic = entry.length > 4 ? entry[4] : '';

      return BankInfo(
        countryCode: cc,
        countryName: countryName,
        bankCode: bankCode,
        name: name,
        street: street,
        postalCode: zip,
        city: city,
        bic: bic,
        isQrIban: isQr,
        isCrossBorderFintech: isKnownCrossBorderFintech(name),
        source: BankInfoSource.offlineDirectory,
      );
    }

    // Fallback über eingebaute CH/LI-Erkennung (falls Asset noch nicht geladen)
    final swissFallback = IbanValidator.lookupSwissBankName(clean);
    return BankInfo(
      countryCode: cc,
      countryName: countryName,
      bankCode: bankCode,
      name: swissFallback ?? '',
      isQrIban: isQr,
      isCrossBorderFintech:
          swissFallback != null && isKnownCrossBorderFintech(swissFallback),
      source: BankInfoSource.fallbackOnly,
    );
  }

  /// Option B: Anonyme Online-Nachfrage nur für den Bankcode (via openiban.com).
  /// Die echte Kontonummer wird vor dem Versand vollständig durch Nullen ersetzt!
  Future<({BankInfo? bankInfo, String? error, String? sentAnonymizedIban})>
      lookupOnlineAnonymous(String iban) async {
    final offline = lookupOffline(iban);
    final anonymized = buildAnonymizedIbanForBankLookup(iban);
    if (anonymized == null) {
      return (
        bankInfo: null,
        error: 'IBAN-Format für Online-Bankabfrage nicht geeignet.',
        sentAnonymizedIban: null,
      );
    }

    final uri = Uri.https(
      'openiban.com',
      '/validate/$anonymized',
      {
        'getBIC': 'true',
        'validateBankCode': 'true',
      },
    );

    try {
      final response = await _client
          .get(
            uri,
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'RechnungsCheck/1.0 (Android; Flutter)',
            },
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        return (
          bankInfo: null,
          error: 'Bankverzeichnis nicht erreichbar (HTTP ${response.statusCode}).',
          sentAnonymizedIban: anonymized,
        );
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final bankData = decoded['bankData'] as Map<String, dynamic>?;
      if (bankData == null || bankData.isEmpty) {
        return (
          bankInfo: null,
          error:
              'Für den Bankcode «${offline.bankCode}» (${offline.countryName}) '
              'wurden online keine zusätzlichen Bankdaten gefunden.',
          sentAnonymizedIban: anonymized,
        );
      }

      final onlineName = ((bankData['name'] as String?) ?? '').trim();
      final onlineZip = ((bankData['zip'] as String?) ?? '').trim();
      final onlineCity = ((bankData['city'] as String?) ?? '').trim();
      final onlineBic = ((bankData['bic'] as String?) ?? '').trim().toUpperCase();

      if (onlineName.isEmpty && onlineCity.isEmpty && onlineBic.isEmpty) {
        return (
          bankInfo: null,
          error:
              'Keine zusätzlichen Bank-Details für Bankcode «${offline.bankCode}» gefunden.',
          sentAnonymizedIban: anonymized,
        );
      }

      final mergedName = onlineName.isNotEmpty ? onlineName : offline.name;
      final merged = offline.copyWith(
        name: mergedName,
        postalCode: onlineZip.isNotEmpty ? onlineZip : offline.postalCode,
        city: onlineCity.isNotEmpty ? onlineCity : offline.city,
        bic: onlineBic.isNotEmpty ? onlineBic : offline.bic,
        isCrossBorderFintech: isKnownCrossBorderFintech(mergedName),
        source: BankInfoSource.onlineAnonymous,
      );

      return (
        bankInfo: merged,
        error: null,
        sentAnonymizedIban: anonymized,
      );
    } on SocketException {
      return (
        bankInfo: null,
        error: 'Keine Internetverbindung für die Online-Bankabfrage.',
        sentAnonymizedIban: anonymized,
      );
    } on TimeoutException {
      return (
        bankInfo: null,
        error: 'Zeitüberschreitung bei der Online-Bankabfrage.',
        sentAnonymizedIban: anonymized,
      );
    } catch (e) {
      return (
        bankInfo: null,
        error: 'Online-Bankabfrage fehlgeschlagen ($e).',
        sentAnonymizedIban: anonymized,
      );
    }
  }
}
