import '../models/payment_qr_data.dart';
import '../models/trusted_recipient.dart';
import '../models/verification_result.dart';
import 'iban_validator.dart';

class RecipientMatcher {
  static const Set<String> _legalNoiseWords = {
    'ag',
    'gmbh',
    'sa',
    'sarl',
    'sagl',
    'co',
    'kg',
    'inc',
    'ltd',
    'llc',
    'ev',
    'genossenschaft',
    'verein',
    'stiftung',
    'schweiz',
    'suisse',
    'svizzera',
    'switzerland',
    'swiss',
    'holding',
    'group',
    'gruppe',
    'dienstleistungen',
    'services',
  };

  /// Normalisiert Firmen- und Personennamen für einen robusten Abgleich.
  static String normalizeName(String input) {
    var value = input.toLowerCase().trim();
    value = value
        .replaceAll('ä', 'ae')
        .replaceAll('ö', 'oe')
        .replaceAll('ü', 'ue')
        .replaceAll('ß', 'ss')
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('à', 'a')
        .replaceAll('â', 'a')
        .replaceAll('ô', 'o')
        .replaceAll('ç', 'c');
    value = value.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    value = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return value;
  }

  /// Extrahiert aussagekräftige Kernbegriffe ohne Rechtsform-Füllwörter.
  static Set<String> _coreTokens(String name) {
    final normalized = normalizeName(name);
    if (normalized.isEmpty) return {};
    final tokens = normalized.split(' ').where((t) => t.length >= 2).toSet();
    final filtered =
        tokens.where((t) => !_legalNoiseWords.contains(t)).toSet();
    return filtered.isNotEmpty ? filtered : tokens;
  }

  /// Prüft, ob zwei Empfängernamen sehr wahrscheinlich dieselbe Firma/Person meinen.
  static bool namesLikelyMatch(String a, String b) {
    final normA = normalizeName(a);
    final normB = normalizeName(b);
    if (normA.isEmpty || normB.isEmpty) return false;
    if (normA == normB) return true;

    final tokensA = _coreTokens(a);
    final tokensB = _coreTokens(b);
    if (tokensA.isEmpty || tokensB.isEmpty) return false;

    // Bindestrich-/Zusammenschreibung ausgleichen
    // (z. B. "CSS Kranken-Versicherung AG" vs. "CSS Krankenversicherung AG")
    final compactA = tokensA.join();
    final compactB = tokensB.join();
    if (compactA == compactB && compactA.length >= 4) {
      return true;
    }

    final intersection = tokensA.intersection(tokensB);
    if (intersection.isEmpty) {
      // Prüfe starke Teilwort-Übereinstimmung (z. B. "swisscom" in "swisscomtel")
      if (normA.length >= 5 && normB.length >= 5) {
        if (normA.contains(normB) || normB.contains(normA)) {
          return true;
        }
      }
      return false;
    }

    final union = tokensA.union(tokensB);
    final jaccard = intersection.length / union.length;
    if (jaccard >= 0.5) return true;

    // Wenn alle Kernwörter des kürzeren Namens im längeren vorkommen
    // (z. B. "Swisscom AG" vs. "Swisscom (Schweiz) AG")
    final minLen =
        tokensA.length < tokensB.length ? tokensA.length : tokensB.length;
    if (intersection.length == minLen &&
        intersection.any((t) => t.length >= 4)) {
      return true;
    }

    return false;
  }

  /// Vergleicht einen gescannten QR-Code mit dem persönlichen Adressbuch.
  static VerificationResult match(
    PaymentQrData scanned,
    List<TrustedRecipient> savedRecipients,
  ) {
    final notices = _buildOfflineSecurityNotices(scanned);
    final scannedIban = scanned.normalizedIban;

    // 1. Suche nach exakt gleicher IBAN
    TrustedRecipient? ibanMatch;
    for (final recipient in savedRecipients) {
      if (IbanValidator.normalize(recipient.iban) == scannedIban) {
        ibanMatch = recipient;
        break;
      }
    }

    if (ibanMatch != null) {
      final sameName = namesLikelyMatch(scanned.creditorName, ibanMatch.name);
      if (sameName) {
        final addressChanged = _hasAddressChanged(scanned, ibanMatch);
        if (addressChanged) {
          notices.add(
            const SecurityNotice(
              severity: SecurityNoticeSeverity.info,
              title: 'Adresse leicht verändert',
              description:
                  'Die Kontonummer stimmt überein, aber die Adresse weicht leicht von Ihrem gespeicherten Eintrag ab.',
            ),
          );
        }
        return VerificationResult(
          scannedData: scanned,
          status: VerificationStatus.verifiedMatch,
          matchedRecipient: ibanMatch,
          addressChanged: addressChanged,
          notices: notices,
        );
      } else {
        // Gleiche IBAN, aber anderer Name!
        notices.insert(
          0,
          SecurityNotice(
            severity: SecurityNoticeSeverity.warning,
            title: 'Anderer Empfängername für bekannte IBAN',
            description:
                'Diese IBAN ist bei Ihnen unter «${ibanMatch.name}» gespeichert, '
                'im aktuellen QR-Code steht jedoch «${scanned.creditorName}». '
                'Bitte prüfen Sie den Briefkopf sorgfältig.',
          ),
        );
        return VerificationResult(
          scannedData: scanned,
          status: VerificationStatus.nameMismatchWarning,
          matchedRecipient: ibanMatch,
          notices: notices,
        );
      }
    }

    // 2. Suche nach bekanntem Firmen-/Empfängernamen mit ANDERER IBAN -> BETRUGS-ALARM!
    TrustedRecipient? nameMatch;
    for (final recipient in savedRecipients) {
      if (namesLikelyMatch(scanned.creditorName, recipient.name)) {
        nameMatch = recipient;
        break;
      }
    }

    if (nameMatch != null) {
      notices.insert(
        0,
        SecurityNotice(
          severity: SecurityNoticeSeverity.critical,
          title: 'Kontonummer (IBAN) wurde geändert!',
          description:
              'Sie haben «${nameMatch.name}» bereits mit einer anderen IBAN gespeichert. '
              'Bezahlen Sie diese Rechnung nicht ungeprüft – rufen Sie die Firma unter einer bekannten Telefonnummer an.',
        ),
      );
      return VerificationResult(
        scannedData: scanned,
        status: VerificationStatus.ibanMismatchAlarm,
        matchedRecipient: nameMatch,
        notices: notices,
      );
    }

    // 3. Neuer Empfänger
    return VerificationResult(
      scannedData: scanned,
      status: VerificationStatus.newRecipient,
      notices: notices,
    );
  }

