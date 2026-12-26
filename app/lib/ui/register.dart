import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../domain/budget.dart'
    show BillFit, BillPayment, billPaidPart, categoryTakes, isUncategorized;
import '../domain/income_ask.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/pay.dart';
import '../domain/sync.dart' show MadeHow;
import 'category_lines.dart';
import 'data_words.dart';
import 'entry_row.dart';
import 'income_ask_line.dart';
import 'language.dart';
import 'theme.dart';

enum RegisterFilter {
  all,
  uncleared,
  cleared,
  reconciled,
  scheduled,

  /// Rows waiting in "Not categorized".
  uncategorized,
}

/// Whether a [row] with this mark is one of those the header's [line] stands
/// for. Account Balance counts what has cleared, reconciled or not, so its
/// line (and its tab) means both (owner, 2026-12-22, #836).
bool onStatusLine(Cleared line, Cleared row) =>
    row == line || line == Cleared.cleared && row == Cleared.reconciled;

/// Column layout shared by the header, entry row and every register row.
abstract final class Cols {
  /// A posted row's checkbox, for Bulk actions (#776), then the bank
  /// mark's place (#557), then the cleared mark's ([mark] wide). [status]
  /// is all three: where the date starts.
  static const check = 26.0;
  static const bank = 20.0;
  static const mark = 24.0;
  static const status = check + bank + mark;
  static const date = 114.0;
  // Kept to what they hold, so the payee has room in the smallest window.
  static const category = 190.0;
  static const amount = 156.0;
  static const balance = 156.0;
  static const gap = 16.0;

  /// The Source column, when it is turned on (Settings): see [SourceColumn].
  static const source = 128.0;
  static const inset = EdgeInsets.symmetric(horizontal: 20);
  static const outer = EdgeInsets.symmetric(horizontal: 12);
}

/// Whether the register shows where each transaction came from, and the
/// names the person gave their phones. Set above the register so the
/// header, the rows and the entry row all follow it.
class SourceColumn extends InheritedWidget {
  const SourceColumn({
    super.key,
    required this.shown,
    this.here,
    this.machines = const {},
    this.computers = const {},
    this.phones = const {},
    required super.child,
  });

  final bool shown;

  /// This computer's id: a row made on it says "here".
  final String? here;

  /// The Mac each computer is on, by id: a row made under another account
  /// of the same Mac says "here" too.
  final Map<String, String> machines;

  bool _isHere(String on) =>
      on == here ||
      (here != null && machines[on] != null && machines[on] == machines[here]);

  /// The computers that made a row, by id, and the name given each ('' for
  /// none), and the same for the phones.
  final Map<String, String> computers;
  final Map<String, String> phones;

  static SourceColumn? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SourceColumn>();

  /// True when a column is to be drawn.
  static bool showing(BuildContext context) => maybeOf(context)?.shown ?? false;

  /// The row's source in words, or an empty string when it isn't known.
  String words(Words t, RegisterRow r) {
    final on = r.madeOn;
    return switch (r.madeHow) {
      MadeHow.typed =>
        on == null
            ? t.sourceTyped
            : _isHere(on)
            ? t.sourceTypedHere
            : _named(computers[on])?.let(t.sourceTypedOn) ??
                  t.sourceTypedElsewhere,
      MadeHow.imported =>
        on == null
            ? t.sourceImported
            : _isHere(on)
            ? t.sourceImportedHere
            : _named(computers[on])?.let(t.sourceImportedOn) ??
                  t.sourceImportedElsewhere,
      MadeHow.phone => _phone(t, on),
      MadeHow.scheduled => t.sourceScheduled,
      // The payee already says it ("Opening balance"), and a blank is not
      // a gap: nothing is said twice.
      _ => '',
    };
  }

  static String? _named(String? name) =>
      name == null || name.trim().isEmpty ? null : name.trim();

  /// A phone by the name it was given, else "your phone" while it is the
  /// only one, else its first four characters.
  String _phone(Words t, String? id) {
    final named = _named(phones[id]);
    if (named != null) return t.sourcePhone(named);
    if (id == null || phones.length <= 1) return t.sourceYourPhone;
    return t.sourcePhoneId(id.length > 4 ? id.substring(0, 4) : id);
  }

  @override
  bool updateShouldNotify(SourceColumn old) =>
      shown != old.shown ||
      here != old.here ||
      !mapEquals(machines, old.machines) ||
      !mapEquals(phones, old.phones) ||
      !mapEquals(computers, old.computers);
}

extension on String {
  T let<T>(T Function(String) f) => f(this);
}

/// What the register asks about income on a row: the paychecks it could be
/// (none: no question), the pay it came from, what a pay is called, and the
/// answers.
typedef IncomeActions = ({
  List<IncomeChoice> Function(RegisterRow row) asked,
  int? Function(RegisterRow row) from,
  String Function(PaySchedule pay) named,
  void Function(RegisterRow row, IncomeChoice choice) onExpected,
  void Function(RegisterRow row) onExtra,
});

/// Everything the register can ask the screen to do.
class RegisterActions {
  const RegisterActions({
    required this.onFilter,
    required this.onRowTap,
    required this.onToggleCleared,
    required this.onConfirm,
    required this.onSetCategory,
    required this.onNewCategory,
    required this.onDelete,
    required this.onClearSelection,
    required this.onEdit,
    required this.onCancelEdit,
    required this.onUnreconcile,
    required this.onMove,
    this.pays = const [],
    this.onSetPay,
    this.income,
    this.onSetPayRemembering,
    this.onSetCategoryRemembering,
    this.onBillPaid,
    this.onNotIt,
    this.onNotThisBill,
    this.onNoBill,
    this.onPoint,
    this.onShowRow,
    this.onDeleteLocked,
    this.deletesLocked,
    this.onCheck,
    this.onBulkCleared,
    this.onBulkCategory,
    this.onBulkMove,
    this.onBulkDelete,
    this.onEditWith,
    this.onSpentAs,
  });

  /// The category a transfer into another budget's account is spent under
  /// in the budget it leaves (#675, piece 4), picked on its chip; or the
  /// one money exchanged into another currency is spent from, null for
  /// none (#497).
  final void Function(RegisterRow row, AccountInfo? category)? onSpentAs;

  /// Split, or an account ("→ Savings"), picked in a row's quick Category
  /// list (#654): the row opens in its editor with it chosen there, since
  /// either takes more than one click. [remember]: the list's box was
  /// ticked.
  final void Function(
    RegisterRow row, {
    AccountInfo? transfer,
    bool split,
    bool remember,
  })?
  onEditWith;

  /// The "Looks paid" line was clicked while its bill is being confirmed:
  /// bring the row it names into sight.
  final ValueChanged<RegisterRow>? onPoint;

  /// The "Looks paid" line was clicked on a bill not open: go to the row
  /// it names, in its own account.
  final ValueChanged<RegisterRow>? onShowRow;

  /// Yes to "Paid on 10.13?": [payment]'s row paid its bill (ADR 0004,
  /// "A bill paid another way"); a row that isn't near the bill is asked
  /// about first.
  final ValueChanged<BillPayment>? onBillPaid;

  /// No to "Paid on 10.13?": the row is something else, and the bill stays.
  final void Function(RegisterRow bill, RegisterRow found)? onNotIt;

  /// "Not this bill" on a row that was taken as a bill paid ([tie], a
  /// split can hold several): the bill comes back to pay.
  final void Function(RegisterRow row, BillTie tie)? onNotThisBill;

  /// "No bill this time" on a category's scheduled bill: it won't come.
  final ValueChanged<RegisterRow>? onNoBill;

  /// Each pay set up, by the name the dropdown says it under ("Income ·
  /// Loveland Solutions"), and the account it's paid into. Picking one on
  /// a row of money in makes the row that pay's paycheck.
  final List<({int id, int accountId, String label})> pays;
  final void Function(RegisterRow row, int payId)? onSetPay;

  /// Where income came from, and whether it's the expected paycheck or
  /// extra money, asked on its row (`income_ask.dart`).
  final IncomeActions? income;
  final void Function(RegisterRow row, int payId)? onSetPayRemembering;

  final ValueChanged<RegisterFilter> onFilter;

  /// [field] is the cell clicked, so a double-click opens the editor with the
  /// cursor there.
  final void Function(int txnId, EditField field) onRowTap;
  final ValueChanged<RegisterRow> onToggleCleared;
  final ValueChanged<RegisterRow> onConfirm;
  final void Function(RegisterRow row, AccountInfo category) onSetCategory;

  /// The same with the box at the foot of the list ticked: the payee is
  /// remembered too, in the same undo. Null: no box.
  final void Function(RegisterRow row, AccountInfo category)?
  onSetCategoryRemembering;

  /// New category in a row's list: the window, then the row is filed in it.
  final ValueChanged<RegisterRow> onNewCategory;
  final ValueChanged<RegisterRow> onDelete;
  final VoidCallback onClearSelection;
  final ValueChanged<RegisterRow> onEdit;
  final VoidCallback onCancelEdit;

  /// Takes back the reconcile that locked this row (the account's latest).
  final ValueChanged<RegisterRow> onUnreconcile;

  /// Moves the row's side to another account (entered in the wrong one).
  final void Function(RegisterRow row, AccountInfo account) onMove;

  /// Delete… on a reconciled row (#778): asks, then takes back the
  /// reconciles that lock it and deletes it. Offered where [deletesLocked]
  /// says it can be (not an opening balance, nor a row another account's
  /// statement locks).
  final ValueChanged<RegisterRow>? onDeleteLocked;
  final bool Function(RegisterRow row)? deletesLocked;

  /// Ticks or unticks rows for Bulk actions (#776); [anchor] is the row
  /// clicked, where a Shift-click's range starts next. Null: no boxes.
  final void Function(List<int> txnIds, bool on, int? anchor)? onCheck;

  /// Bulk actions on the ticked rows that can take them: each is one undo.
  /// [left] is how many ticked rows it leaves as they were, for the toast.
  final void Function(List<RegisterRow> rows, Cleared to)? onBulkCleared;
  final void Function(List<RegisterRow> rows, AccountInfo category, int left)?
  onBulkCategory;
  final void Function(List<RegisterRow> rows, AccountInfo to, int left)?
  onBulkMove;
  final void Function(List<RegisterRow> rows, int left)? onBulkDelete;
}

/// Delete… for a reconciled row, when it can take back its reconciles
/// (#778); null otherwise.
VoidCallback? lockedDelete(RegisterRow r, RegisterActions actions) {
  final go = actions.onDeleteLocked;
  if (r.cleared != Cleared.reconciled ||
      go == null ||
      !(actions.deletesLocked?.call(r) ?? false)) {
    return null;
  }
  return () => go(r);
}

/// A row's quick Category list, on its category and under Categorize: the
/// same lines as the list in its editor (#654, owner 2026-11-25: "Those
/// two lists should be the same!"), New category and Split at the top.
Widget rowCategoryMenu({
  required RegisterRow r,
  required List<AccountInfo> categories,
  required List<AccountInfo> transfers,
  required RegisterActions actions,
  required Widget Function(bool open, VoidCallback toggle) builder,
}) {
  final editWith = actions.onEditWith;
  final lines = categoryLines(
    categories: categories,
    transfers: editWith == null ? const [] : transfers,
    pays: [for (final p in paysFor(r, actions)) (id: p.id, label: p.label)],
    currency: r.currency,
    moneyIn: r.amount > 0,
    keepId: r.categoryId,
    keepTransferId: r.otherAccountId,
    fromAccountId: r.accountId,
  );
  final pays = [
    for (final l in lines)
      if (l.payId != null) l.payId!,
  ];
  return CategoryMenu(
    categories: [
      for (final l in lines)
        if (l.payId == null && !l.account.isBalanceSheet) l.account,
    ],
    transfers: [
      for (final l in lines)
        if (l.account.isBalanceSheet) l.account,
    ],
    transfersLast: true,
    transferLabel: (a) => lines.firstWhere((l) => l.account.id == a.id).label,
    typeToFind: true,
    onTransfer: editWith == null
        ? null
        : (a, remember) => editWith(r, transfer: a, remember: remember),
    onSplit: editWith == null ? null : () => editWith(r, split: true),
    onPicked: (c) => actions.onSetCategory(r, c),
    onNew: () => actions.onNewCategory(r),
    onPickedRemembering: _remembers(r, actions)
        ? (c) => actions.onSetCategoryRemembering!(r, c)
        : null,
    leading: [
      for (final l in lines)
        if (l.payId case final id?)
          (label: l.label, onTap: () => actions.onSetPay!(r, id)),
    ],
    leadingRemembering: [
      for (final id in pays) () => actions.onSetPayRemembering?.call(r, id),
    ],
    current: categoryShown(r, actions),
    builder: builder,
  );
}

