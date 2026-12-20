enum OnlineCheckState {
  idle,
  loading,
  verified,
  partialOrUncertain,
  warning,
  error,
}

class ZefixCandidate {
  const ZefixCandidate({
    required this.name,
    required this.statusRaw,
    required this.statusLabel,
    required this.isActive,
    required this.isInactiveWarning,
    this.ehraid,
    this.legalSeat = '',
    this.uid = '',
    this.registeredAddress = '',
    this.registeredStreet = '',
    this.registeredPostalCode = '',
    this.registeredCity = '',
    this.registeredPoBox = '',
  });

  final String name;
  final String statusRaw;
  final String statusLabel;
  final bool isActive;
  final bool isInactiveWarning;
  final int? ehraid;
  final String legalSeat;
  final String uid;
  final String registeredAddress;
  final String registeredStreet;
  final String registeredPostalCode;
  final String registeredCity;
  final String registeredPoBox;
}

class AddressCheckFinding {
  const AddressCheckFinding({
    required this.existsInRegister,
    required this.summary,
    this.searchQuery = '',
    this.isPostfach = false,
    this.plzOrCityVerified = false,
    this.matchedLabel,
    this.returnedLabels = const [],
    this.errorDetail,
  });

  final bool existsInRegister;
  final String summary;
  final String searchQuery;
  final bool isPostfach;
  final bool plzOrCityVerified;
  final String? matchedLabel;
  final List<String> returnedLabels;
  final String? errorDetail;
}

class CompanyCheckFinding {
  const CompanyCheckFinding({
    required this.foundInRegister,
    required this.isActive,
    required this.cityMatches,
    required this.summary,
    this.isInactiveWarning = false,
    this.addressMatches,
    this.searchQuery = '',
    this.matchedCandidate,
    this.candidates = const [],
    this.errorDetail,
  });

  final bool foundInRegister;
  final bool isActive;
  final bool isInactiveWarning;
  final bool cityMatches;
  final bool? addressMatches;
  final String summary;
  final String searchQuery;
  final ZefixCandidate? matchedCandidate;
  final List<ZefixCandidate> candidates;
  final String? errorDetail;

  String? get officialName => matchedCandidate?.name;
  String? get officialSeat => matchedCandidate?.legalSeat;
  String? get uid => matchedCandidate?.uid;
  String? get statusText => matchedCandidate?.statusLabel;
  String? get registeredAddress => matchedCandidate?.registeredAddress;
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
        details = 'Prüfe Handelsregister (ZEFIX) und Adressregister (geo.admin.ch).',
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
