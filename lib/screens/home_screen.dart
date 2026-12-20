import 'package:material_ui/material_ui.dart';

import '../models/scan_history_entry.dart';
import '../services/iban_validator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onStartScan,
  });

  final AppController controller;
  final VoidCallback onStartScan;

  @override
  Widget build(BuildContext context) {
    final recentHistory = controller.history;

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
              ],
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
                    title: 'Vergleichen & Bestätigen',
                    description:
                        'Angaben mit dem Briefkopf vergleichen (optional online gegenprüfen). Bestätigte Empfänger werden automatisch lokal gemerkt.',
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
                          'Möchten Sie alle Einträge aus den letzten Prüfungen entfernen? '
                          'Ihre gespeicherten Empfänger im Adressbuch bleiben erhalten.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Abbrechen'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Alle löschen'),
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
              _HistoryCard(
                entry: entry,
                onDelete: entry.id != null
                    ? () => controller.deleteHistoryEntry(entry.id!)
                    : null,
              ),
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
  const _HistoryCard({
    required this.entry,
    this.onDelete,
  });

  final ScanHistoryEntry entry;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 14),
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
                const SizedBox(width: 6),
                StatusBadge(status: entry.status),
                if (onDelete != null) ...[
                  const SizedBox(width: 2),
                  IconButton(
                    tooltip: 'Eintrag löschen',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppColors.textSecondary,
                      size: 24,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                IbanValidator.format(entry.iban),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Row(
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
            ),
          ],
        ),
      ),
    );
  }
}
