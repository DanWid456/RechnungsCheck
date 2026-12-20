enum OnlineCheckState {
  idle,
  loading,
  verified,
  partialOrUncertain,
  warning,
  error,
}

class AddressCheckFinding {
  const AddressCheckFinding({
    required this.existsInRegister,
    required this.summary,
    this.matchedLabel,
  });

  final bool existsInRegister;
  final String summary;
  final String? matchedLabel;
}

class CompanyCheckFinding {
  const CompanyCheckFinding({
    required this.foundInRegister,
    required this.isActive,
    required this.cityMatches,
    required this.summary,
    this.officialName,
    this.officialSeat,
    this.uid,
    this.statusText,
  });

  final bool foundInRegister;
  final bool isActive;
  final bool cityMatches;
  final String summary;
  final String? officialName;
  final String? officialSeat;
  final String? uid;
  final String? statusText;
}

class OnlineCheckResult {
  const OnlineCheckResult({
    required this.state,
    required this.headline,
    required this.details,
    this.addressFinding,
    this.companyFinding,
    this.checkedAt,
  });

  const OnlineCheckResult.idle()
      : state = OnlineCheckState.idle,
        headline = '',
        details = '',
        addressFinding = null,
        companyFinding = null,
        checkedAt = null;

  const OnlineCheckResult.loading()
      : state = OnlineCheckState.loading,
        headline = 'Online-Gegenprüfung läuft …',
        details = 'Prüfe Adresse (geo.admin.ch) und Handelsregister (ZEFIX).',
        addressFinding = null,
        companyFinding = null,
        checkedAt = null;

  final OnlineCheckState state;
  final String headline;
  final String details;
  final AddressCheckFinding? addressFinding;
  final CompanyCheckFinding? companyFinding;
  final DateTime? checkedAt;
}
