import 'package:material_ui/material_ui.dart';

import '../models/scan_history_entry.dart';
import '../models/verification_result.dart';
import '../services/iban_validator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class CapturedBillsScreen extends StatelessWidget {
  const CapturedBillsScreen({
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
    final entries = controller.history;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Erfasst'),
        actions: [
          if (entries.isNotEmpty)
            TextButton(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Alle erfassten Rechnungen löschen?'),
                    content: const Text(
                      'Möchten Sie alle Einträge unter «Erfasst» entfernen? '
                      'Gelöschte Rechnungen gelten danach wieder als neu. '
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
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: entries.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: const BoxDecoration(
                        color: AppColors.primaryLight,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        size: 46,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Noch keine Rechnungen erfasst',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Gescannte und bestätigte Rechnungen erscheinen hier. '
                      'So warnt die App automatisch, falls eine Rechnung doppelt erfasst wird.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: onStartScan,
                      icon: const Icon(Icons.qr_code_scanner, size: 24),
                      label: const Text('QR-Rechnung scannen'),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final entry = entries[index];
                return _CapturedBillCard(
                  entry: entry,
                  onTap: () => onOpenHistoryEntry(entry),
                  onDelete: entry.id != null
                      ? () => controller.deleteHistoryEntry(entry.id!)
                      : null,
                );
              },
            ),
    );
  }
}

class _CapturedBillCard extends StatelessWidget {
  const _CapturedBillCard({
    required this.entry,
    required this.onTap,
    this.onDelete,
  });

  final ScanHistoryEntry entry;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isConfirmed = entry.isConfirmed;
    final isAlarm =
        entry.status == VerificationStatus.ibanMismatchAlarm && !isConfirmed;
    final displayDate = entry.confirmedAt ?? entry.scannedAt;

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
                  else if (isConfirmed)
                    const _StatusPill(
                      label: 'Bestätigt',
                      icon: Icons.verified_user,
                      fg: AppColors.verifiedGreen,
                      bg: AppColors.verifiedGreenBg,
                    )
                  else
                    const _StatusPill(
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
                      formatSwissDateTime(displayDate),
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
                    color: isConfirmed
                        ? AppColors.background
                        : AppColors.warningAmberBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isConfirmed
                            ? Icons.visibility_outlined
                            : Icons.check_circle_outline,
                        size: 18,
                        color: isConfirmed
                            ? AppColors.textSecondary
                            : AppColors.warningAmber,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isConfirmed
                              ? 'Antippen für Details'
                              : 'Antippen zum Prüfen & Bestätigen',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: isConfirmed
                                ? AppColors.textSecondary
                                : AppColors.warningAmber,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: isConfirmed
                            ? AppColors.textSecondary
                            : AppColors.warningAmber,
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({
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
