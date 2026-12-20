import 'package:material_ui/material_ui.dart';

import '../models/trusted_recipient.dart';
import '../services/iban_validator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class AddressBookScreen extends StatefulWidget {
  const AddressBookScreen({
    super.key,
    required this.controller,
    required this.onStartScan,
  });

  final AppController controller;
  final VoidCallback onStartScan;

  @override
  State<AddressBookScreen> createState() => _AddressBookScreenState();
}

class _AddressBookScreenState extends State<AddressBookScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<TrustedRecipient> _filteredRecipients() {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.controller.recipients;
    final cleanIbanQuery = q.replaceAll(' ', '');
    return widget.controller.recipients.where((r) {
      return r.name.toLowerCase().contains(q) ||
          r.city.toLowerCase().contains(q) ||
          r.note.toLowerCase().contains(q) ||
          r.iban.toLowerCase().contains(cleanIbanQuery);
    }).toList();
  }

  Future<void> _showAddManualDialog() async {
    final nameCtrl = TextEditingController();
    final ibanCtrl = TextEditingController();
    final streetCtrl = TextEditingController();
    final postalCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Empfänger manuell hinzufügen'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Empfängername *',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: ibanCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'IBAN * (z. B. CH93 0076 …)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: streetCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Strasse & Nr. (optional)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        SizedBox(
                          width: 100,
                          child: TextField(
                            controller: postalCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'PLZ',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: cityCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Ort',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notiz (z. B. Krankenkasse)',
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorText!,
                        style: const TextStyle(
                          color: AppColors.alarmRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Abbrechen'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    final iban = IbanValidator.normalize(ibanCtrl.text);
                    if (name.isEmpty) {
                      setDialogState(
                        () => errorText = 'Bitte geben Sie einen Namen ein.',
                      );
                      return;
                    }
                    if (!IbanValidator.isValid(iban)) {
                      setDialogState(
                        () => errorText =
                            'Die eingegebene IBAN hat keine gültige Prüfziffer.',
                      );
                      return;
                    }
                    final country = iban.length >= 2 ? iban.substring(0, 2) : 'CH';
                    await widget.controller.addManualRecipient(
                      name: name,
                      iban: iban,
                      street: streetCtrl.text,
                      postalCode: postalCtrl.text,
                      city: cityCtrl.text,
                      country: country,
                      note: noteCtrl.text,
                    );
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                    }
                  },
                  child: const Text('Speichern'),
                ),
              ],
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    ibanCtrl.dispose();
    streetCtrl.dispose();
    postalCtrl.dispose();
    cityCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showRecipientDetails(TrustedRecipient recipient) async {
    final noteCtrl = TextEditingController(text: recipient.note);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
            ),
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
                    recipient.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Erstprüfung: ${formatSwissDate(recipient.verifiedAt)} · '
                    '${recipient.checkCount}× kontrolliert',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.verifiedGreen,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (recipient.formattedAddress.isNotEmpty) ...[
                    SeniorDataField(
                      label: 'Adresse',
                      value: recipient.formattedAddress,
                      icon: Icons.location_on_outlined,
                    ),
                    const SizedBox(height: 12),
                  ],
                  Builder(
                    builder: (context) {
                      final bank = widget.controller.lookupBankOffline(
                        recipient.iban,
                      );
                      final bankLabel = bank.hasAddress
                          ? '${bank.displayName} · ${bank.formattedAddress}'
                          : (bank.hasBankName
                              ? bank.displayName
                              : recipient.bankName);
                      return IbanInfoCard(
                        iban: recipient.iban,
                        bankName: bankLabel,
                        isQrIban: IbanValidator.isSwissQrIban(recipient.iban),
                        isChecksumValid: IbanValidator.isValid(recipient.iban),
                        label: 'Gespeicherte Kontonummer (IBAN)',
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Eigene Notiz',
                      prefixIcon: Icon(Icons.note_alt_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () async {
                      await widget.controller.updateRecipient(
                        recipient.copyWith(note: noteCtrl.text.trim()),
                      );
                      if (sheetCtx.mounted) {
                        Navigator.of(sheetCtx).pop();
                      }
                    },
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Notiz speichern'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.alarmRed,
                      side: const BorderSide(
                        color: AppColors.alarmRed,
                        width: 1.8,
                      ),
                    ),
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: sheetCtx,
                        builder: (confirmCtx) => AlertDialog(
                          title: const Text('Empfänger löschen?'),
                          content: Text(
                            'Möchten Sie «${recipient.name}» wirklich aus Ihrem persönlichen Adressbuch entfernen?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.of(confirmCtx).pop(false),
                              child: const Text('Abbrechen'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.alarmRed,
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: () =>
                                  Navigator.of(confirmCtx).pop(true),
                              child: const Text('Löschen'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true && recipient.id != null) {
                        await widget.controller.deleteRecipient(recipient.id!);
                        if (sheetCtx.mounted) {
                          Navigator.of(sheetCtx).pop();
                        }
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Aus Adressbuch löschen'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredRecipients();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mein Adressbuch'),
        actions: [
          IconButton(
            tooltip: 'Empfänger manuell hinzufügen',
            icon: const Icon(Icons.person_add_alt_1, size: 28),
            onPressed: _showAddManualDialog,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Nach Firma, Ort, Notiz oder IBAN suchen …',
                prefixIcon: const Icon(Icons.search, size: 26),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.clear),
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? _EmptyAddressBookView(
                    hasQuery: _query.trim().isNotEmpty,
                    onStartScan: widget.onStartScan,
                    onAddManual: _showAddManualDialog,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final r = items[index];
                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => _showRecipientDetails(r),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.verified_user,
                                      color: AppColors.verifiedGreen,
                                      size: 26,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            r.name,
                                            style: const TextStyle(
                                              fontSize: 19,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          if (r.note.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.primaryLight,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                r.note,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right,
                                      color: AppColors.primary,
                                      size: 28,
                                    ),
                                  ],
                                ),
                                if (r.singleLineAddress.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    r.singleLineAddress,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  IbanValidator.format(r.iban),
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Geprüft am ${formatSwissDate(r.verifiedAt)} · '
                                  '${r.bankName.isNotEmpty ? r.bankName : IbanValidator.countryName(r.iban)}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyAddressBookView extends StatelessWidget {
  const _EmptyAddressBookView({
    required this.hasQuery,
    required this.onStartScan,
    required this.onAddManual,
  });

  final bool hasQuery;
  final VoidCallback onStartScan;
  final VoidCallback onAddManual;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hasQuery ? Icons.search_off_rounded : Icons.contacts_outlined,
                  size: 54,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 14),
                Text(
                  hasQuery
                      ? 'Kein passender Eintrag gefunden'
                      : 'Noch keine Empfänger gespeichert',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  hasQuery
                      ? 'Prüfen Sie Ihre Eingabe im Suchfeld.'
                      : 'Scannen Sie eine QR-Rechnung und speichern Sie geprüfte Empfänger '
                          'mit einem Tipp. Alle Daten bleiben 100 % lokal auf Ihrem Smartphone.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (!hasQuery) ...[
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: onStartScan,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Erste Rechnung scannen'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: onAddManual,
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Manuell hinzufügen'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
