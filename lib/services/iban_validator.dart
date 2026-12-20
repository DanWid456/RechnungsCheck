class IbanValidator {
  static const Map<String, int> _expectedLengths = {
    'CH': 21,
    'LI': 21,
    'DE': 22,
    'AT': 20,
    'FR': 27,
    'IT': 27,
    'NL': 18,
    'BE': 16,
    'LU': 20,
    'ES': 24,
    'GB': 22,
    'IE': 22,
    'PT': 25,
    'PL': 28,
    'LT': 20,
    'CZ': 24,
    'SK': 24,
    'HU': 28,
    'RO': 24,
    'BG': 22,
    'HR': 21,
    'SI': 19,
    'EE': 20,
    'LV': 21,
    'FI': 18,
    'SE': 24,
    'DK': 18,
    'NO': 15,
    'GR': 27,
    'CY': 28,
    'MT': 31,
  };

  static const Map<String, String> _countryNames = {
    'CH': 'Schweiz',
    'LI': 'Liechtenstein',
    'DE': 'Deutschland',
    'AT': 'Österreich',
    'FR': 'Frankreich',
    'IT': 'Italien',
    'NL': 'Niederlande',
    'BE': 'Belgien',
    'LU': 'Luxemburg',
    'ES': 'Spanien',
    'GB': 'Grossbritannien',
    'IE': 'Irland',
    'PT': 'Portugal',
    'PL': 'Polen',
    'LT': 'Litauen',
    'CY': 'Zypern',
    'MT': 'Malta',
    'BG': 'Bulgarien',
    'RO': 'Rumänien',
    'HU': 'Ungarn',
    'CZ': 'Tschechien',
    'SK': 'Slowakei',
    'HR': 'Kroatien',
    'SI': 'Slowenien',
    'EE': 'Estland',
    'LV': 'Lettland',
    'FI': 'Finnland',
    'SE': 'Schweden',
    'DK': 'Dänemark',
    'NO': 'Norwegen',
    'GR': 'Griechenland',
  };

  static String normalize(String iban) {
    return iban.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  }

  /// Formatiert die IBAN in gut lesbare 4er-Blöcke (z. B. CH93 0076 2011 ...).
  static String format(String iban) {
    final clean = normalize(iban);
    if (clean.isEmpty) return '';
    final buffer = StringBuffer();
    for (var i = 0; i < clean.length; i++) {
      if (i > 0 && i % 4 == 0) {
        buffer.write(' ');
      }
      buffer.write(clean[i]);
    }
    return buffer.toString();
  }

  static int? expectedLengthForCountry(String countryCode) {
    return _expectedLengths[countryCode.toUpperCase()];
  }

  /// Berechnet den ISO-13616 Mod-97-Rest eines alphanumerischen IBAN-Strings.
  static int computeMod97(String rearranged) {
    var remainder = 0;
    for (var i = 0; i < rearranged.length; i++) {
      final code = rearranged.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        remainder = (remainder * 10 + (code - 48)) % 97;
      } else if (code >= 65 && code <= 90) {
        final value = code - 55; // A=10 .. Z=35
        remainder = (remainder * 100 + value) % 97;
      } else {
        return -1;
      }
    }
    return remainder;
  }

  /// Prüft Struktur, Länderlänge und ISO-13616 Mod-97-Prüfziffer.
  static bool isValid(String iban) {
    final clean = normalize(iban);
    if (clean.length < 15 || clean.length > 34) return false;
    if (!RegExp(r'^[A-Z]{2}[0-9]{2}[A-Z0-9]+$').hasMatch(clean)) return false;

    final country = clean.substring(0, 2);
    final expected = _expectedLengths[country];
    if (expected != null && clean.length != expected) {
      return false;
    }

    // Ersten 4 Zeichen ans Ende verschieben und Mod-97 prüfen.
    final rearranged = '${clean.substring(4)}${clean.substring(0, 4)}';
    return computeMod97(rearranged) == 1;
  }

  /// Erkennt Schweizer/Liechtensteiner QR-IBAN (IID zwischen 30000 und 31999).
  static bool isSwissQrIban(String iban) {
    final clean = normalize(iban);
    if (clean.length != 21) return false;
    final country = clean.substring(0, 2);
    if (country != 'CH' && country != 'LI') return false;
    final iid = int.tryParse(clean.substring(4, 9));
    return iid != null && iid >= 30000 && iid <= 31999;
  }

  static String countryName(String ibanOrCountryCode) {
    final clean = normalize(ibanOrCountryCode);
    if (clean.length < 2) return 'Unbekannt';
    final code = clean.substring(0, 2);
    return _countryNames[code] ?? 'Ausland ($code)';
  }

  /// Schnelle Fallback-Erkennung bekannter CH/LI-Banken (falls das Offline-Verzeichnis noch nicht geladen wurde).
  static String? lookupSwissBankName(String iban) {
    final clean = normalize(iban);
    if (clean.length != 21) return null;
    final country = clean.substring(0, 2);
    if (country != 'CH' && country != 'LI') return null;

    final iid = int.tryParse(clean.substring(4, 9));
    if (iid == null) return null;

    if (iid == 9000 || (iid >= 9000 && iid <= 9999)) {
      return 'PostFinance';
    }
    if (iid >= 200 && iid <= 299) {
      return 'UBS Switzerland AG';
    }
    if (iid >= 4000 && iid <= 4999) {
      return 'UBS / ehem. Credit Suisse';
    }
    if (iid == 700 || (iid >= 700 && iid <= 759)) {
      return 'Zürcher Kantonalbank (ZKB)';
    }
    if (iid == 761) return 'Aargauische Kantonalbank';
    if (iid == 762) return 'Appenzeller Kantonalbank';
    if (iid == 764) return 'Banca dello Stato del Cantone Ticino';
    if (iid == 765) return 'Banque Cantonale du Valais';
    if (iid == 766) return 'Banque Cantonale Neuchâteloise';
    if (iid == 767) return 'Banque Cantonale Vaudoise (BCV)';
    if (iid == 768) return 'Banque Cantonale de Fribourg';
    if (iid == 769) return 'Basellandschaftliche Kantonalbank';
    if (iid == 770) return 'Basler Kantonalbank (BKB)';
    if (iid == 773) return 'Glarner Kantonalbank';
    if (iid == 774) return 'Graubündner Kantonalbank (GKB)';
    if (iid == 777) return 'Schwyzer Kantonalbank';
    if (iid == 778) return 'Luzerner Kantonalbank (LUKB)';
    if (iid == 779) return 'Nidwaldner Kantonalbank';
    if (iid == 780) return 'Obwaldner Kantonalbank';
    if (iid == 781) return 'St.Galler Kantonalbank (SGKB)';
    if (iid == 782) return 'Schaffhauser Kantonalbank';
    if (iid == 784) return 'Thurgauer Kantonalbank (TKB)';
    if (iid == 785) return 'Urner Kantonalbank';
    if (iid == 787) return 'Zuger Kantonalbank';
    if (iid == 788) return 'Banque Cantonale de Genève (BCGE)';
    if (iid == 789) return 'Banque Cantonale du Jura';
    if (iid == 790) return 'Berner Kantonalbank (BEKB)';
    if (iid == 6300) return 'Valiant Bank';
    if (iid == 8401) return 'Migros Bank';
    if (iid == 8440) return 'Bank Cler';
    if (iid == 8390) return 'Alternative Bank Schweiz (ABS)';
    if (iid == 8800) return 'Liechtensteinische Landesbank (LLB)';
    if (iid == 8810) return 'LGT Bank (Liechtenstein)';
    if (iid == 8805) return 'VP Bank (Liechtenstein)';
    if (iid >= 80000 && iid <= 81499) {
      return 'Raiffeisenbank Schweiz';
    }
    if (iid >= 30000 && iid <= 31999) {
      return 'Schweizer Bank (QR-IBAN)';
    }

    return country == 'LI' ? 'Bank in Liechtenstein' : 'Schweizer Bank';
  }
}
