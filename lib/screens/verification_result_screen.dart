import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/online_check_result.dart';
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

  bool _checkedNameAndAddress = false;
  bool _checkedAmountAndIban = false;
  bool _checkedKnownControl = false;
  bool _showExtraDetails = false;
  bool _isSaving = false;

  OnlineCheckResult _onlineResult = const OnlineCheckResult.idle();

  @override
  void initState() {
    super.initState();
    if (widget.result.hasCriticalWarning && widget.controller.hapticWarnings) {
      HapticFeedback.heavyImpact();
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _startOnlineCrossCheck() async {
    setState(() {
      _onlineResult = const OnlineCheckResult.loading();
    });
    final res = await widget.controller.runOnlineCrossCheck(
      widget.result.scannedData,
    );
    if (!mounted) return;
    setState(() {
      _onlineResult = res;
    });
  }

  Future<void> _openZefixInBrowser() async {
    final query = Uri.encodeComponent(widget.result.scannedData.creditorName);
    final uri = Uri.parse(
      'https://www.zefix.ch/de/search/entity/list?name=$query',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openSearchChInBrowser() async {
    final data = widget.result.scannedData;
    final query = Uri.encodeComponent(
      '${data.creditorName} ${data.creditorCity}'.trim(),
    );
    final uri = Uri.parse('https://tel.search.ch/?was=$query');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _confirmAndAutoSaveNewRecipient() async {
    setState(() => _isSaving = true);
    await widget.controller.saveVerifiedRecipient(
      widget.result.scannedData,
      note: _noteController.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.verifiedGreen,
        content: Text(
          'Rechnung bestätigt. «${widget.result.scannedData.creditorName}» wurde automatisch lokal zur IBAN gemerkt.',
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prüfergebnis'),
        backgroundColor: result.status == VerificationStatus.ibanMismatchAlarm
            ? AppColors.alarmRed
            : AppColors.primary,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
        children: [
          // 1. Grosser Status-Banner
          _StatusHeroBanner(result: result),

          const SizedBox(height: 16),

          // 2. Bei IBAN-Alarm: Direkter Vergleich Alt vs. Neu!
          if (result.status == VerificationStatus.ibanMismatchAlarm &&
              matched != null) ...[
            _IbanComparisonAlarmCard(
              savedRecipient: matched,
              newIban: data.iban,
              newBankName: data.detectedBankName,
            ),
            const SizedBox(height: 16),
          ],

          // 3. Bei Name-Mismatch: Gespeicherter Name vs. Neuer Name
          if (result.status == VerificationStatus.nameMismatchWarning &&
              matched != null) ...[
            Card(
              color: AppColors.warningAmberBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(
                  color: AppColors.warningAmberBorder,
                  width: 2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'VERGLEICH DES EMPFÄNGERNAMENS',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.warningAmber,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Im Adressbuch gespeichert:\n${matched.name}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Divider(height: 22),
                    Text(
                      'Im aktuellen QR-Code:\n${data.creditorName}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.warningAmber,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 4. Automatische Offline-Sicherheitshinweise
          for (final notice in result.notices) ...[
            SecurityNoticeCard(notice: notice),
            const SizedBox(height: 12),
          ],

          // 5. Hauptkarte: Wer erhält das Geld wirklich?
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Wer erhält das Geld?',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          data.formatLabel,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SeniorDataField(
                    label: 'Empfänger (Name)',
                    value: data.creditorName,
                    icon: Icons.business_rounded,
                  ),
                  const SizedBox(height: 12),
                  SeniorDataField(
                    label: 'Adresse laut QR-Code',
                    value: data.formattedAddress.isEmpty
                        ? 'Keine Adresse im QR-Code enthalten'
                        : data.formattedAddress,
                    icon: Icons.location_on_outlined,
                  ),
                  const SizedBox(height: 12),
                  SeniorDataField(
                    label: 'Betrag',
                    value: data.formattedAmount,
                    icon: Icons.payments_outlined,
                    isHighlighted: true,
                    highlightColor: AppColors.primary,
                  ),
                  const SizedBox(height: 12),
                  IbanInfoCard(
                    iban: data.iban,
                    bankName: data.detectedBankName,
                    isQrIban: data.isQrIban,
                    isChecksumValid: data.isIbanChecksumValid,
                    isDanger:
                        result.status == VerificationStatus.ibanMismatchAlarm,
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() {
                        _showExtraDetails = !_showExtraDetails;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Icon(
                            _showExtraDetails
                                ? Icons.expand_less
                                : Icons.expand_more,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _showExtraDetails
                                ? 'Weitere Angaben ausblenden'
                                : 'Weitere Angaben (Referenz & Mitteilung)',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_showExtraDetails) ...[
                    const SizedBox(height: 8),
                    if (data.reference.isNotEmpty) ...[
                      SeniorDataField(
                        label: 'Referenz (${data.referenceType})',
                        value: data.reference,
                        isMonospace: true,
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (data.unstructuredMessage.isNotEmpty) ...[
                      SeniorDataField(
                        label: 'Mitteilung / Rechnungszweck',
                        value: data.unstructuredMessage,
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (data.debtorName.isNotEmpty) ...[
                      SeniorDataField(
                        label: 'Zahlungspflichtiger (Sie)',
                        value: data.debtorName,
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (data.bic.isNotEmpty)
                      SeniorDataField(
                        label: 'BIC',
                        value: data.bic,
                        isMonospace: true,
                      ),
                    if (data.reference.isEmpty &&
                        data.unstructuredMessage.isEmpty &&
                        data.debtorName.isEmpty &&
                        data.bic.isEmpty)
                      const Text(
                        'Keine weiteren Zusatzangaben im QR-Code enthalten.',
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 6. Transparente Online-Gegenprüfung (ZEFIX + geo.admin.ch)
          _OnlineCrossCheckCard(
            onlineResult: _onlineResult,
            onStartCheck: _startOnlineCrossCheck,
            onOpenZefix: _openZefixInBrowser,
            onOpenSearchCh: _openSearchChInBrowser,
          ),

          const SizedBox(height: 18),

          // 7. Geführte Sichtprüfung & Bestätigung (speichert automatisch im Hintergrund)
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
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.alarmRedBorder, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Empfohlenes Vorgehen',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.alarmRed,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '1. Bezahlen Sie diese Rechnung vorerst NICHT.\n'
                '2. Rufen Sie die Firma unter einer bereits bekannten Telefonnummer an '
                '(nicht unter der Nummer auf dieser verdächtigen Rechnung).\n'
                '3. Fragen Sie nach, ob sich die IBAN tatsächlich geändert hat.',
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.textPrimary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.alarmRed,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.shield_outlined, size: 26),
                label: const Text('Nicht bezahlen – zurück'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.alarmRed,
                  side: const BorderSide(color: AppColors.alarmRed, width: 1.8),
                ),
                onPressed: _isSaving
                    ? null
                    : () => _confirmReplaceIban(matched),
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Neue IBAN wurde offiziell bestätigt'),
              ),
            ],
          ),
        ),
      );
    }

    // FALL B: BEKANNTER EMPFÄNGER (bewusste Kontrolle bleibt erhalten!)
    if (result.status == VerificationStatus.verifiedMatch && matched != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bewusste Kurz-Kontrolle',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Empfänger und Kontonummer stimmen mit Ihrem gespeicherten Eintrag vom '
                '${formatSwissDate(matched.verifiedAt)} überein (${matched.checkCount}× bestätigt). '
                'Bitte prüfen Sie dennoch kurz Betrag und Rechnung, damit nichts blind durchgewinkt wird.',
                style: const TextStyle(
                  fontSize: 16,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              _ChecklistTile(
                value: _checkedKnownControl,
                onChanged: (v) => setState(() => _checkedKnownControl = v),
                title:
                    'Ich habe Empfänger und Betrag (${data.formattedAmount}) mit der Papierrechnung verglichen.',
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _checkedKnownControl
                      ? AppColors.verifiedGreen
                      : AppColors.border,
                  foregroundColor: _checkedKnownControl
                      ? Colors.white
                      : AppColors.textSecondary,
                ),
                onPressed: (_checkedKnownControl && !_isSaving)
                    ? () => _confirmKnownRecipient(matched)
                    : null,
                icon: const Icon(Icons.check_circle_outline, size: 26),
                label: const Text('Rechnung bestätigen'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Zurück zur Übersicht'),
              ),
            ],
          ),
        ),
      );
    }

    // FALL C: NAME WEICHT AB (bekannte IBAN, anderer Name)
    if (result.status == VerificationStatus.nameMismatchWarning) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bitte genau prüfen',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Diese IBAN ist bei Ihnen unter einem anderen Namen gespeichert. '
                'Klären Sie ab, ob es sich z. B. um eine Tochterfirma oder eine Verrechnungsstelle handelt.',
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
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

    // FALL D: NEUER EMPFÄNGER -> Bestätigen speichert Name/Adresse automatisch lokal zur IBAN!
    final canConfirm = _checkedNameAndAddress &&
        _checkedAmountAndIban &&
        data.isIbanChecksumValid &&
        !_isSaving;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sichtprüfung & Bestätigung',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Vergleichen Sie die Angaben oben mit dem Briefkopf Ihrer Papierrechnung:',
              style: TextStyle(
                fontSize: 16,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            _ChecklistTile(
              value: _checkedNameAndAddress,
              onChanged: (v) => setState(() => _checkedNameAndAddress = v),
              title:
                  'Name und Adresse stimmen mit dem Briefkopf der Rechnung überein.',
            ),
            const SizedBox(height: 10),
            _ChecklistTile(
              value: _checkedAmountAndIban,
              onChanged: (v) => setState(() => _checkedAmountAndIban = v),
              title:
                  'Betrag (${data.formattedAmount}) und Kontonummer sind plausibel.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Eigene Notiz (optional, z. B. Krankenkasse, Miete)',
                prefixIcon: Icon(Icons.note_alt_outlined),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor:
                    canConfirm ? AppColors.verifiedGreen : AppColors.border,
                foregroundColor:
                    canConfirm ? Colors.white : AppColors.textSecondary,
              ),
              onPressed: canConfirm ? _confirmAndAutoSaveNewRecipient : null,
              icon: const Icon(Icons.check_circle_outline, size: 26),
              label: const Text('Rechnung bestätigen'),
            ),
            const SizedBox(height: 8),
            Text(
              canConfirm
                  ? 'Beim Bestätigen werden Name und Adresse automatisch lokal zur IBAN gemerkt (im Adressbuch jederzeit löschbar).'
                  : 'Bitte setzen Sie oben beide Häkchen nach Ihrer Sichtprüfung. Beim Bestätigen wird der Empfänger automatisch lokal gemerkt.',
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Abbrechen / Zurück'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusHeroBanner extends StatelessWidget {
  const _StatusHeroBanner({required this.result});

  final VerificationResult result;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, fg, bg, border, icon) = switch (result.status) {
      VerificationStatus.verifiedMatch => (
          'Bekannter & geprüfter Empfänger',
          'Die Kontonummer (IBAN) stimmt genau mit Ihrem gespeicherten Eintrag überein.',
          AppColors.verifiedGreen,
          AppColors.verifiedGreenBg,
          AppColors.verifiedGreenBorder,
          Icons.verified_user_rounded,
        ),
      VerificationStatus.ibanMismatchAlarm => (
          'ACHTUNG! KONTONUMMER GEÄNDERT!',
          'Dieser Empfänger ist bereits gespeichert – aber im QR-Code steht eine ANDERE IBAN! Mögliche gefälschte Rechnung!',
          AppColors.alarmRed,
          AppColors.alarmRedBg,
          AppColors.alarmRedBorder,
          Icons.gpp_bad_rounded,
        ),
      VerificationStatus.nameMismatchWarning => (
          'Kontonummer bekannt – anderer Name!',
          'Die IBAN kennen Sie bereits, aber der Name auf dieser Rechnung weicht deutlich ab.',
          AppColors.warningAmber,
          AppColors.warningAmberBg,
          AppColors.warningAmberBorder,
          Icons.warning_amber_rounded,
        ),
      VerificationStatus.newRecipient => (
          'Neuer Empfänger',
          'Dieser Empfänger wurde noch nicht bestätigt. Bitte prüfen Sie Name, Adresse und IBAN anhand des Briefkopfs.',
          AppColors.infoBlue,
          AppColors.infoBlueBg,
          AppColors.infoBlueBorder,
          Icons.person_search_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 2.4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 42, color: fg),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: fg,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    height: 1.4,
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

class _IbanComparisonAlarmCard extends StatelessWidget {
  const _IbanComparisonAlarmCard({
    required this.savedRecipient,
    required this.newIban,
    this.newBankName,
  });

  final TrustedRecipient savedRecipient;
  final String newIban;
  final String? newBankName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.alarmRedBorder, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.compare_arrows, color: AppColors.alarmRed, size: 26),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'KONTONUMMERN-VERGLEICH',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppColors.alarmRed,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.verifiedGreenBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.verifiedGreenBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'IHRE GESPEICHERTE IBAN (geprüft am ${formatSwissDate(savedRecipient.verifiedAt)}):',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.verifiedGreen,
                  ),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  IbanValidator.format(savedRecipient.iban),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (savedRecipient.bankName.isNotEmpty) ...[
                  const SizedBox(height: 4),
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
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.alarmRedBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.alarmRedBorder, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NEUE, ABWEICHENDE IBAN IM QR-CODE:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: AppColors.alarmRed,
                  ),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  IbanValidator.format(newIban),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.alarmRed,
                  ),
                ),
                if (newBankName != null && newBankName!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    newBankName!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.alarmRed,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnlineCrossCheckCard extends StatelessWidget {
  const _OnlineCrossCheckCard({
    required this.onlineResult,
    required this.onStartCheck,
    required this.onOpenZefix,
    required this.onOpenSearchCh,
  });

  final OnlineCheckResult onlineResult;
  final VoidCallback onStartCheck;
  final VoidCallback onOpenZefix;
  final VoidCallback onOpenSearchCh;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.travel_explore_rounded,
                  size: 28,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Online-Gegenprüfung (optional)',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Sucht öffentlich im Schweizer Handelsregister (ZEFIX inkl. offizieller Domizil-Adresse) '
              'und im Adressregister (geo.admin.ch) und zeigt Ihnen alle gefundenen Einträge direkt an.\n'
              'Datenschutz: IBAN, Betrag und Referenz werden NIEMALS übertragen.',
              style: TextStyle(
                fontSize: 15,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            if (onlineResult.state == OnlineCheckState.loading) ...[
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      CircularProgressIndicator(strokeWidth: 3.5),
                      SizedBox(height: 12),
                      Text(
                        'Suche in ZEFIX & geo.admin.ch …',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              if (onlineResult.state != OnlineCheckState.idle) ...[
                _OnlineResultBox(result: onlineResult),
                const SizedBox(height: 12),
              ],
              OutlinedButton.icon(
                onPressed: onStartCheck,
                icon: const Icon(Icons.search_rounded, size: 24),
                label: Text(
                  onlineResult.state == OnlineCheckState.idle
                      ? 'Name & Adresse online gegenprüfen'
                      : 'Online-Gegenprüfung erneut starten',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: onOpenZefix,
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('ZEFIX öffnen'),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: onOpenSearchCh,
                      icon: const Icon(Icons.phone_in_talk_outlined, size: 18),
                      label: const Text('Telefon suchen'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OnlineResultBox extends StatelessWidget {
  const _OnlineResultBox({required this.result});

  final OnlineCheckResult result;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, border, icon) = switch (result.state) {
      OnlineCheckState.verified => (
          AppColors.verifiedGreen,
          AppColors.verifiedGreenBg,
          AppColors.verifiedGreenBorder,
          Icons.check_circle_rounded,
        ),
      OnlineCheckState.partialOrUncertain => (
          AppColors.infoBlue,
          AppColors.infoBlueBg,
          AppColors.infoBlueBorder,
          Icons.info_rounded,
        ),
      OnlineCheckState.warning => (
          AppColors.alarmRed,
          AppColors.alarmRedBg,
          AppColors.alarmRedBorder,
          Icons.warning_rounded,
        ),
      OnlineCheckState.error => (
          AppColors.warningAmber,
          AppColors.warningAmberBg,
          AppColors.warningAmberBorder,
          Icons.wifi_off_rounded,
        ),
      _ => (
          AppColors.infoBlue,
          AppColors.infoBlueBg,
          AppColors.infoBlueBorder,
          Icons.info_outline,
        ),
    };

    final company = result.companyFinding;
    final address = result.addressFinding;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 1.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: fg, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  result.headline,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            result.details,
            style: const TextStyle(
              fontSize: 15,
              color: AppColors.textPrimary,
              height: 1.4,
            ),
          ),

          // ZEFIX-Details transparent anzeigen
          if (company != null) ...[
            const Divider(height: 22),
            _ZefixFindingSection(finding: company),
          ],

          // geo.admin.ch-Details transparent anzeigen
          if (address != null) ...[
            const Divider(height: 22),
            _GeoAdminFindingSection(finding: address),
          ],
        ],
      ),
    );
  }
}

class _ZefixFindingSection extends StatelessWidget {
  const _ZefixFindingSection({required this.finding});

  final CompanyCheckFinding finding;

  @override
  Widget build(BuildContext context) {
    final color = finding.isInactiveWarning
        ? AppColors.alarmRed
        : (finding.foundInRegister && finding.isActive
            ? AppColors.verifiedGreen
            : AppColors.textSecondary);
    final icon = finding.isInactiveWarning
        ? Icons.dangerous
        : (finding.foundInRegister && finding.isActive
            ? Icons.check_circle
            : Icons.help_outline);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Handelsregister (ZEFIX)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        if (finding.searchQuery.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Gesucht nach: «${finding.searchQuery}»',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          finding.summary,
          style: const TextStyle(
            fontSize: 15,
            color: AppColors.textPrimary,
            height: 1.35,
          ),
        ),
        if (finding.candidates.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            finding.candidates.length == 1
                ? 'Gefundener Eintrag im Handelsregister:'
                : 'Gefundene Einträge im Handelsregister (${finding.candidates.length}):',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          for (final c in finding.candidates) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: c.isInactiveWarning
                      ? AppColors.alarmRedBorder
                      : AppColors.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _MiniTag(
                        text: c.statusLabel,
                        fg: c.isInactiveWarning
                            ? AppColors.alarmRed
                            : (c.isActive
                                ? AppColors.verifiedGreen
                                : AppColors.textSecondary),
                        bg: c.isInactiveWarning
                            ? AppColors.alarmRedBg
                            : (c.isActive
                                ? AppColors.verifiedGreenBg
                                : AppColors.background),
                      ),
                      if (c.legalSeat.isNotEmpty)
                        _MiniTag(
                          text: 'Sitz: ${c.legalSeat}',
                          fg: AppColors.primary,
                          bg: AppColors.primaryLight,
                        ),
                      if (c.uid.isNotEmpty)
                        _MiniTag(
                          text: c.uid,
                          fg: AppColors.textSecondary,
                          bg: AppColors.background,
                        ),
                    ],
                  ),
                  if (c.registeredAddress.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Offizielle Register-Adresse:\n${c.registeredAddress}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _GeoAdminFindingSection extends StatelessWidget {
  const _GeoAdminFindingSection({required this.finding});

  final AddressCheckFinding finding;

  @override
  Widget build(BuildContext context) {
    final isOk = finding.existsInRegister || finding.plzOrCityVerified;
    final color = isOk ? AppColors.verifiedGreen : AppColors.warningAmber;
    final icon = isOk ? Icons.check_circle : Icons.help_outline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Adressregister (geo.admin.ch)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        if (finding.searchQuery.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Gesucht nach: «${finding.searchQuery}»',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          finding.summary,
          style: const TextStyle(
            fontSize: 15,
            color: AppColors.textPrimary,
            height: 1.35,
          ),
        ),
        if (finding.returnedLabels.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Antwort vom Adressregister:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                for (final label in finding.returnedLabels)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '• $label',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _ChecklistTile extends StatelessWidget {
  const _ChecklistTile({
    required this.value,
    required this.onChanged,
    required this.title,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String title;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: value ? AppColors.verifiedGreenBg : AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: value ? AppColors.verifiedGreenBorder : AppColors.border,
            width: 1.6,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: value,
              onChanged: (v) => onChanged(v ?? false),
              activeColor: AppColors.verifiedGreen,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
