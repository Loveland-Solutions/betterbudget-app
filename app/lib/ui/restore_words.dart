// What a restore of this ledger's own backup takes back, in the Restore
// dialog's words: device by device, then the reconciles it takes out
// (#451 part 3, sketch A, owner 2026-12-10). The computer's dialog and the
// phone's say it the same way.
import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/since_backup.dart';
import 'language.dart';
import 'theme.dart';

/// One sentence for each place transactions were typed since, then those
/// imported from bank files, cash counts, rows brought back, payees' names
/// given to rows, the ones changed, confirmed, cleared and deleted, Assigned, the accounts,
/// and other settings; the reconciles are [reconcileLines]. [phone]: said
/// on a phone, where "here" is this phone.
List<String> sinceLines(Words t, SinceBackup s, {bool phone = false}) {
  final lines = [
    for (final a in s.added)
      switch ((a.where, a.name)) {
        (AddedWhere.here, _) =>
          phone
              ? t.ledgerSinceAddedThisPhone(a.count)
              : t.ledgerSinceAddedHere(a.count),
        (AddedWhere.computer || AddedWhere.phone, final name?) =>
          t.ledgerSinceAddedOn(a.count, name),
        (AddedWhere.computer, null) => t.ledgerSinceAddedElsewhere(a.count),
        (AddedWhere.phone, null) => t.ledgerSinceAddedYourPhone(a.count),
        (AddedWhere.unknown, _) => t.ledgerSinceAdded(a.count),
      },
    if (s.imported > 0) t.ledgerSinceImported(s.imported),
    if (s.counts > 0) t.ledgerSinceCounts(s.counts),
    if (s.broughtBack > 0) t.ledgerSinceBroughtBack(s.broughtBack),
    // Up to two payees by name; more, one line for all their rows.
    if (s.renamed.length > 2)
      t.ledgerSinceRenamedMany(s.renamed.fold(0, (n, r) => n + r.count))
    else
      for (final r in s.renamed) t.ledgerSinceRenamed(r.count, r.payee),
    if (s.changed > 0) t.ledgerSinceChanged(s.changed),
    if (s.confirmed > 0) t.ledgerSinceConfirmed(s.confirmed),
    if (s.cleared > 0) t.ledgerSinceCleared(s.cleared),
    if (s.deleted > 0) t.ledgerSinceDeleted(s.deleted),
    if (s.assigned > 0) t.ledgerSinceAssigned(s.assigned),
    if (s.accountsAdded.length == 1)
      t.ledgerSinceAccount(s.accountsAdded.single)
    else if (s.accountsAdded.length > 1)
      t.ledgerSinceAccounts(s.accountsAdded.length),
    if (s.categoriesAdded.length == 1)
      t.ledgerSinceAccount(s.categoriesAdded.single)
    else if (s.categoriesAdded.length > 1)
      t.ledgerSinceCategories(s.categoriesAdded.length),
    if (s.accountsBack.length == 1)
      t.ledgerSinceAccountBack(s.accountsBack.single)
    else if (s.accountsBack.length > 1)
      t.ledgerSinceAccountsBack(s.accountsBack.length),
    if (s.categoriesBack.length == 1)
      t.ledgerSinceAccountBack(s.categoriesBack.single)
    else if (s.categoriesBack.length > 1)
      t.ledgerSinceCategoriesBack(s.categoriesBack.length),
  ];
  if (s.settings) {
    lines.add(
      lines.isEmpty && s.reconciles.isEmpty
          ? t.ledgerSinceSettingsOnly
          : t.ledgerSinceSettings,
    );
  }
  return lines;
}

/// Each reconcile made since, and what taking it out frees. [shared]: the
/// ledger is shared, so every device loses it. [year]: this year, which
/// the dates leave out.
List<String> reconcileLines(
  Words t,
  SinceBackup s, {
  bool shared = false,
  required int year,
}) => [
  for (final r in s.reconciles)
    [
      shared
          ? t.ledgerSinceReconcileShared(r.account, _day(t, r.date, year))
          : t.ledgerSinceReconcile(r.account, _day(t, r.date, year)),
      if (r.difference != 0)
        t.ledgerSinceDifference(
          formatShort(r.difference, currency: r.currency),
        ),
      if (r.unlocks > 0) t.ledgerSinceUnlocks(r.unlocks),
    ].join(' '),
];

String _day(Words t, DateTime d, int year) =>
    d.year == year ? sayDate(t, d) : sayFullDate(t, d);

/// Who else gets the backup, by name, and that what they haven't sent yet
/// still comes: null when any of them has no name, so the dialog says it
/// without names.
String? sharedLine(Words t, String folder, List<String?> others) {
  if (others.isEmpty || others.any((n) => n == null || n.trim().isEmpty)) {
    return null;
  }
  final names = [for (final n in others) n!.trim()];
  final who = switch (names.length) {
    1 => t.ledgerRestoreSharedOne(names[0], folder),
    2 => t.ledgerRestoreSharedTwo(names[0], names[1], folder),
    _ => t.ledgerRestoreSharedMany(
      names.length - 2,
      names[0],
      names[1],
      folder,
    ),
  };
  return '$who ${t.ledgerRestoreSharedUnsent}';
}

/// The card under "It holds": what restoring takes back, a sentence a line,
/// the reconciles beside a lock. [size]: the sentences' size (the phone's
/// is larger). [watch]: [since] again at each change to the ledger, so
/// what another device sends in while the dialog is open is in it.
class SinceBackupCard extends StatefulWidget {
  const SinceBackupCard({
    super.key,
    required this.since,
    required this.year,
    this.watch,
    this.shared = false,
    this.phone = false,
    this.size = 13.5,
  });

  final SinceBackup since;
  final Stream<SinceBackup> Function()? watch;
  final int year;
  final bool shared;
  final bool phone;
  final double size;

  @override
  State<SinceBackupCard> createState() => _SinceBackupCardState();
}

class _SinceBackupCardState extends State<SinceBackupCard> {
  late SinceBackup _since = widget.since;
  StreamSubscription<SinceBackup>? _watching;

  @override
  void initState() {
    super.initState();
    _watching = widget.watch?.call().listen((s) {
      if (mounted) setState(() => _since = s);
    });
  }

  @override
  void dispose() {
    _watching?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final since = _since;
    final SinceBackupCard(:year, :shared, :phone, :size) = widget;
    final lines = sinceLines(t, since, phone: phone);
    final reconciles = reconcileLines(t, since, shared: shared, year: year);
    final style = onest(size, color: Mid.ink, height: 1.4);
    return Container(
      key: const ValueKey('restore-since'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Mid.card,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.ledgerSinceBackup,
            style: onest(size - 1, weight: 600, color: Mid.ink2),
          ),
          const SizedBox(height: 8),
          if (since.isEmpty) Text(t.ledgerSinceNothing, style: style),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(l, style: style),
            ),
          if (lines.isNotEmpty && reconciles.isNotEmpty) ...[
            const SizedBox(height: 4),
            Divider(height: 1, thickness: 1, color: Mid.rule),
            const SizedBox(height: 10),
          ],
          for (final r in reconciles)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.lock_open_rounded,
                      size: size + 2,
                      color: Mid.ink2,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(r, style: style)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
