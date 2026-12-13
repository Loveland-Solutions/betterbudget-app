import 'ledger.dart';
import 'money.dart';
import 'phone.dart';
import 'sync.dart';

/// Where transactions added since a backup were added (#451 part 3).
enum AddedWhere {
  /// On this computer, or under another account of the same Mac; on a
  /// phone, this phone.
  here,

  /// On another computer, by the name it was given if it has one.
  computer,

  /// On a phone, by the name it was given if it has one.
  phone,

  /// Nobody knows: a row from before v21 kept where it came from.
  unknown,
}

/// How many transactions a person added in one place since a backup. Every
/// place of one kind with no name is one line.
typedef AddedSince = ({AddedWhere where, String? name, int count});

/// A payee whose name was given to rows already in since a backup (the
/// payee's card, "Show the name on rows already in"): the name, and how many
/// rows show it. A restore gives them back their old payee.
typedef RenamedSince = ({String payee, int count});

/// A reconcile made since a backup, which a restore of it takes out:
/// the account (and its name), the statement's day, how many of the
/// transactions it locked stay in the ledger (and so can be changed again),
/// and the difference it saved, if any, which goes with it.
typedef ReconcileSince = ({
  int accountId,
  String account,
  DateTime date,
  int unlocks,
  int difference,
  Currency currency,
});

/// What a restore of a backup of this ledger takes back, worked out from
/// the backup and the ledger here (#451 part 3, the Restore dialog's sketch
/// A, owner 2026-12-10, and the two reviews after it): the transactions
/// added since, by where; those changed, confirmed, cleared or deleted
/// since, which go back to how the backup has them; Assigned; the accounts
/// and categories added or deleted since; the reconciles made since; and
/// whether anything else (plans, pay, payees' settings, budgets, settings)
/// differs.
///
/// What the app made by itself and still holds as expected (a payday or a
/// bill not yet confirmed), an opening balance and a reconcile's adjustment
/// are left out of the transactions: they come and go with what made them.
class SinceBackup {
  const SinceBackup({
    this.added = const [],
    this.imported = 0,
    this.counts = 0,
    this.broughtBack = 0,
    this.renamed = const [],
    this.changed = 0,
    this.cleared = 0,
    this.confirmed = 0,
    this.deleted = 0,
    this.assigned = 0,
    this.accountsAdded = const [],
    this.categoriesAdded = const [],
    this.accountsBack = const [],
    this.categoriesBack = const [],
    this.reconciles = const [],
    this.settings = false,
  });

  /// Typed since, by where, most first: rows from bank files and cash
  /// counts are [imported] and [counts].
  final List<AddedSince> added;

  /// Transactions brought in from a bank's file since, on any device.
  final int imported;

  /// Cash counts made since.
  final int counts;

  /// Transactions the backup holds as deleted, brought back since (an
  /// Undo, or an import that revived one): deleted again.
  final int broughtBack;

  /// Payees whose name was given to rows already in, most rows first.
  final List<RenamedSince> renamed;

  /// Transactions in both, changed since.
  final int changed;

  /// Transactions whose only change since is a cleared mark.
  final int cleared;

  /// Paydays and bills the app scheduled and a person (or a bank file)
  /// confirmed since: no longer confirmed after the restore.
  final int confirmed;

  /// Transactions in the backup deleted since: they come back.
  final int deleted;

  /// Categories whose Assigned differs.
  final int assigned;

  /// Accounts added since, by name.
  final List<String> accountsAdded;

  /// Categories added since, by name.
  final List<String> categoriesAdded;

  /// Accounts deleted since, by name: they come back.
  final List<String> accountsBack;

  /// Categories deleted since, by name: they come back.
  final List<String> categoriesBack;

  /// Oldest first.
  final List<ReconcileSince> reconciles;

  /// Anything else the restore puts back differs: an account's name or
  /// Type, a plan, a pay, a payee's settings, a budget, a setting.
  final bool settings;

  bool get isEmpty =>
      added.isEmpty &&
      imported == 0 &&
      counts == 0 &&
      broughtBack == 0 &&
      renamed.isEmpty &&
      changed == 0 &&
      cleared == 0 &&
      confirmed == 0 &&
      deleted == 0 &&
      assigned == 0 &&
      accountsAdded.isEmpty &&
      categoriesAdded.isEmpty &&
      accountsBack.isEmpty &&
      categoriesBack.isEmpty &&
      reconciles.isEmpty &&
      !settings;
}

