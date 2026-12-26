// The words for what the data and domain layers report. Those layers are
// pure Dart and say what happened as a kind (an enum, a flag, a count); this
// file says it in the user's language.
import '../data/backup.dart';
import '../data/database.dart';
import '../data/encryption.dart';
import '../data/keys.dart';
import '../data/phone_inbox.dart' show PhoneNotKeptException;
import '../data/setup_finish.dart' show HadCorrected;
import '../domain/account_move.dart';
import '../domain/income_ask.dart' show paycheckAmount;
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/pay.dart';
import '../domain/sync.dart' show MadeHow;
import 'language.dart';
import 'plan_form.dart' show PlanUnit, planEveryLabel;

/// Why a typed recovery key isn't one.
String keyProblem(Words t, KeyProblem p) => switch (p.kind) {
  KeyProblemKind.cyrillic => t.startKeyCyrillic,
  KeyProblemKind.length => t.startKeyLength(p.typed, p.total),
  KeyProblemKind.checksum => t.startKeyChecksum,
};

/// What the app put right by itself in Had before the budget (#881), as
/// what it made of Left to assign: whole sentences for each currency, or
/// null when nothing the page shows changed.
String? hadCorrectedLabel(Words t, List<HadCorrected> corrected) {
  final said = [
    for (final h in corrected)
      if (h.leftNow != h.leftWas) _hadCorrected(t, h),
  ];
  return said.isEmpty ? null : said.join(' ');
}

String _hadCorrected(Words t, HadCorrected h) {
  String money(int v) => formatShort(v, currency: h.currency);
  final twice = money((h.leftNow - h.leftWas).abs());
  final left = money(h.leftNow), was = money(h.leftWas);
  final over = money(h.leftNow.abs());
  // The budget left some money out, or had a figure typed: all of it now.
  if (!h.twice) {
    return switch ((h.budget, h.leftNow < 0)) {
      (null, false) => t.budgetUsesAll(left, was),
      (null, true) => t.budgetUsesAllOver(over),
      (final b?, false) => t.budgetUsesAllOf(budgetNameOf(t, b), left, was),
      (final b?, true) => t.budgetUsesAllOverOf(budgetNameOf(t, b), over),
    };
  }
  // Money in counted twice, or money out taken off twice; what is left to
  // assign now, or how far over the budget is.
  return switch ((h.budget, h.leftNow < h.leftWas, h.leftNow < 0)) {
    (null, true, false) => t.budgetFixedIn(twice, left, was),
    (null, true, true) => t.budgetFixedInOver(twice, over),
    (null, false, false) => t.budgetFixedOut(twice, left, was),
    (null, false, true) => t.budgetFixedOutOver(twice, over),
    (final b?, true, false) => t.budgetFixedInOf(
      budgetNameOf(t, b),
      twice,
      left,
      was,
    ),
    (final b?, true, true) => t.budgetFixedInOverOf(
      budgetNameOf(t, b),
      twice,
      over,
    ),
    (final b?, false, false) => t.budgetFixedOutOf(
      budgetNameOf(t, b),
      twice,
      left,
      was,
    ),
    (final b?, false, true) => t.budgetFixedOutOverOf(
      budgetNameOf(t, b),
      twice,
      over,
    ),
  };
}

/// What the phone says when it couldn't write down what was just typed
/// (#298), on that screen and in Recent problems.
String notKeptWords(Words t, PhoneNotKeptException e) => e.storageFull
    ? t.phoneNotKeptFull(e.saving.name)
    : t.phoneNotKept(e.saving.name);

/// Why a file can't be restored.
String restoreProblem(Words t, RestoreProblem p) => switch (p) {
  RestoreProblem.nothingToRestoreInto => t.startRestoreNothingInto,
  RestoreProblem.newerApp => t.startRestoreNewer,
  RestoreProblem.notABackup => t.startRestoreNotABackup,
  RestoreProblem.needsKey => t.startRestoreNeedsKey,
  RestoreProblem.wrongKey => t.startRestoreWrongKey,
  RestoreProblem.damaged => t.startRestoreDamaged,
  RestoreProblem.noAccounts => t.startRestoreNoAccounts,
};