/// Whether a row's Category list has the box that remembers the payee:
/// there's a payee to remember, as for the box under a row.
bool _remembers(RegisterRow r, RegisterActions actions) =>
    actions.onSetCategoryRemembering != null &&
    (r.txnPayee ?? '').trim().isNotEmpty;

/// The pays [r] could be a paycheck of: money in, into the pay's account.
List<({int id, int accountId, String label})> paysFor(
  RegisterRow r,
  RegisterActions actions,
) => r.amount > 0 && actions.onSetPay != null
    ? [
        for (final p in actions.pays)
          if (p.accountId == r.accountId) p,
      ]
    : const [];

/// What a row's category chip says: the name of the pay it came from, its
/// paycheck or not (owner, 2026-12-26: "that's where it came from").
String categoryShown(RegisterRow r, RegisterActions actions) =>
    actions.pays
        .where((p) => p.id == (actions.income?.from(r) ?? r.payScheduleId))
        .firstOrNull
        ?.label ??
    r.categoryLabel;

/// The transaction open for editing, if any.
typedef RegisterEditing = ({
  int txnId,
  EditField focus,
  EntryRowController controller,

  /// Opened from Confirm: dated today, amount selected, and saving confirms.
  bool confirming,
});

class RegisterPanel extends StatelessWidget {
  const RegisterPanel({
    super.key,
    required this.posted,
    this.checked = const {},
    this.checkAnchor,
    this.everyPosted,
    required this.scheduled,
    required this.filter,
    required this.search,
    required this.selected,
    this.selectedKey,
    required this.hoveredStatus,
    required this.categories,
    required this.transferTargets,
    this.currency = Currency.mnt,
    this.allAccounts,
    this.ledgerAccounts = const {},
    required this.unclearedCheck,
    this.pointed,
    this.pointedKey,
    this.lit,
    this.litKey,
    this.litGlow,
    this.litPlace,
    this.listController,
    required this.entryController,
    required this.today,
    required this.actions,
    this.editing,
    this.adding = false,
    this.shown,
    this.onCloseEntry,
    this.addButton,
    this.importButton,
    this.searchBox,
    this.reconcileThrough,
    this.owed = false,
    this.cashIds = const {},
    this.cash = false,
    this.accountName,
    this.uncategorizedId,
    this.uncategorizedFrom,
    this.uncategorizedTo,
    this.looksPaid = const {},
    this.notItFor = _noNotIt,
    this.billsPaidBy = _paysNoBill,
    this.accountNamed,
  });

  static List<BillTie> _paysNoBill(RegisterRow _) => const [];

  /// The bills a row was taken to have paid ([billTies]): its bar has Not
  /// this bill for each.
  final List<BillTie> Function(RegisterRow row) billsPaidBy;

  static Set<int> _noNotIt(int _) => const {};

  /// The rows said not to have paid a bill ([billNotIt]).
  final Set<int> Function(int billTxnId) notItFor;

  /// Each scheduled bill a row already in may have paid, by the bill's
  /// transaction (`billPayments`): the bill's row asks.
  final Map<int, BillPayment> looksPaid;

  /// Any account's name, for a bill paid from another account.
  final String? Function(int accountId)? accountNamed;

  /// The "Not categorized" category, if the ledger has one: its rows get a
  /// tab of their own while there are any (owner, 2026-10-06: they're said
  /// here, where they're fixed, not on the Budget page).
  final int? uncategorizedId;

  /// The budget period today is in: the tab holds the rows waiting within
  /// it (owner, 2026-10-06). Older ones change nothing the budget shows.
  final DateTime? uncategorizedFrom, uncategorizedTo;

  /// The account shown, so a transfer being entered can say which way it goes.
  final String? accountName;

  /// A credit account: the Balance column shows what's owed, positive, and
  /// is never coral.
  final bool owed;

  /// Cash accounts (#119): their rows have no tick or clock, since nothing
  /// clears cash; a count says what is counted (a row above the last
  /// count).
  final Set<int> cashIds;

  /// The register shown is a cash account's: no Uncleared tab.
  final bool cash;

  /// Reconciling: only rows not yet reconciled, dated on or before this
  /// statement date, so they can be ticked off against it.
  final DateTime? reconcileThrough;

  /// Opens the new-transaction row; in the tab row, above where the row
  /// opens.
  final Widget? addButton;

  /// Opens the import dialog, beside Add (owner, 2026-11-07: a prominent
  /// button on the Add row). None on a cash account: no bank file.
  final Widget? importButton;

  /// The search box: at the very right of the tab row, beside what it
  /// narrows (owner, 2026-09-30 and 2026-11-07), not at the top of the page.
  final Widget? searchBox;

  /// The new-transaction row is open (from Add or ⌘N).
  final bool adding;

  /// Filled with the rows drawn, so the screen's keys act only on a row
  /// that's on screen (a tab or search hides the others).
  final Set<int>? shown;
  final VoidCallback? onCloseEntry;

  final RegisterEditing? editing;
  final List<RegisterRow> posted;

  /// The rows ticked for Bulk actions, by transaction, and the last one
  /// clicked, where a Shift-click's range starts.
  final Set<int> checked;
  final int? checkAnchor;

  /// Every account's rows, unfiltered, for the row already in that a bill
  /// being confirmed would put in twice: it may be in another account, or
  /// out of the filter shown (#141). Asked only while confirming.
  final Iterable<RegisterRow> Function()? everyPosted;
  final List<RegisterRow> scheduled;
  final RegisterFilter filter;
  final String search;
  final int? selected;

  /// Put on the selected row so the screen can scroll it into view.
  final Key? selectedKey;
  final ValueNotifier<Cleared?> hoveredStatus;
  final List<AccountInfo> categories;
  final List<AccountInfo> transferTargets;

  /// The register's account's currency, for the row that adds.
  final Currency currency;

  /// All accounts: each row's account by id. The last column names it, in
  /// place of a running balance that would mix accounts, and the entry row
  /// asks which account a new row goes in.
  final Map<int, AccountInfo>? allAccounts;

  /// Every account and category in the ledger, every budget's, by id: the
  /// categories a transfer into another budget can be spent under.
  final Map<int, AccountInfo> ledgerAccounts;

  /// Money moved into another budget's account, on the side it leaves:
  /// its chip picks what it's spent under in this budget (#675, piece 4).
  /// Money exchanged into another currency, on the side it leaves, too:
  /// its chip picks the category it's spent from, or none (#497).
  bool spends(RegisterRow r) =>
      (r.betweenBudgets || r.exchangeOut) &&
      r.amount < 0 &&
      actions.onSpentAs != null;

  /// Spent here with no category yet: money into another budget only. An
  /// exchange with none is Exchanged, not waiting.
  bool _spendsWithNone(RegisterRow r) =>
      spends(r) && r.betweenBudgets && r.spentAs == null;