/// A row the app made and holds by itself: an opening balance, a
/// reconcile's adjustment, or a payday or bill still expected. A typed row
/// with a later date is scheduled too, and is the person's.
bool _apps(TxnData t) => switch (t.madeHow) {
  MadeHow.opening || MadeHow.adjustment => true,
  MadeHow.scheduled || null => t.scheduled,
  _ => false,
};

/// A payday or bill the app scheduled, since confirmed.
bool _confirmedSchedule(TxnData t) =>
    t.madeHow == MadeHow.scheduled && !t.scheduled;

/// A row's money and words, in one string two versions can be compared by.
/// [cleared]: with each side's cleared mark too. [words]: with its payee
/// and memo.
String _form(TxnData t, {required bool cleared, bool words = true}) {
  final entries = [...t.entries]..sort((a, b) => a.id.compareTo(b.id));
  return [
    t.date.toIso8601String(),
    if (words) t.payee,
    if (words) t.memo,
    t.scheduled,
    t.counted,
    t.payScheduleId,
    t.planCategoryId,
    for (final e in entries)
      '${e.id}:${e.accountId}:${e.amount}:${e.currency.code}'
          '${cleared ? ':${e.cleared.name}' : ''}',
  ].join('|');
}

/// An account's or category's own settings, compared to say they changed.
String _accountForm(AccountInfo a) => [
  a.name,
  a.type.name,
  a.archived,
  a.group,
  a.budgetGroup,
  a.note,
  a.currency.code,
  a.budgetId,
  a.institution,
  a.mask,
].join('|');

/// A row whose only change is the payee's name given to it, as the payee's
/// card does: the bank's words kept beside it ([TxnData.bankPayee]), the
/// money as it was.
bool _renamed(TxnData then, TxnData now) =>
    now.bankPayee != null &&
    (now.payee ?? '').trim().isNotEmpty &&
    now.payee != then.payee &&
    _form(then, cleared: false, words: false) ==
        _form(now, cleared: false, words: false);