/// What went wrong opening or encrypting the ledger: a failed check in the
/// user's language, anything else as SQLite reported it.
String cipherProblem(Words t, CipherException e) => switch (e.uncheckedCopyOf) {
  final name? => t.startEncryptedCopyFailed(name),
  null => e.message,
};

/// The name of a cleared state: Uncleared, Cleared, Reconciled.
String clearedName(Words t, Cleared s) => switch (s) {
  Cleared.uncleared => t.startUncleared,
  Cleared.cleared => t.startCleared,
  Cleared.reconciled => t.startReconciled,
};

/// How other accounts' rows name [a]: "… (deleted)" once it's deleted.
String accountLabel(Words t, AccountInfo a) =>
    a.deleted ? t.startDeletedAccount(a.name) : a.name;

/// What a toast adds when rows were filed elsewhere and the payments they
/// had made are to pay again ([AppDatabase.refiling], #824): each payment
/// with its day, or past two only how many, and whether earlier ones of the
/// same plan stay paid.
List<String> billsOwedWords(Words t, LedgerData? data, BillsOwed owed) => [
  if (owed.bills.length > 2)
    t.ledgerBillsStillDue(owed.bills.length)
  else
    for (final b in owed.bills)
      if (data?.accounts[b.category]?.name case final name?)
        t.ledgerNotTheBill(name, sayDate(t, b.date)),
  if (owed.earlierPaid) t.ledgerEarlierStayPaid,
];

/// The toast after "Not this payment": [name]'s payment is still [due], or
/// with null nothing is to pay again ([AppDatabase.notTheBill]).
String notTheBillWords(Words t, String name, DateTime? due) => due == null
    ? t.ledgerNotTheBillOnly(name)
    : t.ledgerNotTheBill(name, sayDate(t, due));

/// The payee a row shows: "Opening balance" when an opening balance has
/// none, "Reconcile adjustment" on one a reconcile posted, a deleted
/// account's name marked so on a transfer.
String rowPayee(Words t, RegisterRow r) {
  if (r.kind == RowKind.opening && (r.txnPayee ?? '').isEmpty) {
    return t.startOpeningBalance;
  }
  if (r.equity == AppEquity.adjustments &&
      r.txnPayee == reconcileAdjustmentPayee) {
    return t.startReconcileAdjustment;
  }
  if (r.deletedOther case final name?) return t.startDeletedAccount(name);
  if (r.counted != null && (r.txnPayee ?? '').isEmpty) return t.countRowPayee;
  return r.payName ?? r.payee;
}

/// The category a row shows: "Transfer", "3 categories", the app's own
/// "Opening balances" or "Balance adjustments", or the name.
String rowCategory(Words t, RegisterRow r) => switch (r.kind) {
  // Into another budget's account: spent here, or Income here (#675).
  RowKind.transfer when r.betweenBudgets =>
    r.amount > 0
        ? t.rowsBetweenBudgetsIncome
        : r.spentAs == null
        ? t.rowsBetweenBudgetsNotCategorized
        : r.categoryLabel,
  // Exchanged money spent from a category (#497).
  RowKind.transfer when r.exchangeOut && r.spentAs != null => r.categoryLabel,
  RowKind.transfer => t.startTransfer,
  RowKind.split => t.startSplitCategories(r.splitLines.length),
  _ => switch (r.equity) {
    AppEquity.openingBalances => t.startOpeningBalances,
    AppEquity.adjustments => t.startBalanceAdjustments,
    null => r.categoryLabel,
  },
};

/// A split line's category, a deleted one marked so.
String splitLineName(Words t, SplitLine l) => switch (l.deleted) {
  final name? => t.startDeletedAccount(name),
  null => l.name,
};

/// What a forecast step is called: a transfer's other account, otherwise
/// the category.
String stepLabel(Words t, RegisterRow r) =>
    r.kind == RowKind.transfer ? rowPayee(t, r) : rowCategory(t, r);

