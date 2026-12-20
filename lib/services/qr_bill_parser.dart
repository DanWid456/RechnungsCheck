import '../models/payment_qr_data.dart';
import 'bank_directory_service.dart';
import 'iban_validator.dart';

class QrParseResult {
  const QrParseResult.success(this.data) : errorMessage = null;
  const QrParseResult.failure(this.errorMessage) : data = null;

  final PaymentQrData? data;
  final String? errorMessage;

  bool get isSuccess => data != null;
}

class QrBillParser {
  /// Parst Schweizer QR-Rechnungen (SIX SPC 0200) sowie europäische GiroCodes (EPC BCD).
  static QrParseResult parse(
    String rawPayload, {
    BankDirectoryService? bankDirectory,
  }) {
    final normalized = rawPayload.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized.split('\n');

    if (lines.isEmpty || lines.first.trim().isEmpty) {
      return const QrParseResult.failure(
        'Der QR-Code enthält keine lesbaren Daten.',
      );
    }

    final directory = bankDirectory ?? BankDirectoryService.instance;
    final header = lines.first.trim();
    if (header == 'SPC') {
      return _parseSwissQrBill(rawPayload, lines, directory);
    }
    if (header == 'BCD') {
      return _parseSepaGiroCode(rawPayload, lines, directory);
    }

    if (header.startsWith('http://') || header.startsWith('https://')) {
      return const QrParseResult.failure(
        'Dies ist ein Internet-Link und keine QR-Rechnung. '
        'Bitte halten Sie die Kamera über den QR-Code im Zahlteil.',
      );
    }

    return const QrParseResult.failure(
      'Kein gültiger Zahlungs-QR-Code erkannt. '
      'Unterstützt werden Schweizer QR-Rechnungen (CH/LI) und europäische GiroCodes (SEPA).',
    );
  }

  static QrParseResult _parseSwissQrBill(
    String rawPayload,
    List<String> lines,
    BankDirectoryService directory,
  ) {
    // SIX Swiss Payment Standards v2.0 verlangt mindestens 31 Zeilen (Index 0..30).
    if (lines.length < 30) {
      return const QrParseResult.failure(
        'Unvollständige Schweizer QR-Rechnung. Bitte den QR-Code erneut sauber scannen.',
      );
    }

    String lineAt(int index) =>
        index < lines.length ? lines[index].trim() : '';

    final version = lineAt(1);
    if (version != '0200') {
      return QrParseResult.failure(
        'Nicht unterstützte QR-Rechnungs-Version ($version). Erwartet wird Version 0200.',
      );
    }

    final iban = IbanValidator.normalize(lineAt(3));
    if (iban.isEmpty) {
      return const QrParseResult.failure(
        'Im QR-Code fehlt die Kontonummer (IBAN).',
      );
    }

    final addressType = lineAt(4).toUpperCase();
    final creditorName = lineAt(5);
    if (creditorName.isEmpty) {
      return const QrParseResult.failure(
        'Im QR-Code fehlt der Empfängername.',
      );
    }

    String street = '';
    String buildingNumber = '';
    String postalCode = '';
    String city = '';
    final country = lineAt(10).toUpperCase();

    if (addressType == 'K') {
      // Kombinierte Adresse: Zeile 6 = Strasse/Nr, Zeile 7 = PLZ + Ort
      street = lineAt(6);
      final combinedCity = lineAt(7);
      final plzMatch = RegExp(r'^([0-9]{4,5})\s+(.+)$').firstMatch(combinedCity);
      if (plzMatch != null) {
        postalCode = plzMatch.group(1)!.trim();
        city = plzMatch.group(2)!.trim();
      } else {
        city = combinedCity;
      }
    } else {
      // Strukturierte Adresse ('S')
      street = lineAt(6);
      buildingNumber = lineAt(7);
      postalCode = lineAt(8);
      city = lineAt(9);
    }

    final amountRaw = lineAt(18).replaceAll(',', '.');
    final double? amount = amountRaw.isEmpty ? null : double.tryParse(amountRaw);
    final currency = lineAt(19).isEmpty ? 'CHF' : lineAt(19).toUpperCase();

    final debtorName = lineAt(21);
    final referenceType = lineAt(27).toUpperCase();
    final reference = lineAt(28);
    final unstructuredMessage = lineAt(29);

    final bankInfo = directory.lookupOffline(iban);

    return QrParseResult.success(
      PaymentQrData(
        format: PaymentQrFormat.swissQrBill,
        rawPayload: rawPayload,
        iban: iban,
        creditorName: creditorName,
        creditorStreet: street,
        creditorBuildingNumber: buildingNumber,
        creditorPostalCode: postalCode,
        creditorCity: city,
        creditorCountry: country,
        amount: amount,
        currency: currency,
        referenceType: referenceType,
        reference: reference,
        unstructuredMessage: unstructuredMessage,
        debtorName: debtorName,
        bic: bankInfo.bic,
        isQrIban: IbanValidator.isSwissQrIban(iban),
        isIbanChecksumValid: IbanValidator.isValid(iban),
        detectedBankName: bankInfo.hasBankName ? bankInfo.name : null,
        bankInfo: bankInfo,
      ),
    );
  }

