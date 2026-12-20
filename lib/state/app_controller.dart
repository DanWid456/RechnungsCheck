import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/online_check_result.dart';
import '../models/payment_qr_data.dart';
import '../models/scan_history_entry.dart';
import '../models/trusted_recipient.dart';
import '../models/verification_result.dart';
import '../services/iban_validator.dart';
import '../services/local_database.dart';
import '../services/online_verification_service.dart';
import '../services/qr_bill_parser.dart';
import '../services/recipient_matcher.dart';

class AppController extends ChangeNotifier {
  AppController({
    LocalDatabase? database,
    OnlineVerificationService? onlineService,
    this.enablePersistence = true,
  })  : _database = database ?? LocalDatabase(),
        _onlineService = onlineService ?? OnlineVerificationService();

  static const _prefCompactText = 'compact_text';
  static const _prefHapticWarnings = 'haptic_warnings';

  final LocalDatabase _database;
  final OnlineVerificationService _onlineService;
  final bool enablePersistence;

  List<TrustedRecipient> _recipients = const [];
  List<ScanHistoryEntry> _history = const [];
  bool _isLoading = true;
  bool _compactText = false;
  bool _hapticWarnings = true;
  int _nextMemoryRecipientId = 1;
  int _nextMemoryHistoryId = 1;

  List<TrustedRecipient> get recipients => _recipients;
  List<ScanHistoryEntry> get history => _history;
  bool get isLoading => _isLoading;
  bool get compactText => _compactText;
  bool get hapticWarnings => _hapticWarnings;

  /// Standard ist bereits gross und gut lesbar (1.0).
  /// Mit «Kleinere Schrift» wird kompakt auf 0.86 skaliert.
  double get textScaleFactor => _compactText ? 0.86 : 1.0;

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    if (enablePersistence) {
      try {
        final prefs = await SharedPreferences.getInstance();
        _compactText = prefs.getBool(_prefCompactText) ?? false;
        _hapticWarnings = prefs.getBool(_prefHapticWarnings) ?? true;
        _recipients = await _database.getAllRecipients();
        _history = await _database.getRecentHistory(limit: 20);
      } catch (e) {
        debugPrint('Initialisierung fehlgeschlagen: $e');
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> setCompactText(bool enabled) async {
    _compactText = enabled;
    notifyListeners();
    if (enablePersistence) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefCompactText, enabled);
    }
  }

