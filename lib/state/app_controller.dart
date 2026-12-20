import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bank_info.dart';
import '../models/payment_qr_data.dart';
import '../models/scan_history_entry.dart';
import '../models/trusted_recipient.dart';
import '../models/verification_result.dart';
import '../services/bank_directory_service.dart';
import '../services/iban_validator.dart';
import '../services/local_database.dart';
import '../services/qr_bill_parser.dart';
import '../services/recipient_matcher.dart';

class AppController extends ChangeNotifier {
  AppController({
    LocalDatabase? database,
    BankDirectoryService? bankDirectory,
    this.enablePersistence = true,
  })  : _database = database ?? LocalDatabase(),
        _bankDirectory = bankDirectory ?? BankDirectoryService.instance;

  static const _prefCompactText = 'compact_text';
  static const _prefHapticWarnings = 'haptic_warnings';

  /// Zeitfenster für die gelbe Doppelzahlungs-Warnung bei Rechnungen ohne Referenznummer.
  static const int noReferenceDuplicateWindowDays = 25;

  final LocalDatabase _database;
  final BankDirectoryService _bankDirectory;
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
  BankDirectoryService get bankDirectory => _bankDirectory;

  /// Standard ist bereits gross und gut lesbar (1.0).
  /// Mit «Kleinere Schrift» wird kompakt auf 0.86 skaliert.
  double get textScaleFactor => _compactText ? 0.86 : 1.0;

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    await _bankDirectory.ensureLoaded();