  static QrParseResult _parseSepaGiroCode(
    String rawPayload,
    List<String> lines,
    BankDirectoryService directory,
  ) {
    // EPC069-12: mindestens 7 Zeilen (BCD, Version, Charset, SCT, BIC, Name, IBAN)
    if (lines.length < 7) {
      return const QrParseResult.failure(
        'Unvollständiger SEPA-GiroCode. Bitte erneut scannen.',
      );
    }

    String lineAt(int index) =>
        index < lines.length ? lines[index].trim() : '';

    final identification = lineAt(3).toUpperCase();
    if (identification != 'SCT') {
      return const QrParseResult.failure(
        'Nicht unterstützter EPC-Code (kein SEPA-Überweisungsauftrag SCT).',
      );
    }

    final qrBic = lineAt(4);
    final creditorName = lineAt(5);
    final iban = IbanValidator.normalize(lineAt(6));

    if (creditorName.isEmpty || iban.isEmpty) {
      return const QrParseResult.failure(
        'Im GiroCode fehlen Empfängername oder IBAN.',
      );
    }

    // Betrag im Format "EUR123.45" oder leer
    final amountField = lineAt(7);
    double? amount;
    String currency = 'EUR';
    if (amountField.isNotEmpty) {
      final match =
          RegExp(r'^([A-Z]{3})\s*([0-9]+(?:[.,][0-9]{1,2})?)$').firstMatch(
        amountField.toUpperCase(),
      );
      if (match != null) {
        currency = match.group(1)!;
        amount = double.tryParse(match.group(2)!.replaceAll(',', '.'));
      }
    }

    final reference = lineAt(9);
    final unstructuredMessage = lineAt(10).isNotEmpty ? lineAt(10) : lineAt(11);
    final country = iban.length >= 2 ? iban.substring(0, 2) : '';
    final bankInfo = directory.lookupOffline(iban);
    final resolvedBic = qrBic.isNotEmpty ? qrBic : bankInfo.bic;
    final enrichedBankInfo =
        resolvedBic.isNotEmpty && bankInfo.bic.isEmpty
            ? bankInfo.copyWith(bic: resolvedBic)
            : bankInfo;

    return QrParseResult.success(
      PaymentQrData(
        format: PaymentQrFormat.sepaGiroCode,
        rawPayload: rawPayload,
        iban: iban,
        creditorName: creditorName,
        creditorCountry: country,
        amount: amount,
        currency: currency,
        referenceType: reference.isNotEmpty ? 'SCOR' : 'NON',
        reference: reference,
        unstructuredMessage: unstructuredMessage,
        bic: resolvedBic,
        isQrIban: IbanValidator.isSwissQrIban(iban),
        isIbanChecksumValid: IbanValidator.isValid(iban),
        detectedBankName:
            enrichedBankInfo.hasBankName ? enrichedBankInfo.name : null,
        bankInfo: enrichedBankInfo,
      ),
    );
  }
}