/// What restoring [then] over [now] takes back. [here]: this computer's
/// id (or this phone's), whose rows are said to be added here.
/// [deletedThen]: the transactions the backup holds as deleted, which
/// [LedgerData] leaves out. [otherSettings]: the tables `sinceBackup`
/// doesn't read differ (worked out where both files are open,
/// `Backups.inspect`).
SinceBackup sinceBackup(
  LedgerData then,
  LedgerData now, {
  String? here,
  Set<int> deletedThen = const {},
  bool otherSettings = false,
}) {
  final before = {for (final t in then.txns) t.id: t};
  final after = {for (final t in now.txns) t.id: t};

  // The reconciles made since, the rows of the backup each locked, and the
  // difference each saved.
  final hadReconcile = {for (final r in then.reconciliations) r.id};
  final made = [
    for (final r in now.reconciliations)
      if (!hadReconcile.contains(r.id)) r,
  ]..sort((a, b) => a.statementDate.compareTo(b.statementDate));
  final madeIds = {for (final r in made) r.id};
  final unlocks = <int, int>{};
  final unlocked = <int>{};
  final difference = <int, int>{};
  for (final t in now.txns) {
    final by = t.entries
        .map((e) => e.reconciliationId)
        .whereType<int>()
        .where(madeIds.contains)
        .toSet();
    if (by.isEmpty) continue;
    if (t.madeHow == MadeHow.adjustment && !before.containsKey(t.id)) {
      for (final r in made.where((r) => by.contains(r.id))) {
        for (final e in t.entries.where((e) => e.accountId == r.accountId)) {
          difference[r.id] = (difference[r.id] ?? 0) + e.amount;
        }
      }
      continue;
    }
    if (!before.containsKey(t.id)) continue;
    unlocked.add(t.id);
    for (final r in by) {
      unlocks[r] = (unlocks[r] ?? 0) + 1;
    }
  }

  // Added since, by where.
  final machine = here == null
      ? null
      : now.prefs['$computerMachinePrefix$here'];
  bool isHere(String on) =>
      on == here ||
      (machine != null && now.prefs['$computerMachinePrefix$on'] == machine);
  String? named(String? name) =>
      name == null || name.trim().isEmpty ? null : name.trim();
  final counts = <(AddedWhere, String?), int>{};
  var confirmed = 0, imported = 0, cashCounts = 0, broughtBack = 0;
  for (final t in now.txns) {
    if (before.containsKey(t.id) || _apps(t)) continue;
    if (deletedThen.contains(t.id)) {
      broughtBack++;
      continue;
    }
    if (_confirmedSchedule(t)) {
      confirmed++;
      continue;
    }
    if (t.counted != null) {
      cashCounts++;
      continue;
    }
    if (t.madeHow == MadeHow.imported) {
      imported++;
      continue;
    }
    final on = t.madeOn;
    final (AddedWhere, String?) where;
    if (on == null) {
      where = (AddedWhere.unknown, null);
    } else if (isHere(on)) {
      where = (AddedWhere.here, null);
    } else if (t.madeHow == MadeHow.phone) {
      where = (AddedWhere.phone, named(now.prefs['$phoneNamePrefix$on']));
    } else {
      where = (AddedWhere.computer, named(now.prefs['$computerNamePrefix$on']));
    }
    counts[where] = (counts[where] ?? 0) + 1;
  }
  final added = [
    for (final e in counts.entries)
      (where: e.key.$1, name: e.key.$2, count: e.value),
  ]..sort((a, b) => b.count.compareTo(a.count));

  // Changed, confirmed, cleared and deleted since. A row a reconcile since
  // only marked is said with the reconcile, not again here.
  var changed = 0;
  var cleared = 0;
  var deleted = 0;
  final renamedTo = <String, int>{};
  for (final t in then.txns) {
    final later = after[t.id];
    if (later == null) {
      if (!_apps(t)) deleted++;
      continue;
    }
    if (_apps(t) && _apps(later)) continue;
    if (_apps(t) && _confirmedSchedule(later)) {
      confirmed++;
    } else if (_renamed(t, later)) {
      final name = later.payee!.trim();
      renamedTo[name] = (renamedTo[name] ?? 0) + 1;
    } else if (_form(t, cleared: false) != _form(later, cleared: false)) {
      changed++;
    } else if (!unlocked.contains(t.id) &&
        _form(t, cleared: true) != _form(later, cleared: true)) {
      cleared++;
    }
  }

  // Assigned, by category: what each period holds.
  Map<int, Map<DateTime, int>> assignedIn(LedgerData d) {
    final by = <int, Map<DateTime, int>>{};
    for (final a in d.budgetAmounts) {
      final days = by.putIfAbsent(a.categoryId, () => {});
      days[a.date] = (days[a.date] ?? 0) + a.amount;
    }
    for (final days in by.values) {
      days.removeWhere((_, v) => v == 0);
    }
    return by;
  }

  final assignedThen = assignedIn(then);
  final assignedNow = assignedIn(now);
  bool sameDays(Map<DateTime, int>? a, Map<DateTime, int>? b) {
    final x = a ?? const <DateTime, int>{};
    final y = b ?? const <DateTime, int>{};
    return x.length == y.length && x.entries.every((e) => y[e.key] == e.value);
  }

  final assigned = {
    ...assignedThen.keys,
    ...assignedNow.keys,
  }.where((c) => !sameDays(assignedThen[c], assignedNow[c])).length;

  // Accounts and categories: added, deleted, or their settings changed.
  // Equity is the app's own (opening balances, adjustments).
  bool live(AccountInfo? a) =>
      a != null && !a.deleted && a.role == null && a.type != AccountType.equity;
  final accountsAdded = <String>[], categoriesAdded = <String>[];
  final accountsBack = <String>[], categoriesBack = <String>[];
  var accountEdited = false;
  for (final id in {...then.accounts.keys, ...now.accounts.keys}) {
    final a = then.accounts[id];
    final b = now.accounts[id];
    if (!live(a) && live(b)) {
      (b!.isCategory ? categoriesAdded : accountsAdded).add(b.name);
    } else if (live(a) && !live(b)) {
      (a!.isCategory ? categoriesBack : accountsBack).add(a.name);
    } else if (live(a) && _accountForm(a!) != _accountForm(b!)) {
      accountEdited = true;
    }
  }

  final renamed = [
    for (final e in renamedTo.entries) (payee: e.key, count: e.value),
  ]..sort((a, b) => b.count.compareTo(a.count));

  return SinceBackup(
    added: added,
    imported: imported,
    counts: cashCounts,
    broughtBack: broughtBack,
    renamed: renamed,
    changed: changed,
    cleared: cleared,
    confirmed: confirmed,
    deleted: deleted,
    assigned: assigned,
    accountsAdded: accountsAdded,
    categoriesAdded: categoriesAdded,
    accountsBack: accountsBack,
    categoriesBack: categoriesBack,
    settings: otherSettings || accountEdited,
    reconciles: [
      for (final r in made)
        (
          accountId: r.accountId,
          account: now.accounts[r.accountId]?.name ?? '',
          date: r.statementDate,
          unlocks: unlocks[r.id] ?? 0,
          difference: (difference[r.id] ?? 0).abs(),
          currency: now.accounts[r.accountId]?.currency ?? Currency.mnt,
        ),
    ],
  );
}
