enum BankInfoSource {
  offlineDirectory,
  onlineAnonymous,
  fallbackOnly,
}

class BankInfo {
  const BankInfo({
    required this.countryCode,
    required this.countryName,
    this.bankCode = '',
    this.name = '',
    this.street = '',
    this.postalCode = '',
    this.city = '',
    this.bic = '',
    this.isQrIban = false,
    this.isCrossBorderFintech = false,
    this.source = BankInfoSource.fallbackOnly,
  });

  final String countryCode;
  final String countryName;
  final String bankCode;
  final String name;
  final String street;
  final String postalCode;
  final String city;
  final String bic;
  final bool isQrIban;
  final bool isCrossBorderFintech;
  final BankInfoSource source;

  bool get hasBankName => name.trim().isNotEmpty;

  String get cityLine {
    final parts = [postalCode.trim(), city.trim()]
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.join(' ');
  }

  String get formattedAddress {
    final parts = <String>[];
    if (street.trim().isNotEmpty) {
      parts.add(street.trim());
    }
    if (cityLine.isNotEmpty) {
      parts.add(cityLine);
    }
    return parts.join(', ');
  }

  bool get hasAddress => formattedAddress.isNotEmpty;

  String get displayName =>
      hasBankName ? name.trim() : 'Bank in $countryName';

  /// Kompakte Anzeige für Listen / Adressbuch (z. B. "PostFinance AG · 3030 Bern").
  String get shortSummary {
    if (hasBankName && city.trim().isNotEmpty) {
      return '${name.trim()} · ${city.trim()}';
    }
    if (hasBankName) return '${name.trim()} ($countryName)';
    return countryName;
  }

  BankInfo copyWith({
    String? countryCode,
    String? countryName,
    String? bankCode,
    String? name,
    String? street,
    String? postalCode,
    String? city,
    String? bic,
    bool? isQrIban,
    bool? isCrossBorderFintech,
    BankInfoSource? source,
  }) {
    return BankInfo(
      countryCode: countryCode ?? this.countryCode,
      countryName: countryName ?? this.countryName,
      bankCode: bankCode ?? this.bankCode,
      name: name ?? this.name,
      street: street ?? this.street,
      postalCode: postalCode ?? this.postalCode,
      city: city ?? this.city,
      bic: bic ?? this.bic,
      isQrIban: isQrIban ?? this.isQrIban,
      isCrossBorderFintech: isCrossBorderFintech ?? this.isCrossBorderFintech,
      source: source ?? this.source,
    );
  }
}