/// "not on the 09.10 statement" on an uncleared row a reconcile passed over,
/// or "not cleared for 34 days" in an account never reconciled; otherwise
/// null.
String? unclearedNoteIn(
  Words t,
  RegisterRow r,
  DateTime today,
  UnclearedCheck? check,
) => switch (unclearedDoubt(r, today, check)) {
  (statement: final statement?, days: _) => t.startNotOnStatement(
    sayDate(t, statement),
  ),
  (statement: _, days: final days?) => t.startStaleNote(days),
  _ => null,
};

/// "due 7 days ago" on a scheduled row past its date; otherwise null. On
/// the register's row, [working] adds "· not in your balance yet": the
/// balances leave it out until it's confirmed (the forecast counts it as
/// today, so its list doesn't).
String? overdueNoteIn(
  Words t,
  RegisterRow r,
  DateTime today, {
  bool working = false,
}) => switch ((overdueDays(r, today), working)) {
  (1, false) => t.startDueYesterday,
  (1, true) => t.rowsDueYesterdayNotInWorking,
  (final days?, false) => t.startDueDaysAgo(days),
  (final days?, true) => t.rowsDueDaysAgoNotInWorking(days),
  (null, _) => null,
};

/// A day of the month pay comes on: "25th", `25-нд`.
String payDay(Words t, int day) =>
    t.startDayOn(PaySchedule.ordinal(day), day, day % 10 == 2 ? 'yes' : 'no');

/// When pay comes: "monthly on the 25th", "on the 10th and 25th", "every 2
/// weeks".
String payWhen(Words t, PaySchedule p) {
  switch (p.rule) {
    case PayRule.monthly:
      return t.startPayMonthly(payDay(t, p.day1));
    case PayRule.twiceMonthly:
      final a = p.day1 < p.day2 ? p.day1 : p.day2;
      final b = p.day1 < p.day2 ? p.day2 : p.day1;
      return t.startPayTwiceMonthly(payDay(t, a), payDay(t, b), a);
    case PayRule.everyWeeks:
      return p.weeks == 1 ? t.startPayEveryWeek : t.startPayEveryWeeks(p.weeks);
    case PayRule.custom:
      final r = p.repeat;
      final label = switch ((r?.onDates, r?.everyDays, r?.everyMonths)) {
        (final d?, _, _) when d.isNotEmpty => t.planDatesAYear(d.length),
        (_, final days?, _) =>
          days % 7 == 0
              ? planEveryLabel(t, days ~/ 7, PlanUnit.weeks)
              : planEveryLabel(t, days, PlanUnit.days),
        (_, _, final m?) =>
          m % 12 == 0
              ? planEveryLabel(t, m ~/ 12, PlanUnit.years)
              : planEveryLabel(t, m, PlanUnit.months),
        _ => t.planCustomOn,
      };
      // Used inside a line, so lowercase, as the others are.
      return label.isEmpty
          ? label
          : label[0].toLowerCase() + label.substring(1);
  }
}

/// How much and when, with [money] formatting an amount: "₮2,100,000 or
/// more monthly on the 25th", or split, "₮500,000 on the 10th and ₮1,600,000
/// on the 25th". [dotted] puts ` · ` between the amount and when.
String payAmounts(
  Words t,
  PaySchedule p,
  String Function(int) money, {
  bool dotted = false,
}) {
  if (!p.split) {
    final amount = money(p.amount), when = payWhen(t, p);
    return switch ((p.varies, dotted)) {
      (false, false) => t.startPayAmountWhen(amount, when),
      (true, false) => t.startPayAmountOrMoreWhen(amount, when),
      (false, true) => t.startPayAmountDotWhen(amount, when),
      (true, true) => t.startPayAmountOrMoreDotWhen(amount, when),
    };
  }
  final d = p.byDay;
  final first = money(d[0].amount), second = money(d[1].amount);
  final firstDay = payDay(t, d[0].day), secondDay = payDay(t, d[1].day);
  return p.varies
      ? t.startPaySplitAtLeast(first, firstDay, second, secondDay)
      : t.startPaySplit(first, firstDay, second, secondDay);
}