  /// The spending categories of the budget [r]'s money leaves, in its
  /// currency.
  List<AccountInfo> _spentAsChoices(RegisterRow r) {
    final from = ledgerAccounts[r.accountId];
    return [
      for (final a in ledgerAccounts.values)
        if (a.type == AccountType.expense &&
            !a.deleted &&
            !a.archived &&
            !isUncategorized(a) &&
            a.budgetId == from?.budgetId &&
            a.currency == r.currency)
          a,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// What an account's uncleared rows are held against, for the note an
  /// old one gets (`LedgerData.unclearedCheck`).
  final UnclearedCheck? Function(int accountId) unclearedCheck;

  /// The row the "Already in this account" line led to, outlined, with
  /// [pointedKey] on it so the screen can scroll it into view.
  final int? pointed;
  final Key? pointedKey;

  /// The row the person just added or saved, lit in gold by [litGlow] as it
  /// fades (#546), with [litKey] on it so the screen can scroll it into view.
  /// [litPlace], when given, is filled with where it is among the list's
  /// children and how many there are: a row far down isn't built until
  /// scrolled near.
  final int? lit;
  final Key? litKey;
  final Animation<double>? litGlow;
  final List<int>? litPlace;

  /// The list of rows' scroll position, for the screen to move.
  final ScrollController? listController;
  final EntryRowController entryController;
  final DateTime today;
  final RegisterActions actions;

  /// Matches what the row shows, in the language shown.
  bool _matches(Words t, RegisterRow r) {
    final q = search.trim().toLowerCase();
    if (q.isEmpty) return true;
    // The sign a row shows is typed as often as not: "-30000" finds it.
    final digits = q
        .replaceAll(RegExp(r"[,.\s'’₮$]"), '')
        .replaceFirst(RegExp(r'^[-−+]'), '');
    return rowPayee(t, r).toLowerCase().contains(q) ||
        r.memo.toLowerCase().contains(q) ||
        (_accountOf(r)?.toLowerCase().contains(q) ?? false) ||
        rowCategory(t, r).toLowerCase().contains(q) ||
        // A split by any of its lines' categories.
        r.splitLines.any(
          (l) => splitLineName(t, l).toLowerCase().contains(q),
        ) ||
        (digits.isNotEmpty &&
            RegExp(r'^\d+$').hasMatch(digits) &&
            formatWhole(
              r.amount,
              r.currency,
            ).replaceAll(RegExp(r'\D'), '').contains(digits));
  }

  String? _accountOf(RegisterRow r) => allAccounts?[r.accountId]?.name;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    // Nothing clears cash: its rows aren't waiting to be (#119).
    final uncleared = posted
        .where(
          (r) =>
              r.cleared == Cleared.uncleared && !cashIds.contains(r.accountId),
        )
        .length;
    bool waiting(RegisterRow r) => waitsForCategory(
      r,
      uncategorizedId: uncategorizedId,
      from: uncategorizedFrom,
      to: uncategorizedTo,
    );
    final uncategorized = posted.where(waiting).length;
    // The last one categorized: the tab goes, and so does its filter.
    final filter =
        this.filter == RegisterFilter.uncategorized && uncategorized == 0
        ? RegisterFilter.all
        : this.filter;
    final status = switch (filter) {
      RegisterFilter.uncleared => Cleared.uncleared,
      RegisterFilter.cleared => Cleared.cleared,
      RegisterFilter.reconciled => Cleared.reconciled,
      _ => null,
    };
    final through = reconcileThrough;
    final visiblePosted = posted.reversed
        .where(
          (r) => through == null
              ? (status == null ||
                        onStatusLine(status, r.cleared) &&
                            !(status == Cleared.uncleared &&
                                cashIds.contains(r.accountId))) &&
                    (filter != RegisterFilter.uncategorized || waiting(r))
              : r.cleared != Cleared.reconciled && !r.date.isAfter(through),
        )
        .where((r) => _matches(t, r))
        .toList();
    final visibleScheduled = scheduled.where((r) => _matches(t, r)).toList();
    final showScheduled = through == null && filter == RegisterFilter.scheduled;
    final showNext =
        through == null &&
        filter == RegisterFilter.all &&
        visibleScheduled.isNotEmpty &&
        search.isEmpty;

    // Boxes for Bulk actions on the posted rows, not while reconciling or
    // in the Scheduled tab.
    final onCheck = through == null && !showScheduled ? actions.onCheck : null;
    final ticked = onCheck == null
        ? const <RegisterRow>[]
        : visiblePosted.where((r) => checked.contains(r.txnId)).toList();
    final shownIds = [for (final r in visiblePosted) r.txnId];
    void checkRow(RegisterRow r, bool shift) {
      final on = !checked.contains(r.txnId);
      final from = shift && checkAnchor != null
          ? shownIds.indexOf(checkAnchor!)
          : -1;
      final to = shownIds.indexOf(r.txnId);
      onCheck!(
        from < 0
            ? [r.txnId]
            : shownIds.sublist(
                from < to ? from : to,
                (from < to ? to : from) + 1,
              ),
        on,
        r.txnId,
      );
    }

    void tap(int id, [EditField field = EditField.payee]) =>
        actions.onRowTap(id, field);
    Widget? bar(RegisterRow r) => selected == r.txnId
        ? _RowActions(
            row: r,
            categories: categories,
            accounts: transferTargets,
            actions: actions,
            billsPaid: billsPaidBy(r),
          )
        : null;

    // A bill that a row already in looks to have paid: confirming it
    // would put it in twice, so its row says so, open or not.
    BillPayment? paidBy(RegisterRow r) {
      final e = editing;
      if (actions.onBillPaid == null || through != null) return null;
      if (e != null && e.txnId == r.txnId && !e.confirming) return null;
      if (looksPaid[r.txnId] case final p?) return p;
      // Confirming anything else (a transfer, money in): a row already in
      // here would still be put in twice.
      if (e == null || e.txnId != r.txnId) return null;
      final found = alreadyIn(
        r,
        everyPosted?.call() ?? posted,
        today,
        uncategorizedId: uncategorizedId,
        notIt: notItFor(r.txnId),
      );
      if (found == null) return null;
      return (bill: r, row: found, fit: BillFit.paid, bills: 1);
    }

    // Drawn in this register: the same account, or All accounts.
    bool here(RegisterRow found, RegisterRow bill) =>
        allAccounts != null || found.accountId == bill.accountId;

    Widget? paidLine(RegisterRow r, {required bool open}) {
      final p = paidBy(r);
      if (p == null) return null;
      final found = p.row;
      return _PaidAskLine(
        key: ValueKey('looks-paid-${r.txnId}-${found.txnId}'),
        found: found,
        paid: billPaidPart(p),
        account: found.accountId == r.accountId
            ? null
            : accountNamed?.call(found.accountId),
        // In the Scheduled tab the row is drawn right under this one.
        onShow: showScheduled && here(found, r)
            ? null
            : open && here(found, r)
            ? (actions.onPoint == null ? null : () => actions.onPoint!(found))
            : (actions.onShowRow == null
                  ? null
                  : () => actions.onShowRow!(found)),
        onYes: () => actions.onBillPaid!(p),
        onNo: actions.onNotIt == null ? null : () => actions.onNotIt!(r, found),
      );
    }

    // Only a pay with a name says more than "Income" does.
    String? scheduledCategory(RegisterRow r) {
      if (actions.income?.from(r) == null) return null;
      final said = categoryShown(r, actions);
      return said == t.rowsIncomePaycheck ? null : said;
    }

    // "Is this your expected paycheck, or extra money?", under its row.
    Widget? askLine(RegisterRow r) {
      final income = actions.income;
      if (income == null || through != null) return null;
      final asks = income.asked(r);
      if (asks.isEmpty) return null;
      return Padding(
        // From where Payee begins, as in the new row.
        padding: const EdgeInsets.only(
          top: 2,
          bottom: 8,
          left: Cols.check + Cols.bank + Cols.mark + 2 * Cols.gap + Cols.date,
        ),
        child: IncomeAskLine(
          key: ValueKey('income-ask-${r.txnId}'),
          choices: asks,
          named: income.named,
          onExpected: (c) => income.onExpected(r, c),
          onExtra: () => income.onExtra(r),
        ),
      );
    }

    Widget? editor(RegisterRow r) {
      final e = editing;
      if (e == null || e.txnId != r.txnId) return null;
      return EntryRow(
        key: ValueKey('edit-${r.txnId}'),
        controller: e.controller,
        categories: categories,
        // Never a transfer to its own account.
        transferTargets: transferTargets
            .where((a) => a.id != r.accountId)
            .toList(),
        today: today,
        accountName: _accountOf(r) ?? accountName,
        currency: r.currency,
        initial: EditInitial.fromRow(
          r,
          focus: e.focus,
          confirmingOn: e.confirming ? today : null,
        ),
        notice: paidLine(r, open: true),
        onCancel: actions.onCancelEdit,
        // As the bar offers it: not on a reconciled row, a transfer locked
        // on its other side, a category's bill (skipped, not deleted), or a
        // bill being confirmed.
        onDelete: switch (lockedDelete(r, actions)) {
          // Reconciled: Delete… asks first which reconciles go (#778).
          final go? => () {
            actions.onCancelEdit();
            go();
          },
          _
              when r.cleared == Cleared.reconciled ||
                  r.lockedIn != null ||
                  e.confirming ||
                  (r.scheduled &&
                      r.planCategoryId != null &&
                      actions.onNoBill != null) =>
            null,
          _ => () {
            actions.onCancelEdit();
            actions.onDelete(r);
          },
        },
        deleteLabel: lockedDelete(r, actions) == null
            ? null
            : context.t.rowsDeleteLocked,
      );
    }

    // A row opening into the editor (or its action bar) grows smoothly, and
    // shrinks back when it closes. Keyed by transaction so the animation
    // follows the row, not its place in the list.
    final grow = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    Widget sized(RegisterRow r, Widget row) {
      Widget child = r.txnId == selected && selectedKey != null
          ? KeyedSubtree(key: selectedKey, child: row)
          : r.txnId == pointed && pointedKey != null
          ? KeyedSubtree(key: pointedKey, child: row)
          : row;
      final isLit = r.txnId == lit;
      child = SavedGlow(
        mark: isLit ? litKey : null,
        glow: isLit ? litGlow : null,
        padding: Cols.outer,
        child: child,
      );
      return SmoothHeight(
        key: ValueKey('row-${r.txnId}'),
        duration: grow,
        child: child,
      );
    }

    final children = <Widget>[];
    shown?.clear();
    litPlace?.clear();
    Widget keyed(RegisterRow r, Widget row) {
      shown?.add(r.txnId);
      if (r.txnId == lit && litPlace != null && litPlace!.isEmpty) {
        litPlace!.add(children.length);
      }
      return sized(r, row);
    }

    Widget postedRow(int i, RegisterRow r, {bool? isPointed}) => _RowMenu(
      row: r,
      actions: actions,
      child: _PostedRow(
        row: r,
        notCategorized:
            (uncategorizedId != null && r.categoryId == uncategorizedId) ||
            _spendsWithNone(r),
        today: today,
        check: unclearedCheck(r.accountId),
        owed: owed,
        cash: cashIds.contains(r.accountId),
        accountName: _accountOf(r),
        striped: i.isOdd,
        pointed: isPointed ?? r.txnId == pointed,
        reconciling: through != null,
        ask: isPointed == true ? null : askLine(r),
        bar: bar(r),
        onTap: (field) => tap(r.txnId, field),
        onToggleCleared: () => actions.onToggleCleared(r),
        categoryMenu: (builder) => spends(r)
            ? CategoryMenu(
                categories: _spentAsChoices(r),
                current: r.spentAs == null ? null : r.categoryLabel,
                leading: [
                  if (r.exchangeOut && r.spentAs != null)
                    (
                      label: t.rowsExchangeNoCategory,
                      onTap: () => actions.onSpentAs!(r, null),
                    ),
                ],
                onPicked: (c) => actions.onSpentAs!(r, c),
                typeToFind: true,
                builder: builder,
              )
            : rowCategoryMenu(
                r: r,
                categories: categories,
                transfers: transferTargets,
                actions: actions,
                builder: builder,
              ),
        categoryShown: spends(r)
            ? rowCategory(t, r)
            : categoryShown(r, actions),
        spends: spends(r),
        hoveredStatus: hoveredStatus,
        checked: onCheck == null || isPointed == true
            ? null
            : checked.contains(r.txnId),
        onCheck: (shift) => checkRow(r, shift),
      ),
    );

    if (showScheduled) {
      if (visibleScheduled.isEmpty) {
        children.add(_empty(t.rowsNothingScheduled));
      }
      for (final r in visibleScheduled) {
        children.add(
          keyed(
            r,
            editor(r) ??
                _ScheduledRow(
                  row: r,
                  today: today,
                  onConfirm: () => actions.onConfirm(r),
                  extra: null,
                  accountName: _accountOf(r),
                  category: scheduledCategory(r),
                  paid: paidLine(r, open: false) ?? askLine(r),
                  bar: bar(r),
                  onTap: () => tap(r.txnId),
                ),
          ),
        );
        // This tab lists no rows already in, so the one the line names is
        // drawn under it.
        if (paidBy(r)?.row case final found? when here(found, r)) {
          children.add(
            KeyedSubtree(
              key: const ValueKey('already-in-row'),
              child: postedRow(0, found, isPointed: true),
            ),
          );
        }
      }
    } else {
      if (showNext) {
        final next = visibleScheduled.first;
        // Bills that look paid show here too, not only the first: their
        // line is the one thing left to do with them.
        final paidToo = [
          for (final r in visibleScheduled.skip(1))
            if (paidBy(r) != null) r,
        ];
        // Only the first shows here, so a second late bill would go unsaid.
        final late = visibleScheduled
            .where((r) => overdueDays(r, today) != null)
            .length;
        children.add(
          keyed(
            next,
            editor(next) ??
                _ScheduledRow(
                  row: next,
                  today: today,
                  onConfirm: () => actions.onConfirm(next),
                  // All accounts: which account, not how many (the
                  // Scheduled tab counts them), so the payee keeps its room.
                  extra: _accountOf(next) != null
                      ? null
                      : (visibleScheduled.length > 1
                            ? t.rowsNextOfScheduled(visibleScheduled.length)
                            : t.rowsScheduledOnly),
                  accountName: _accountOf(next),
                  overdueMore: late > 1 ? t.rowsMoreOverdue(late - 1) : null,
                  onMore: () => actions.onFilter(RegisterFilter.scheduled),
                  category: scheduledCategory(next),
                  paid: paidLine(next, open: false) ?? askLine(next),
                  bar: bar(next),
                  onTap: () => tap(next.txnId),
                ),
          ),
        );
        for (final r in paidToo) {
          children.add(
            keyed(
              r,
              editor(r) ??
                  _ScheduledRow(
                    row: r,
                    today: today,
                    onConfirm: () => actions.onConfirm(r),
                    extra: null,
                    accountName: _accountOf(r),
                    category: scheduledCategory(r),
                    paid: paidLine(r, open: false) ?? askLine(r),
                    bar: bar(r),
                    onTap: () => tap(r.txnId),
                  ),
            ),
          );
        }
      }
      if (visiblePosted.isEmpty) {
        children.add(
          _empty(
            search.isEmpty
                ? t.rowsNoTransactions
                : t.rowsNothingMatches(search),
          ),
        );
      }
      for (final (i, r) in visiblePosted.indexed) {
        children.add(keyed(r, editor(r) ?? postedRow(i, r)));
      }
    }

    if (litPlace case final p? when p.length == 1) p.add(children.length);
    return Container(
      decoration: BoxDecoration(
        color: Mid.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Mid.rule),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(
                children: [
                  // Narrow, or with a fourth tab beside the two buttons, the
                  // tabs are drawn smaller rather than losing one off the
                  // end (ADR 0004, "No overflow stripe").
                  Expanded(
                    child: through != null
                        ? Text(
                            t.rowsNotReconciledThrough(sayFullDate(t, through)),
                            style: onest(13, color: Mid.ink2),
                          )
                        : Row(
                            children: [
                              Flexible(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  // Only as wide as the tabs: Bulk actions
                                  // follows them.
                                  widthFactor: 1,
                                  child: Shrink(
                                    _Tabs(
                                      filter: filter,
                                      uncleared: uncleared,
                                      scheduled: scheduled.length,
                                      uncategorized: uncategorized,
                                      onFilter: actions.onFilter,
                                      cash: cash,
                                    ),
                                  ),
                                ),
                              ),
                              if (onCheck != null) ...[
                                const SizedBox(width: 8),
                                _BulkActions(
                                  rows: ticked,
                                  categories: categories,
                                  accounts: transferTargets,
                                  cashIds: cashIds,
                                  actions: actions,
                                ),
                              ],
                            ],
                          ),
                  ),
                  if (importButton case final button?) ...[
                    button,
                    const SizedBox(width: 10),
                  ],
                  ?addButton,
                  if (searchBox case final box?) ...[
                    const SizedBox(width: 10),
                    box,
                  ],
                ],
              ),
            ),
          ),
          // Account Balance's rows and the reconciled ones are reached from
          // the header's lines; the tab shows only while it's the active
          // filter, with a way back out. It keeps the plain ink chip and
          // leads with its own glyph, so gold still says "done" on the
          // reconciled lock while Scheduled wears gold (owner, 2026-11-07).
          // On a line of its own: beside the others, "In Account Balance"
          // drew every tab too small to read.
          if (through == null &&
              (filter == RegisterFilter.cleared ||
                  filter == RegisterFilter.reconciled))
            Padding(
              key: const ValueKey('tab-status'),
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _Tab(
                  filter == RegisterFilter.cleared
                      ? t.rowsTabInAccountBalance
                      : clearedName(t, Cleared.reconciled),
                  null,
                  true,
                  () => actions.onFilter(RegisterFilter.all),
                  closable: true,
                  leading: StatusGlyph(status!),
                ),
              ),
            ),
          _HeaderRow(
            all: ticked.isEmpty
                ? false
                : ticked.length == visiblePosted.length
                ? true
                : null,
            onCheckAll: onCheck == null || visiblePosted.isEmpty
                ? null
                // Some ticked: the first click unticks them, as a slip
                // shouldn't tick every row; none ticked: all.
                : () => onCheck(shownIds, ticked.isEmpty, null),
            balance: allAccounts != null
                ? t.rowsColumnAccount
                : through != null
                ? t.rowsColumnClearedBalance
                : (owed ? t.rowsColumnOwed : t.rowsColumnBalance),
          ),
          SmoothHeight(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            child: adding
                ? EntryRow(
                    controller: entryController,
                    categories: categories,
                    transferTargets: transferTargets,
                    today: today,
                    accountName: accountName,
                    currency: currency,
                    accountChoices: allAccounts == null
                        ? null
                        : transferTargets,
                    pays: actions.onSetPay == null ? const [] : actions.pays,
                    onCancel: onCloseEntry,
                  )
                : const SizedBox(width: double.infinity),
          ),
          Expanded(
            child: ListView(
              controller: listController,
              padding: const EdgeInsets.only(bottom: 12),
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Center(
      child: Text(text, style: onest(13, color: Mid.ink3)),
    ),
  );
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.filter,
    required this.uncleared,
    required this.scheduled,
    required this.uncategorized,
    required this.onFilter,
    this.cash = false,
  });

  /// A cash account: nothing to clear, so no Uncleared tab.
  final bool cash;
  final RegisterFilter filter;
  final int uncleared;
  final int scheduled;
  final int uncategorized;
  final ValueChanged<RegisterFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Row(
      // Its natural width, so [Shrink] can draw it smaller when the row is
      // tight rather than cut a tab off.
      mainAxisSize: MainAxisSize.min,
      children: [
        _Tab(
          t.rowsTabAll,
          null,
          filter == RegisterFilter.all,
          () => onFilter(RegisterFilter.all),
        ),
        if (!cash)
          _Tab(
            t.rowsTabUncleared,
            uncleared,
            filter == RegisterFilter.uncleared,
            () => onFilter(RegisterFilter.uncleared),
            hue: Mid.blue,
          ),
        _Tab(
          t.rowsTabScheduled,
          scheduled,
          filter == RegisterFilter.scheduled,
          () => onFilter(RegisterFilter.scheduled),
          hue: Mid.gold,
        ),
        // Only while rows wait there: nothing to say otherwise.
        if (uncategorized > 0)
          _Tab(
            key: const ValueKey('tab-uncategorized'),
            t.rowsTabUncategorized,
            uncategorized,
            filter == RegisterFilter.uncategorized,
            () => onFilter(RegisterFilter.uncategorized),
            hue: Mid.coral,
          ),
      ],
    );
  }
}