  static bool _hasAddressChanged(
    PaymentQrData scanned,
    TrustedRecipient saved,
  ) {
    final scannedCity = normalizeName(scanned.creditorCity);
    final savedCity = normalizeName(saved.city);
    if (scannedCity.isNotEmpty &&
        savedCity.isNotEmpty &&
        scannedCity != savedCity) {
      return true;
    }
    final scannedPostal = scanned.creditorPostalCode.trim();
    final savedPostal = saved.postalCode.trim();
    if (scannedPostal.isNotEmpty &&
        savedPostal.isNotEmpty &&
        scannedPostal != savedPostal) {
      return true;
    }
    return false;
  }

  static List<SecurityNotice> _buildOfflineSecurityNotices(
    PaymentQrData scanned,
  ) {
    final notices = <SecurityNotice>[];

    if (!scanned.isIbanChecksumValid) {
      notices.add(
        const SecurityNotice(
          severity: SecurityNoticeSeverity.critical,
          title: 'Ungültige IBAN-Prüfziffer',
          description:
              'Die Kontonummer im QR-Code hat keine gültige Prüfziffer. '
              'Diese Rechnung sollte nicht bezahlt werden.',
        ),
      );
    }

    final creditorCountry = scanned.creditorCountry.trim().toUpperCase();
    final ibanCountry = scanned.ibanCountryCode.trim().toUpperCase();
    final bothInChLiArea = (creditorCountry == 'CH' || creditorCountry == 'LI') &&
        (ibanCountry == 'CH' || ibanCountry == 'LI');

    if (creditorCountry.isNotEmpty &&
        ibanCountry.isNotEmpty &&
        creditorCountry != ibanCountry &&
        !bothInChLiArea) {
      final ibanCountryName = IbanValidator.countryName(ibanCountry);
      final creditorCountryName = IbanValidator.countryName(creditorCountry);
      final isSwissBill = creditorCountry == 'CH' || creditorCountry == 'LI';
      notices.add(
        SecurityNotice(
          severity: SecurityNoticeSeverity.critical,
          title: isSwissBill
              ? 'Ausländisches Konto bei Schweizer Adresse!'
              : 'Konto im Ausland ($ibanCountryName statt $creditorCountryName)!',
          description:
              'Die Rechnungsadresse liegt in $creditorCountryName, aber das Konto ($ibanCountry) '
              'führt zu einer Bank in $ibanCountryName. Das ist ein häufiges Warnsignal für Rechnungsbetrug!',
        ),
      );
    } else if (scanned.format == PaymentQrFormat.swissQrBill &&
        !scanned.isSwissOrLiechtensteinIban &&
        ibanCountry.isNotEmpty) {
      final ibanCountryName = IbanValidator.countryName(ibanCountry);
      notices.add(
        SecurityNotice(
          severity: SecurityNoticeSeverity.warning,
          title: 'Ausländische IBAN ($ibanCountryName)',
          description:
              'Die Kontonummer gehört zu einer Bank in $ibanCountryName. '
              'Bitte besonders genau prüfen.',
        ),
      );
    }

    final bankInfo = scanned.bankInfo;
    if (bankInfo != null && bankInfo.isCrossBorderFintech) {
      notices.add(
        SecurityNotice(
          severity: SecurityNoticeSeverity.warning,
          title: 'Hinweis zur Empfängerbank: ${bankInfo.displayName}',
          description:
              'Das Konto liegt bei einer internationalen Online-/Fintech-Bank (${bankInfo.countryName}). '
              'Prüfen Sie genau, ob Sie diese Bank für «${scanned.creditorName}» wirklich erwarten.',
        ),
      );
    }

    if (scanned.amount == null) {
      notices.add(
        const SecurityNotice(
          severity: SecurityNoticeSeverity.info,
          title: 'Offener Betrag',
          description:
              'Im QR-Code ist kein fester Betrag hinterlegt. Prüfen Sie den Betrag direkt auf der Papierrechnung.',
        ),
      );
    }

    return notices;
  }
}