/// What a pay is called on screen: the name the user gave it, else the
/// payer, else "Income" (or, with more than one pay, "Income into TDB
/// Checking", so two unnamed pays are told apart by the account).
String payTitle(Words t, LedgerData data, PaySchedule p) {
  // A pay since stopped (a category can still be per it) says so.
  if (!data.paySchedules.any((x) => x.id == p.id)) {
    return t.payStopped(_payTitle(t, data, p));
  }
  return _payTitle(t, data, p);
}

/// Who [t], a paycheck of [pay] still waiting, is from: as Scheduled says it.
String paycheckName(Words w, LedgerData data, PaySchedule pay, TxnData t) =>
    switch (t.payee) {
      final who? when who.isNotEmpty => who,
      _ => payTitle(w, data, pay),
    };

/// What [t], a paycheck, brings in, with its currency.
String paycheckMoney(LedgerData data, TxnData t) {
  final (:amount, :currency) = paycheckAmount(data, t);
  return formatShort(amount, currency: currency);
}

String _payTitle(Words t, LedgerData data, PaySchedule p) {
  if (p.name case final n? when n.isNotEmpty) return n;
  if (p.payee case final who? when who.isNotEmpty) return who;
  if (data.paySchedules.length < 2) return t.ledgerIncome;
  final a = data.accounts[p.accountId];
  final account = a == null
      ? ''
      : a.deleted
      ? t.startDeletedAccount(a.name)
      : a.archived
      ? t.setupNameArchived(a.name)
      : a.name;
  return t.setupCategoryInto(t.ledgerIncome, account);
}

/// The budget span's name: "This pay period" or "This month".
String periodName(Words t, ({DateTime start, DateTime end, String label}) p) =>
    p.label == payPeriodLabel ? t.startThisPayPeriod : t.startThisMonth;

/// A refusal from the database, which gives its reason in English, in the
/// language showing. One it doesn't know stays in English.
String dbProblem(Words t, DbException e) => switch (e.problem) {
  DbProblem.reconciled => t.ledgerDbReconciled,
  DbProblem.ownAccount => t.ledgerDbOwnAccount,
  DbProblem.futureConfirm => t.ledgerDbFutureConfirm,
  DbProblem.openingStays => t.ledgerDbOpeningStays,
  DbProblem.alreadyThere => t.ledgerDbAlreadyThere,
  DbProblem.changedSince => t.ledgerDbChangedSince,
  DbProblem.stillHasRows => t.ledgerDbStillHasRows,
  DbProblem.notSingleCategory => t.ledgerDbNotSingleCategory,
  DbProblem.notInAccount => t.ledgerDbNotInAccount,
  DbProblem.notAnAccount => t.ledgerDbNotAnAccount,
  DbProblem.splitNotEditable => t.ledgerDbSplitNotEditable,
  DbProblem.splitDoesntAddUp => t.ledgerDbSplitDoesntAddUp,
  DbProblem.payIsIn => t.ledgerDbPayIsIn,
  DbProblem.notCategory => t.ledgerDbNotCategory,
  DbProblem.sameCategory => t.ledgerDbSameCategory,
  DbProblem.accountDeleted => t.ledgerDbAccountDeleted,
  DbProblem.neverReconciled => t.ledgerDbNeverReconciled,
  DbProblem.statementAfterToday => t.ledgerStatementAfterToday,
  DbProblem.otherCurrency => t.ledgerDbOtherCurrency,
  DbProblem.needsOtherAmount => t.ledgerDbNeedsOtherAmount,
  DbProblem.alreadyReconciledThrough => switch (e) {
    ReconcileDateException(:final through?) => t.ledgerAlreadyReconciled(
      sayDate(t, through),
    ),
    _ => e.message,
  },
};

/// What the small bank before a row's cleared mark says (#557): brought in
/// from a bank's file, or a row made here that a bank's file matched. The
/// bank's day is said only when it isn't the row's own; an amount changed
/// since is said with the bank's.
String bankTip(Words t, RegisterRow r) {
  final day = r.bankDay;
  final bank = r.bankAmount;
  if (day != null && bank != null && bank.abs() != r.amount.abs()) {
    return t.rowsBankTipOtherAmount(
      formatMoney(
        r.amount < 0 ? -bank.abs() : bank.abs(),
        currency: r.currency,
      ),
      sayDate(t, day),
    );
  }
  final own = DateTime(r.date.year, r.date.month, r.date.day);
  if (day != null && day != own) return t.rowsBankTipMatched(sayDate(t, day));
  // A row brought in before v21 has no word for how it was made, so it
  // isn't said to have come from the file.
  return r.madeHow == MadeHow.imported
      ? t.rowsBankTipImported
      : t.rowsBankTipMatchedNoDay;
}

