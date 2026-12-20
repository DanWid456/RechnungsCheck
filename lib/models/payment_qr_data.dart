import 'bank_info.dart';

enum PaymentQrFormat {
  swissQrBill,
  sepaGiroCode,
}

class PaymentQrData {
  const PaymentQrData({
    required this.format,
    required this.rawPayload,
    required this.iban,
    required this.creditorName,
    this.creditorStreet = '',
    this.creditorBuildingNumber = '',
    this.creditorPostalCode = '',
    this.creditorCity = '',
    this.creditorCountry = '',
    this.amount,
    this.currency = 'CHF',
    this.referenceType = '',
    this.reference = '',
    this.unstructuredMessage = '',
    this.debtorName = '',
    this.bic = '',
    this.isQrIban = false,
    this.isIbanChecksumValid = true,
    this.detectedBankName,
    this.bankInfo,
  });

  final PaymentQrFormat format;
  final String rawPayload;
  final String iban;
  final String creditorName;
  final String creditorStreet;
  final String creditorBuildingNumber;
  final String creditorPostalCode;
  final String creditorCity;
  final String creditorCountry;
  final double? amount;
  final String currency;
  final String referenceType;
  final String reference;
  final String unstructuredMessage;
  final String debtorName;
  final String bic;
  final bool isQrIban;
  final bool isIbanChecksumValid;
  final String? detectedBankName;
  final BankInfo? bankInfo;

  String get normalizedIban => iban.replaceAll(RegExp(r'\s+'), '').toUpperCase();

  String get ibanCountryCode =>
      normalizedIban.length >= 2 ? normalizedIban.substring(0, 2) : '';

  bool get isSwissOrLiechtensteinIban =>
      ibanCountryCode == 'CH' || ibanCountryCode == 'LI';

  String get streetLine {
    final parts = [creditorStreet.trim(), creditorBuildingNumber.trim()]
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.join(' ');
  }

  String get cityLine {
    final parts = [creditorPostalCode.trim(), creditorCity.trim()]
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.join(' ');
  }

  String get formattedAddress {
    final lines = <String>[];
    if (streetLine.isNotEmpty) {
      lines.add(streetLine);
    }
    if (cityLine.isNotEmpty) {
      final countrySuffix =
          creditorCountry.isNotEmpty && creditorCountry != 'CH'
              ? ' ($creditorCountry)'
              : '';
      lines.add('$cityLine$countrySuffix');
    } else if (creditorCountry.isNotEmpty) {
      lines.add(creditorCountry);
    }
    return lines.join('\n');
  }

  String get singleLineAddress {
    return formattedAddress.replaceAll('\n', ', ');
  }

  String get formatLabel => switch (format) {
        PaymentQrFormat.swissQrBill => 'Schweizer QR-Rechnung',
        PaymentQrFormat.sepaGiroCode => 'Europäischer GiroCode (SEPA)',
      };

  String get formattedAmount {
    if (amount == null) {
      return 'Offener Betrag ($currency)';
    }
    final fixed = amount!.toStringAsFixed(2);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final decPart = parts[1];
    final buffer = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      final reverseIndex = intPart.length - i;
      buffer.write(intPart[i]);
      if (reverseIndex > 1 && (reverseIndex - 1) % 3 == 0) {
        buffer.write("'");
      }
    }
    return '$currency ${buffer.toString()}.$decPart';
  }
}
