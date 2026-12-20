import 'package:material_ui/material_ui.dart';

import '../models/scan_history_entry.dart';
import '../services/demo_qr_samples.dart';
import '../services/iban_validator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onStartScan,
    required this.onOpenAddressBook,
    required this.onInspectPayload,
  });

  final AppController controller;
  final VoidCallback onStartScan;
  final VoidCallback onOpenAddressBook;
  final Future<void> Function(String rawPayload) onInspectPayload;

  void _showDemoSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Beispiel-Rechnungen zum Üben',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Testen Sie die App gefahrlos ohne echte Rechnung. '
                    'Tipp: Speichern Sie zuerst Beispiel 1 und testen Sie danach Beispiel 2, um den automatischen IBAN-Betrugsalarm zu erleben.',
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final sample in DemoQrSamples.samples) ...[
                    Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          onInspectPayload(sample.payload);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: sample.badge.contains('Alarm') ||
                                                sample.badge.contains('Betrug')
                                            ? AppColors.alarmRedBg
                                            : AppColors.primaryLight,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        sample.badge,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color:
                                              sample.badge.contains('Alarm') ||
                                                      sample.badge
                                                          .contains('Betrug')
                                                  ? AppColors.alarmRed
                                                  : AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      sample.title,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      sample.subtitle,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.chevron_right,
                                size: 30,
                                color: AppColors.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final recipientCount = controller.recipients.length;
    final recentHistory = controller.history.take(5).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.verified_user, size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Rechnungs-Check',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        children: [
          // Haupt-Aktionskarte
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.primary, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.verifiedGreenBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock,
                        size: 16,
                        color: AppColors.verifiedGreen,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Sicher & ohne E-Banking',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.verifiedGreen,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'QR-Rechnung vor dem Bezahlen prüfen',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sehen Sie sofort in grosser Schrift, wer das Geld wirklich erhält – '
                  'und erhalten Sie eine Warnung, wenn eine Kontonummer heimlich geändert wurde.',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                Semantics(
                  button: true,
                  label: 'QR-Rechnung jetzt mit Kamera scannen',
                  child: FilledButton.icon(
                    onPressed: onStartScan,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 68),
                      backgroundColor: AppColors.primary,
                      textStyle: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    icon: const Icon(Icons.qr_code_scanner, size: 30),
                    label: const Text('QR-Rechnung scannen'),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _showDemoSheet(context),
                  icon: const Icon(Icons.play_circle_outline, size: 24),
                  label: const Text('Beispiel-Rechnung testen'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Adressbuch-Statuskarte
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onOpenAddressBook,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.contacts_rounded,
                        size: 30,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            recipientCount == 1
                                ? '1 geprüfter Empfänger'
                                : '$recipientCount geprüfte Empfänger',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            recipientCount == 0
                                ? 'Speichern Sie Empfänger nach dem ersten Scan lokal ab.'
                                : 'Alle Einträge bleiben 100 % lokal auf Ihrem Gerät.',
                            style: const TextStyle(
                              fontSize: 15,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 30,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 18),

          // So einfach funktioniert es
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'So einfach funktioniert es',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  const _StepRow(
                    number: '1',
                    title: 'QR-Code scannen',
                    description:
                        'Kamera über den Zahlteil halten – Name, Adresse, IBAN und Betrag erscheinen gross.',
                  ),
                  const SizedBox(height: 12),
                  const _StepRow(
                    number: '2',
                    title: 'Vergleichen & Speichern',
                    description:
                        'Angaben mit dem Briefkopf vergleichen (optional online gegenprüfen) und lokal speichern.',
                  ),
                  const SizedBox(height: 12),
                  const _StepRow(
                    number: '3',
                    title: 'Automatische Warnung',
                    description:
                        'Ändert sich bei einer bekannten Firma die Kontonummer, schlägt die App sofort Alarm.',
                  ),
                ],
              ),
            ),
          ),

          if (recentHistory.isNotEmpty) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Letzte Prüfungen',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Verlauf löschen?'),
                        content: const Text(
                          'Möchten Sie die Liste der letzten Prüfungen entfernen? '
                          'Ihre gespeicherten Empfänger im Adressbuch bleiben erhalten.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Abbrechen'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Verlauf löschen'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      await controller.clearHistory();
                    }
                  },
                  child: const Text(
                    'Leeren',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final entry in recentHistory) ...[
              _HistoryCard(entry: entry),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.entry});

  final ScanHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    entry.recipientName,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(status: entry.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              IbanValidator.format(entry.iban),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  entry.formattedAmount,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                Text(
                  formatSwissDateTime(entry.scannedAt),
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
