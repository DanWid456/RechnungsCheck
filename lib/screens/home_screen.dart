import 'package:material_ui/material_ui.dart';

import '../models/scan_history_entry.dart';
import '../models/verification_result.dart';
import '../services/iban_validator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onStartScan,
    required this.onOpenHistoryEntry,
  });

  final AppController controller;
  final VoidCallback onStartScan;
  final ValueChanged<ScanHistoryEntry> onOpenHistoryEntry;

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
                        'Kamera über den Zahlteil halten – Empfänger, IBAN, Bank (inkl. Sitz) und Betrag erscheinen klar lesbar.',
                  ),
                  const SizedBox(height: 12),
                  const _StepRow(
                    number: '2',
                    title: 'Vergleichen & Bestätigen',
                    description:
                        'Angaben und Empfängerbank mit dem Briefkopf vergleichen. Bestätigte Empfänger werden automatisch lokal gemerkt.',
                  ),
                  const SizedBox(height: 12),
                  const _StepRow(
                    number: '3',
                    title: 'Automatische Warnung',
                    description:
                        'Ändert sich bei einer bekannten Firma die Kontonummer oder führt sie ins Ausland, schlägt die App sofort Alarm.',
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
                isConfirmedInAddressBook:
                    controller.isIbanSavedInAddressBook(entry.iban),
                onTap: () => onOpenHistoryEntry(entry),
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
    required this.isConfirmedInAddressBook,
    required this.onTap,
    this.onDelete,
  });

  final ScanHistoryEntry entry;
  final bool isConfirmedInAddressBook;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isAlarm = entry.status == VerificationStatus.ibanMismatchAlarm &&
        !isConfirmedInAddressBook;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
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
                  if (isAlarm)
                    StatusBadge(status: entry.status)
                  else if (isConfirmedInAddressBook)
                    const _HistoryStatusPill(
                      label: 'Bestätigt',
                      icon: Icons.verified_user,
                      fg: AppColors.verifiedGreen,
                      bg: AppColors.verifiedGreenBg,
                    )
                  else
                    const _HistoryStatusPill(
                      label: 'Offen',
                      icon: Icons.pending_actions_rounded,
                      fg: AppColors.warningAmber,
                      bg: AppColors.warningAmberBg,
                    ),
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
              const SizedBox(height: 4),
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
                        fontWeight: FontWeight.w800,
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
              if (entry.canReopen) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isConfirmedInAddressBook
                        ? AppColors.background
                        : AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isConfirmedInAddressBook
                            ? Icons.visibility_outlined
                            : Icons.check_circle_outline,
                        size: 18,
                        color: isConfirmedInAddressBook
                            ? AppColors.textSecondary
                            : AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isConfirmedInAddressBook
                              ? 'Antippen für Details'
                              : 'Antippen zum Prüfen & Bestätigen',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: isConfirmedInAddressBook
                                ? AppColors.textSecondary
                                : AppColors.primary,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: isConfirmedInAddressBook
                            ? AppColors.textSecondary
                            : AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryStatusPill extends StatelessWidget {
  const _HistoryStatusPill({
    required this.label,
    required this.icon,
    required this.fg,
    required this.bg,
  });

  final String label;
  final IconData icon;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
