class TrustedRecipient {
  const TrustedRecipient({
    this.id,
    required this.name,
    required this.normalizedName,
    required this.iban,
    required this.street,
    required this.postalCode,
    required this.city,
    required this.country,
    this.bankName = '',
    this.note = '',
    required this.verifiedAt,
    required this.lastCheckedAt,
    this.checkCount = 1,
  });

  final int? id;
  final String name;
  final String normalizedName;
  final String iban;
  final String street;
  final String postalCode;
  final String city;
  final String country;
  final String bankName;
  final String note;
  final DateTime verifiedAt;
  final DateTime lastCheckedAt;
  final int checkCount;

  String get formattedAddress {
    final lines = <String>[];
    if (street.trim().isNotEmpty) {
      lines.add(street.trim());
    }
    final cityPart = [postalCode.trim(), city.trim()]
        .where((s) => s.isNotEmpty)
        .join(' ');
    if (cityPart.isNotEmpty) {
      final countrySuffix =
          country.trim().isNotEmpty && country.trim().toUpperCase() != 'CH'
              ? ' (${country.trim().toUpperCase()})'
              : '';
      lines.add('$cityPart$countrySuffix');
    } else if (country.trim().isNotEmpty) {
      lines.add(country.trim().toUpperCase());
    }
    return lines.join('\n');
  }

  String get singleLineAddress => formattedAddress.replaceAll('\n', ', ');

  TrustedRecipient copyWith({
    int? id,
    String? name,
    String? normalizedName,
    String? iban,
    String? street,
    String? postalCode,
    String? city,
    String? country,
    String? bankName,
    String? note,
    DateTime? verifiedAt,
    DateTime? lastCheckedAt,
    int? checkCount,
  }) {
    return TrustedRecipient(
      id: id ?? this.id,
      name: name ?? this.name,
      normalizedName: normalizedName ?? this.normalizedName,
      iban: iban ?? this.iban,
      street: street ?? this.street,
      postalCode: postalCode ?? this.postalCode,
      city: city ?? this.city,
      country: country ?? this.country,
      bankName: bankName ?? this.bankName,
      note: note ?? this.note,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      checkCount: checkCount ?? this.checkCount,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'normalized_name': normalizedName,
      'iban': iban,
      'street': street,
      'postal_code': postalCode,
      'city': city,
      'country': country,
      'bank_name': bankName,
      'note': note,
      'verified_at': verifiedAt.millisecondsSinceEpoch,
      'last_checked_at': lastCheckedAt.millisecondsSinceEpoch,
      'check_count': checkCount,
    };
  }

  factory TrustedRecipient.fromMap(Map<String, Object?> map) {
    return TrustedRecipient(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      normalizedName: (map['normalized_name'] as String?) ?? '',
      iban: (map['iban'] as String?) ?? '',
      street: (map['street'] as String?) ?? '',
      postalCode: (map['postal_code'] as String?) ?? '',
      city: (map['city'] as String?) ?? '',
      country: (map['country'] as String?) ?? '',
      bankName: (map['bank_name'] as String?) ?? '',
      note: (map['note'] as String?) ?? '',
      verifiedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['verified_at'] as int?) ?? 0,
      ),
      lastCheckedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['last_checked_at'] as int?) ?? 0,
      ),
      checkCount: (map['check_count'] as int?) ?? 1,
    );
  }
}