/// A budget's name as the screen says it: the first budget is "Household"
/// until the person names it (#675).
String budgetNameOf(Words t, BudgetInfo b) => switch (b.name?.trim()) {
  final n? when n.isNotEmpty => n,
  _ => t.budgetsFirstName,
};

/// What Move to budget…'s window says, before it moves [account] into
/// [to] (#685): the computer's and the phone's (#691) alike. A recurring
/// payment in [plansWith] goes with it, so isn't said to be paid by
/// another account; its box, and the box to start [to] earlier, are the
/// window's own.
List<String> accountMoveLines(
  Words t,
  LedgerData data,
  AccountInfo account,
  BudgetInfo to, {
  Set<int> plansWith = const {},
  AccountMovePlan? plan,
}) {
  final into = budgetNameOf(t, to);
  final from = budgetNameOf(
    t,
    data.budgets.firstWhere(
      (b) => b.id == account.budgetId,
      orElse: () => data.budgets.first,
    ),
  );
  final p = plan ?? accountMovePlan(data, account.id, to.id);
  String money(int amount) => formatMoney(amount, currency: account.currency);
  String names(Iterable<MovedCategory> cs) => [
    // One only its scheduled rows are in has spent nothing yet: its name.
    for (final c in cs)
      c.amount == 0
          ? c.name
          : t.accountMoveCategoryAmount(
              c.name,
              formatMoney(c.amount, currency: c.currency),
            ),
  ].join(', ');
  final filed = p.categories.where((c) => !c.made);
  final made = p.categories.where((c) => c.made);
  final stays = [
    for (final r in p.repaid)
      if (!plansWith.contains(r.category.id)) r,
  ];
  return [
    t.accountMoveRows(p.rows, into, from),
    if (filed.isNotEmpty) t.accountMoveFiled(into, names(filed)),
    if (made.isNotEmpty) t.accountMoveMade(into, names(made), from),
    if (p.before case final b?)
      t.accountMoveBefore(b.rows, money(b.amount), into, sayDate(t, b.began)),
    if (p.income != 0) t.accountMoveIncome(money(p.income), into, from),
    if (p.pays > 0) t.accountMovePay(p.pays, account.name, into, from),
    if (p.noPayLeft) t.accountMovePayNoneLeft(from),
    if (p.onPayday.isNotEmpty)
      t.accountMovePayFollowers(
        p.onPayday.length,
        p.onPayday.map((c) => c.name).join(', '),
        into,
      ),
    for (final h in p.had)
      h.budget == account.budgetId
          ? t.accountMoveHadDown(from, money(h.held))
          : t.accountMoveHadUp(into, money(h.held)),
    if (p.paymentsIn > 0)
      if (p.paymentsCategory case final c?)
        t.accountMovePaymentsUnder(
          p.paymentsIn,
          money(p.paymentsInAmount),
          from,
          c.name,
          into,
        )
      else
        t.accountMovePaymentsLoose(
          p.paymentsIn,
          money(p.paymentsInAmount),
          from,
          into,
        ),
    if (p.between > 0)
      t.accountMoveBetween(p.between, money(p.betweenAmount), into, from),
    // One sentence for each account that pays them from now on.
    for (final payer in {for (final r in stays) r.paidBy})
      if ([
            for (final r in stays)
              if (r.paidBy == payer) r.category.name,
          ]
          case final names)
        payer == null
            ? t.accountMoveRepaidNone(
                names.length,
                names.join(', '),
                account.name,
                from,
              )
            : t.accountMoveRepaid(
                names.length,
                names.join(', '),
                account.name,
                payer.name,
              ),
  ];
}
