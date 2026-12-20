import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/bank_info.dart';
import '../models/trusted_recipient.dart';
import '../models/verification_result.dart';
import '../services/iban_validator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class VerificationResultScreen extends StatefulWidget {
  const VerificationResultScreen({
    super.key,
    required this.controller,
    required this.result,
  });

  final AppController controller;
  final VerificationResult result;

  @override
  State<VerificationResultScreen> createState() =>
      _VerificationResultScreenState();
}

class _VerificationResultScreenState extends State<VerificationResultScreen> {
  final TextEditingController _noteController = TextEditingController();

  bool _showNoteField = false;
  bool _showExtraDetails = false;
  bool _isSaving = false;

  late BankInfo _bankInfo;
  bool _isLoadingOnlineBank = false;
  String? _onlineBankMessage;
  bool _onlineBankMessageIsError = false;

  @override
  void initState() {
    super.initState();
    _bankInfo = widget.result.scannedData.bankInfo ??
        widget.controller.lookupBankOffline(widget.result.scannedData.iban);
    if (widget.result.hasCriticalWarning && widget.controller.hapticWarnings) {
      HapticFeedback.heavyImpact();
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _lookupBankOnlineAnonymous() async {
    setState(() {
      _isLoadingOnlineBank = true;
      _onlineBankMessage = null;
      _onlineBankMessageIsError = false;
    });

    final res = await widget.controller.lookupBankOnlineAnonymous(
      widget.result.scannedData.iban,
    );

    if (!mounted) return;
    setState(() {
      _isLoadingOnlineBank = false;
      if (res.bankInfo != null) {
        _bankInfo = res.bankInfo!;
        _onlineBankMessage =
            'Bankdaten anonym über Bankcode «${_bankInfo.bankCode}» ergänzt '
            '(Kontonummer wurde nicht übertragen).';
        _onlineBankMessageIsError = false;
      } else {
        _onlineBankMessage =
            res.error ?? 'Keine zusätzlichen Bankdaten gefunden.';
        _onlineBankMessageIsError = true;
      }
    });
  }

  Future<void> _confirmAndAutoSaveNewRecipient() async {
    setState(() => _isSaving = true);
    await widget.controller.saveVerifiedRecipient(
      widget.result.scannedData,
      note: _noteController.text,
      resolvedBankInfo: _bankInfo,
      historyEntryId: widget.result.historyEntryId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.verifiedGreen,
        content: Text(
          'Rechnung bestätigt. «${widget.result.scannedData.creditorName}» wurde lokal im Adressbuch gespeichert.',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  Future<void> _confirmKnownRecipient(TrustedRecipient recipient) async {
    setState(() => _isSaving = true);
    await widget.controller.confirmKnownRecipient(
      recipient,
      latestData: widget.result.scannedData,
      historyEntryId: widget.result.historyEntryId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.verifiedGreen,
        content: Text(
          'Kontrolle abgeschlossen. Sie können die Rechnung jetzt sicher bezahlen.',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  Future<void> _confirmReplaceIban(TrustedRecipient existing) async {
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Neue Kontonummer wirklich übernehmen?'),
        content: Text(
          'WARNUNG: Die bisherige Kontonummer von «${existing.name}» wird überschrieben.\n\n'
          'Alte IBAN:\n${IbanValidator.format(existing.iban)}\n\n'
          'Neue IBAN:\n${IbanValidator.format(widget.result.scannedData.iban)}\n\n'
          'Haben Sie bei der Firma telefonisch oder über ein offizielles Schreiben bestätigt, '
          'dass die Kontonummer wirklich geändert wurde?',
          style: const TextStyle(fontSize: 16, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Nein, abbrechen'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.alarmRed,
              minimumSize: const Size(0, 48),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ja, offiziell bestätigt'),
          ),
        ],
      ),
    );

    if (step1 != true || !mounted) return;

    setState(() => _isSaving = true);
    await widget.controller.replaceRecipientIban(
      existing,
      widget.result.scannedData,
      resolvedBankInfo: _bankInfo,
      historyEntryId: widget.result.historyEntryId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.primary,
        content: Text(
          'Neue IBAN für «${existing.name}» im Adressbuch gespeichert.',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final data = result.scannedData;
    final matched = result.matchedRecipient;
    final canQueryOnlineBank =
        (!_bankInfo.hasBankName || !_bankInfo.hasAddress) &&
            _bankInfo.source != BankInfoSource.onlineAnonymous;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prüfergebnis'),
        backgroundColor: result.status == VerificationStatus.ibanMismatchAlarm
            ? AppColors.alarmRed
            : AppColors.primary,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          // 1. Kompakter Status-Banner
          _CompactStatusBanner(result: result),
          const SizedBox(height: 10),

          // 1b. Doppelzahlungs-Hinweis direkt unter dem Status-Banner
          if (result.duplicateBill != null) ...[
            _DuplicateBillBanner(duplicate: result.duplicateBill!),
            const SizedBox(height: 10),
          ] else if (result.isViewingConfirmedEntry) ...[
            _AlreadyConfirmedInfoBanner(
              confirmedAt: result.viewingConfirmedAt,
            ),
            const SizedBox(height: 10),
          ],

          // 2. Bei IBAN-Alarm: Direkter Vergleich Alt vs. Neu
          if (result.status == VerificationStatus.ibanMismatchAlarm &&
              matched != null) ...[
            _IbanComparisonAlarmCard(
              savedRecipient: matched,
              newIban: data.iban,
              newBankInfo: _bankInfo,
            ),
            const SizedBox(height: 10),
          ],

          // 3. Bei Name-Mismatch: Gespeicherter Name vs. Neuer Name
          if (result.status == VerificationStatus.nameMismatchWarning &&
              matched != null) ...[
            Card(
              color: AppColors.warningAmberBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(
                  color: AppColors.warningAmberBorder,
                  width: 2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'VERGLEICH DES EMPFÄNGERNAMENS',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.warningAmber,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Gespeichert: ${matched.name}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Aktueller QR-Code: ${data.creditorName}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.warningAmber,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

          // 4. Automatische Sicherheits-Hinweise (Auslandskonto, Fintech, ungültige Prüfziffer …)
          for (final notice in result.notices) ...[
            SecurityNoticeCard(notice: notice),
            const SizedBox(height: 10),
          ],

          // 5. Kompakte, gut lesbare Hauptkarte: Empfänger, Betrag, IBAN & Empfängerbank
          Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Wer erhält das Geld?',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          data.formatLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Empfängername (gross & fett) + Adresse kompakt direkt darunter
                  SelectableText(
                    data.creditorName,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  if (data.formattedAddress.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: SelectableText(
                            data.singleLineAddress,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 12),

                  // Betrag kompakt & klar hervorgehoben auf einer Zeile
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.payments_outlined,
                          size: 22,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Betrag',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const Spacer(),
                        SelectableText(
                          data.formattedAmount,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // IBAN + Bankname, Bank-Adresse, BIC & optionaler anonymer Online-Fallback
                  _IbanAndBankPanel(
                    iban: data.iban,
                    bankInfo: _bankInfo,
                    isChecksumValid: data.isIbanChecksumValid,
                    isDanger:
                        result.status == VerificationStatus.ibanMismatchAlarm,
                    creditorCountry: data.creditorCountry,
                    canQueryOnlineBank: canQueryOnlineBank,
                    isLoadingOnlineBank: _isLoadingOnlineBank,
                    onlineBankMessage: _onlineBankMessage,
                    onlineBankMessageIsError: _onlineBankMessageIsError,
                    onQueryOnlineBank: _lookupBankOnlineAnonymous,
                  ),

                  // Optionale Zusatzangaben (Referenz, Mitteilung, Zahlungspflichtiger)
                  const SizedBox(height: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      setState(() {
                        _showExtraDetails = !_showExtraDetails;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            _showExtraDetails
                                ? Icons.expand_less
                                : Icons.expand_more,
                            color: AppColors.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _showExtraDetails
                                ? 'Referenz & Mitteilung ausblenden'
                                : 'Referenz & Mitteilung anzeigen',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_showExtraDetails) ...[
                    const SizedBox(height: 4),
                    _ExtraDetailsBlock(
                      referenceType: data.referenceType,
                      reference: data.reference,
                      message: data.unstructuredMessage,
                      debtorName: data.debtorName,
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // 6. Kompakter Bestätigungs-Bereich direkt darunter!
          _buildActionSection(context, result),
        ],
      ),
    );
  }

  Widget _buildActionSection(BuildContext context, VerificationResult result) {
    final data = result.scannedData;
    final matched = result.matchedRecipient;

    // FALL A: IBAN-BETRUGS-ALARM
    if (result.status == VerificationStatus.ibanMismatchAlarm &&
        matched != null) {
      return Card(
        color: AppColors.alarmRedBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.alarmRedBorder, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Empfohlenes Vorgehen',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.alarmRed,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '1. Bezahlen Sie diese Rechnung vorerst NICHT.\n'
                '2. Rufen Sie die Firma unter einer bereits bekannten Telefonnummer an.\n'
                '3. Prüfen Sie, ob sich die IBAN wirklich geändert hat.',
                style: TextStyle(
                  fontSize: 15,
                  color: AppColors.textPrimary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.alarmRed,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.shield_outlined, size: 24),
                label: const Text('Nicht bezahlen – zurück'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.alarmRed,
                  side: const BorderSide(color: AppColors.alarmRed, width: 1.8),
                ),
                onPressed:
                    _isSaving ? null : () => _confirmReplaceIban(matched),
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Neue IBAN wurde offiziell bestätigt'),
              ),
            ],
          ),
        ),
      );
    }

    // FALL 0: EXAKTE DOPPELTE RECHNUNG ODER BEREITS BESTÄTIGTER EINTRAG AUS «ERFASST»
    // -> Feld «Kurz-Kontrolle» entfällt komplett, stattdessen klarer «Zurück»-Button.
    if (result.isExactDuplicate || result.isViewingConfirmedEntry) {
      return FilledButton.icon(
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back, size: 24),
        label: const Text('Zurück'),
      );
    }

    // FALL B: BEKANNTER EMPFÄNGER (IBAN & Name stimmen bereits -> nur Betrag prüfen)
    if (result.status == VerificationStatus.verifiedMatch && matched != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kurz-Kontrolle (geprüft am ${formatSwissDate(matched.verifiedAt)} · ${matched.checkCount}×)',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.verifiedGreen,
                ),
              ),
              const SizedBox(height: 10),
              const _ReviewChecklistBox(
                items: [
                  'Betrag ist korrekt (oder plausibel)?',
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.verifiedGreenBg,
                  foregroundColor: AppColors.verifiedGreen,
                  disabledBackgroundColor: AppColors.background,
                  disabledForegroundColor: AppColors.textSecondary,
                  side: BorderSide(
                    color: _isSaving
                        ? AppColors.border
                        : AppColors.verifiedGreenBorder,
                    width: 2,
                  ),
                ),
                onPressed:
                    _isSaving ? null : () => _confirmKnownRecipient(matched),
                icon: const Icon(Icons.check_circle_outline, size: 26),
                label: const Text('Rechnung bestätigen'),
              ),
              if (result.isPossibleRecentDuplicate) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back, size: 22),
                  label: const Text('Zurück'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    // FALL C: NAME WEICHT AB (bekannte IBAN, anderer Name)
    if (result.status == VerificationStatus.nameMismatchWarning) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bitte genau prüfen',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Diese IBAN ist bei Ihnen unter einem anderen Namen gespeichert. '
                'Klären Sie ab, ob es sich um eine Tochterfirma oder Verrechnungsstelle handelt.',
                style: TextStyle(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Zurück & Rechnung nochmals prüfen'),
              ),
            ],
          ),
        ),
      );
    }

    // FALL D: NEUER EMPFÄNGER -> Checkliste ohne Pflicht-Häkchen + optionale Notiz + direkt grüner Button
    final canConfirm = data.isIbanChecksumValid && !_isSaving;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Prüfen und Bestätigen',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            const _ReviewChecklistBox(
              items: [
                'Name Empfänger ist korrekt?',
                'Bankangaben sind plausibel?',
                'Betrag ist korrekt (oder plausibel)?',
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _showNoteField = !_showNoteField),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _showNoteField
                          ? Icons.remove_circle_outline
                          : Icons.add_circle_outline,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _showNoteField
                          ? 'Notiz ausblenden'
                          : 'Eigene Notiz hinzufügen (optional)',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_showNoteField) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Notiz (z. B. Krankenkasse, Miete)',
                  prefixIcon: Icon(Icons.note_alt_outlined),
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.verifiedGreenBg,
                foregroundColor: AppColors.verifiedGreen,
                disabledBackgroundColor: AppColors.background,
                disabledForegroundColor: AppColors.textSecondary,
                side: BorderSide(
                  color: canConfirm
                      ? AppColors.verifiedGreenBorder
                      : AppColors.border,
                  width: 2,
                ),
              ),
              onPressed: canConfirm ? _confirmAndAutoSaveNewRecipient : null,
              icon: const Icon(Icons.check_circle_outline, size: 26),
              label: const Text('Rechnung bestätigen'),
            ),
            const SizedBox(height: 6),
            Text(
              data.isIbanChecksumValid
                  ? 'Wird beim Bestätigen automatisch lokal im Adressbuch gemerkt (jederzeit löschbar).'
                  : 'Die IBAN-Prüfziffer ist ungültig – diese Rechnung kann nicht als geprüft gespeichert werden.',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactStatusBanner extends StatelessWidget {
  const _CompactStatusBanner({required this.result});

  final VerificationResult result;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, fg, bg, border, icon) = switch (result.status) {
      VerificationStatus.verifiedMatch => (
          'Bekannter & geprüfter Empfänger',
          'Kontonummer (IBAN) stimmt mit Ihrem Adressbuch überein.',
          AppColors.verifiedGreen,
          AppColors.verifiedGreenBg,
          AppColors.verifiedGreenBorder,
          Icons.verified_user_rounded,
        ),
      VerificationStatus.ibanMismatchAlarm => (
          'ACHTUNG! KONTONUMMER GEÄNDERT!',
          'Bekannter Empfänger, aber ANDERE IBAN im QR-Code – mögliche Fälschung!',
          AppColors.alarmRed,
          AppColors.alarmRedBg,
          AppColors.alarmRedBorder,
          Icons.gpp_bad_rounded,
        ),
      VerificationStatus.nameMismatchWarning => (
          'Kontonummer bekannt – anderer Name!',
          'Die IBAN ist gespeichert, aber der Empfängername weicht ab.',
          AppColors.warningAmber,
          AppColors.warningAmberBg,
          AppColors.warningAmberBorder,
          Icons.warning_amber_rounded,
        ),
      VerificationStatus.newRecipient => (
          'Neuer Empfänger – bitte prüfen',
          'Vergleichen Sie Empfänger, Betrag und Bank mit Ihrer Papierrechnung.',
          AppColors.warningAmber,
          AppColors.warningAmberBg,
          AppColors.warningAmberBorder,
          Icons.person_search_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 34, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: fg,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IbanAndBankPanel extends StatelessWidget {
  const _IbanAndBankPanel({
    required this.iban,
    required this.bankInfo,
    required this.isChecksumValid,
    required this.isDanger,
    required this.creditorCountry,
    required this.canQueryOnlineBank,
    required this.isLoadingOnlineBank,
    required this.onlineBankMessage,
    required this.onlineBankMessageIsError,
    required this.onQueryOnlineBank,
  });

  final String iban;
  final BankInfo bankInfo;
  final bool isChecksumValid;
  final bool isDanger;
  final String creditorCountry;
  final bool canQueryOnlineBank;
  final bool isLoadingOnlineBank;
  final String? onlineBankMessage;
  final bool onlineBankMessageIsError;
  final VoidCallback onQueryOnlineBank;

  @override
  Widget build(BuildContext context) {
    final cleanCreditorCountry = creditorCountry.trim().toUpperCase();
    final bothChLi =
        (cleanCreditorCountry == 'CH' || cleanCreditorCountry == 'LI') &&
            (bankInfo.countryCode == 'CH' || bankInfo.countryCode == 'LI');
    final isForeignMismatch = cleanCreditorCountry.isNotEmpty &&
        bankInfo.countryCode.isNotEmpty &&
        cleanCreditorCountry != bankInfo.countryCode &&
        !bothChLi;

    final borderColor = isDanger || !isChecksumValid
        ? AppColors.alarmRedBorder
        : (isForeignMismatch || bankInfo.isCrossBorderFintech
            ? AppColors.warningAmberBorder
            : AppColors.border);
    final bgColor = isDanger || !isChecksumValid
        ? AppColors.alarmRedBg
        : (isForeignMismatch || bankInfo.isCrossBorderFintech
            ? AppColors.warningAmberBg
            : AppColors.background);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor,
          width: isDanger || !isChecksumValid || isForeignMismatch ? 2 : 1.3,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance,
                size: 18,
                color: isDanger ? AppColors.alarmRed : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'KONTONUMMER (IBAN) & EMPFÄNGERBANK',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color:
                        isDanger ? AppColors.alarmRed : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            IbanValidator.format(iban),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              letterSpacing: 0.7,
              color: isDanger ? AppColors.alarmRed : AppColors.textPrimary,
              height: 1.3,
            ),
          ),
          const Divider(height: 18),

          // Ermittelte Bank + Bank-Adresse direkt aus der IBAN!
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.assured_workload_outlined,
                size: 22,
                color: isForeignMismatch
                    ? AppColors.alarmRed
                    : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bankInfo.displayName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      bankInfo.hasAddress
                          ? '${bankInfo.formattedAddress} · ${bankInfo.countryName}'
                          : 'Land der Bank: ${bankInfo.countryName} (${bankInfo.countryCode})',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: isForeignMismatch
                            ? AppColors.alarmRed
                            : AppColors.textSecondary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _CompactTag(
                text: '${bankInfo.countryName} (${bankInfo.countryCode})',
                fg: isForeignMismatch
                    ? AppColors.alarmRed
                    : AppColors.primary,
                bg: isForeignMismatch ? Colors.white : AppColors.primaryLight,
              ),
              if (bankInfo.bic.isNotEmpty)
                _CompactTag(
                  text: 'BIC: ${bankInfo.bic}',
                  fg: AppColors.textSecondary,
                  bg: Colors.white,
                ),
              if (bankInfo.bankCode.isNotEmpty)
                _CompactTag(
                  text: 'Code: ${bankInfo.bankCode}',
                  fg: AppColors.textSecondary,
                  bg: Colors.white,
                ),
              if (bankInfo.isQrIban)
                const _CompactTag(
                  text: 'QR-IBAN',
                  fg: AppColors.primary,
                  bg: AppColors.primaryLight,
                ),
              if (!isChecksumValid)
                const _CompactTag(
                  text: 'Prüfziffer ungültig!',
                  fg: Colors.white,
                  bg: AppColors.alarmRed,
                ),
            ],
          ),

          // Option B: Anonyme Online-Bankabfrage nur wenn Name oder Ort/Adresse offline fehlt
          if (canQueryOnlineBank || isLoadingOnlineBank) ...[
            const SizedBox(height: 10),
            if (isLoadingOnlineBank)
              const Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Bankcode wird anonym abgefragt …',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OutlinedButton.icon(
                    onPressed: onQueryOnlineBank,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 44),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(Icons.travel_explore, size: 18),
                    label: const Text('Bank-Ort & Details online abfragen (anonym)'),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Sendet nur Land & Bankcode – niemals Ihre Kontonummer.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
          ],

          if (onlineBankMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              onlineBankMessage!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: onlineBankMessageIsError
                    ? AppColors.warningAmber
                    : AppColors.verifiedGreen,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ExtraDetailsBlock extends StatelessWidget {
  const _ExtraDetailsBlock({
    required this.referenceType,
    required this.reference,
    required this.message,
    required this.debtorName,
  });

  final String referenceType;
  final String reference;
  final String message;
  final String debtorName;

  @override
  Widget build(BuildContext context) {
    final hasAny =
        reference.isNotEmpty || message.isNotEmpty || debtorName.isNotEmpty;
    if (!hasAny) {
      return const Text(
        'Keine weiteren Zusatzangaben im QR-Code enthalten.',
        style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reference.isNotEmpty) ...[
            Text(
              'Referenz${referenceType.isNotEmpty ? ' ($referenceType)' : ''}:',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
              ),
            ),
            SelectableText(
              reference,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            if (message.isNotEmpty || debtorName.isNotEmpty)
              const SizedBox(height: 8),
          ],
          if (message.isNotEmpty) ...[
            const Text(
              'Mitteilung / Rechnungszweck:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
              ),
            ),
            SelectableText(
              message,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            if (debtorName.isNotEmpty) const SizedBox(height: 8),
          ],
          if (debtorName.isNotEmpty) ...[
            const Text(
              'Zahlungspflichtiger:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              debtorName,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _IbanComparisonAlarmCard extends StatelessWidget {
  const _IbanComparisonAlarmCard({
    required this.savedRecipient,
    required this.newIban,
    required this.newBankInfo,
  });

  final TrustedRecipient savedRecipient;
  final String newIban;
  final BankInfo newBankInfo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.alarmRedBorder, width: 2.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.compare_arrows, color: AppColors.alarmRed, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'KONTONUMMERN-VERGLEICH',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: AppColors.alarmRed,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.verifiedGreenBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.verifiedGreenBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GESPEICHERTE IBAN (geprüft am ${formatSwissDate(savedRecipient.verifiedAt)}):',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.verifiedGreen,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  IbanValidator.format(savedRecipient.iban),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (savedRecipient.bankName.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    savedRecipient.bankName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.alarmRedBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.alarmRedBorder, width: 1.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NEUE, ABWEICHENDE IBAN IM QR-CODE:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: AppColors.alarmRed,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  IbanValidator.format(newIban),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: AppColors.alarmRed,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  newBankInfo.hasAddress
                      ? '${newBankInfo.displayName} · ${newBankInfo.formattedAddress}'
                      : '${newBankInfo.displayName} (${newBankInfo.countryName})',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.alarmRed,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactTag extends StatelessWidget {
  const _CompactTag({
    required this.text,
    required this.fg,
    required this.bg,
  });

  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _ReviewChecklistBox extends StatelessWidget {
  const _ReviewChecklistBox({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFD600).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFD99B00),
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 7),
                  decoration: const BoxDecoration(
                    color: Color(0xFFB57C00),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    items[i],
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
            if (i < items.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _DuplicateBillBanner extends StatelessWidget {
  const _DuplicateBillBanner({required this.duplicate});

  final DuplicateBillInfo duplicate;

  @override
  Widget build(BuildContext context) {
    final isExact = duplicate.type == DuplicateBillMatchType.exactSameBill;
    final dateText = formatSwissDateTime(duplicate.previousDate);

    final bgColor = isExact
        ? AppColors.alarmRedBg
        : const Color(0xFFFFD600).withValues(alpha: 0.18);
    final borderColor =
        isExact ? AppColors.alarmRedBorder : const Color(0xFFD99B00);
    final titleColor = isExact ? AppColors.alarmRed : const Color(0xFF7A5200);
    final iconColor = isExact ? AppColors.alarmRed : const Color(0xFFB57C00);
    final icon = isExact
        ? Icons.error_outline_rounded
        : Icons.warning_amber_rounded;
    final title = isExact
        ? 'Achtung, diese Rechnung wurde bereits erfasst'
        : 'Hinweis: Ähnliche Rechnung kürzlich erfasst';
    final description = isExact
        ? 'Bereits bestätigt am $dateText. Bitte prüfen Sie, ob Sie diese Rechnung nicht doppelt bezahlen.'
        : 'Eine Rechnung ohne Referenznummer mit gleicher IBAN und gleichem Betrag '
            'wurde bereits am $dateText bestätigt (innert der letzten 25 Tage). '
            'Bitte prüfen Sie, ob es sich um eine Doppelzahlung handelt.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: isExact ? 2.2 : 2.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 32, color: iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: titleColor,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AlreadyConfirmedInfoBanner extends StatelessWidget {
  const _AlreadyConfirmedInfoBanner({this.confirmedAt});

  final DateTime? confirmedAt;

  @override
  Widget build(BuildContext context) {
    final text = confirmedAt != null
        ? 'Diese Rechnung wurde bereits am ${formatSwissDateTime(confirmedAt!)} bestätigt.'
        : 'Diese Rechnung wurde bereits bestätigt.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.verifiedGreenBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.verifiedGreenBorder, width: 1.6),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 22,
            color: AppColors.verifiedGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.verifiedGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