    if (enablePersistence) {
      try {
        final prefs = await SharedPreferences.getInstance();
        _compactText = prefs.getBool(_prefCompactText) ?? false;
        _hapticWarnings = prefs.getBool(_prefHapticWarnings) ?? true;
        _recipients = await _database.getAllRecipients();
        _history = await _database.getRecentHistory(limit: 200);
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

  /// Prüft, ob eine IBAN aktuell im persönlichen Adressbuch bestätigt/gespeichert ist.
  bool isIbanSavedInAddressBook(String iban) {
    final clean = IbanValidator.normalize(iban);
    if (clean.isEmpty) return false;
    return _recipients.any((r) => IbanValidator.normalize(r.iban) == clean);
  }

  /// Prüft gegen alle bereits bestätigten Einträge unter «Erfasst»,
  /// ob dieselbe oder eine kürzlich ähnliche Rechnung schon erfasst wurde.
  ///
  /// - Mit Referenznummer (QRR/SCOR): Gleiche IBAN + gleiche Referenz -> Rot (exakt dieselbe Rechnung, zeitlich unbegrenzt).
  /// - Ohne Referenznummer: Gleiche IBAN + gleicher Betrag + gleiche Mitteilung
  ///   innert der letzten 25 Tage -> Gelb; älter als 25 Tage -> keine Warnung.
  DuplicateBillInfo? _findDuplicateBill(
    PaymentQrData data, {
    int? excludeEntryId,
    DateTime? now,
  }) {
    final checkTime = now ?? DateTime.now();
    final cleanIban = data.normalizedIban;
    final cleanRef =
        data.reference.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    final cleanMsg = data.unstructuredMessage
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .toLowerCase();

    for (final entry in _history) {
      if (!entry.isConfirmed) continue;
      if (excludeEntryId != null && entry.id == excludeEntryId) continue;

      final entryIban = IbanValidator.normalize(entry.iban);
      if (entryIban != cleanIban) continue;

      if (cleanRef.isNotEmpty) {
        if (entry.normalizedReference == cleanRef) {
          return DuplicateBillInfo(
            type: DuplicateBillMatchType.exactSameBill,
            previousEntry: entry,
          );
        }
      } else {
        if (entry.normalizedReference.isNotEmpty) continue;
        if (entry.formattedAmount != data.formattedAmount) continue;
        if (entry.normalizedMessage != cleanMsg) continue;

        final confirmedAt = entry.confirmedAt!;
        final age = checkTime.difference(confirmedAt);
        if (!age.isNegative &&
            age <= const Duration(days: noReferenceDuplicateWindowDays)) {
          return DuplicateBillInfo(
            type: DuplicateBillMatchType.possibleRecentDuplicate,
            previousEntry: entry,
          );
        }
      }
    }

    return null;
  }

  /// Parst einen QR-Code, gleicht ihn mit Adressbuch & bereits erfassten Rechnungen ab
  /// und protokolliert den Scan lokal unter «Erfasst».
  Future<({VerificationResult? result, String? error})> inspectQrPayload(
    String rawPayload, {
    DateTime? now,
  }) async {
    await _bankDirectory.ensureLoaded();
    final parsed = QrBillParser.parse(
      rawPayload,
      bankDirectory: _bankDirectory,
    );
    if (!parsed.isSuccess || parsed.data == null) {
      return (result: null, error: parsed.errorMessage ?? 'Unbekannter QR-Code');
    }

    final checkTime = now ?? DateTime.now();
    final data = parsed.data!;
    final baseResult = RecipientMatcher.match(data, _recipients);
    final duplicate = _findDuplicateBill(data, now: checkTime);

    // Bei exakt derselben bereits bestätigten Rechnung keinen doppelten «Offen»-Eintrag anlegen.
    if (duplicate?.type == DuplicateBillMatchType.exactSameBill) {
      return (
        result: baseResult.copyWith(duplicateBill: duplicate),
        error: null,
      );
    }

    final cleanRef =
        data.reference.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    final trimmedPayload = rawPayload.trim();

    // Wenn bereits ein identischer unbestätigter («Offen») Eintrag existiert, aktualisieren statt duplizieren.
    final existingOpenIdx = _history.indexWhere(
      (e) => !e.isConfirmed && e.rawPayload.trim() == trimmedPayload,
    );

    int? entryId;
    if (existingOpenIdx >= 0) {
      final existingOpen = _history[existingOpenIdx];
      final updatedOpen = existingOpen.copyWith(
        status: baseResult.status,
        scannedAt: checkTime,
      );
      entryId = updatedOpen.id;
      if (enablePersistence && updatedOpen.id != null) {
        await _database.updateHistoryEntry(updatedOpen);
        _history = await _database.getRecentHistory(limit: 200);
      } else {
        final copy = [..._history];
        copy.removeAt(existingOpenIdx);
        copy.insert(0, updatedOpen);
        _history = copy;
      }
    } else {
      final entry = ScanHistoryEntry(
        id: enablePersistence ? null : _nextMemoryHistoryId++,
        recipientName: data.creditorName,
        iban: data.normalizedIban,
        formattedAmount: data.formattedAmount,
        status: baseResult.status,
        scannedAt: checkTime,
        rawPayload: rawPayload,
        reference: cleanRef,
        message: data.unstructuredMessage.trim(),
      );

      if (enablePersistence) {
        entryId = await _database.addHistoryEntry(entry);
        _history = await _database.getRecentHistory(limit: 200);
      } else {
        entryId = entry.id;
        _history = [entry, ..._history].take(200).toList();
      }
    }

    notifyListeners();

    return (
      result: baseResult.copyWith(
        duplicateBill: duplicate,
        historyEntryId: entryId,
      ),
      error: null,
    );
  }

  /// Öffnet einen bestehenden Eintrag aus «Erfasst» erneut gegen den aktuellen Stand des Adressbuchs
  /// (ohne einen doppelten Eintrag anzulegen).
  Future<({VerificationResult? result, String? error})> reopenHistoryEntry(
    ScanHistoryEntry entry, {
    DateTime? now,
  }) async {
    if (!entry.canReopen) {
      return (
        result: null,
        error:
            'Dieser ältere Eintrag enthält noch keine vollständigen QR-Daten. Bitte die Rechnung erneut scannen.',
      );
    }
    await _bankDirectory.ensureLoaded();
    final parsed = QrBillParser.parse(
      entry.rawPayload,
      bankDirectory: _bankDirectory,
    );
    if (!parsed.isSuccess || parsed.data == null) {
      return (
        result: null,
        error: parsed.errorMessage ?? 'Eintrag konnte nicht wiederhergestellt werden.',
      );
    }
    final baseResult = RecipientMatcher.match(parsed.data!, _recipients);

    if (entry.isConfirmed) {
      return (
        result: baseResult.copyWith(
          historyEntryId: entry.id,
          isViewingConfirmedEntry: true,
          viewingConfirmedAt: entry.confirmedAt,
        ),
        error: null,
      );
    }

    final duplicate = _findDuplicateBill(
      parsed.data!,
      excludeEntryId: entry.id,
      now: now,
    );
    return (
      result: baseResult.copyWith(
        duplicateBill: duplicate,
        historyEntryId: entry.id,
      ),
      error: null,
    );
  }

  Future<void> _markHistoryConfirmed(
    int? historyEntryId, {
    required PaymentQrData data,
    required DateTime confirmedAt,
  }) async {
    int? targetId = historyEntryId;
    if (targetId == null) {
      final idx = _history.indexWhere(
        (e) =>
            !e.isConfirmed &&
            IbanValidator.normalize(e.iban) == data.normalizedIban &&
            e.formattedAmount == data.formattedAmount,
      );
      if (idx >= 0) {
        targetId = _history[idx].id;
      }
    }
    if (targetId == null) return;

    if (enablePersistence) {
      await _database.markHistoryEntryConfirmed(
        targetId,
        status: VerificationStatus.verifiedMatch,
        confirmedAt: confirmedAt,
      );
      _history = await _database.getRecentHistory(limit: 200);
    } else {
      _history = _history
          .map(
            (e) => e.id == targetId
                ? e.copyWith(
                    status: VerificationStatus.verifiedMatch,
                    confirmedAt: confirmedAt,
                  )
                : e,
          )
          .toList();
    }
  }

  /// Speichert Name & Adresse automatisch zur IBAN im lokalen Adressbuch (jederzeit löschbar)
  /// und markiert den Eintrag unter «Erfasst» als bestätigt.
  Future<TrustedRecipient> saveVerifiedRecipient(
    PaymentQrData data, {
    String note = '',
    BankInfo? resolvedBankInfo,
    int? historyEntryId,
    DateTime? confirmedAt,
  }) async {
    final now = confirmedAt ?? DateTime.now();
    final bankInfo = resolvedBankInfo ??
        data.bankInfo ??
        _bankDirectory.lookupOffline(data.iban);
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
      bankName: bankInfo.shortSummary,
      note: note.trim(),
      verifiedAt: now,
      lastCheckedAt: now,
      checkCount: 1,
    );

    TrustedRecipient saved;
    if (enablePersistence) {
      saved = await _database.saveRecipient(recipient);
      _recipients = await _database.getAllRecipients();
    } else {
      final existingIdx = _recipients.indexWhere(
        (r) => IbanValidator.normalize(r.iban) == recipient.iban,
      );
      if (existingIdx >= 0) {
        final current = _recipients[existingIdx];
        saved = recipient.copyWith(
          id: current.id,
          verifiedAt: current.verifiedAt,
          checkCount: current.checkCount + 1,
          note: note.trim().isEmpty ? current.note : note.trim(),
        );
        _recipients = [
          for (var i = 0; i < _recipients.length; i++)
            if (i == existingIdx) saved else _recipients[i],
        ];
      } else {
        saved = recipient.copyWith(id: _nextMemoryRecipientId++);
        _recipients = [..._recipients, saved]
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      }
    }

    await _markHistoryConfirmed(
      historyEntryId,
      data: data,
      confirmedAt: now,
    );
    notifyListeners();
    return saved;
  }

  /// Bestätigt die bewusste Kontrolle eines bekannten Empfängers, hält Adresse aktuell
  /// und markiert den Eintrag unter «Erfasst» als bestätigt.
  Future<void> confirmKnownRecipient(
    TrustedRecipient recipient, {
    PaymentQrData? latestData,
    int? historyEntryId,
    DateTime? confirmedAt,
  }) async {
    if (recipient.id == null) return;
    final now = confirmedAt ?? DateTime.now();

    if (latestData != null && latestData.streetLine.isNotEmpty) {
      final updated = recipient.copyWith(
        street: latestData.streetLine,
        postalCode: latestData.creditorPostalCode.isNotEmpty
            ? latestData.creditorPostalCode
            : recipient.postalCode,
        city: latestData.creditorCity.isNotEmpty
            ? latestData.creditorCity
            : recipient.city,
        lastCheckedAt: now,
        checkCount: recipient.checkCount + 1,
      );
      if (enablePersistence) {
        await _database.updateRecipient(updated);
        _recipients = await _database.getAllRecipients();
      } else {
        _recipients = _recipients
            .map((r) => r.id == updated.id ? updated : r)
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      }
    } else if (enablePersistence) {
      await _database.markRecipientChecked(recipient.id!);
      _recipients = await _database.getAllRecipients();
    } else {
      _recipients = _recipients
          .map(
            (r) => r.id == recipient.id
                ? r.copyWith(
                    checkCount: r.checkCount + 1,
                    lastCheckedAt: now,
                  )
                : r,
          )
          .toList();
    }

    if (latestData != null) {
      await _markHistoryConfirmed(
        historyEntryId,
        data: latestData,
        confirmedAt: now,
      );
    }
    notifyListeners();
  }

  /// Ersetzt nach ausdrücklicher Doppelbestätigung die IBAN eines bestehenden Empfängers.
  Future<void> replaceRecipientIban(
    TrustedRecipient existing,
    PaymentQrData newData, {
    BankInfo? resolvedBankInfo,
    int? historyEntryId,
  }) async {
    if (existing.id == null) return;
    final now = DateTime.now();
    final bankInfo = resolvedBankInfo ??
        newData.bankInfo ??
        _bankDirectory.lookupOffline(newData.iban);
    final updated = existing.copyWith(
      iban: newData.normalizedIban,
      street:
          newData.streetLine.isNotEmpty ? newData.streetLine : existing.street,
      postalCode: newData.creditorPostalCode.isNotEmpty
          ? newData.creditorPostalCode
          : existing.postalCode,
      city: newData.creditorCity.isNotEmpty
          ? newData.creditorCity
          : existing.city,
      country: newData.creditorCountry.isNotEmpty
          ? newData.creditorCountry
          : existing.country,
      bankName: bankInfo.shortSummary,
      verifiedAt: now,
      lastCheckedAt: now,
      checkCount: existing.checkCount + 1,
    );
    await updateRecipient(updated);
    await _markHistoryConfirmed(
      historyEntryId,
      data: newData,
      confirmedAt: now,
    );
    notifyListeners();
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
    final bankInfo = _bankDirectory.lookupOffline(cleanIban);
    final recipient = TrustedRecipient(
      name: name.trim(),
      normalizedName: RecipientMatcher.normalizeName(name),
      iban: cleanIban,
      street: street.trim(),
      postalCode: postalCode.trim(),
      city: city.trim(),
      country: country.trim().toUpperCase(),
      bankName: bankInfo.shortSummary,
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

  /// Löscht eine erfasste Rechnung vollständig – sie gilt danach wieder als nicht erfasst.
  Future<void> deleteHistoryEntry(int id) async {
    if (enablePersistence) {
      await _database.deleteHistoryEntry(id);
      _history = await _database.getRecentHistory(limit: 200);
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

  /// Sofortige lokale Bank-Erkennung (Name, Adresse, BIC, Land) anhand der IBAN.
  BankInfo lookupBankOffline(String iban) {
    return _bankDirectory.lookupOffline(iban);
  }

  /// Optionaler anonymer Online-Fallback für unbekannte/unvollständige Auslands-Bankcodes.
  /// Sendet NIEMALS die echte Kontonummer – nur Land + Bankcode + Nullen.
  Future<({BankInfo? bankInfo, String? error, String? sentAnonymizedIban})>
      lookupBankOnlineAnonymous(String iban) {
    return _bankDirectory.lookupOnlineAnonymous(iban);
  }
}