/// One filter, drawn as a button in its own color (owner, 2026-11-07:
/// "Let's make this section more intuitive. Maybe change them into buttons
/// of different colors"). Every tab carries a box and a border, because the
/// flat gray words beside two filled buttons read as a caption rather than
/// something to click; [hue] is the color that filter wears, and the one
/// you're on fills deeper, outlines in full color and sets its label in 600.
class _Tab extends StatelessWidget {
  const _Tab(
    this.label,
    this.count,
    this.active,
    this.onTap, {
    super.key,
    this.closable = false,
    this.hue,
    this.leading,
  });
  final String label;
  final int? count;
  final bool active;
  final VoidCallback onTap;
  final bool closable;

  /// What this filter wears: blue for Uncleared, gold for Scheduled, coral
  /// for Not categorized. None for All and for the closable In Account
  /// Balance and Reconciled tab, which keep the page's quieter ink.
  final Color? hue;

  /// Drawn before the label: the closable tab's own cleared glyph.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = hue ?? Mid.ink2;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Hoverable(
        onTap: onTap,
        builder: (hover) => Container(
          height: 32,
          padding: EdgeInsets.only(left: 10, right: closable ? 7 : 10),
          decoration: BoxDecoration(
            color: c.withValues(
              alpha: active
                  ? 0.22
                  : hover
                  ? 0.16
                  : 0.10,
            ),
            border: Border.all(color: c.withValues(alpha: active ? 0.9 : 0.25)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading case final g?) ...[g, const SizedBox(width: 6)],
              Text(
                label,
                style: onest(13, color: c, weight: active ? 600 : 400),
              ),
              if (count != null && count! > 0) ...[
                const SizedBox(width: 4),
                Text('($count)', style: onest(11.5, color: c, tabular: true)),
              ],
              if (closable) ...[
                const SizedBox(width: 6),
                Icon(Icons.close_rounded, size: 13, color: c),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A row's cells keep to its first 52 points, so a long memo grows downward
/// and the date and amount stay level with the payee. The payee, which is
/// [Expanded], is the cell that grows.
List<Widget> _onFirstLine(List<Widget> cells) => [
  for (final c in cells)
    if (c is Expanded)
      Expanded(
        flex: c.flex,
        child: ExcludeFocus(child: c.child),
      )
    else
      SizedBox(
        height: 52,
        child: Center(
          widthFactor: 1,
          child: c is _TakesKeys ? c : ExcludeFocus(child: c),
        ),
      ),
];

/// A cell of a row's line that the keys can reach. The rest of the line
/// is shut out, so Tab goes to the row's bar and not through every row;
/// a list that opens from the line is drawn inside its cell, and shut out
/// with it, its box could never hold the cursor (owner, 2026-12-01: "I
/// click and type and nothing happens"). What stays closed in it mustn't
/// be a Tab stop itself ([CategoryChip.focusable]).
class _TakesKeys extends StatelessWidget {
  const _TakesKeys({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// The clicked row's actions, attached under it. Only what applies to this
/// row shows: one of Mark cleared / Mark uncleared, no Categorize on splits
/// and transfers. Reconciled rows keep Edit and Categorize (payee, memo and
/// category aren't on a statement) but not Move, Delete or clearing.
/// A posted row's right-click menu (#750): Edit, Mark cleared or uncleared,
/// and Delete, as its bar has them, where the click was. Deleting is a click
/// here or on the bar, never a key: Backspace once took a bank row out
/// unseen. A popup over the page rather than a menu anchored to the row,
/// which would hold the row's own Category menus inside it.
class _RowMenu extends StatelessWidget {
  const _RowMenu({
    required this.row,
    required this.actions,
    required this.child,
  });
  final RegisterRow row;
  final RegisterActions actions;
  final Widget child;

  Future<void> _open(BuildContext context, Offset at) async {
    final t = context.t;
    final r = row;
    // What the bar offers: a reconciled row only opens; a transfer locked
    // on its other side can still clear here.
    final locked = r.cleared == Cleared.reconciled;
    final lockedIn = r.lockedIn != null;
    PopupMenuItem<VoidCallback> item(
      String label,
      String key,
      VoidCallback onTap, {
      Color? color,
    }) => PopupMenuItem<VoidCallback>(
      key: ValueKey(key),
      value: onTap,
      height: 34,
      child: SizedBox(
        width: 180,
        child: Text(label, style: onest(13, color: color ?? Mid.ink2)),
      ),
    );
    final picked = await showMenu<VoidCallback>(
      context: context,
      position: RelativeRect.fromLTRB(at.dx, at.dy, at.dx, at.dy),
      color: Mid.raised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
      items: [
        item(t.rowsEdit, 'row-menu-edit', () => actions.onEdit(r)),
        if (!locked)
          item(
            r.cleared == Cleared.uncleared
                ? t.rowsMarkCleared
                : t.rowsMarkUncleared,
            'row-menu-cleared',
            () => actions.onToggleCleared(r),
          ),
        if (!locked && !lockedIn) ...[
          const PopupMenuDivider(height: 9),
          item(
            t.rowsDelete,
            'row-menu-delete',
            () => actions.onDelete(r),
            color: Mid.coral,
          ),
        ] else if (lockedDelete(r, actions) case final go?) ...[
          const PopupMenuDivider(height: 9),
          item(
            t.rowsDeleteLocked,
            'row-menu-delete-locked',
            go,
            color: Mid.coral,
          ),
        ],
      ],
    );
    picked?.call();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onSecondaryTapDown: (d) => _open(context, d.globalPosition),
    child: child,
  );
}

class _RowActions extends StatelessWidget {
  const _RowActions({
    required this.row,
    required this.categories,
    required this.accounts,
    required this.actions,
    this.billsPaid = const [],
  });

  /// The bills it was taken to have paid: it may not have.
  final List<BillTie> billsPaid;

  final RegisterRow row;
  final List<AccountInfo> categories;

  /// The other accounts, for Move to.
  final List<AccountInfo> accounts;
  final RegisterActions actions;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final r = row;
    final locked = r.cleared == Cleared.reconciled;
    final edit = BarButton(
      label: t.rowsEdit,
      leading: Icon(Icons.edit_rounded, size: 13, color: Mid.ink3),
      onTap: () => actions.onEdit(r),
    );
    final categorize = r.kind == RowKind.simple
        ? rowCategoryMenu(
            r: r,
            categories: categories,
            transfers: accounts,
            actions: actions,
            builder: (open, toggle) => BarButton(
              label: t.rowsCategorize,
              trailing: Icons.keyboard_arrow_down_rounded,
              active: open,
              onTap: toggle,
            ),
          )
        : null;
    final clearButton = r.cleared == Cleared.uncleared
        ? BarButton(
            label: t.rowsMarkCleared,
            leading: const StatusGlyph(Cleared.cleared),
            onTap: () => actions.onToggleCleared(r),
          )
        : BarButton(
            label: t.rowsMarkUncleared,
            leading: const StatusGlyph(Cleared.uncleared),
            onTap: () => actions.onToggleCleared(r),
          );
    // A transfer can't move onto its own other side; an opening balance
    // belongs to its account.
    // In All accounts the list has every account, its own included.
    // Only accounts in the same currency: the amount means something else
    // in another one, and a transfer between currencies stays where it is.
    final targets = r.otherAmount != null
        ? const <AccountInfo>[]
        : accounts
              .where(
                (a) =>
                    a.id != r.accountId &&
                    a.currency == r.currency &&
                    !(r.kind == RowKind.transfer && a.name == r.payee),
              )
              .toList();
    final move = r.kind != RowKind.opening && targets.isNotEmpty
        ? CategoryMenu(
            categories: targets,
            onPicked: (a) => actions.onMove(r, a),
            builder: (open, toggle) => BarButton(
              key: const ValueKey('move-to'),
              label: t.rowsMoveTo,
              trailing: Icons.keyboard_arrow_down_rounded,
              active: open,
              onTap: toggle,
            ),
          )
        : null;
    // Taps between the buttons mustn't reach the row and deselect it.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Container(
        height: 40,
        padding: const EdgeInsets.fromLTRB(
          Cols.status + Cols.gap - 10,
          0,
          0,
          4,
        ),
        child: Row(
          children: [
            // In the row's bottom right corner, where buttons are looked
            // for (owner, 2026-12-15); what a lock leaves is said first,
            // taking the room to their left.
            if (locked) ...[
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    // What can still change, not only what can't.
                    switch (r.reconciledOn) {
                      null => t.rowsReconciledLocked,
                      final on when r.kind == RowKind.transfer =>
                        t.rowsReconciledOnCanChangeTransfer(sayDate(t, on)),
                      final on => t.rowsReconciledOnCanChange(sayDate(t, on)),
                    },
                    style: onest(13, color: Mid.ink3),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              edit,
              ?categorize,
              // Only the newest reconcile comes undone, so they unwind in
              // order and every older lock still matches its statement.
              if (r.latestReconcile)
                BarButton(
                  key: const ValueKey('unreconcile'),
                  label: t.rowsUndoThisReconcile,
                  onTap: () => actions.onUnreconcile(r),
                ),
              if (lockedDelete(r, actions) case final go?)
                BarButton(
                  key: const ValueKey('delete-locked'),
                  label: t.rowsDeleteLocked,
                  color: Mid.coral,
                  onTap: go,
                ),
            ]
            // This side of a transfer can still clear; the rest is locked.
            else if (r.lockedIn != null) ...[
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    t.rowsReconciledInLocked(r.lockedIn!),
                    style: onest(13, color: Mid.ink3),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              edit,
              clearButton,
            ] else ...[
              const Spacer(),
              edit,
              ?categorize,
              if (!r.scheduled) clearButton,
              ?move,
              // Taken as a category's bill paid: it may not have been.
              // A split names which, since it can pay several (#714).
              if (!r.scheduled && actions.onNotThisBill != null)
                for (final tie in billsPaid)
                  BarButton(
                    key: ValueKey(
                      r.kind == RowKind.split
                          ? 'not-this-bill-${tie.category}'
                          : 'not-this-bill',
                    ),
                    label: switch (r.splitLines
                        .where((l) => l.accountId == tie.category)
                        .firstOrNull) {
                      final line? => t.rowsNotThePayment(line.name),
                      null => t.rowsNotThisBill,
                    },
                    onTap: () => actions.onNotThisBill!(r, tie),
                  ),
              // A category's bill: deleting it was always skipping it, so
              // the button says so, and its money stays for the next.
              if (r.scheduled &&
                  r.planCategoryId != null &&
                  actions.onNoBill != null)
                BarButton(
                  key: const ValueKey('no-bill'),
                  label: t.rowsNoBillThisTime,
                  onTap: () => actions.onNoBill!(r),
                )
              else
                BarButton(
                  label: t.rowsDelete,
                  color: Mid.coral,
                  onTap: () => actions.onDelete(r),
                ),
            ],
            // Apart from Delete, so closing the bar can't land on it.
            const SizedBox(width: 10),
            Hoverable(
              onTap: actions.onClearSelection,
              builder: (h) => Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: h ? Mid.ink : Mid.ink3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A box ticked for Bulk actions (#776): the register's rows and, in the
/// header, every row shown ([value] null when only some are).
class RowCheckbox extends StatelessWidget {
  const RowCheckbox({super.key, required this.value, required this.onTap});
  final bool? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Hoverable(
    onTap: onTap,
    focusable: false,
    builder: (h) => Padding(
      padding: const EdgeInsets.all(3),
      child: Icon(
        switch (value) {
          true => Icons.check_box_rounded,
          false => Icons.check_box_outline_blank_rounded,
          null => Icons.indeterminate_check_box_rounded,
        },
        size: 16,
        color: value ?? true ? Mid.blue : (h ? Mid.ink2 : Mid.ink3),
      ),
    ),
  );
}

/// Bulk actions (#776): what can be done to every row ticked, after the
/// filter tabs. Dim until a box is ticked. Each action is offered only
/// while one of the ticked rows can take it, and says how many it changes;
/// rows it can't change (reconciled ones, for Delete) are left and the
/// toast says so.
class _BulkActions extends StatefulWidget {
  const _BulkActions({
    required this.rows,
    required this.categories,
    required this.accounts,
    required this.cashIds,
    required this.actions,
  });

  /// The ticked rows the register shows.
  final List<RegisterRow> rows;
  final List<AccountInfo> categories;
  final List<AccountInfo> accounts;
  final Set<int> cashIds;
  final RegisterActions actions;

  @override
  State<_BulkActions> createState() => _BulkActionsState();
}

class _BulkActionsState extends State<_BulkActions> {
  final _categorize = MenuController();
  final _move = MenuController();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final w = widget;
    final a = w.actions;
    final rows = w.rows;
    bool clears(RegisterRow r) =>
        r.cleared != Cleared.reconciled && !w.cashIds.contains(r.accountId);
    final toClear = rows
        .where((r) => clears(r) && r.cleared == Cleared.uncleared)
        .toList();
    final toUnclear = rows
        .where((r) => clears(r) && r.cleared == Cleared.cleared)
        .toList();
    // Splits and transfers have no one category to change, as on the bar.
    final filed = rows.where((r) => r.kind == RowKind.simple).toList();
    final currencies = {for (final r in rows) r.currency};
    final lines = filed.isEmpty
        ? const <CategoryLine>[]
        : categoryLines(
            categories: w.categories,
            transfers: const [],
            pays: const [],
            currency: filed.first.currency,
            moneyIn: filed.every((r) => r.amount > 0),
          ).where((l) {
            final c = l.account;
            return !c.isBalanceSheet &&
                filed.every((r) => categoryTakes(c, r.currency));
          }).toList();
    // An account every row can go to: one currency, not an opening balance,
    // and not a row a statement locks (on either side of a transfer).
    final movable = rows
        .where(
          (r) =>
              r.kind != RowKind.opening &&
              r.cleared != Cleared.reconciled &&
              r.lockedIn == null &&
              r.otherAmount == null,
        )
        .toList();
    final targets = currencies.length == 1 && movable.isNotEmpty
        ? w.accounts
              .where(
                (acc) =>
                    acc.currency == currencies.single &&
                    movable.any((r) => r.accountId != acc.id),
              )
              .toList()
        : const <AccountInfo>[];
    final deletable = rows
        .where((r) => r.cleared != Cleared.reconciled && r.lockedIn == null)
        .toList();

    Future<void> open(BuildContext anchor) async {
      final box = anchor.findRenderObject() as RenderBox?;
      if (box == null) return;
      final at = box.localToGlobal(Offset(0, box.size.height + 4));
      PopupMenuItem<VoidCallback> item(
        String label,
        String key,
        VoidCallback onTap, {
        Color? color,
      }) => PopupMenuItem<VoidCallback>(
        key: ValueKey(key),
        value: onTap,
        height: 34,
        child: SizedBox(
          width: 200,
          child: Text(label, style: onest(13, color: color ?? Mid.ink2)),
        ),
      );
      final picked = await showMenu<VoidCallback>(
        context: context,
        position: RelativeRect.fromLTRB(at.dx, at.dy, at.dx, at.dy),
        color: Mid.raised,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        items: [
          if (toClear.isNotEmpty)
            item(
              t.rowsBulkMarkCleared(toClear.length),
              'bulk-cleared',
              () => a.onBulkCleared!(toClear, Cleared.cleared),
            ),
          if (toUnclear.isNotEmpty)
            item(
              t.rowsBulkMarkUncleared(toUnclear.length),
              'bulk-uncleared',
              () => a.onBulkCleared!(toUnclear, Cleared.uncleared),
            ),
          if (lines.isNotEmpty)
            item(
              t.rowsBulkCategorize(filed.length),
              'bulk-categorize',
              _categorize.open,
            ),
          if (targets.isNotEmpty)
            item(t.rowsBulkMoveTo(movable.length), 'bulk-move', _move.open),
          if (deletable.isNotEmpty) ...[
            const PopupMenuDivider(height: 9),
            item(
              t.rowsBulkDelete(deletable.length),
              'bulk-delete',
              () => a.onBulkDelete!(deletable, rows.length - deletable.length),
              color: Mid.coral,
            ),
          ],
        ],
      );
      picked?.call();
    }

    // Categorize and Move to open their lists where the menu was.
    return CategoryMenu(
      controller: _move,
      categories: targets,
      onPicked: (to) =>
          a.onBulkMove!(movable, to, rows.length - movable.length),
      builder: (_, _) => CategoryMenu(
        controller: _categorize,
        categories: [for (final l in lines) l.account],
        typeToFind: true,
        onPicked: (c) =>
            a.onBulkCategory!(filed, c, rows.length - filed.length),
        builder: (_, _) => Builder(
          builder: (anchor) => Opacity(
            opacity: rows.isEmpty ? 0.45 : 1,
            child: IgnorePointer(
              ignoring: rows.isEmpty,
              child: BarButton(
                key: const ValueKey('bulk-actions'),
                label: rows.isEmpty
                    ? t.rowsBulkActions
                    : t.rowsBulkActionsCount(rows.length),
                trailing: Icons.keyboard_arrow_down_rounded,
                onTap: () => open(anchor),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether [r] waits for a category, on a day from [from] to [to]: one in
/// Not categorized, or a transfer into another budget with none (#675,
/// piece 4), which is spent here all the same. What the Not categorized tab
/// lists, and the count beside Ledger in the sidebar.
bool waitsForCategory(
  RegisterRow r, {
  required int? uncategorizedId,
  required DateTime? from,
  required DateTime? to,
}) =>
    ((uncategorizedId != null && r.categoryId == uncategorizedId) ||
        (r.betweenBudgets && r.amount < 0 && r.spentAs == null)) &&
    !(from?.isAfter(r.date) ?? false) &&
    !(to?.isBefore(r.date) ?? false);

/// An outlined button, so it reads as a button and not a label.
class BarButton extends StatelessWidget {
  const BarButton({
    super.key,
    required this.label,
    required this.onTap,
    this.leading,
    this.trailing,
    this.color,
    this.active = false,
    this.focusNode,
  });

  final String label;
  final VoidCallback onTap;
  final Widget? leading;
  final IconData? trailing;
  final Color? color;
  final bool active;

  /// For a caller that puts focus back on it, as after a field it opened.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Hoverable(
      onTap: onTap,
      focusNode: focusNode,
      builder: (hover) => Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: hover || active ? Mid.raised : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          // Outlined so each reads as a button, not a label.
          border: Border.all(
            color: (color ?? Mid.ink2).withValues(
              alpha: hover || active ? 0.6 : 0.3,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 6)],
            // A name chosen in it (an account's) can be any length.
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: onest(
                  13,
                  color: hover || active
                      ? (color ?? Mid.ink)
                      : (color ?? Mid.ink2),
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 2),
              Icon(trailing, size: 14, color: Mid.ink3),
            ],
          ],
        ),
      ),
    ),
  );
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.balance, this.all, this.onCheckAll});

  /// The last column's name: it shows cleared rows only while reconciling.
  final String balance;

  /// Whether every row shown is ticked: null when only some are. Drawn only
  /// with [onCheckAll], which ticks them all or, all ticked, none.
  final bool? all;
  final VoidCallback? onCheckAll;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = onest(12, color: Mid.ink3);
    return Padding(
      padding: Cols.outer,
      child: Container(
        height: 30,
        padding: Cols.inset,
        child: Row(
          children: [
            SizedBox(
              width: Cols.check,
              child: switch (onCheckAll) {
                final tap? => Align(
                  alignment: Alignment.centerLeft,
                  child: RowCheckbox(
                    key: const ValueKey('check-all'),
                    value: all,
                    onTap: tap,
                  ),
                ),
                null => null,
              },
            ),
            const SizedBox(width: Cols.status - Cols.check),
            const SizedBox(width: Cols.gap),
            SizedBox(
              width: Cols.date,
              child: Text(t.rowsColumnDate, style: s),
            ),
            const SizedBox(width: Cols.gap),
            Expanded(child: Text(t.rowsColumnPayee, style: s)),
            const SizedBox(width: Cols.gap),
            SizedBox(
              width: Cols.category,
              child: Text(t.rowsColumnCategory, style: s),
            ),
            const SizedBox(width: Cols.gap),
            if (SourceColumn.showing(context)) ...[
              SizedBox(
                width: Cols.source,
                child: Text(t.rowsColumnSource, style: s),
              ),
              const SizedBox(width: Cols.gap),
            ],
            SizedBox(
              width: Cols.amount,
              child: Text(
                t.rowsColumnAmount,
                style: s,
                textAlign: TextAlign.right,
              ),
            ),
            const SizedBox(width: Cols.gap),
            SizedBox(
              width: Cols.balance,
              child: Text(balance, style: s, textAlign: TextAlign.right),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostedRow extends StatelessWidget {
  const _PostedRow({
    required this.row,
    this.notCategorized = false,
    required this.today,
    required this.check,
    required this.owed,
    this.cash = false,
    this.accountName,
    required this.striped,
    this.pointed = false,
    required this.reconciling,
    this.ask,
    required this.bar,
    required this.onTap,
    required this.onToggleCleared,
    required this.categoryMenu,
    this.categoryShown,
    this.spends = false,
    required this.hoveredStatus,
    this.checked,
    this.onCheck,
  });

  /// Money moved into another budget's account, seen from the side it
  /// leaves: its chip picks what it is spent under here (#675, piece 4).
  final bool spends;

  /// The row's quick Category list ([rowCategoryMenu]) around its chip.
  final Widget Function(Widget Function(bool open, VoidCallback toggle))
  categoryMenu;

  /// The chip's words when they aren't the category's own (a paycheck).
  final String? categoryShown;

  final RegisterRow row;

  /// The row sits in Not categorized: its chip is red so it's found at a glance.
  final bool notCategorized;
  final DateTime today;

  /// The row a line elsewhere names: outlined so it's found at a glance.
  final bool pointed;

  /// What this row's account holds an uncleared row against.
  final UnclearedCheck? check;
  final bool owed;

  /// A cash account's row: no tick or clock.
  final bool cash;

  /// All accounts: the row's account, shown where the balance would be.
  final String? accountName;

  /// Every other row is tinted, to tell transactions apart at a glance.
  final bool striped;

  /// While reconciling, the Balance column runs over cleared rows only, to
  /// compare line by line with the statement's running balance. Uncleared
  /// rows show none.
  final bool reconciling;

  /// The row's actions, attached under it while it's selected.

  /// "Is this your expected paycheck, or extra money?"
  final Widget? ask;
  final Widget? bar;

  /// Which cell was clicked, so a double-click edits that field.
  final ValueChanged<EditField> onTap;
  final VoidCallback onToggleCleared;
  final ValueNotifier<Cleared?> hoveredStatus;

  /// Ticked for Bulk actions; null draws no box (while reconciling).
  final bool? checked;

  /// The box clicked: with Shift held, every row from the last one ticked.
  final ValueChanged<bool>? onCheck;

  @override
  Widget build(BuildContext context) => CurrencyScope(
    currency: row.currency,
    child: Builder(builder: _build),
  );

  Widget _build(BuildContext context) {
    final t = context.t;
    final selected = bar != null;
    final r = row;
    final rate = r.otherAmount == null
        ? null
        : exchangeRate(r.amount, r.currency, r.otherAmount, r.otherCurrency!);
    // A split's breakdown, then its memo: "Groceries ₮98,000 · Clothing
    // ₮37,500 · birthday". Each share as money shows elsewhere, unrounded.
    final memo = r.kind == RowKind.split
        ? [
            for (final l in r.splitLines)
              // A line the other way from the row (a return on the same
              // receipt) carries its sign, as an amount does. Its amount
              // stays beside its name when the line wraps.
              '${splitLineName(t, l)}\u00A0${(l.amount > 0) != (r.amount > 0) ? (l.amount > 0 ? '+' : '−') : ''}${formatShort(l.amount.abs(), currency: r.currency)}',
            if (r.memo.isNotEmpty) r.memo,
          ].join(' · ')
        : r.otherAmount != null
        ? [
            if (r.memo.isNotEmpty) r.memo,
            t.rowsExchangeNote(
              rowPayee(t, r),
              formatMoney(r.otherAmount!.abs(), currency: r.otherCurrency!),
              rate == null ? '' : formatMoney(rate.rate, currency: rate.quote),
              rate == null
                  ? ''
                  : formatRounded(rate.base.scale, currency: rate.base),
            ),
          ].join(' · ')
        : r.counted != null
        ? [
            t.countRowCounted(formatShort(r.counted!, currency: r.currency)),
            if (r.memo.isNotEmpty) r.memo,
          ].join(' · ')
        : r.memo;
    final stale = unclearedNoteIn(t, r, today, check);
    final statusTip = r.clearedIn == null
        ? t.rowsStatusTip(r.cleared.name)
        : t.rowsStatusTipIn(r.clearedIn!, r.cleared.name);
    final (toBefore, toAfter) = r.amount < 0
        ? (t.rowsTransferToBefore, t.rowsTransferToAfter)
        : (t.rowsTransferFromBefore, t.rowsTransferFromAfter);

    return ValueListenableBuilder<Cleared?>(
      valueListenable: hoveredStatus,
      builder: (context, hovered, child) => AnimatedOpacity(
        duration: const Duration(milliseconds: 120),
        opacity: hovered == null || onStatusLine(hovered, r.cleared) ? 1 : 0.35,
        child: child,
      ),
      child: Padding(
        padding: Cols.outer,
        child: Hoverable(
          onTap: () => onTap(EditField.payee),
          focusable: false,
          builder: (hover) => Container(
            padding: Cols.inset,
            decoration: BoxDecoration(
              // Hover lays over the stripe, so it still shows on tinted rows.
              color: selected || (checked ?? false)
                  ? Mid.blueWash
                  : Color.alphaBlend(
                      hover ? Mid.rowHover : Colors.transparent,
                      striped ? Mid.stripe : Colors.transparent,
                    ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected || pointed ? Mid.blueEdge : Colors.transparent,
              ),
            ),
            child: Column(
              children: [
                // The row's line is chosen with ↑ ↓; only its bar takes Tab
                // ([_onFirstLine] shuts each cell out of it).
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _onFirstLine([
                    SizedBox(
                      width: Cols.check,
                      height: 28,
                      child: switch ((checked, onCheck)) {
                        (final on?, final tap?) => Align(
                          alignment: Alignment.centerLeft,
                          child: RowCheckbox(
                            key: ValueKey('check-${r.txnId}'),
                            value: on,
                            onTap: () =>
                                tap(HardwareKeyboard.instance.isShiftPressed),
                          ),
                        ),
                        _ => null,
                      },
                    ),
                    SizedBox(
                      width: Cols.bank,
                      height: 28,
                      child: r.inBankFile
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: Tooltip(
                                message: bankTip(t, r),
                                child: const BankGlyph(),
                              ),
                            )
                          : null,
                    ),
                    SizedBox(
                      width: Cols.mark,
                      child: cash
                          ? null
                          : MouseRegion(
                              onEnter: (_) => hoveredStatus.value = r.cleared,
                              // Whatever is lit: a click has changed this
                              // row's status since the mouse came in.
                              onExit: (_) => hoveredStatus.value = null,
                              child: Tooltip(
                                message: statusTip,
                                child: Hoverable(
                                  onTap: r.cleared == Cleared.reconciled
                                      ? null
                                      : () {
                                          // The status pointed at is no
                                          // longer this row's, and the row
                                          // may leave the list with no exit.
                                          hoveredStatus.value = null;
                                          onToggleCleared();
                                        },
                                  builder: (h) => Container(
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color:
                                          h && r.cleared != Cleared.reconciled
                                          ? Mid.raised
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Center(
                                      child: StatusGlyph(r.cleared),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: Cols.gap),
                    _Cell(
                      width: Cols.date,
                      onTap: () => onTap(EditField.date),
                      child: Text(
                        fullDate(r.date),
                        style: onest(13, color: Mid.ink3, tabular: true),
                      ),
                    ),
                    const SizedBox(width: Cols.gap),
                    Expanded(
                      // 52 tall until a long memo needs more.
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  // The direction word goes before or after
                                  // the account's name, as the language has it.
                                  if (r.kind == RowKind.transfer &&
                                      toBefore.isNotEmpty) ...[
                                    Text(
                                      toBefore,
                                      style: onest(14.5, color: Mid.ink3),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Flexible(
                                    child: Text(
                                      rowPayee(t, r),
                                      style: onest(14.5, weight: 500),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (r.kind == RowKind.transfer &&
                                      toAfter.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        toAfter,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: onest(14.5, color: Mid.ink3),
                                      ),
                                    ),
                                  ],
                                  if (r.kind == RowKind.transfer ||
                                      r.kind == RowKind.split) ...[
                                    const SizedBox(width: 8),
                                    Icon(
                                      r.kind == RowKind.transfer
                                          ? Icons.swap_horiz_rounded
                                          : Icons.call_split_rounded,
                                      size: 14,
                                      color: Mid.ink3,
                                    ),
                                  ],
                                ],
                              ),
                              if (memo.isNotEmpty || stale != null) ...[
                                const SizedBox(height: 2),
                                if (memo.isEmpty)
                                  // Brighter than the memo: it's why Working
                                  // may be lower than it should be.
                                  Text(
                                    stale!,
                                    key: const ValueKey('stale-note'),
                                    style: onest(12.5, color: Mid.ink2),
                                    maxLines: 1,
                                  )
                                else
                                  GestureDetector(
                                    onTap: () => onTap(EditField.memo),
                                    // Whole, a split's shares too, on as many
                                    // lines as it takes; the note follows its
                                    // last word, so it never squeezes the memo.
                                    child: stale == null
                                        ? Text(
                                            memo,
                                            key: const ValueKey('row-memo'),
                                            style: onest(12.5, color: Mid.ink3),
                                          )
                                        : Text.rich(
                                            TextSpan(
                                              text: memo,
                                              children: [
                                                TextSpan(
                                                  text: ' · $stale',
                                                  style: onest(
                                                    12.5,
                                                    color: Mid.ink2,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            key: const ValueKey('row-memo'),
                                            style: onest(12.5, color: Mid.ink3),
                                          ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: Cols.gap),
                    // Its list's box takes the typing.
                    _TakesKeys(
                      child: SizedBox(
                        width: Cols.category,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: r.kind == RowKind.simple || spends
                              ? categoryMenu(
                                  (open, toggle) => CategoryChip(
                                    label: categoryShown ?? r.categoryLabel,
                                    alert: notCategorized,
                                    open: open,
                                    onTap: toggle,
                                    focusable: false,
                                  ),
                                )
                              : Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    rowCategory(t, r),
                                    style: onest(12.5, color: Mid.ink3),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: Cols.gap),
                    if (SourceColumn.showing(context)) ...[
                      _SourceCell(r),
                      const SizedBox(width: Cols.gap),
                    ],
                    _Cell(
                      width: Cols.amount,
                      onTap: () => onTap(EditField.amount),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _Amount(r.amount, lit: hover || selected),
                      ),
                    ),
                    const SizedBox(width: Cols.gap),
                    SizedBox(
                      width: Cols.balance,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: accountName != null
                            ? Text(
                                accountName!,
                                style: onest(13, color: Mid.ink2),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : reconciling && r.cleared == Cleared.uncleared
                            ? null
                            : Builder(
                                builder: (context) {
                                  final raw = reconciling
                                      ? r.clearedBalance
                                      : r.balance;
                                  final b = owed ? -raw : raw;
                                  return Money(
                                    b,
                                    centsColor: hover || selected
                                        ? Mid.ink2
                                        : null,
                                    color: !owed && b < 0
                                        ? Mid.coral
                                        : (r.cleared == Cleared.uncleared
                                              ? Mid.ink2
                                              : Mid.ink),
                                  );
                                },
                              ),
                      ),
                    ),
                  ]),
                ),
                ?ask,
                ?bar,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Under a scheduled row being confirmed: the row already in that looks
/// to be the same bill, as its own row reads, and the way out that doesn't
/// put it in twice.
/// Under a scheduled bill: the row already in that may have paid it,
/// asked (ADR 0004, "A bill paid another way"). The person answers.
class _PaidAskLine extends StatelessWidget {
  const _PaidAskLine({
    super.key,
    required this.found,
    required this.paid,
    required this.account,
    required this.onShow,
    required this.onYes,
    required this.onNo,
  });
  final RegisterRow found;

  /// What it paid toward this bill: a split's part ([billPaidPart]).
  final int paid;

  /// The account [found] is in, when it isn't the bill's.
  final String? account;

  /// Brings that row into sight; null where it is already beside this line.
  final VoidCallback? onShow;
  final VoidCallback onYes;
  final VoidCallback? onNo;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final amount = formatMoney(paid, currency: found.currency);
    final text = account == null
        ? t.rowsPaidOnAsk(sayDate(t, found.date), rowPayee(t, found), amount)
        : t.rowsPaidOnAskFrom(
            sayDate(t, found.date),
            rowPayee(t, found),
            amount,
            account!,
          );
    Widget button(String label, Key key, VoidCallback? onTap, Color color) =>
        Hoverable(
          onTap: onTap,
          builder: (h) => Container(
            key: key,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: h ? Mid.blueWash : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(label, style: onest(13, weight: 500, color: color)),
          ),
        );
    return Padding(
      key: const ValueKey('looks-paid'),
      padding: const EdgeInsets.only(top: 2, bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(
            child: Hoverable(
              onTap: onShow,
              builder: (h) => Text(
                text,
                key: const ValueKey('looks-paid-text'),
                style: onest(13, weight: 600, color: Mid.ink, tabular: true)
                    .copyWith(
                      decoration: onShow != null && h
                          ? TextDecoration.underline
                          : null,
                      decorationColor: Mid.ink,
                    ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
              ),
            ),
          ),
          const SizedBox(width: 10),
          button(
            t.rowsPaidYes,
            const ValueKey('looks-paid-yes'),
            onYes,
            Mid.blue,
          ),
          if (onNo != null)
            button(
              t.rowsPaidNo,
              const ValueKey('looks-paid-no'),
              onNo,
              Mid.ink2,
            ),
        ],
      ),
    );
  }
}

class _ScheduledRow extends StatelessWidget {
  const _ScheduledRow({
    required this.row,
    required this.today,
    required this.onConfirm,
    required this.extra,
    required this.bar,
    required this.onTap,
    this.onMore,
    this.accountName,
    this.overdueMore,
    this.paid,
    this.category,
  });

  /// "Income · Altan Gadas": what it says when income is from a pay set up.
  final String? category;

  /// "Looks paid · …": a row already in that looks to have paid this bill.
  final Widget? paid;

  /// "2 more overdue", when this late row is not the only late one; it opens the
  /// Scheduled tab, as [extra] does.
  final String? overdueMore;

  /// All accounts: which account it's in, shown even when overdue.
  final String? accountName;

  final RegisterRow row;
  final DateTime today;
  final VoidCallback onConfirm;
  final String? extra;
  final VoidCallback? onMore;

  /// The row's actions, attached under it while it's selected.
  final Widget? bar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CurrencyScope(
    currency: row.currency,
    child: Builder(builder: _build),
  );

  /// What's said under the row's name (#556), each after a dot but the
  /// first: late, and how many more are, in full ink (late is the one thing
  /// on this row to notice, now that it isn't gold); the account; else
  /// "next of 4 scheduled".
  List<Widget> _notes(String? overdue) {
    final ink = onest(13, weight: 600, color: Mid.ink);
    final soft = onest(13, color: Mid.ink3);
    final parts = <(String, TextStyle, Key?, bool)>[
      if (overdue != null)
        (overdue, ink, const ValueKey('overdue-note'), false),
      if (overdue != null && overdueMore != null)
        (overdueMore!, ink, const ValueKey('overdue-count'), true),
      if (accountName != null) (accountName!, soft, null, false),
      if (extra != null && overdue == null) (extra!, soft, null, true),
    ];
    return [
      for (final (i, (text, style, key, opens)) in parts.indexed)
        Hoverable(
          key: key,
          onTap: opens ? onMore : null,
          builder: (h) => Text(
            i == 0 ? text : '· $text',
            style: style.copyWith(
              decoration: opens && onMore != null && h
                  ? TextDecoration.underline
                  : null,
              decorationColor: style.color,
            ),
          ),
        ),
    ];
  }

  Widget _build(BuildContext context) {
    final t = context.t;
    final selected = bar != null;
    final r = row;
    final label = r.kind == RowKind.transfer
        ? (r.amount < 0
              ? t.rowsScheduledTransferTo(rowPayee(t, r))
              : t.rowsScheduledTransferFrom(rowPayee(t, r)))
        : rowPayee(t, r);
    final overdue = overdueNoteIn(t, r, today, working: true);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Hoverable(
        onTap: onTap,
        focusable: false,
        builder: (hover) => CustomPaint(
          painter: _DashedBorder(
            color: selected
                ? Mid.blueEdge
                // "Not real yet", in gray: gold is for what is done (owner,
                // 2026-10-09). Stronger on white, where a faint dash vanishes.
                : Mid.ink3.withValues(alpha: (hover ? 0.75 : 0.55)),
          ),
          child: Container(
            padding: Cols.inset,
            decoration: BoxDecoration(
              color: selected ? Mid.blueWash : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                // The row's line is chosen with ↑ ↓; only its bar takes Tab.
                ExcludeFocus(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 46),
                    child: Row(
                      children: [
                        const SizedBox(width: Cols.check + Cols.bank),
                        SizedBox(
                          width: Cols.mark,
                          child: Tooltip(
                            message: t.rowsScheduledTip,
                            child: Icon(
                              Icons.event_repeat_rounded,
                              size: 14,
                              color: Mid.ink3,
                            ),
                          ),
                        ),
                        const SizedBox(width: Cols.gap),
                        SizedBox(
                          width: Cols.date,
                          child: Text(
                            fullDate(r.date),
                            style: onest(13, color: Mid.ink2, tabular: true),
                          ),
                        ),
                        const SizedBox(width: Cols.gap),
                        Expanded(
                          // The name, and under it what's said of the row,
                          // as a posted row has its memo: late, how many more
                          // are, the account, "next of 4 scheduled". Too long
                          // for the column, that line goes onto another,
                          // never cut (#556).
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(label, style: onest(14, color: Mid.ink2)),
                                if (_notes(overdue).isNotEmpty)
                                  Wrap(spacing: 6, children: _notes(overdue)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: Cols.gap),
                        SizedBox(
                          width: Cols.category,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              category ?? rowCategory(t, r),
                              style: onest(12.5, color: Mid.ink3),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: Cols.gap),
                        if (SourceColumn.showing(context)) ...[
                          _SourceCell(r),
                          const SizedBox(width: Cols.gap),
                        ],
                        SizedBox(
                          width: Cols.amount,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _Amount(r.amount, lit: hover || selected),
                          ),
                        ),
                        const SizedBox(width: Cols.gap),
                        SizedBox(
                          width: Cols.balance,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Hoverable(
                              onTap: onConfirm,
                              builder: (h) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: h ? Mid.blueWash : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  t.rowsConfirm,
                                  style: onest(
                                    13,
                                    weight: 500,
                                    color: Mid.blue,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ?paid,
                ?bar,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One row's source, kept to a line (the whole words are the tooltip).
class _SourceCell extends StatelessWidget {
  const _SourceCell(this.row);
  final RegisterRow row;

  @override
  Widget build(BuildContext context) {
    final words = SourceColumn.maybeOf(context)?.words(context.t, row) ?? '';
    return SizedBox(
      width: Cols.source,
      // Two lines, so a name isn't cut: the column is narrow, the row tall.
      child: Text(
        words,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: onest(12.5, color: Mid.ink3),
      ),
    );
  }
}

/// A row's amount, told apart at a glance (owner, 2026-10-06: "it's hard
/// to tell if the values are negative or positive"): money out has a minus
/// in front, money in is green with a plus. Money out is in ordinary ink, not
/// red (owner, 2026-10-09): red is for a shortfall, and spending isn't one.
class _Amount extends StatelessWidget {
  const _Amount(this.minor, {this.lit = false});
  final int minor;

  /// Under the pointer or chosen: the cents a step darker, so they still
  /// read on the row's tint (#148).
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final cents = lit ? Mid.ink2 : null;
    if (minor == 0) {
      return Money(minor, sign: MoneySign.none, centsColor: cents);
    }
    if (minor < 0) {
      return Money(
        minor,
        color: Mid.ink,
        centsColor: cents,
        sign: MoneySign.plusForPositive,
      );
    }
    return Money(
      minor,
      color: Mid.green,
      // Quieter at night, without fading into a hovered row.
      centsColor: Mid.isLight ? Mid.green : Mid.green.withValues(alpha: 0.8),
      sign: MoneySign.plusForPositive,
    );
  }
}

/// A row's category as a pill that opens its dropdown; the Payees page
/// shows a payee's the same way.
class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.label,
    required this.open,
    required this.onTap,
    this.arrow = true,
    this.alert = false,
    this.focusNode,
    this.focusable = true,
  });
  final String label;

  /// False on a register row's line, which Tab passes over.
  final bool focusable;

  /// Red words: the row is still in Not categorized.
  final bool alert;
  final bool open;
  final VoidCallback onTap;
  final FocusNode? focusNode;

  /// The ▾ on hover: off where a click opens something else than a list.
  final bool arrow;

  @override
  Widget build(BuildContext context) => Hoverable(
    onTap: onTap,
    focusNode: focusNode,
    focusable: focusable,
    builder: (hover) => Container(
      height: 28,
      padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
      decoration: BoxDecoration(
        color: alert && !open
            ? Mid.coral.withValues(alpha: hover ? 0.16 : 0.10)
            : (open ? Mid.ground : (hover ? Mid.raised : Mid.chip)),
        borderRadius: BorderRadius.circular(open ? 8 : 14),
        border: Border.all(
          color: open
              ? Mid.blue
              : (alert
                    ? Mid.coral.withValues(alpha: 0.25)
                    : Colors.transparent),
          width: 1.5,
        ),
        boxShadow: open
            ? [
                BoxShadow(
                  color: Mid.blue.withValues(alpha: 0.18),
                  spreadRadius: 4,
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              style: onest(
                12.5,
                color: alert ? Mid.coral : (open ? Mid.ink : Mid.ink2),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if ((hover && arrow) || open) ...[
            const SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: Mid.ink2),
          ],
        ],
      ),
    ),
  );
}

/// A list of categories (or accounts, for Move to) that opens in place.
/// No modal.
class CategoryMenu extends StatefulWidget {
  const CategoryMenu({
    super.key,
    required this.categories,
    required this.onPicked,
    required this.builder,
    this.current,
    this.leading = const [],
    this.onNew,
    this.controller,
    this.consumeOutsideTap = false,
    this.onPickedRemembering,
    this.leadingRemembering,
    this.transfers = const [],
    this.transfersLast = false,
    this.transferLabel,
    this.onTransfer,
    this.onSplit,
    this.typeToFind = false,
  });

  /// A box at the top, the cursor in it when the list opens: typing narrows
  /// the list as the editor's Category box does, and Enter takes the first
  /// line left (owner, 2026-11-25, #654).
  final bool typeToFind;

  /// [transfers] after the categories, with no line between, as in a row's
  /// list in its editor (#654); otherwise before them (a payee's list).
  final bool transfersLast;

  /// How a transfer's line reads; "→ name" when not given. The row's list
  /// adds the currency's code to two of one name (#656).
  final String Function(AccountInfo)? transferLabel;

  /// One of [transfers] picked, and whether the box was ticked; without it
  /// they go through [onPicked] like a category.
  final void Function(AccountInfo account, bool remember)? onTransfer;

  /// Split at the top, beside New category, with its icon (#654).
  final VoidCallback? onSplit;

  /// Accounts listed before the categories, "→ Khan Savings", a line
  /// under them: money moved to or from them (a payee's list, #117). At
  /// the top, as a long list of categories would hide them (#516). Picked
  /// through [onPicked].
  final List<AccountInfo> transfers;

  /// A row's list (#117, owner 2026-11-18: "do it"): a box at its foot,
  /// worded as the one under a row, and a pick made with it ticked goes
  /// here instead of [onPicked]. Unticked each time the list opens.
  final ValueChanged<AccountInfo>? onPickedRemembering;

  /// The same for each of [leading], in its order.
  final List<VoidCallback>? leadingRemembering;

  /// New category at the top, over a line, as in the entry row's list
  /// (owner, 2026-10-22). The keys start on the first choice under it.
  final VoidCallback? onNew;

  /// For a panel that wants to close the list itself (Esc closes a dropdown
  /// before it closes the panel).
  final MenuController? controller;

  /// A click outside closes the list and nothing else: in a panel that a
  /// click away closes, one click shouldn't close both.
  final bool consumeOutsideTap;

  /// Choices that aren't categories, listed first (a pay, by its name).
  final List<({String label, VoidCallback onTap})> leading;

  final List<AccountInfo> categories;
  final ValueChanged<AccountInfo> onPicked;
  final String? current;
  final Widget Function(bool open, VoidCallback toggle) builder;

  @override
  State<CategoryMenu> createState() => _CategoryMenuState();
}

class _CategoryMenuState extends State<CategoryMenu> {
  var _remember = false;
  final _find = TextEditingController();
  final _findFocus = FocusNode(debugLabel: 'menu-find');
  final _own = MenuController();

  @override
  void dispose() {
    _find.dispose();
    _findFocus.dispose();
    super.dispose();
  }

  /// A letter typed while one of the lines holds the keys (after ↓) goes
  /// into the box, and the cursor with it: typing narrows the list wherever
  /// the keys are in it.
  KeyEventResult _typedOnLine(FocusNode _, KeyEvent e) {
    final typed = e.character;
    final keys = HardwareKeyboard.instance;
    if (e is! KeyDownEvent ||
        typed == null ||
        typed.trim().isEmpty ||
        keys.isMetaPressed ||
        keys.isControlPressed) {
      return KeyEventResult.ignored;
    }
    void atEnd() =>
        _find.selection = TextSelection.collapsed(offset: _find.text.length);
    setState(() => _find.text += typed);
    atEnd();
    _findFocus.requestFocus();
    // A box given the cursor by the keys selects its words, and the next
    // letter would take their place.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) atEnd();
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final onNew = w.onNew, onSplit = w.onSplit, current = w.current;
    final remembering = w.onPickedRemembering;
    void picked(AccountInfo c) =>
        _remember && remembering != null ? remembering(c) : w.onPicked(c);
    void transfer(AccountInfo a) {
      final take = w.onTransfer;
      take != null ? take(a, _remember) : picked(a);
    }

    void led(int i) {
      final also = w.leadingRemembering;
      _remember && also != null ? also[i]() : w.leading[i].onTap();
    }

    // Every line under the top ones, in the list's order: what typing
    // narrows.
    final transfers = [
      for (final a in w.transfers)
        if (!a.archived) a,
    ];
    ({String label, VoidCallback onTap}) toTransfer(AccountInfo a) => (
      label: w.transferLabel?.call(a) ?? '→ ${a.name}',
      onTap: () => transfer(a),
    );
    final lines = [
      for (final (i, l) in w.leading.indexed)
        (label: l.label, onTap: () => led(i)),
      if (!w.transfersLast) ...transfers.map(toTransfer),
      for (final c in w.categories)
        if (!c.archived) (label: c.name, onTap: () => picked(c)),
      if (w.transfersLast) ...transfers.map(toTransfer),
    ];
    final q = w.typeToFind ? _find.text.trim().toLowerCase() : '';
    final shown = q.isEmpty
        ? lines
        : startsFirst(
            lines.where((l) => l.label.toLowerCase().contains(q)),
            q,
            (l) => l.label,
          );
    final menu = w.controller ?? _own;
    // Under the pointer a line lights up but leaves the cursor in the box:
    // the list opens under the pointer, and the keys went to whichever
    // line it crossed (owner, 2026-12-01: "I click and type and nothing
    // happens").
    final hoverTakesKeys = !w.typeToFind;
    Widget toBox(Widget item) => w.typeToFind
        ? Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _typedOnLine,
            child: item,
          )
        : item;
    Widget line(({String label, VoidCallback onTap}) l, {bool first = false}) =>
        MenuItemButton(
          onPressed: l.onTap,
          requestFocusOnHover: hoverTakesKeys,
          style: ButtonStyle(
            minimumSize: const WidgetStatePropertyAll(Size(220, 34)),
            overlayColor: WidgetStatePropertyAll(Mid.blueWash),
            // What Enter takes while something is typed.
            backgroundColor: WidgetStatePropertyAll(
              first && q.isNotEmpty ? Mid.blueWash : null,
            ),
          ),
          trailingIcon: l.label == current
              ? Icon(Icons.check_rounded, size: 14, color: Mid.blue)
              : null,
          child: Text(
            l.label,
            style: onest(13, color: l.label == current ? Mid.ink : Mid.ink2),
          ),
        );
    final dividerAfter = q.isEmpty && !w.transfersLast && transfers.isNotEmpty
        ? w.leading.length + transfers.length - 1
        : -1;

    return MenuAnchor(
      controller: menu,
      consumeOutsideTap: w.consumeOutsideTap,
      onOpen: () {
        if (_remember || _find.text.isNotEmpty) {
          setState(() {
            _remember = false;
            _find.clear();
          });
        }
      },
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(Mid.raised),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 6),
        ),
        // Wider with the box, so its words fit on one line.
        maximumSize: WidgetStatePropertyAll(
          Size(remembering != null ? 320 : 260, 360),
        ),
      ),
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        if (w.typeToFind)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
            child: SizedBox(
              width: 240,
              child: CallbackShortcuts(
                // Down from the box to the lines, as in the menu itself.
                bindings: {
                  // From the box itself: this context is the page's, not
                  // the list's.
                  const SingleActivator(LogicalKeyboardKey.arrowDown):
                      _findFocus.nextFocus,
                },
                child: TextField(
                  key: const ValueKey('menu-find'),
                  controller: _find,
                  focusNode: _findFocus,
                  autofocus: true,
                  style: onest(13, color: Mid.ink),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: context.t.rowsHintCategory,
                    hintStyle: onest(13, color: Mid.ink3),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 16,
                      color: Mid.ink3,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (shown.isEmpty) return;
                    menu.close();
                    shown.first.onTap();
                  },
                ),
              ),
            ),
          ),
        if (onNew != null)
          toBox(
            MenuItemButton(
              onPressed: onNew,
              requestFocusOnHover: hoverTakesKeys,
              style: ButtonStyle(
                minimumSize: const WidgetStatePropertyAll(Size(220, 34)),
                overlayColor: WidgetStatePropertyAll(Mid.blueWash),
              ),
              leadingIcon: Icon(Icons.add_rounded, size: 14, color: Mid.ink2),
              child: Text(
                context.t.rowsNewCategoryBlank,
                style: onest(13, color: Mid.ink2),
              ),
            ),
          ),
        if (onSplit != null)
          toBox(
            MenuItemButton(
              key: const ValueKey('menu-split'),
              onPressed: onSplit,
              requestFocusOnHover: hoverTakesKeys,
              style: ButtonStyle(
                minimumSize: const WidgetStatePropertyAll(Size(220, 34)),
                overlayColor: WidgetStatePropertyAll(Mid.blueWash),
              ),
              leadingIcon: Icon(
                Icons.call_split_rounded,
                size: 14,
                color: Mid.ink2,
              ),
              child: Text(
                context.t.rowsSplitOption,
                style: onest(13, color: Mid.ink2),
              ),
            ),
          ),
        if (onNew != null || onSplit != null)
          Divider(height: 1, color: Mid.rule),
        if (remembering != null) ...[
          // Ticked here, then a category picked: the row is filed and the
          // payee remembered at once. At the top, under New category, in
          // the order it's used and in sight however long the list (the
          // foot of a long list is out of sight until scrolled to). The
          // list stays open while it's ticked.
          toBox(
            MenuItemButton(
              key: const ValueKey('menu-remember'),
              closeOnActivate: false,
              requestFocusOnHover: hoverTakesKeys,
              onPressed: () => setState(() => _remember = !_remember),
              style: ButtonStyle(
                minimumSize: const WidgetStatePropertyAll(Size(220, 34)),
                overlayColor: WidgetStatePropertyAll(Mid.blueWash),
              ),
              leadingIcon: Icon(
                _remember
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 16,
                color: _remember ? Mid.blue : Mid.ink3,
              ),
              child: Text(
                context.t.rowsRemember,
                style: onest(12.5, color: _remember ? Mid.ink : Mid.ink2),
              ),
            ),
          ),
          Divider(height: 1, color: Mid.rule),
        ],
        ...(w.typeToFind ? (List<Widget> l) => l : focusFirstOnKeys)([
          for (final (i, l) in shown.indexed) ...[
            toBox(line(l, first: i == 0)),
            if (i == dividerAfter) Divider(height: 1, color: Mid.rule),
          ],
        ]),
      ],
      builder: (context, m, _) =>
          w.builder(m.isOpen, () => m.isOpen ? m.close() : m.open()),
    );
  }
}

/// Eases its height to its child's whenever the child's height changes, from
/// wherever it is at that moment. Flutter's AnimatedSize snaps instead when
/// the size changes again mid-animation, which is exactly a double-click: the
/// first click opens the action bar, the second opens the editor.
class SmoothHeight extends StatefulWidget {
  const SmoothHeight({super.key, required this.duration, required this.child});
  final Duration duration;
  final Widget child;

  @override
  State<SmoothHeight> createState() => _SmoothHeightState();
}

class _SmoothHeightState extends State<SmoothHeight>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );

  @override
  void didUpdateWidget(SmoothHeight old) {
    super.didUpdateWidget(old);
    _controller.duration = widget.duration;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _SmoothHeightBox(controller: _controller, child: widget.child);
}

class _SmoothHeightBox extends SingleChildRenderObjectWidget {
  const _SmoothHeightBox({required this.controller, super.child});
  final AnimationController controller;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSmoothHeight(controller);
}

/// Only for rows in a scrolling list: intrinsic and dry sizes come from the
/// child, since lists never ask for them.
class _RenderSmoothHeight extends RenderProxyBox {
  _RenderSmoothHeight(this.controller);
  final AnimationController controller;
  double? _from, _to, _width;
  final _clip = LayerHandle<ClipRectLayer>();

  /// A new target is set and the animation starts after this frame.
  bool _starting = false;

  /// The height shown this frame.
  double get _height {
    if (_starting) return _from!;
    // Exactly the target once done, or a rounding error would clip for good.
    if (controller.value == 1) return _to!;
    final t = Curves.easeOutCubic.transform(controller.value);
    return _from! * (1 - t) + _to! * t;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    controller.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    controller.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
    final target = child.size.height;
    // A new width (the window resized) snaps: only opening and closing ease.
    final resized = _width != null && _width != constraints.maxWidth;
    _width = constraints.maxWidth;
    if (_to == null || resized || controller.duration == Duration.zero) {
      _from = _to = target;
    } else if (target != _to) {
      // Start from what's on screen now, even mid-animation.
      _from = _height;
      _to = target;
      // Not during layout: the controller's listener would ask for another.
      if (!_starting) {
        _starting = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          _starting = false;
          if (attached) controller.forward(from: 0);
        });
      }
    }
    size = constraints.constrain(Size(child.size.width, _height));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_height >= child!.size.height) {
      _clip.layer = null;
      super.paint(context, offset);
    } else {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        super.paint,
        oldLayer: _clip.layer,
      );
    }
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

class Hoverable extends StatefulWidget {
  const Hoverable({
    super.key,
    required this.builder,
    this.onTap,
    this.focusable = true,
    this.focusNode,
  });
  final Widget Function(bool hover) builder;
  final VoidCallback? onTap;

  /// Its own, when focus is to come back to it (an amount typed in it,
  /// an editor it opened, closed).
  final FocusNode? focusNode;

  /// False for a register row, which ↑ ↓ choose: Tab goes to its buttons
  /// once it's chosen, not through every row.
  final bool focusable;

  @override
  State<Hoverable> createState() => _HoverableState();
}

class _HoverableState extends State<Hoverable> {
  bool _hover = false;

  /// Reached with Tab: drawn as under the pointer, so the keyboard alone
  /// shows where it is (#162).
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final region = MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: widget.builder(_hover || _focused),
      ),
    );
    if (onTap == null || !widget.focusable) return region;
    return FocusableActionDetector(
      focusNode: widget.focusNode,
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      // Its own, so Enter presses it before the register's keys see it.
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            onTap();
            return null;
          },
        ),
      },
      child: region,
    );
  }
}

/// A menu's items, the first taking focus when the menu was opened from
/// the keyboard, so ↑ ↓, Enter and Esc work in it (#163). Opened with the
/// mouse, focus stays where it was, and Esc still closes it (#339: a
/// right-click menu otherwise stayed open until a click away).
List<Widget> focusFirstOnKeys(List<Widget> items) => [
  if (items.isNotEmpty) _FocusFirstOnKeys(child: items.first),
  ...items.skip(1),
];

class _FocusFirstOnKeys extends StatefulWidget {
  const _FocusFirstOnKeys({required this.child});
  final Widget child;

  @override
  State<_FocusFirstOnKeys> createState() => _FocusFirstOnKeysState();
}

class _FocusFirstOnKeysState extends State<_FocusFirstOnKeys> {
  /// Esc while the menu is open closes it, wherever focus is; taken, so
  /// it doesn't also cancel what's under the menu.
  bool _esc(KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    final menu = mounted ? MenuController.maybeOf(context) : null;
    if (menu == null || !menu.isOpen) return false;
    menu.close();
    return true;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_esc);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_esc);
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // The item's own focus: the first Focus under it.
      FocusNode? first;
      void visit(Element e) {
        if (first != null) return;
        if (e.widget is Focus) {
          e.visitChildElements(
            (c) => first ??= Focus.maybeOf(c, createDependency: false),
          );
          if (first != null) return;
        }
        e.visitChildElements(visit);
      }

      context.visitChildElements(visit);
      first?.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _DashedBorder extends CustomPainter {
  _DashedBorder({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(10),
    ).deflate(0.5);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 3.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

/// A register cell that reports its own click, so a double-click can open the
/// editor on the matching field.
class _Cell extends StatelessWidget {
  const _Cell({required this.width, required this.onTap, required this.child});
  final double width;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: SizedBox(
      width: width,
      height: 52,
      child: Align(alignment: Alignment.centerLeft, child: child),
    ),
  );
}
