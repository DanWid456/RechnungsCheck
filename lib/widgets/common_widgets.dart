import 'package:material_ui/material_ui.dart';

import '../models/verification_result.dart';
import '../services/iban_validator.dart';
import '../theme/app_theme.dart';

String formatSwissDate(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d.$m.${date.year}';
}

String formatSwissDateTime(DateTime date) {
  final h = date.hour.toString().padLeft(2, '0');
  final min = date.minute.toString().padLeft(2, '0');
  return '${formatSwissDate(date)}, $h:$min';
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
  });

  final VerificationStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg, icon) = switch (status) {
      VerificationStatus.verifiedMatch => (
          'Bekannt',
          AppColors.verifiedGreen,
          AppColors.verifiedGreenBg,
          Icons.verified_user,
        ),
      VerificationStatus.ibanMismatchAlarm => (
          'IBAN-Alarm',
          AppColors.alarmRed,
          AppColors.alarmRedBg,
          Icons.gpp_bad,
        ),
      VerificationStatus.nameMismatchWarning => (
          'Name weicht ab',
          AppColors.warningAmber,
          AppColors.warningAmberBg,
          Icons.warning_amber_rounded,
        ),
      VerificationStatus.newRecipient => (
          'Neu',
          AppColors.warningAmber,
          AppColors.warningAmberBg,
          Icons.person_search,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class SeniorDataField extends StatelessWidget {
  const SeniorDataField({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.isMonospace = false,
    this.isHighlighted = false,
    this.highlightColor,
    this.subtitle,
  });

  final String label;
  final String value;
  final IconData? icon;
  final bool isMonospace;
  final bool isHighlighted;
  final Color? highlightColor;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final accent = highlightColor ?? AppColors.primary;
    return Semantics(
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isHighlighted
              ? accent.withValues(alpha: 0.08)
              : AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isHighlighted ? accent : AppColors.border,
            width: isHighlighted ? 2 : 1.2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: AppColors.textSecondary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SelectableText(
              value.isEmpty ? '—' : value,
              style: TextStyle(
                fontSize: isMonospace ? 19 : 21,
                fontWeight: FontWeight.w800,
                fontFamily: isMonospace ? 'monospace' : null,
                letterSpacing: isMonospace ? 0.8 : 0.1,
                color: isHighlighted ? accent : AppColors.textPrimary,
                height: 1.35,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class IbanInfoCard extends StatelessWidget {
  const IbanInfoCard({
    super.key,
    required this.iban,
    this.bankName,
    this.isQrIban = false,
    this.isChecksumValid = true,
    this.isDanger = false,
    this.label = 'Kontonummer (IBAN) im QR-Code',
  });

  final String iban;
  final String? bankName;
  final bool isQrIban;
  final bool isChecksumValid;
  final bool isDanger;
  final String label;

  @override
  Widget build(BuildContext context) {
    final formatted = IbanValidator.format(iban);
    final country = IbanValidator.countryName(iban);
    final isSwiss = iban.toUpperCase().startsWith('CH') ||
        iban.toUpperCase().startsWith('LI');

    final borderColor = isDanger || !isChecksumValid
        ? AppColors.alarmRedBorder
        : (!isSwiss ? AppColors.warningAmberBorder : AppColors.border);
    final bgColor = isDanger || !isChecksumValid
        ? AppColors.alarmRedBg
        : (!isSwiss ? AppColors.warningAmberBg : AppColors.background);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor,
          width: isDanger || !isChecksumValid ? 2.2 : 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance,
                size: 20,
                color: isDanger
                    ? AppColors.alarmRed
                    : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: isDanger
                        ? AppColors.alarmRed
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            formatted,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              letterSpacing: 0.9,
              color: isDanger ? AppColors.alarmRed : AppColors.textPrimary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(
                icon: isSwiss ? Icons.flag : Icons.public,
                text: bankName != null && bankName!.isNotEmpty
                    ? '$bankName ($country)'
                    : country,
                fg: isSwiss ? AppColors.primary : AppColors.warningAmber,
                bg: isSwiss ? AppColors.primaryLight : Colors.white,
              ),
              if (isQrIban)
                const _InfoChip(
                  icon: Icons.qr_code,
                  text: 'QR-IBAN',
                  fg: AppColors.primary,
                  bg: AppColors.primaryLight,
                ),
              if (!isChecksumValid)
                const _InfoChip(
                  icon: Icons.error,
                  text: 'Prüfziffer ungültig!',
                  fg: Colors.white,
                  bg: AppColors.alarmRed,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.text,
    required this.fg,
    required this.bg,
  });

  final IconData icon;
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SecurityNoticeCard extends StatelessWidget {
  const SecurityNoticeCard({
    super.key,
    required this.notice,
  });

  final SecurityNotice notice;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, border, icon) = switch (notice.severity) {
      SecurityNoticeSeverity.critical => (
          AppColors.alarmRed,
          AppColors.alarmRedBg,
          AppColors.alarmRedBorder,
          Icons.gpp_bad,
        ),
      SecurityNoticeSeverity.warning => (
          AppColors.warningAmber,
          AppColors.warningAmberBg,
          AppColors.warningAmberBorder,
          Icons.warning_amber_rounded,
        ),
      SecurityNoticeSeverity.info => (
          AppColors.infoBlue,
          AppColors.infoBlueBg,
          AppColors.infoBlueBorder,
          Icons.info_outline,
        ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 28, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notice.title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  notice.description,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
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