  Future<void> setHapticWarnings(bool enabled) async {
    _hapticWarnings = enabled;
    notifyListeners();
    if (enablePersistence) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefHapticWarnings, enabled);
    }
  }

  /// Parst einen QR-Code, gleicht ihn mit dem Adressbuch ab und protokolliert den Scan lokal.
  Future<({VerificationResult? result, String? error})> inspectQrPayload(
    String rawPayload,
  ) async {
    final parsed = QrBillParser.parse(rawPayload);
    if (!parsed.isSuccess || parsed.data == null) {
      return (result: null, error: parsed.errorMessage ?? 'Unbekannter QR-Code');
    }

    final data = parsed.data!;
    final result = RecipientMatcher.match(data, _recipients);

    final entry = ScanHistoryEntry(
      id: enablePersistence ? null : _nextMemoryHistoryId++,
      recipientName: data.creditorName,
      iban: data.normalizedIban,
      formattedAmount: data.formattedAmount,
      status: result.status,
      scannedAt: DateTime.now(),
    );

    if (enablePersistence) {
      await _database.addHistoryEntry(entry);
      _history = await _database.getRecentHistory(limit: 20);
    } else {
      _history = [entry, ..._history].take(20).toList();
    }
    notifyListeners();

    return (result: result, error: null);
  }

  /// Speichert Name & Adresse automatisch zur IBAN im lokalen Adressbuch (jederzeit löschbar).
  Future<TrustedRecipient> saveVerifiedRecipient(
    PaymentQrData data, {
    String note = '',
  }) async {
    final now = DateTime.now();
    final recipient = TrustedRecipient(
      name: data.creditorName.trim(),
      normalizedName: RecipientMatcher.normalizeName(data.creditorName),
      iban: data.normalizedIban,
      street: data.streetLine,
      postalCode: data.creditorPostalCode.trim(),
      city: data.creditorCity.trim(),
      country: data.creditorCountry.trim().isEmpty
          ? data.ibanCountryCode
          : data.creditorCountry.trim(),
      bankName: data.detectedBankName ?? IbanValidator.countryName(data.iban),
      note: note.trim(),
      verifiedAt: now,
      lastCheckedAt: now,
      checkCount: 1,
    );

    if (enablePersistence) {
      final saved = await _database.saveRecipient(recipient);
      _recipients = await _database.getAllRecipients();
      notifyListeners();
      return saved;
    } else {
      final existingIdx = _recipients.indexWhere(
        (r) => IbanValidator.normalize(r.iban) == recipient.iban,
      );
      if (existingIdx >= 0) {
        final current = _recipients[existingIdx];
        final updated = recipient.copyWith(
          id: current.id,
          verifiedAt: current.verifiedAt,
          checkCount: current.checkCount + 1,
          note: note.trim().isEmpty ? current.note : note.trim(),
        );
        _recipients = [
          for (var i = 0; i < _recipients.length; i++)
            if (i == existingIdx) updated else _recipients[i],
        ];
        notifyListeners();
        return updated;
      }
      final saved = recipient.copyWith(id: _nextMemoryRecipientId++);
      _recipients = [..._recipients, saved]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      notifyListeners();
      return saved;
    }
  }

  /// Bestätigt die bewusste Kontrolle eines bekannten Empfängers und hält Adresse aktuell.
  Future<void> confirmKnownRecipient(
    TrustedRecipient recipient, {
    PaymentQrData? latestData,
  }) async {
    if (recipient.id == null) return;
    if (latestData != null && latestData.streetLine.isNotEmpty) {
      final updated = recipient.copyWith(
        street: latestData.streetLine,
        postalCode: latestData.creditorPostalCode.isNotEmpty
            ? latestData.creditorPostalCode
            : recipient.postalCode,
        city: latestData.creditorCity.isNotEmpty
            ? latestData.creditorCity
            : recipient.city,
        lastCheckedAt: DateTime.now(),
        checkCount: recipient.checkCount + 1,
      );
      await updateRecipient(updated);
      return;
    }

    if (enablePersistence) {
      await _database.markRecipientChecked(recipient.id!);
      _recipients = await _database.getAllRecipients();
    } else {
      _recipients = _recipients
          .map(
            (r) => r.id == recipient.id
                ? r.copyWith(
                    checkCount: r.checkCount + 1,
                    lastCheckedAt: DateTime.now(),
                  )
                : r,
          )
          .toList();
    }
    notifyListeners();
  }

  /// Ersetzt nach ausdrücklicher Doppelbestätigung die IBAN eines bestehenden Empfängers.
  Future<void> replaceRecipientIban(
    TrustedRecipient existing,
    PaymentQrData newData,
  ) async {
    if (existing.id == null) return;
    final now = DateTime.now();
    final updated = existing.copyWith(
      iban: newData.normalizedIban,
      street: newData.streetLine.isNotEmpty ? newData.streetLine : existing.street,
      postalCode: newData.creditorPostalCode.isNotEmpty
          ? newData.creditorPostalCode
          : existing.postalCode,
      city: newData.creditorCity.isNotEmpty ? newData.creditorCity : existing.city,
      country: newData.creditorCountry.isNotEmpty
          ? newData.creditorCountry
          : existing.country,
      bankName: newData.detectedBankName ?? IbanValidator.countryName(newData.iban),
      verifiedAt: now,
      lastCheckedAt: now,
      checkCount: existing.checkCount + 1,
    );
    await updateRecipient(updated);
  }

  Future<void> addManualRecipient({
    required String name,
    required String iban,
    String street = '',
    String postalCode = '',
    String city = '',
    String country = 'CH',
    String note = '',
  }) async {
    final cleanIban = IbanValidator.normalize(iban);
    final now = DateTime.now();
    final recipient = TrustedRecipient(
      name: name.trim(),
      normalizedName: RecipientMatcher.normalizeName(name),
      iban: cleanIban,
      street: street.trim(),
      postalCode: postalCode.trim(),
      city: city.trim(),
      country: country.trim().toUpperCase(),
      bankName:
          IbanValidator.lookupSwissBankName(cleanIban) ??
          IbanValidator.countryName(cleanIban),
      note: note.trim(),
      verifiedAt: now,
      lastCheckedAt: now,
      checkCount: 1,
    );

    if (enablePersistence) {
      await _database.saveRecipient(recipient);
      _recipients = await _database.getAllRecipients();
    } else {
      _recipients = [
        ..._recipients,
        recipient.copyWith(id: _nextMemoryRecipientId++),
      ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    notifyListeners();
  }

  Future<void> updateRecipient(TrustedRecipient recipient) async {
    if (enablePersistence) {
      await _database.updateRecipient(recipient);
      _recipients = await _database.getAllRecipients();
    } else {
      _recipients = _recipients
          .map((r) => r.id == recipient.id ? recipient : r)
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    notifyListeners();
  }

  Future<void> deleteRecipient(int id) async {
    if (enablePersistence) {
      await _database.deleteRecipient(id);
      _recipients = await _database.getAllRecipients();
    } else {
      _recipients = _recipients.where((r) => r.id != id).toList();
    }
    notifyListeners();
  }

  Future<void> deleteHistoryEntry(int id) async {
    if (enablePersistence) {
      await _database.deleteHistoryEntry(id);
      _history = await _database.getRecentHistory(limit: 20);
    } else {
      _history = _history.where((e) => e.id != id).toList();
    }
    notifyListeners();
  }

  Future<void> clearHistory() async {
    if (enablePersistence) {
      await _database.clearHistory();
    }
    _history = const [];
    notifyListeners();
  }

  /// Startet auf ausdrücklichen Wunsch des Nutzers die Online-Gegenprüfung von Name & Adresse.
  /// IBAN, Betrag und Referenz werden NICHT übergeben.
  Future<OnlineCheckResult> runOnlineCrossCheck(PaymentQrData data) {
    return _onlineService.verifyNameAndAddress(
      creditorName: data.creditorName,
      street: data.streetLine,
      postalCode: data.creditorPostalCode,
      city: data.creditorCity,
      country: data.creditorCountry,
    );
  }
}
