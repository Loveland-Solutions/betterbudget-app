import 'dart:io';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/budget_amounts.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/row_ready.dart' show askedOf, readyOf;
import 'package:betterbudget/ui/language.dart';
import 'package:betterbudget/ui/plan_form.dart' show planNote;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

/// The envelopes (rule 26), worked out from a small ledger.
void main() {
  final today = DateTime(2026, 10, 20);
  final oct = (start: DateTime(2026, 10, 1), end: DateTime(2026, 10, 31));
  final nov = (start: DateTime(2026, 11, 1), end: DateTime(2026, 11, 30));
  const checking = 1, visa = 2, mortgage = 3, dollars = 4;
  const food = 10, dining = 11, xmas = 12, coffee = 13, salary = 20;
  const opening = 30, waiting = 31, housing = 32;
  var nextId = 100;

  AccountInfo acct(
    int id,
    String name,
    AccountType t, {
    AccountRole? role,
    Currency currency = Currency.mnt,
    bool deleted = false,
  }) => AccountInfo(
    id: id,
    name: name,
    type: t,
    role: role,
    currency: currency,
    deleted: deleted,
  );

  TxnData move(
    DateTime date,
    int from,
    int to,
    int amount, {
    bool scheduled = false,
    Currency currency = Currency.mnt,
    int? plan,
  }) => TxnData(
    id: nextId++,
    date: date,
    scheduled: scheduled,
    planCategoryId: plan,
    entries: [
      EntryData(
        id: nextId++,
        accountId: from,
        amount: -amount,
        currency: currency,
      ),
      EntryData(
        id: nextId++,
        accountId: to,
        amount: amount,
        currency: currency,
      ),
    ],
  );

  BudgetAmount put(int category, DateTime date, int amount) =>
      BudgetAmount(categoryId: category, date: date, amount: amount);

  /// ₮5,400,000 in checking, ₮860,000 owed on the card, a mortgage and a
  /// dollar account that don't count.
  LedgerData ledger({
    List<TxnData> rows = const [],
    List<BudgetAmount> amounts = const [],
    bool diningDeleted = false,
    Map<String, String> prefs = const {},
    List<CategoryPlan> plans = const [],
    List<PaySchedule> pay = const [],
    List<AccountInfo> more = const [],
    Map<int, int> paidFrom = const {},
  }) => LedgerData(
    prefs: prefs,
    plans: plans,
    paySchedules: pay,
    paidFrom: paidFrom,
    accounts: [
      acct(checking, 'Checking', AccountType.asset),
      acct(visa, 'Visa', AccountType.liability),
      acct(mortgage, 'Home', AccountType.liability, role: AccountRole.mortgage),
      acct(dollars, 'AFCU', AccountType.asset, currency: Currency.usd),
      acct(food, 'Groceries', AccountType.expense),
      acct(dining, 'Dining out', AccountType.expense, deleted: diningDeleted),
      acct(xmas, 'Christmas', AccountType.expense),
      acct(coffee, 'Coffee', AccountType.expense),
      acct(salary, 'Salary', AccountType.income),
      acct(waiting, 'Not categorized', AccountType.expense),
      acct(housing, 'Housing', AccountType.expense),
      acct(opening, 'Opening balances', AccountType.equity),
      ...more,
    ],
    txns: [
      move(DateTime(2026, 8, 1), opening, checking, 540000000),
      move(DateTime(2026, 8, 1), visa, opening, 86000000),
      move(DateTime(2026, 8, 1), mortgage, opening, 9000000000),
      move(
        DateTime(2026, 8, 1),
        opening,
        dollars,
        250000,
        currency: Currency.usd,
      ),
      ...rows,
    ],
    budgetAmounts: amounts,
  );

  Budget of(LedgerData d, ({DateTime start, DateTime end}) p) =>
      Budget.of(d, start: p.start, end: p.end, today: today);

  group('Left to assign by account', () {
    const tdb = 5;
    final banks = [acct(tdb, 'TDB', AccountType.asset)];
    final period = budgetPeriod(today, null);
    final start = {BudgetKeys.began: dateKey(oct.start)};
    final cash = [
      move(oct.start, salary, checking, 74600000),
      move(oct.start, salary, tdb, 24000000),
    ];
    AccountFunding funding(LedgerData d) {
      final b = of(d, oct);
      return b.byAccount(b.pools.first);
    }

    test('an archived account never increases the open bank’s limit', () {
      final d = ledger(
        more: [
          const AccountInfo(
            id: tdb,
            name: 'Old bank',
            type: AccountType.asset,
            archived: true,
            currency: Currency.mnt,
          ),
        ],
        prefs: start,
        rows: cash,
        plans: [
          CategoryPlan(
            categoryId: food,
            kind: PlanKind.each,
            amount: 90000000,
            start: oct.start,
          ),
        ],
      );
      final a = funding(d);
      expect(a.leftIn(checking), 74600000);
      expect(a.leftIn(tdb), 24000000);
      expect(a.eligible.map((x) => x.id), [checking]);
      expect(
        assignPlannedWithin(
          d,
          of(d, oct),
          period,
          Currency.mnt,
          [food],
          today: today,
          byAccount: true,
        ),
        {food: 74600000},
      );
    });

    test(
      'a missing payment bank is resolved on the card, never on Groceries',
      () {
        AccountFunding card(bool linked) => funding(
          ledger(
            more: banks,
            prefs: {
              ...start,
              if (linked) '${BudgetKeys.loanPrefix}$visa': dining.toString(),
            },
            paidFrom: {food: visa},
            rows: [...cash, move(oct.start, visa, food, 5000000)],
            amounts: [put(food, oct.start, 10000000)],
          ),
        );
        final linked = card(true);
        expect(linked.complete, isFalse);
        expect(linked.unresolved, {dining});
        expect(linked.unlinkedCards, isEmpty);
        final unlinked = card(false);
        expect(unlinked.complete, isFalse);
        expect(unlinked.unresolved, isEmpty);
        expect(unlinked.unlinkedCards, {visa});
      },
    );

    test(
      'covering spending already funded next month cannot use another bank',
      () {
        final d = ledger(
          more: banks,
          prefs: start,
          paidFrom: {food: checking},
          plans: [
            CategoryPlan(
              categoryId: food,
              kind: PlanKind.each,
              amount: 60000,
              start: oct.start,
            ),
          ],
          amounts: [put(food, nov.start, 30000)],
          rows: [
            move(oct.start, salary, checking, 30000),
            move(oct.start, checking, food, 30000),
            move(oct.start, salary, tdb, 50000),
          ],
        );
        final b = of(d, oct);
        expect(funding(d).leftIn(checking), 0);
        expect(funding(d).leftIn(tdb), 50000);
        final once = onceAssigned(d, b, period, Currency.mnt, today: today);
        expect(
          assignPlannedWithin(
            d,
            b,
            period,
            Currency.mnt,
            [food],
            today: today,
            byAccount: true,
          ),
          isEmpty,
        );
        expect(
          assignRoomOf(once, period, food, today: today, byAccount: true).most,
          0,
        );
      },
    );

    test('rent uses its own bank, even when another bank has enough', () {
      final d = ledger(
        more: banks,
        prefs: start,
        paidFrom: {housing: checking, food: tdb},
        rows: [
          ...cash,
          move(today, salary, checking, 77000000, scheduled: true),
        ],
        plans: [
          for (final id in [housing, food])
            CategoryPlan(
              categoryId: id,
              kind: PlanKind.each,
              amount: id == housing ? 80000000 : 30000000,
              start: oct.start,
            ),
        ],
        amounts: [put(housing, oct.start, 60000000)],
      );
      final b = of(d, oct);
      final a = funding(d);
      expect(b.notAssigned, 38600000);
      expect(a.leftIn(checking), 14600000);
      expect(a.leftIn(tdb), 24000000);
      expect(
        assignRoomOf(
          onceAssigned(d, b, period, Currency.mnt, today: today),
          period,
          housing,
          today: today,
          byAccount: true,
        ).most,
        14600000,
      );
      expect(
        assignPlannedWithin(
          d,
          b,
          period,
          Currency.mnt,
          [housing, food],
          today: today,
          byAccount: true,
        ),
        {housing: 74600000, food: 24000000},
      );
      final preview = funding(
        d.withCategory(d.accounts[housing]!, payingAccount: tdb),
      );
      expect(preview.leftIn(checking), 74600000);
      expect(preview.leftIn(tdb), -36000000);
      expect(d.paidFrom[housing], checking);
      final given = d.withAmounts([put(housing, oct.start, 14600000)]);
      expect(funding(given).leftIn(checking), 0);
      expect(funding(given).leftIn(tdb), 24000000);
      expect(of(given, oct).notAssigned, 24000000);
    });

    test('funded spending, uncovered spending, negative bank and transfer', () {
      AccountFunding state(List<TxnData> changes) => funding(
        ledger(
          more: banks,
          prefs: start,
          paidFrom: {housing: checking},
          rows: [...cash, ...changes],
          amounts: [put(housing, oct.start, 80000000)],
        ),
      );
      final rent = move(today, checking, housing, 50000000);
      expect(state([]).leftIn(checking), -5400000);
      expect(state([rent]).leftIn(checking), -5400000);
      final extra = move(today, tdb, dining, 2000000);
      final sent = move(today, tdb, checking, 5400000);
      final a = state([rent, extra, sent]);
      expect(a.leftIn(checking), 0);
      expect(a.leftIn(tdb), 16600000);
    });

    test(
      'counts rollover, later funding and opening money once per currency',
      () {
        final d = ledger(
          more: banks,
          prefs: {
            ...start,
            BudgetKeys.hadAll: 'yes',
            BudgetKeys.began: '2026-09-01',
          },
          paidFrom: {housing: checking, food: tdb},
          rows: cash,
          amounts: [
            put(housing, DateTime(2026, 9, 15), 20000000),
            put(food, nov.start, 5000000),
          ],
        );
        final b = of(d, oct);
        final a = funding(d);
        expect(a.leftIn(checking), 540000000 + 54600000);
        expect(a.leftIn(tdb), 19000000);
        expect(a.leftIn(checking)! + a.leftIn(tdb)!, b.notAssigned);
        expect(
          b
              .byAccount(b.pools.singleWhere((x) => x.currency == Currency.usd))
              .leftIn(dollars),
          250000,
        );
      },
    );

    test('card payments cover purchases before the old balance (#925)', () {
      Budget at(int month, {bool partial = false}) {
        final data = ledger(
          more: banks,
          prefs: {...start, '${BudgetKeys.loanPrefix}$visa': '$housing'},
          paidFrom: {housing: checking, food: visa},
          amounts: [
            put(food, oct.start, 44500000),
            for (var m = 10; m <= month; m++)
              put(housing, DateTime(2026, m), 30000000),
          ],
          plans: [
            CategoryPlan(
              categoryId: housing,
              kind: PlanKind.byDate,
              amount: 30000000,
              due: DateTime(2026, 10, 8),
              everyMonths: 1,
              start: oct.start,
            ),
          ],
          rows: [
            // The fixture starts with ₮860,000 owed. Bring it to ₮900,000.
            move(DateTime(2026, 9, 2), visa, food, 4000000),
            move(oct.start, salary, checking, 194500000),
            move(oct.start, salary, tdb, 24000000),
            move(DateTime(2026, 10, 8), checking, visa, 30000000),
            if (!partial) move(DateTime(2026, 10, 9), checking, visa, 44500000),
            // A purchase imported later, dated before the first payment.
            move(DateTime(2026, 10, 2), visa, food, 44500000),
            for (var m = 11; m <= month; m++)
              move(DateTime(2026, m, 8), checking, visa, 30000000),
          ],
        );
        return Budget.of(
          data,
          start: DateTime(2026, month),
          end: DateTime(2026, month + 1, 0),
          today: DateTime(2026, month, 20),
        );
      }

      final first = at(10, partial: true);
      expect(first.lines[housing]!.spent, 0);
      expect(first.lines[housing]!.left, 30000000);
      for (var month = 10; month <= 12; month++) {
        final b = at(month);
        expect(b.lines[housing]!.spent, 30000000);
        expect(b.lines[housing]!.left, 0);
        final bank = b.byAccount(b.pools.first);
        expect(bank.leftIn(tdb), 24000000);
        expect(bank.leftIn(checking), 60000000 + (12 - month) * 30000000);
        expect(b.notAssigned, bank.leftIn(checking)! + 24000000);
      }
      expect(first.notAssigned, at(10).notAssigned);
    });

    test('a refund, later purchase and scheduled charge cannot inflate the payment reserve', () {
      final b = of(
        ledger(
          prefs: start,
          amounts: [put(food, oct.start, 15000000)],
          rows: [
            move(oct.start, visa, food, 8000000),
            move(DateTime(2026, 10, 2), food, visa, 3000000),
            move(DateTime(2026, 10, 3), visa, food, 7000000, scheduled: true),
            move(DateTime(2026, 10, 4), checking, visa, 9000000),
            move(DateTime(2026, 10, 5), visa, food, 10000000),
          ],
        ),
        oct,
      );
      expect(b.oldDebts[visa], (owed: 82000000, paid: 4000000));
    });

    test('a partial card payment carries purchases into the next month', () {
      final d = ledger(
        more: banks,
        prefs: {...start, '${BudgetKeys.loanPrefix}$visa': '$housing'},
        paidFrom: {housing: checking, food: visa},
        amounts: [
          put(food, oct.start, 10000000),
          put(housing, nov.start, 2000000),
        ],
        rows: [
          ...cash,
          move(oct.start, visa, food, 10000000),
          move(today, checking, visa, 4000000),
          move(nov.start, checking, visa, 8000000),
        ],
      );
      final b = of(d, nov);
      expect(b.lines[housing]!.spent, 2000000);
      expect(b.lines[housing]!.left, 0);
      expect(b.byAccount(b.pools.first).leftIn(checking), 62600000);
      expect(b.byAccount(b.pools.first).leftIn(tdb), 24000000);
    });

    test('paying a charge counts once before and after categorization', () {
      const adjustments = 35;
      for (final category in [waiting, dining, food, housing, adjustments]) {
        final b = of(
          ledger(
            more: [
              ...banks,
              acct(adjustments, balanceAdjustmentsName, AccountType.equity),
            ],
            prefs: {...start, '${BudgetKeys.loanPrefix}$visa': '$housing'},
            paidFrom: {housing: checking},
            diningDeleted: true,
            rows: [
              ...cash,
              move(oct.start, visa, category, 4000000),
              move(today, checking, visa, 4000000),
            ],
          ),
          oct,
        );
        expect(b.notAssigned, 94600000, reason: 'category $category');
        expect(b.byAccount(b.pools.first).leftIn(checking), 70600000);
        expect(b.lines[housing]!.spent, category == housing ? 4000000 : 0);
      }
    });

    test(
      'a refund after payment reduces old debt on the day of the return',
      () {
        for (final linked in [false, true]) {
          final d = ledger(
            more: banks,
            prefs: {
              ...start,
              if (linked) '${BudgetKeys.loanPrefix}$visa': '$housing',
            },
            // The refunded category needs an explicit bank when the card
            // has no payment category to identify one.
            paidFrom: {housing: checking, food: linked ? visa : checking},
            amounts: [put(food, oct.start, 10000000)],
            rows: [
              ...cash,
              move(oct.start, visa, food, 10000000),
              move(today, checking, visa, 10000000),
              move(nov.start, food, visa, 10000000),
            ],
          );
          final before = of(d, oct);
          expect(before.notAssigned, 88600000);
          expect(before.lines[housing]!.spent, 0);
          final b = of(d, nov);
          expect(b.lines[food]!.left, 10000000);
          expect(b.lines[housing]!.spent, linked ? 10000000 : 0);
          if (!linked) {
            expect(b.oldDebts[visa], (owed: 76000000, paid: 10000000));
          }
          expect(b.byAccount(b.pools.first).leftIn(checking), 54600000);
          expect(b.notAssigned, 78600000);
        }
      },
    );

    test('a card purchase and its payment consume the money once', () {
      AccountFunding state(bool paid) => funding(
        ledger(
          more: banks,
          prefs: {...start, '${BudgetKeys.loanPrefix}$visa': dining.toString()},
          paidFrom: {dining: checking, food: visa},
          amounts: [put(food, oct.start, 10000000)],
          rows: [
            ...cash,
            move(DateTime(2026, 8, 5), checking, visa, 86000000),
            move(oct.start, visa, food, 5000000),
            if (paid) move(today, checking, visa, 5000000),
          ],
        ),
      );
      for (final paid in [false, true]) {
        final a = state(paid);
        expect(a.leftIn(checking), 64600000);
        expect(a.leftIn(tdb), 24000000);
      }
    });

    test(
      'unlinked commitments are explicit and do not get guessed by Fill',
      () {
        LedgerData sample({bool one = false, Map<int, int> from = const {}}) =>
            ledger(
              more: one ? [] : banks,
              prefs: start,
              rows: [cash.first],
              paidFrom: from,
              amounts: [put(food, oct.start, 3000000)],
              plans: [
                CategoryPlan(
                  categoryId: food,
                  kind: PlanKind.each,
                  amount: 4000000,
                  start: oct.start,
                ),
              ],
            );
        final d = sample();
        final b = of(d, oct);
        expect(b.notAssigned, 71600000);
        expect(funding(d).unresolved, {food});
        expect(funding(d).leftIn(checking), isNull);
        expect(
          assignPlannedWithin(
            d,
            b,
            period,
            Currency.mnt,
            [food],
            today: today,
            byAccount: true,
          ),
          isEmpty,
        );
        expect(funding(sample(one: true)).leftIn(checking), 71600000);
        final chosen = sample(from: {food: tdb});
        expect(of(chosen, oct).notAssigned, b.notAssigned);
        expect(funding(chosen).leftIn(checking), 74600000);
        expect(funding(chosen).leftIn(tdb), -3000000);
      },
    );
  });

  // Since #461 (owner, 2026-11-14) Not assigned is income in, less what was
  // given out or spent, from the day the budget began: the ₮5,400,000 in
  // checking is no part of it.
  test('money not given out: income less what the categories were given', () {
    final b = of(
      ledger(
        amounts: [
          put(food, oct.start, 90000000),
          put(xmas, oct.start, 30000000),
        ],
      ),
      oct,
    );
    // Checking only: what's owed and the dollars aren't counted. And it
    // is no part of Not assigned: with no income, ₮1,200,000 given out is
    // ₮1,200,000 too much.
    expect(b.notAssigned, -120000000);
    expect(b.pools.first.fromBefore, 0);
    expect(b.pools.first.assigned, 120000000);
    expect(b.lines[food]!.assigned, 90000000);
    expect(b.lines[food]!.left, 90000000);
    expect(b.began, oct.start);
  });

  // ADR 0004, "What's owed is not the Budget page's job": a credit card or
  // loan balance never comes off the money there is to assign. What's owed is
  // the Savings page's business; here only the payment is budgeted.
  test('what a credit card owes is not taken off the money to assign', () {
    final b = of(ledger(), oct);
    // Checking only. The Visa's ₮860,000, the mortgage and the dollars are
    // all out of it. With no income and nothing given out, nothing is
    // waiting to be assigned, whatever the bank holds.
    expect(b.notAssigned, 0);

    // Buying on the card is spending in its category and nothing else: the
    // money to assign doesn't move, because no money has left the bank.
    final bought = of(
      ledger(rows: [move(DateTime(2026, 10, 5), visa, food, 5000000)]),
      oct,
    );
    expect(bought.lines[food]!.spent, 5000000);
  });

  test('paying a credit card is its category\'s spending', () {
    final key = '${BudgetKeys.loanPrefix}$visa';
    final paid = of(
      ledger(
        amounts: [put(housing, oct.start, 86000000)],
        rows: [move(DateTime(2026, 10, 25), checking, visa, 86000000)],
        prefs: {key: '$housing'},
      ),
      oct,
    );
    // The bank is ₮860,000 lighter, and the category it was budgeted in
    // carries the spending, the way rent does.
    expect(paid.lines[housing]!.spent, 86000000);
    expect(paid.lines[housing]!.left, 0);
  });

  test('a card purchase comes out of its category and nothing else', () {
    final amounts = [put(food, oct.start, 90000000)];
    final before = of(ledger(amounts: amounts), oct);
    final after = of(
      ledger(
        amounts: amounts,
        rows: [move(DateTime(2026, 10, 5), visa, food, 8800000)],
      ),
      oct,
    );
    expect(after.lines[food]!.spent, 8800000);
    expect(after.lines[food]!.left, 90000000 - 8800000);

    // Nothing left the bank, and Not assigned doesn't move either: the
    // ₮88,000 was given to the category and spent from it. (Counted from
    // the bank, a card purchase used to raise it until the card was paid.)
    expect(after.notAssigned, before.notAssigned);

    // Paying the card is what takes it out of the bank. The category it
    // was bought in doesn't move again: the spending was counted when it
    // was bought. The purchase is covered before old debt (#925).
    final paid = of(
      ledger(
        amounts: amounts,
        rows: [
          move(DateTime(2026, 10, 5), visa, food, 8800000),
          move(DateTime(2026, 10, 9), checking, visa, 8800000),
        ],
      ),
      oct,
    );
    expect(paid.notAssigned, before.notAssigned);
    expect(paid.pools.first.oldDebt, 0);
    expect(paid.oldDebts[visa], (owed: 86000000, paid: 0));
    expect(paid.lines[food]!.left, after.lines[food]!.left);
  });

  test('income adds to the money not given out', () {
    final b = of(
      ledger(rows: [move(DateTime(2026, 10, 10), salary, checking, 420000000)]),
      oct,
    );
    expect(b.cameIn[salary], {Currency.mnt: 420000000});
    expect(b.notAssigned, 420000000);
    expect(b.pools.first.income, 420000000);
  });

  test('assigned more than was spent, and still nothing left: the period '
      'before was overspent', () {
    final o = of(
      ledger(
        rows: [
          move(DateTime(2026, 9, 20), checking, food, 5000000),
          move(DateTime(2026, 10, 5), checking, food, 2000000),
        ],
        amounts: [
          put(dining, DateTime(2026, 9, 1), 100000),
          put(food, DateTime(2026, 10, 1), 7000000),
        ],
      ),
      oct,
    );
    final line = o.lines[food]!;
    expect(line.fromBefore, -5000000);
    expect(line.assigned, 7000000);
    expect(line.spent, 2000000);
    expect(line.left, 0);
    expect(line.fromBefore + line.assigned - line.spent, line.left);
    // No plan, so the row says no "of".
    expect(askedOf(o, food), isNull);
  });

  test('overspending carries as minus into the next period', () {
    final d = ledger(
      amounts: [
        put(dining, oct.start, 15000000),
        put(dining, nov.start, 15000000),
      ],
      rows: [move(DateTime(2026, 10, 12), checking, dining, 18200000)],
    );
    final o = of(d, oct);
    expect(o.lines[dining]!.left, -3200000);
    final n = of(d, nov);
    expect(n.lines[dining]!.fromBefore, -3200000);
    expect(n.lines[dining]!.assigned, 15000000);
    expect(n.lines[dining]!.spent, 0);
    expect(n.lines[dining]!.left, 11800000);
  });

  test('what is left builds up in a category that is saved in', () {
    final d = ledger(
      amounts: [
        put(xmas, DateTime(2026, 9, 1), 10000000),
        put(xmas, oct.start, 10000000),
      ],
    );
    final o = of(d, oct);
    expect(o.lines[xmas]!.fromBefore, 10000000);
    expect(o.lines[xmas]!.left, 20000000);
  });

  test('spending before the budget began counts against no category', () {
    final d = ledger(
      amounts: [put(food, oct.start, 90000000)],
      rows: [
        move(DateTime(2026, 9, 20), checking, food, 5000000),
        move(DateTime(2026, 10, 3), checking, food, 1000000),
      ],
    );
    final o = of(d, oct);
    expect(o.lines[food]!.left, 89000000);
    expect(o.lines[food]!.fromBefore, 0);
    // September still shows what it spent; nothing was in it yet.
    final sep = of(d, (
      start: DateTime(2026, 9, 1),
      end: DateTime(2026, 9, 30),
    ));
    expect(sep.lines[food]!.spent, 5000000);
    expect(sep.lines[food]!.left, 0);
    expect(sep.lines[food]!.fromBefore, 0);
  });

  test('a category nothing was put in goes below zero when spent from', () {
    final d = ledger(
      amounts: [put(food, oct.start, 90000000)],
      rows: [move(DateTime(2026, 10, 3), checking, coffee, 450000)],
    );
    final o = of(d, oct);
    expect(o.lines[coffee]!.left, -450000);
    // Spent with nothing behind it: it comes off Not assigned, as the
    // ₮900,000 given to Groceries does, and the ₮4,500 over is said.
    expect(o.notAssigned, -450000 - 90000000);
    expect(o.pools.first.overspent, 450000);
    expect(o.pools.first.assigned, 90000000);
  });

  test('how used up: the ring\'s share is built from Left', () {
    final d = ledger(
      amounts: [
        put(food, oct.start, 90000000),
        put(xmas, DateTime(2026, 9, 1), 200000000),
        put(dining, oct.start, 8000000),
      ],
      rows: [
        move(DateTime(2026, 10, 3), checking, food, 27665050),
        move(DateTime(2026, 10, 5), checking, xmas, 15000000),
        move(DateTime(2026, 10, 9), checking, dining, 9200000),
        move(DateTime(2026, 10, 9), checking, coffee, 38000),
      ],
    );
    final o = of(d, oct);
    // Groceries: ₮276,650.50 of ₮900,000 used.
    expect(o.lines[food]!.had, 90000000);
    expect(o.lines[food]!.used, 27665050);
    // Christmas: nothing assigned this month, ₮2,000,000 from before and
    // ₮150,000 spent: a share of what it had, not of nothing.
    expect(o.lines[xmas]!.had, 200000000);
    expect(o.lines[xmas]!.used, 15000000);
    expect(o.lines[coffee]!.used, 38000);
    // Last month's overspending carried in outweighs what's assigned:
    // nothing had, so none.
    final behind = ledger(
      amounts: [
        put(dining, DateTime(2026, 9, 1), 1000000),
        put(dining, oct.start, 2000000),
      ],
      rows: [move(DateTime(2026, 9, 9), checking, dining, 5000000)],
    );
    expect(of(behind, oct).lines[dining]!.had, lessThan(0));
  });

  test('how used up, the month the budget began in: from Left, not Spent', () {
    // Spent shows the whole month's spending; Left counts only what came
    // after the start, and so does the ring.
    final d = ledger(
      amounts: [put(food, oct.start, 90000000)],
      rows: [
        move(DateTime(2026, 9, 20), checking, food, 5000000),
        move(DateTime(2026, 10, 3), checking, food, 2000000),
        move(DateTime(2026, 10, 20), checking, food, 1000000),
      ],
      prefs: {BudgetKeys.began: '2026-10-15'},
    );
    final o = of(d, oct).lines[food]!;
    expect(o.spent, 3000000);
    expect(o.left, 89000000);
    expect(o.used, 1000000);
    // September, before it began: nothing had, so no ring, though it
    // shows what was spent.
    final sep = of(d, (
      start: DateTime(2026, 9, 1),
      end: DateTime(2026, 9, 30),
    )).lines[food]!;
    expect(sep.spent, 5000000);
  });

  test('refunds put money back', () {
    final d = ledger(
      amounts: [put(food, oct.start, 90000000)],
      rows: [
        move(DateTime(2026, 10, 3), checking, food, 2000000),
        move(DateTime(2026, 10, 4), food, checking, 500000),
      ],
    );
    expect(of(d, oct).lines[food]!.spent, 1500000);
    expect(of(d, oct).lines[food]!.left, 88500000);
  });

  test('scheduled rows and the other currency are left out', () {
    final d = ledger(
      amounts: [put(food, oct.start, 90000000)],
      rows: [
        move(DateTime(2026, 10, 25), checking, food, 7000000, scheduled: true),
        move(
          DateTime(2026, 10, 5),
          dollars,
          food,
          2500,
          currency: Currency.usd,
        ),
      ],
    );
    expect(of(d, oct).lines[food]!.spent, 0);
    expect(of(d, oct).notAssigned, -90000000);
  });

  test('money a later period was given is no longer left in this one', () {
    final d = ledger(
      amounts: [put(food, oct.start, 90000000), put(food, nov.start, 90000000)],
    );
    expect(of(d, oct).lines[food]!.left, 90000000);
    // November was given ₮900,000 too: October has that much less.
    final o = of(d, oct).pools.first;
    expect((o.later, o.notAssigned), (90000000, -180000000));
    expect(o.assigned, 90000000);
    expect(o.shortBy(), const ShortBy(assigned: 180000000));
    final n = of(d, nov);
    expect(n.pools.first.fromBefore, -90000000);
    expect(n.notAssigned, -180000000);
  });

  group('money given to a later period (2026-12-24)', () {
    final pay = move(DateTime(2026, 10, 10), salary, checking, 100000000);

    test('all of it given to November leaves nothing in October', () {
      final d = ledger(
        amounts: [
          put(food, oct.start, 50000000),
          put(xmas, nov.start, 50000000),
        ],
        rows: [pay],
      );
      final o = of(d, oct).pools.first;
      expect((o.later, o.notAssigned), (50000000, 0));
      // Each period's own count is as it was.
      final n = of(d, nov).pools.first;
      expect((n.fromBefore, n.later, n.notAssigned), (50000000, 0, 0));
    });

    test('money going back at the month\'s end is not a false Short', () {
      // Groceries doesn't roll over: its ₮1,000,000 goes back on 10.31,
      // and November is given ₮400,000 of that.
      final d = ledger(
        amounts: [
          put(food, oct.start, 100000000),
          put(xmas, nov.start, 40000000),
        ],
        rows: [pay],
        plans: [
          CategoryPlan(
            categoryId: food,
            kind: PlanKind.each,
            amount: 100000000,
            spentEach: true,
            rollover: false,
            start: oct.start,
          ),
        ],
      );
      expect(of(d, nov).notAssigned, 60000000);
      final o = of(d, oct).pools.first;
      expect((o.later, o.notAssigned), (0, 0));
    });

    test('a month that is over shows only what is still there', () {
      final d = ledger(
        amounts: [
          put(food, oct.start, 20000000),
          put(xmas, nov.start, 50000000),
        ],
        rows: [pay],
      );
      Budget at(DateTime day) =>
          Budget.of(d, start: oct.start, end: oct.end, today: day);
      expect(at(DateTime(2026, 11, 5)).notAssigned, 30000000);
      // November gave out more than there was: November is short, and
      // October, which wasn't, reads ₮0.
      final over = ledger(
        amounts: [
          put(food, oct.start, 20000000),
          put(xmas, nov.start, 95000000),
        ],
        rows: [pay],
      );
      expect(of(over, nov).notAssigned, -15000000);
      expect(
        Budget.of(
          over,
          start: oct.start,
          end: oct.end,
          today: DateTime(2026, 11, 5),
        ).notAssigned,
        0,
      );
    });
  });

  group('a card with no payment category (2026-12-24)', () {
    test('paying off what it owed when the budget began is money gone', () {
      // ₮1,000,000 came in, ₮100,000 went to Groceries and was spent on the
      // card, which already owed ₮860,000. Of the ₮900,000 paid, the
      // first ₮100,000 covers Groceries, leaving ₮800,000 for old debt.
      final d = ledger(
        amounts: [put(food, oct.start, 10000000)],
        rows: [
          move(DateTime(2026, 10, 2), salary, checking, 100000000),
          move(DateTime(2026, 10, 5), visa, food, 10000000),
          move(DateTime(2026, 10, 12), checking, visa, 30000000),
          move(DateTime(2026, 10, 25), checking, visa, 60000000),
        ],
      );
      final b = of(d, oct);
      final p = b.pools.first;
      expect(
        (p.loose, p.oldDebt, p.notAssigned),
        (80000000, 80000000, 10000000),
      );
      expect(b.oldDebts[visa], (owed: 6000000, paid: 80000000));
      expect(p.assigned, 10000000);
      // November starts from what is left.
      final n = of(d, nov).pools.first;
      expect((n.oldDebt, n.fromBefore, n.notAssigned), (0, 10000000, 10000000));
    });

    test('paying for what was bought since counts nothing twice', () {
      final d = ledger(
        amounts: [put(food, oct.start, 10000000)],
        rows: [
          move(DateTime(2026, 9, 1), checking, visa, 86000000),
          move(DateTime(2026, 10, 5), visa, food, 10000000),
          move(DateTime(2026, 10, 25), checking, visa, 10000000),
        ],
      );
      final p = of(d, oct).pools.first;
      expect((p.loose, p.notAssigned), (0, -10000000));
    });
  });

  test('what a period leaves, short or spare, is the next one\'s start', () {
    // October: ₮4,200,000 came in and ₮900,000 went to Groceries, so
    // ₮3,300,000 is left for November, which has used it all by the time
    // October is looked at (2026-12-24). November gives out ₮5,000,000 against no income:
    // the ₮3,300,000 from October covers part, and it is ₮1,700,000 short.
    // December brings ₮1,000,000 and gives out nothing: still ₮700,000
    // short, since a shortfall has to be made up (owner, 2026-11-14).
    final d = ledger(
      amounts: [
        put(food, oct.start, 90000000),
        put(xmas, nov.start, 500000000),
      ],
      rows: [
        move(DateTime(2026, 10, 10), salary, checking, 420000000),
        move(DateTime(2026, 12, 10), salary, checking, 100000000),
      ],
    );
    final o = of(d, oct).pools.first;
    expect(
      (o.fromBefore, o.income, o.assigned, o.later, o.notAssigned),
      (0, 420000000, 90000000, 500000000, -170000000),
    );
    final n = of(d, nov).pools.first;
    expect(
      (n.fromBefore, n.income, n.assigned, n.notAssigned),
      (330000000, 0, 500000000, -170000000),
    );
    final dec = of(d, (
      start: DateTime(2026, 12, 1),
      end: DateTime(2026, 12, 31),
    )).pools.first;
    expect(
      (dec.fromBefore, dec.income, dec.assigned, dec.notAssigned),
      (-170000000, 100000000, 0, -70000000),
    );
  });

  // Money out is counted once, when it's spent (owner's pick, 2026-11-17,
  // #461): what was bought on a credit card since the budget began was
  // counted in its category, so paying the card counts in its payment
  // category only for what the card owed when the budget began.
  test('paying a card counts only what it owed when the budget began', () {
    final key = '${BudgetKeys.loanPrefix}$visa';
    // The Visa owed ₮860,000 before October; ₮88,000 of groceries went on
    // it in October, and ₮948,000 paid it off.
    final b = of(
      ledger(
        amounts: [
          put(food, oct.start, 90000000),
          put(housing, oct.start, 86000000),
        ],
        rows: [
          move(DateTime(2026, 10, 1), salary, checking, 200000000),
          move(DateTime(2026, 10, 5), visa, food, 8800000),
          move(DateTime(2026, 10, 25), checking, visa, 94800000),
        ],
        prefs: {key: '$housing'},
      ),
      oct,
    );
    expect(b.lines[food]!.spent, 8800000);
    expect(b.lines[housing]!.spent, 86000000);
    // ₮2,000,000 in, ₮1,760,000 given out: ₮240,000 left, the groceries
    // not counted a second time.
    expect(b.notAssigned, 24000000);
  });

  test('a card paid in full each month: its payment counts nothing', () {
    final key = '${BudgetKeys.loanPrefix}$visa';
    // The old ₮860,000 was paid in September, before the budget began.
    final d = ledger(
      amounts: [
        put(food, oct.start, 90000000),
        put(housing, oct.start, 8800000),
      ],
      rows: [
        move(DateTime(2026, 9, 20), checking, visa, 86000000),
        move(DateTime(2026, 10, 1), salary, checking, 200000000),
        move(DateTime(2026, 10, 5), visa, food, 8800000),
        move(DateTime(2026, 10, 25), checking, visa, 8800000),
      ],
      prefs: {key: '$housing'},
    );
    final b = of(d, oct);
    expect(b.lines[food]!.spent, 8800000);
    // The payment is money already counted in Groceries: what was given to
    // the payment category is still there to move back.
    expect(b.lines[housing]!.spent, 0);
    expect(b.lines[housing]!.left, 8800000);
    expect(b.notAssigned, 200000000 - 90000000 - 8800000);
  });

  // Exchanged money is gone from one currency and come into the other
  // (owner, 2026-11-17, #461).
  test('money exchanged counts out of one currency and into the other', () {
    const exchange = 60;
    final d = ledger(
      more: [acct(exchange, currencyExchangeName, AccountType.equity)],
      amounts: [put(food, oct.start, 10000000)],
      rows: [
        move(DateTime(2026, 10, 1), salary, checking, 200000000),
        TxnData(
          id: nextId++,
          date: DateTime(2026, 10, 10),
          entries: [
            EntryData(id: nextId++, accountId: checking, amount: -34000000),
            EntryData(id: nextId++, accountId: exchange, amount: 34000000),
            EntryData(
              id: nextId++,
              accountId: exchange,
              amount: -10000,
              currency: Currency.usd,
            ),
            EntryData(
              id: nextId++,
              accountId: dollars,
              amount: 10000,
              currency: Currency.usd,
            ),
          ],
        ),
      ],
      prefs: {BudgetKeys.beganIn(Currency.usd): '2026-10-01'},
    );
    final o = of(d, oct);
    final mnt = o.pools.first, usd = o.pools[1];
    expect(mnt.exchanged, -34000000);
    expect(mnt.notAssigned, 200000000 - 34000000 - 10000000);
    expect(usd.exchanged, 10000);
    expect(usd.notAssigned, 10000);
    // November starts from it.
    final n = of(d, nov);
    expect(n.pools.first.exchanged, 0);
    expect(n.pools.first.fromBefore, 200000000 - 34000000 - 10000000);
    expect(n.pools[1].fromBefore, 10000);
  });

  // Money set aside in a category and then exchanged is spent from that
  // category when its row names it (owner's pick, #497): not Exchanged
  // too, which had read "Assigned too much".
  test('money exchanged from a category is spent there, not twice', () {
    const exchange = 60, dollarFood = 61;
    final txn = nextId++;
    TxnData row() => TxnData(
      id: txn,
      date: DateTime(2026, 10, 10),
      entries: [
        EntryData(id: 901, accountId: checking, amount: -34000000),
        EntryData(id: 902, accountId: exchange, amount: 34000000),
        EntryData(
          id: 903,
          accountId: exchange,
          amount: -10000,
          currency: Currency.usd,
        ),
        EntryData(
          id: 904,
          accountId: dollars,
          amount: 10000,
          currency: Currency.usd,
        ),
      ],
    );
    LedgerData withPick(String? pick) => ledger(
      more: [
        acct(exchange, currencyExchangeName, AccountType.equity),
        acct(
          dollarFood,
          'Food abroad',
          AccountType.expense,
          currency: Currency.usd,
        ),
      ],
      amounts: [put(food, oct.start, 34000000)],
      rows: [move(DateTime(2026, 10, 1), salary, checking, 200000000), row()],
      prefs: {
        BudgetKeys.beganIn(Currency.usd): '2026-10-01',
        spentAsKey(txn): ?pick,
      },
    );

    // None picked: Exchanged, and the category still holds its money.
    final before = of(withPick(null), oct);
    expect(before.pools.first.exchanged, -34000000);
    expect(before.lines[food]!.left, 34000000);
    expect(before.pools.first.notAssigned, 200000000 - 34000000 * 2);

    final d = withPick('$food');
    final o = of(d, oct);
    final mnt = o.pools.first, usd = o.pools[1];
    expect(mnt.exchanged, 0);
    expect(o.lines[food]!.spent, 34000000);
    expect(o.lines[food]!.left, 0);
    expect(mnt.notAssigned, 200000000 - 34000000);
    // The dollars still came in by the exchange.
    expect(usd.exchanged, 10000);
    expect(usd.notAssigned, 10000);
    // The category's own rows and total list it.
    expect(d.categoryTotals(food)[Currency.mnt], 34000000);
    final listed = d.registerAll(categoryId: food).posted;
    expect(listed.map((r) => r.txnId), [txn]);
    expect(listed.single.amount, -34000000);
    // The row, on the side the money leaves, names it.
    final out = d
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.txnId == txn);
    expect(out.exchangeOut, isTrue);
    expect(out.spentAs, food);
    final into = d
        .registerFor(dollars)
        .posted
        .firstWhere((r) => r.txnId == txn);
    expect(into.exchangeOut, isFalse);
    expect(into.spentAs, isNull);

    // A category in another currency can't be picked: Exchanged again.
    final wrong = of(withPick('$dollarFood'), oct);
    expect(wrong.pools.first.exchanged, -34000000);
  });

  // Money the household had when the budget began is counted as income
  // that day, once it's typed in (owner, 2026-11-17, #461).
  test('what they had when the budget began counts from that day', () {
    final d = ledger(
      amounts: [put(food, oct.start, 90000000)],
      prefs: {BudgetKeys.hadBefore(Currency.mnt): '100000000'},
    );
    final o = of(d, oct).pools.first;
    expect(o.hadBefore, 100000000);
    expect(o.notAssigned, 10000000);
    expect(o.shortBy().assigned, 0);
    final n = of(d, nov).pools.first;
    expect(n.hadBefore, 0);
    expect(n.fromBefore, 10000000);
    // Nothing assigned yet, no budget day: it waits.
    final none = of(
      ledger(prefs: {BudgetKeys.hadBefore(Currency.mnt): '100000000'}),
      oct,
    ).pools.first;
    expect((none.hadBefore, none.notAssigned), (0, 0));
  });

  test('pay filed into another account isn\'t still expected (#461)', () {
    const savings = 61;
    const pay = PaySchedule(
      id: 1,
      categoryId: salary,
      accountId: checking,
      amount: 150000000,
      rule: PayRule.monthly,
      day1: 25,
      weekend: PayWeekend.keep,
    );
    final d = ledger(
      pay: [pay],
      more: [acct(savings, 'Savings', AccountType.asset)],
      amounts: [put(food, oct.start, 100)],
      rows: [
        TxnData(
          id: nextId++,
          date: DateTime(2026, 10, 18),
          payScheduleId: 1,
          entries: [
            EntryData(id: nextId++, accountId: salary, amount: -150000000),
            EntryData(id: nextId++, accountId: savings, amount: 150000000),
          ],
        ),
        // A gift filed under the same Income into Savings is not the pay
        // (budget review).
        move(DateTime(2026, 10, 19), salary, savings, 30000000),
      ],
    );
    final o = of(d, oct).pools.first;
    expect((o.income, o.toCome), (180000000, 0));
    final gift = of(
      ledger(
        pay: [pay],
        more: [acct(savings, 'Savings', AccountType.asset)],
        amounts: [put(food, oct.start, 100)],
        rows: [move(DateTime(2026, 10, 19), salary, savings, 30000000)],
      ),
      oct,
    ).pools.first;
    expect((gift.income, gift.toCome), (30000000, 150000000));
  });

  // Money put into the pay's own account by someone else, filed under
  // Income, was taken for the pay arriving: "still to come" fell by it
  // (#766).
  test('income from someone else into the pay\'s account is not the pay', () {
    PaySchedule payFrom(String? payer) => PaySchedule(
      id: 1,
      categoryId: salary,
      accountId: checking,
      amount: 150000000,
      payee: payer,
      rule: PayRule.twiceMonthly,
      day1: 16,
      day2: 1,
      weekend: PayWeekend.keep,
    );
    TxnData income(int day, int amount, {String? payee, String? memo}) =>
        TxnData(
          id: nextId++,
          date: DateTime(2026, 10, day),
          payee: payee,
          memo: memo,
          entries: [
            EntryData(id: nextId++, accountId: salary, amount: -amount),
            EntryData(id: nextId++, accountId: checking, amount: amount),
          ],
        );
    LedgerData withRows(List<TxnData> rows, {String? payer = 'Employer'}) =>
        ledger(
          pay: [payFrom(payer)],
          amounts: [put(food, oct.start, 100)],
          rows: rows,
        );
    BudgetPool on14(LedgerData d) => Budget.of(
      d,
      start: oct.start,
      end: oct.end,
      today: DateTime(2026, 10, 14),
    ).pools.first;
    // The 1st's pay came, typed with the payer's name and a word more;
    // on the 2nd, money from someone else. The 16th is still all ahead.
    final other = on14(
      withRows([
        income(1, 150000000, payee: 'Employer salary'),
        income(2, 90000000, payee: 'A friend'),
      ]),
    );
    expect((other.income, other.toCome), (240000000, 150000000));
    // The same money with no payee can't be told from pay: as before.
    final unnamed = on14(
      withRows([
        income(1, 150000000, payee: 'Employer salary'),
        income(2, 90000000),
      ]),
    );
    expect((unnamed.income, unnamed.toCome), (240000000, 60000000));
    // A pay with no payer set: as before too.
    final noPayer = on14(
      withRows([
        income(1, 150000000, payee: 'Employer salary'),
        income(2, 90000000, payee: 'A friend'),
      ], payer: null),
    );
    expect(noPayer.toCome, 60000000);
    // The payer named only in the bank's words in the memo, or typed
    // short, is still the pay: ₮500,000 more than the payday's came, and
    // that much less is still expected.
    final memo = on14(
      withRows([
        income(1, 200000000, payee: 'Transfer in', memo: 'EMPLOYER  LLC 10'),
      ]),
    );
    expect(memo.toCome, 100000000);
    final short = on14(withRows([income(1, 200000000, payee: 'Emp')]));
    expect(short.toCome, 100000000);
    // And with no row from the payer at all, both paydays' worth is not
    // eaten by the other money: the 1st went by without it (#234), the
    // 16th is ahead.
    final none = on14(withRows([income(2, 90000000, payee: 'A friend')]));
    expect(none.toCome, 150000000);
  });

  test('a card added after the budget began: what it owed still counts', () {
    // Set up on 10.17 with ₮500,000 owed on a new card; the budget began
    // 10.01. Paying it off is its payment category's spending.
    const card = 62;
    final key = '${BudgetKeys.loanPrefix}$card';
    final b = of(
      ledger(
        more: [acct(card, 'Golomt Visa', AccountType.liability)],
        amounts: [put(housing, oct.start, 50000000)],
        rows: [
          move(DateTime(2026, 10, 17), card, opening, 50000000),
          move(DateTime(2026, 10, 18), checking, card, 50000000),
        ],
        prefs: {key: '$housing'},
      ),
      oct,
    );
    expect(b.lines[housing]!.spent, 50000000);
  });

  test(
    'an exchange that pays a card in the other currency brings nothing in',
    () {
      const exchange = 60, usdCard = 63;
      final d = ledger(
        more: [
          acct(exchange, currencyExchangeName, AccountType.equity),
          acct(
            usdCard,
            'Dollar card',
            AccountType.liability,
            currency: Currency.usd,
          ),
        ],
        amounts: [put(food, oct.start, 10000000)],
        rows: [
          move(DateTime(2026, 10, 1), salary, checking, 200000000),
          TxnData(
            id: nextId++,
            date: DateTime(2026, 10, 10),
            entries: [
              EntryData(id: nextId++, accountId: checking, amount: -34000000),
              EntryData(id: nextId++, accountId: exchange, amount: 34000000),
              EntryData(
                id: nextId++,
                accountId: exchange,
                amount: -10000,
                currency: Currency.usd,
              ),
              EntryData(
                id: nextId++,
                accountId: usdCard,
                amount: 10000,
                currency: Currency.usd,
              ),
            ],
          ),
        ],
        prefs: {BudgetKeys.beganIn(Currency.usd): '2026-10-01'},
      );
      final o = of(d, oct);
      expect(o.pools.first.exchanged, -34000000);
      expect(o.pools[1].exchanged, 0);
    },
  );

  test('exchanged past what there was is its own cause', () {
    const pool = BudgetPool(
      currency: Currency.mnt,
      income: 200000000,
      fromBefore: 50000000,
      exchanged: -350000000,
      notAssigned: -100000000,
    );
    expect(pool.shortBy(), const ShortBy(exchanged: 100000000));
  });

  test('pay that came early isn\'t expected again from a period ahead', () {
    // ₮1,500,000 due on the 25th arrives on the 20th; today is the 22nd.
    // October has it once, and November starts from that, not from twice
    // it (code review, #461).
    const pay = PaySchedule(
      id: 1,
      categoryId: salary,
      accountId: checking,
      amount: 150000000,
      rule: PayRule.monthly,
      day1: 25,
      weekend: PayWeekend.keep,
    );
    final d = ledger(
      pay: [pay],
      amounts: [put(food, oct.start, 100)],
      rows: [move(DateTime(2026, 10, 20), salary, checking, 150000000)],
    );
    Budget on(({DateTime start, DateTime end}) p) =>
        Budget.of(d, start: p.start, end: p.end, today: DateTime(2026, 10, 22));
    final o = on(oct).pools.first;
    expect((o.income, o.toCome, o.notAssigned), (150000000, 0, 149999900));
    final n = on(nov).pools.first;
    expect(n.fromBefore, 149999900);
    // November's own pay, on the 25th, is still to come: named, and not
    // money to assign until it is here.
    expect((n.income, n.toCome), (0, 150000000));
    expect(n.notAssigned, 149999900);
  });

  test('what’s planned is assigned in order until the money runs out', () {
    CategoryPlan each(int id, int amount) => CategoryPlan(
      categoryId: id,
      kind: PlanKind.each,
      amount: amount,
      start: oct.start,
    );
    // Food was given 100 and spent 400: 300 of its 1,000 covers what it
    // overspent, which already came off what there is.
    final d = ledger(
      plans: [each(food, 1000), each(dining, 500), each(xmas, 500)],
      amounts: [put(food, oct.start, 100)],
      rows: [
        move(DateTime(2026, 10, 2), salary, checking, 2000),
        move(DateTime(2026, 10, 3), checking, food, 400),
      ],
    );
    final b = of(d, oct);
    expect(b.lines[food]!.left, -300);
    expect(assignWithin(b, [food, dining, xmas], 5000), {
      food: 1000,
      dining: 500,
      xmas: 500,
    });
    // 600 goes to Food, the 300 left to Dining, nothing to the last.
    expect(assignWithin(b, [food, dining, xmas], 900), {
      food: 1000,
      dining: 300,
    });
    expect(assignWithin(b, [dining, food], 500), {dining: 500, food: 400});
    // With nothing left, only overspending can be covered.
    expect(assignWithin(b, [dining, food], 0), {food: 400});
    expect(assignWithin(b, [dining], -100), isEmpty);
  });

  test('what’s planned never over-allocates, whatever a later month already '
      'gave the overspent categories (#871)', () {
    CategoryPlan each(int id, int amount) => CategoryPlan(
      categoryId: id,
      kind: PlanKind.each,
      amount: amount,
      start: oct.start,
    );
    final month = budgetPeriod(oct.start, null);
    // Food spent ₮300 and Dining ₮200 with nothing assigned.
    LedgerData made({required int income, int food11 = 0, int dining11 = 0}) =>
        ledger(
          prefs: {BudgetKeys.began: '2026-10-01'},
          plans: [each(food, 60000), each(dining, 50000), each(xmas, 40000)],
          amounts: [
            if (food11 != 0) put(food, DateTime(2026, 11), food11),
            if (dining11 != 0) put(dining, DateTime(2026, 11), dining11),
          ],
          rows: [
            move(DateTime(2026, 10, 2), salary, checking, income),
            move(DateTime(2026, 10, 3), checking, food, 30000),
            move(DateTime(2026, 10, 4), checking, dining, 20000),
          ],
        );
    Map<int, int> fill(LedgerData d) => assignPlannedWithin(
      d,
      of(d, oct),
      month,
      Currency.mnt,
      [food, dining, xmas],
      today: oct.start,
    );
    // ₮500 came and is spent. With nothing in November, covering is free.
    expect(fill(made(income: 50000)), {food: 30000, dining: 20000});
    // November already gives Food its ₮300: only Dining's is free here.
    expect(fill(made(income: 50000, food11: 30000)), {dining: 20000});

    for (final income in [40000, 50000, 65000, 100000, 200000]) {
      for (final food11 in [0, 10000, 30000, 50000]) {
        for (final dining11 in [0, 15000, 40000]) {
          final d = made(income: income, food11: food11, dining11: dining11);
          final was = of(d, oct).notAssigned;
          final given = fill(d);
          final then = of(
            d.withAmounts([
              for (final e in given.entries) put(e.key, oct.start, e.value),
            ]),
            oct,
          ).notAssigned;
          final why = '$income, $food11, $dining11: $given';
          final floor = was < 0 ? was : 0;
          expect(then, greaterThanOrEqualTo(floor), reason: why);
          // It stops only for want of money, or with every plan filled.
          final full = given.values.fold(0, (a, v) => a + v) == 150000;
          if (!full) expect(then, floor, reason: why);
        }
      }
    }
  });

  test('on the phone, a purchase still waiting past what is left can have its '
      'own overspending covered (#871)', () {
    PhoneCategory bill(int left, AssignRoom room) => PhoneCategory(
      id: '1',
      name: 'Phone & internet',
      leftMinor: left,
      room: room,
    );
    // ₮50,000 in and nothing left to assign; ₮80,000 waits.
    final none = bill(5000000, (most: 0, of: RoomIs.left));
    expect(roomNow(none, left: -3000000, free: 0), (
      most: 3000000,
      of: RoomIs.covers,
    ));
    // Nothing waiting, or what waits still fits in it: as the ledger says.
    expect(roomNow(none, left: 5000000, free: 0), none.room);
    expect(roomNow(none, left: 1000000, free: 0), none.room);
    // ₮20,000 left takes the first of it; the other ₮10,000 is past it.
    final some = bill(5000000, (most: 2000000, of: RoomIs.left));
    expect(roomNow(some, left: -3000000, free: 2000000), (
      most: 3000000,
      of: RoomIs.covers,
    ));
    // Overspent before: only what waits is new.
    final over = bill(-1000000, (most: 1000000, of: RoomIs.covers));
    expect(roomNow(over, left: -4000000, free: -500000), (
      most: 4000000,
      of: RoomIs.covers,
    ));
  });

  test('a row’s Assign gives no more than there is, and what covers its own '
      'overspending on top (#858)', () {
    final month = budgetPeriod(oct.start, null);
    LedgerData made({required int income, int? given, int next = 0}) => ledger(
      prefs: {if (given != null) BudgetKeys.began: '2026-10-01'},
      amounts: [
        if (given != null) put(food, oct.start, given),
        if (next != 0) put(food, DateTime(2026, 11), next),
      ],
      rows: [
        move(DateTime(2026, 10, 2), salary, checking, income),
        move(DateTime(2026, 10, 3), checking, food, 40000),
      ],
    );
    AssignRoom roomIn(LedgerData d, int id) => assignRoomOf(
      onceAssigned(d, of(d, oct), month, Currency.mnt, today: oct.start),
      month,
      id,
      today: oct.start,
    );
    AssignRoom room(int id, {required int income, int? given}) =>
        roomIn(made(income: income, given: given), id);

    // ₮1,000 came, Food was given ₮100 and spent ₮400: ₮600 is left.
    expect(room(dining, income: 100000, given: 10000), (
      most: 60000,
      of: RoomIs.left,
    ));
    // Food's own ₮300 already came off what is left.
    expect(room(food, income: 100000, given: 10000), (
      most: 90000,
      of: RoomIs.leftAndCovers,
    ));
    // Nothing left, over-allocated, or less than one tugrik: nothing.
    expect(room(dining, income: 40000, given: 10000).most, 0);
    expect(room(dining, income: 20000, given: 10000).most, 0);
    expect(room(dining, income: 40050, given: 10000).most, 0);
    // Over-allocated, a category can still have its overspending covered.
    expect(room(food, income: 20000, given: 10000), (
      most: 30000,
      of: RoomIs.covers,
    ));
    // The first amount ever begins the budget, and then October's ₮400
    // counts as spent: ₮600 is there, not the ₮1,000 before it.
    expect(room(dining, income: 100000), (most: 60000, of: RoomIs.afterSpent));
    expect(room(dining, income: 20000), (most: 0, of: RoomIs.afterSpent));

    // November already gave Food ₮300, which covers October's overspending:
    // covering it here too would come out of what is left.
    final d = made(income: 40000, given: 10000, next: 30000);
    expect(of(d, oct).notAssigned, 0);
    expect(roomIn(d, food), (most: 0, of: RoomIs.left));
    // Never further below zero than before, whatever November holds.
    for (final income in [30000, 40000, 55000, 100000]) {
      for (final next in [0, 10000, 30000, 50000]) {
        final d = made(income: income, given: 10000, next: next);
        final was = of(d, oct).notAssigned;
        final most = roomIn(d, food).most;
        int after(int more) =>
            of(d.withAmounts([put(food, oct.start, more)]), oct).notAssigned;
        final floor = was < 0 ? was : 0;
        final why = '$income, $next: $most';
        expect(after(most), greaterThanOrEqualTo(floor), reason: why);
        // And it is the most: a tugrik more would.
        expect(after(most + 100), lessThan(floor), reason: why);
      }
    }
  });

  test('money out in a currency its category isn\'t in still went out', () {
    // $1,000 came in; $200 of it was filed under Groceries, a tugrik
    // category. No category can count it, so it is out with none behind
    // it, in dollars (code review, #461).
    final d = ledger(
      // The budget's first day is every currency's until one has its own.
      prefs: {BudgetKeys.began: '2026-10-01'},
      amounts: [put(food, oct.start, 100)],
      rows: [
        move(
          DateTime(2026, 10, 2),
          salary,
          dollars,
          100000,
          currency: Currency.usd,
        ),
        move(
          DateTime(2026, 10, 5),
          dollars,
          food,
          20000,
          currency: Currency.usd,
        ),
      ],
    );
    final usd = of(d, oct).pools.firstWhere((p) => p.currency == Currency.usd);
    expect((usd.income, usd.loose, usd.notAssigned), (100000, 20000, 80000));
    expect(of(d, oct).lines[food]!.spent, 0);
  });

  test('a deleted category gives its money back', () {
    final d = ledger(
      amounts: [put(dining, oct.start, 15000000)],
      diningDeleted: true,
    );
    expect(of(d, oct).lines.containsKey(dining), isFalse);
    expect(of(d, oct).notAssigned, 0);
    expect(of(d, oct).began, isNull);
  });

  test('periods step by month, or by pay period', () {
    final m = budgetPeriod(DateTime(2026, 10, 20), null);
    expect(nextBudgetPeriod(m, null).start, nov.start);
    expect(previousBudgetPeriod(m, null).end, DateTime(2026, 9, 30));
    const pay = PaySchedule(
      id: 1,
      categoryId: salary,
      accountId: checking,
      amount: 100,
      rule: PayRule.twiceMonthly,
      day1: 10,
      day2: 25,
      weekend: PayWeekend.keep,
    );
    final p = budgetPeriod(DateTime(2026, 10, 20), pay);
    expect(p.start, DateTime(2026, 10, 10));
    expect(p.end, DateTime(2026, 10, 24));
    expect(nextBudgetPeriod(p, pay).start, DateTime(2026, 10, 25));
    expect(previousBudgetPeriod(p, pay).start, DateTime(2026, 9, 25));
  });

  test(
    'the saved start never moves: an earlier amount counts, not its spending',
    () {
      final d = ledger(
        prefs: {BudgetKeys.began: '2026-10-01'},
        amounts: [
          put(food, oct.start, 90000000),
          put(dining, DateTime(2026, 9, 1), 100),
        ],
        rows: [move(DateTime(2026, 9, 10), checking, dining, 18200000)],
      );
      final o = of(d, oct);
      expect(o.began, oct.start);
      // September's dining isn't counted; the ₮1 assigned then is.
      expect(o.lines[dining]!.left, 100);
      expect(o.notAssigned, -90000000 - 100);
    },
  );

  test('a first period under way: what unassigned categories spent', () {
    final d = ledger(
      amounts: [put(food, oct.start, 90000000)],
      rows: [
        move(DateTime(2026, 10, 3), checking, dining, 800000),
        move(DateTime(2026, 10, 4), checking, coffee, 450000),
        move(DateTime(2026, 10, 5), checking, food, 1000000),
      ],
    );
    expect(of(d, oct).unassignedSpent, (count: 2, amount: 1250000));
  });

  test('Not categorized holds nothing: its money out counts, its money in '
      'waits to be filed', () {
    final d = ledger(
      amounts: [put(food, oct.start, 90000000)],
      rows: [
        move(DateTime(2026, 10, 10), waiting, checking, 250000000),
        move(DateTime(2026, 10, 11), checking, waiting, 3000000),
      ],
    );
    final o = of(d, oct);
    expect(o.lines.containsKey(waiting), isFalse);
    // The ₮30,000 out was spent, whatever it turns out to be for; the
    // ₮2,500,000 in isn't income until it's filed as income (#182).
    expect(o.notAssigned, -3000000 - 90000000);
    expect(o.pools.first.loose, 3000000);
    expect(o.pools.first.overspent, 0);
    expect(o.pools.first.assigned, 90000000);
    // Before any amount is assigned no spending counts, out of a category
    // or in one: only the period's income.
    final fresh = of(
      ledger(
        rows: [
          move(DateTime(2026, 10, 10), salary, checking, 420000000),
          move(DateTime(2026, 10, 11), checking, waiting, 3000000),
          move(DateTime(2026, 10, 12), checking, food, 5000000),
        ],
      ),
      oct,
    );
    expect(fresh.began, isNull);
    expect(fresh.notAssigned, 420000000);
    expect(fresh.pools.first.loose, 0);
  });

  test('a loan paid from a category spends from it', () {
    final key = '${BudgetKeys.loanPrefix}$mortgage';
    final rows = [move(DateTime(2026, 10, 15), checking, mortgage, 100000000)];
    final amounts = [put(housing, oct.start, 100000000)];
    final linked = of(
      ledger(prefs: {key: '$housing'}, amounts: amounts, rows: rows),
      oct,
    );
    expect(linked.lines[housing]!.spent, 100000000);
    expect(linked.lines[housing]!.left, 0);
    expect(linked.notAssigned, -100000000);
    // Without the link, the payment went out all the same, with nothing
    // behind it, while Housing still holds its ₮1,000,000.
    final plain = of(ledger(amounts: amounts, rows: rows), oct);
    expect(plain.lines[housing]!.left, 100000000);
    expect(plain.notAssigned, linked.notAssigned - 100000000);
  });

  test('the budget keeps its currency when dollar accounts outnumber', () {
    final d = LedgerData(
      accounts: [
        AccountInfo(id: 1, name: 'A', type: AccountType.asset),
        for (final i in [2, 3])
          AccountInfo(
            id: i,
            name: 'D$i',
            type: AccountType.asset,
            currency: Currency.usd,
          ),
        AccountInfo(id: food, name: 'Groceries', type: AccountType.expense),
      ],
      txns: const [],
      prefs: {BudgetKeys.currency: 'MNT'},
    );
    expect(Budget.currencyOf(d), Currency.mnt);
  });

  test('once nothing is in the currency the budget began in, it is in the '
      'currency the accounts are in', () {
    LedgerData ledger({
      bool dollarAccount = false,
      bool dollarCategory = false,
    }) => LedgerData(
      accounts: [
        AccountInfo(id: 1, name: 'A', type: AccountType.asset),
        if (dollarAccount)
          AccountInfo(
            id: 2,
            name: 'D',
            type: AccountType.asset,
            currency: Currency.usd,
            archived: true,
          ),
        AccountInfo(id: food, name: 'Groceries', type: AccountType.expense),
        if (dollarCategory)
          AccountInfo(
            id: 9,
            name: 'Car insurance',
            type: AccountType.expense,
            currency: Currency.usd,
          ),
      ],
      txns: const [],
      prefs: {BudgetKeys.currency: 'USD'},
    );
    // Every dollar account deleted, no dollar category: tugrik.
    expect(Budget.currencyOf(ledger()), Currency.mnt);
    // An archived dollar account still exists, and a dollar category still
    // holds dollars: the budget stays in dollars.
    expect(Budget.currencyOf(ledger(dollarAccount: true)), Currency.usd);
    expect(Budget.currencyOf(ledger(dollarCategory: true)), Currency.usd);
  });

  group('plans', () {
    final sep = (start: DateTime(2026, 9, 1), end: DateTime(2026, 9, 30));
    final dec = (start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 31));
    CategoryPlan plan(
      int category,
      PlanKind kind,
      int amount, {
      DateTime? due,
      int? every,
      bool rollover = true,
      DateTime? start,
      int? upTo,
      int? everyDays,
      List<(int, int)>? onDates,
      List<int>? monthDays,
      int? payScheduleId,
      int daysAfterPay = 0,
      PayWeekend weekend = PayWeekend.keep,
      List<int>? weekdays,
      int? nth,
      int? nthWeekday,
      DateTime? endDate,
      int? endCount,
      Map<DateTime, int> once = const {},
    }) => CategoryPlan(
      categoryId: category,
      kind: kind,
      amount: amount,
      start: start ?? DateTime(2026, 10, 5),
      due: due,
      everyMonths: every,
      everyDays: everyDays,
      onDates: onDates,
      monthDays: monthDays,
      payScheduleId: payScheduleId,
      daysAfterPay: daysAfterPay,
      weekend: weekend,
      weekdays: weekdays,
      nth: nth,
      nthWeekday: nthWeekday,
      endDate: endDate,
      endCount: endCount,
      rollover: rollover,
      upTo: upTo,
      once: once,
    );

    test('any time: the set amount each period', () {
      final d = ledger(
        plans: [
          plan(food, PlanKind.each, 90000000),
          plan(xmas, PlanKind.each, 5000000),
        ],
        amounts: [
          put(food, oct.start, 50000000),
          put(xmas, DateTime(2026, 9, 1), 5000000),
          put(xmas, oct.start, 5000000),
        ],
      );
      final o = of(d, oct);
      expect(o.lines[food]!.plan!.planned, 90000000);
      expect(o.lines[food]!.toAssign, 40000000);
      expect(o.lines[food]!.short, 0);
      // Saved in: it builds, and this period's part is in.
      expect(o.lines[xmas]!.left, 10000000);
      expect(o.lines[xmas]!.toAssign, 0);
      // A category with no plan asks for nothing.
      expect(o.lines[dining]!.plan, isNull);
      expect(o.lines[dining]!.toAssign, 0);
    });

    test('a set amount asks nothing before the month it starts in (#804)', () {
      final d = ledger(
        plans: [plan(food, PlanKind.each, 10000000, start: nov.start)],
      );
      final o = of(d, oct).lines[food]!;
      expect(o.plan!.planned, 0);
      expect(o.plan!.waiting, isTrue);
      expect(o.toAssign, 0);
      // A month already over keeps what it asked: Edit starts a plan over
      // on the day it changes, and the months behind it were planned.
      expect(of(d, sep).lines[food]!.plan!.planned, 10000000);
      // From its own month on, it asks as before.
      final n = of(d, nov).lines[food]!;
      expect(n.plan!.planned, 10000000);
      expect(n.plan!.waiting, isFalse);
      // A month before the start given its own amount asks for it.
      final once = ledger(
        plans: [
          plan(
            food,
            PlanKind.each,
            10000000,
            start: nov.start,
            once: {oct.start: 5000000},
          ),
        ],
      );
      expect(of(once, oct).lines[food]!.plan!.planned, 5000000);
      // Started mid-month, that month asks for the whole amount.
      final mid = ledger(
        plans: [
          plan(food, PlanKind.each, 10000000, start: DateTime(2026, 11, 20)),
        ],
      );
      expect(of(mid, oct).lines[food]!.plan!.planned, 0);
      expect(of(mid, nov).lines[food]!.plan!.planned, 10000000);
    });

    test('a bill saved to end before its first payment says so (#800)', () {
      final d = ledger(
        plans: [
          plan(
            housing,
            PlanKind.byDate,
            50000000,
            every: 1,
            due: DateTime(2027, 1, 1),
            endDate: DateTime(2026, 3, 16),
          ),
        ],
      );
      final note = planNote(
        lookupWords(const Locale('en')),
        of(d, oct).lines[housing]!,
        (start: oct.start, end: oct.end, label: 'month'),
        today,
        Currency.mnt,
      );
      expect(note.text, contains('ends 2026.03.16'));
      expect(note.text, contains('before its first payment on 2027.01.01'));
    });

    test('not carried over: what is left goes back when the period ends', () {
      final d = ledger(
        plans: [
          plan(
            food,
            PlanKind.each,
            90000000,
            rollover: false,
            start: sep.start,
          ),
        ],
        amounts: [
          put(food, sep.start, 90000000),
          put(food, oct.start, 90000000),
        ],
        rows: [
          move(DateTime(2026, 9, 12), checking, food, 85800000),
          move(DateTime(2026, 10, 3), checking, food, 10000000),
        ],
      );
      final s = of(d, sep);
      expect(s.lines[food]!.left, 4200000);
      final o = of(d, oct);
      // October starts empty; September's ₮42,000 went back.
      expect(o.lines[food]!.fromBefore, 0);
      expect(o.lines[food]!.plan!.wentBack, 4200000);
      expect(o.lines[food]!.left, 80000000);
      // The count: ₮958,000 spent, and October's ₮800,000 held. September's
      // ₮42,000 is back in it.
      expect(o.notAssigned, -95800000 - 80000000);
      expect(o.pools.first.fromBefore, -85800000);
      // November: October's has gone back by then too.
      final n = of(d, nov);
      expect(n.lines[food]!.fromBefore, 0);
      expect(n.lines[food]!.plan!.wentBack, 80000000);
      expect(n.notAssigned, -95800000);
    });

    test('not carried over: what is overspent still carries', () {
      final d = ledger(
        plans: [
          plan(
            dining,
            PlanKind.each,
            15000000,
            rollover: false,
            start: sep.start,
          ),
        ],
        amounts: [
          put(dining, sep.start, 15000000),
          put(dining, oct.start, 15000000),
        ],
        rows: [move(DateTime(2026, 9, 12), checking, dining, 18200000)],
      );
      final o = of(d, oct);
      expect(o.lines[dining]!.fromBefore, -3200000);
      expect(o.lines[dining]!.plan!.wentBack, 0);
      expect(o.lines[dining]!.left, 11800000);
      // Both ₮150,000 were given out; none of it came back.
      expect(o.notAssigned, -30000000);
    });

    test('not carried over, by pay, seen by month: the ring leaves out what '
        'went back', () {
      // ₮450,000 each pay (the 10th and 25th), not carried over, seen by
      // the month on 10.20: the 09.25 pay's ₮50,000 went back on 10.09.
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.twiceMonthly,
        day1: 10,
        day2: 25,
        weekend: PayWeekend.keep,
      );
      final d = ledger(
        pay: [pay],
        plans: [
          plan(
            food,
            PlanKind.each,
            45000000,
            rollover: false,
            start: DateTime(2026, 9, 25),
            payScheduleId: 1,
          ),
        ],
        amounts: [
          put(food, DateTime(2026, 9, 25), 45000000),
          put(food, DateTime(2026, 10, 10), 45000000),
          put(food, DateTime(2026, 10, 25), 45000000),
        ],
        rows: [
          move(DateTime(2026, 10, 3), checking, food, 40000000),
          move(DateTime(2026, 10, 15), checking, food, 20000000),
        ],
      );
      final o = of(d, oct).lines[food]!;
      expect(o.plan!.wentBack, 5000000);
      expect(o.left, 70000000);
      // Used is what was spent, ₮600,000, of what it had less what went
      // back, ₮1,300,000: not ₮650,000 of ₮1,350,000 (code review).
      expect(o.counted, 60000000);
      expect(o.used, 60000000);
      expect(o.had, 130000000);
    });

    test('carried over: the same category keeps what is left', () {
      final d = ledger(
        plans: [plan(food, PlanKind.each, 90000000)],
        amounts: [put(food, sep.start, 90000000)],
        rows: [move(DateTime(2026, 9, 12), checking, food, 85800000)],
      );
      expect(of(d, oct).lines[food]!.fromBefore, 4200000);
    });

    test('a bill due on a date: equal parts up to it', () {
      final bill = plan(
        xmas,
        PlanKind.byDate,
        120000000,
        due: DateTime(2027, 3, 15),
      );
      // October to March: six parts of ₮200,000.
      var d = ledger(plans: [bill]);
      var o = of(d, oct).lines[xmas]!;
      expect(o.plan!.each, 20000000);
      expect(o.plan!.planned, 20000000);
      expect(o.plan!.due, DateTime(2027, 3, 15));
      expect(o.toAssign, 20000000);
      // Nothing behind yet: this period's part just isn't in.
      expect(o.short, 0);

      // Nothing assigned in October (a plan made after that month's
      // money was assigned): the parts start with November, five of
      // ₮240,000, and nothing is short.
      var n = of(d, nov).lines[xmas]!;
      expect(n.plan!.each, 24000000);
      expect(n.plan!.planned, 24000000);
      expect(n.short, 0);

      // October's part in, November's skipped: the ₮1,000,000 missing is
      // spread over December to March, and November's part is short.
      d = ledger(plans: [bill], amounts: [put(xmas, oct.start, 20000000)]);
      final dc = of(d, dec).lines[xmas]!;
      expect(dc.plan!.planned, 25000000);
      expect(dc.toAssign, 25000000);
      expect(dc.short, 20000000);

      // October's part in: November is on track once its own is.
      d = ledger(
        plans: [bill],
        amounts: [
          put(xmas, oct.start, 20000000),
          put(xmas, nov.start, 20000000),
        ],
      );
      n = of(d, nov).lines[xmas]!;
      expect(n.plan!.planned, 20000000);
      expect(n.toAssign, 0);
      // More than the part one period: the rest is spread over the five
      // left, so the next asks for less.
      d = ledger(plans: [bill], amounts: [put(xmas, oct.start, 30000000)]);
      expect(of(d, nov).lines[xmas]!.plan!.planned, 18000000);
      // Before the plan was made it asks for nothing.
      expect(of(d, sep).lines[xmas]!.plan!.planned, 0);
    });

    test('a: what the category held already counts toward it', () {
      final d = ledger(
        plans: [
          plan(xmas, PlanKind.byDate, 120000000, due: DateTime(2027, 3, 15)),
        ],
        amounts: [put(xmas, sep.start, 40000000)],
      );
      // ₮800,000 to go in six parts, each rounded up to a whole tugrik.
      final o = of(d, oct).lines[xmas]!;
      expect(o.plan!.each, 13333400);
      // The last part is whatever is left, never past the bill.
      final march = (start: DateTime(2027, 3, 1), end: DateTime(2027, 3, 31));
      expect(of(d, march).lines[xmas]!.plan!.planned, 80000000);
    });

    test('a bill that comes again: the next one starts after it is due', () {
      final d = ledger(
        plans: [
          plan(
            xmas,
            PlanKind.byDate,
            120000000,
            due: DateTime(2027, 3, 15),
            every: 12,
          ),
        ],
        amounts: [
          for (var m = 10; m <= 15; m++)
            put(xmas, DateTime(2026, m, 1), 20000000),
        ],
        // Paid late, in April: it doesn't count as saved for next year's.
        rows: [move(DateTime(2027, 4, 2), checking, xmas, 120000000)],
      );
      final april = (start: DateTime(2027, 4, 1), end: DateTime(2027, 4, 30));
      final a = of(d, april).lines[xmas]!;
      expect(a.plan!.due, DateTime(2028, 3, 15));
      // Twelve parts of ₮100,000.
      expect(a.plan!.each, 10000000);
      expect(a.plan!.planned, 10000000);
      expect(a.short, 0);
      final may = (start: DateTime(2027, 5, 1), end: DateTime(2027, 5, 31));
      expect(of(d, may).lines[xmas]!.short, 10000000);
    });

    test('a bill every three months, and one due at a month’s end', () {
      final d = ledger(
        plans: [
          plan(
            xmas,
            PlanKind.byDate,
            9000000,
            due: DateTime(2026, 11, 30),
            every: 3,
          ),
        ],
      );
      // October and November: two parts.
      expect(of(d, oct).lines[xmas]!.plan!.each, 4500000);
      // December to February: the last day of February.
      final l = of(d, dec).lines[xmas]!;
      expect(l.plan!.due, DateTime(2027, 2, 28));
      expect(l.plan!.each, 3000000);
    });

    test('a bill that does not repeat, its date gone', () {
      final bill = plan(
        xmas,
        PlanKind.byDate,
        30000000,
        due: DateTime(2026, 11, 20),
      );
      var l = of(ledger(plans: [bill]), dec).lines[xmas]!;
      expect(l.plan!.done, isTrue);
      expect(l.toAssign, 30000000);
      expect(l.short, 30000000);
      l = of(
        ledger(
          plans: [bill],
          amounts: [
            put(xmas, oct.start, 15000000),
            put(xmas, nov.start, 15000000),
          ],
        ),
        dec,
      ).lines[xmas]!;
      expect(l.toAssign, 0);
    });

    test('an amount by a date, once: each period follows what is left', () {
      final goal = plan(
        coffee,
        PlanKind.byDate,
        350000000,
        due: DateTime(2027, 6, 1),
      );
      // ₮1,000,000 saved; ₮2,500,000 over October to June, nine periods.
      var d = ledger(
        plans: [goal],
        amounts: [put(coffee, sep.start, 100000000)],
      );
      var o = of(d, oct).lines[coffee]!;
      expect(o.plan!.each, 27777800);
      expect(o.toAssign, 27777800);
      expect(o.short, 0);
      // Nothing in October: November's part is bigger, eight periods.
      expect(of(d, nov).lines[coffee]!.plan!.each, 31250000);
      // Set aside in full.
      d = ledger(plans: [goal], amounts: [put(coffee, sep.start, 350000000)]);
      o = of(d, oct).lines[coffee]!;
      expect(o.plan!.done, isTrue);
      expect(o.toAssign, 0);
      // Its date gone: all of what's missing, and it's short.
      d = ledger(
        plans: [
          plan(coffee, PlanKind.byDate, 5000000, due: DateTime(2026, 9, 30)),
        ],
        amounts: [put(coffee, sep.start, 2000000)],
      );
      o = of(d, oct).lines[coffee]!;
      expect(o.toAssign, 3000000);
      expect(o.short, 3000000);
    });

    test('by pay period, a bill is split into pay periods', () {
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.twiceMonthly,
        day1: 10,
        day2: 25,
        weekend: PayWeekend.keep,
        definesPeriod: true,
      );
      final d = ledger(
        pay: [pay],
        plans: [
          plan(xmas, PlanKind.byDate, 6000000, due: DateTime(2026, 11, 30)),
        ],
      );
      // 09.25, 10.10, 10.25, 11.10 and 11.25: five pay periods.
      Budget at(DateTime day, LedgerData d) {
        final p = budgetPeriod(day, pay);
        return Budget.of(d, start: p.start, end: p.end, today: today);
      }

      expect(at(DateTime(2026, 10, 5), d).lines[xmas]!.plan!.each, 1200000);
      // The first part in, the second of them asks for one more.
      final first = budgetPeriod(DateTime(2026, 10, 5), pay);
      final l = at(
        DateTime(2026, 10, 20),
        ledger(
          pay: [pay],
          plans: d.plans.values.toList(),
          amounts: [put(xmas, first.start, 1200000)],
        ),
      ).lines[xmas]!;
      expect(l.plan!.planned, 1200000);
      expect(l.short, 0);
    });
    test('two bills due in one pay period are both asked for', () {
      // Paid on the 25th, moved back off a weekend: 10.25 is a Sunday, so
      // the period 10.23–11.24 holds the bills of 10.24 and 11.24.
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.monthly,
        day1: 25,
        weekend: PayWeekend.before,
        definesPeriod: true,
      );
      final p = budgetPeriod(DateTime(2026, 11, 1), pay);
      expect(
        (p.start, p.end),
        (DateTime(2026, 10, 23), DateTime(2026, 11, 24)),
      );
      final d = ledger(
        pay: [pay],
        plans: [
          plan(
            xmas,
            PlanKind.byDate,
            10000000,
            due: DateTime(2026, 10, 24),
            every: 1,
            start: DateTime(2026, 10, 23),
          ),
        ],
      );
      final l = Budget.of(
        d,
        start: p.start,
        end: p.end,
        today: today,
      ).lines[xmas]!;
      expect(l.plan!.planned, 20000000);
      expect(l.short, 0);
    });

    test('by the month, a bill due before the next pay is asked for in the '
        'month of the pay before it', () {
      // Paid on the 25th; rent due on the 1st (owner, 2026-10-24): the
      // 10.25 pay covers 11.01's rent, so October asks for it.
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.monthly,
        day1: 25,
        weekend: PayWeekend.keep,
      );
      final d = ledger(
        pay: [pay],
        plans: [
          plan(
            xmas,
            PlanKind.byDate,
            180000000,
            due: DateTime(2026, 11, 1),
            every: 1,
            start: DateTime(2026, 10, 1),
          ),
        ],
      );
      final october = of(d, oct).lines[xmas]!.plan!;
      expect(october.planned, 180000000);
      // The note keeps the bill's own date.
      expect(october.due, DateTime(2026, 11, 1));
      expect(october.lastPeriod, isTrue);
      // November asks for December's.
      final nov = (start: DateTime(2026, 11, 1), end: DateTime(2026, 11, 30));
      final november = of(d, nov).lines[xmas]!.plan!;
      expect(november.due, DateTime(2026, 12, 1));
      expect(november.planned, 180000000);
      // With no pay set up, October asks for nothing: the bill is
      // November's.
      final none = ledger(plans: d.plans.values.toList());
      expect(of(none, oct).lines[xmas]!.plan!.planned, lessThan(180000000));
    });

    test(
      'a bill dated before the plan was made stays that month\'s (#342)',
      () {
        final today = DateTime(2026, 11, 2);
        PaySchedule payOn(int day, PayWeekend weekend) => PaySchedule(
          id: 1,
          categoryId: salary,
          accountId: checking,
          amount: 100,
          rule: PayRule.monthly,
          day1: day,
          weekend: weekend,
        );
        PlanLine line(LedgerData d, int y, int m) => Budget.of(
          d,
          start: DateTime(y, m),
          end: DateTime(y, m + 1, 0),
          today: today,
        ).lines[xmas]!.plan!;
        LedgerData bill(DateTime due, PaySchedule pay) => ledger(
          pay: [pay],
          plans: [
            plan(
              xmas,
              PlanKind.byDate,
              4000000,
              due: due,
              every: 1,
              start: today,
            ),
          ],
        );

        // Paid on the 1st, a Sunday in November, so on Friday 10.30: the pay
        // before 11.01 is older than the plan, and the bill is still its own.
        final first = bill(DateTime(2026, 11, 1), payOn(1, PayWeekend.before));
        var november = line(first, 2026, 11);
        expect(november.due, DateTime(2026, 11, 1));
        expect(november.each, 4000000);
        expect(november.planned, 4000000);
        expect(line(first, 2026, 12).due, DateTime(2026, 12, 1));
        expect(line(first, 2026, 12).planned, 4000000);

        // Paid on the 25th, November's pay also covers 12.01: two bills to
        // find, and a month's amount is still one.
        final twice = bill(DateTime(2026, 11, 1), payOn(25, PayWeekend.keep));
        november = line(twice, 2026, 11);
        expect(november.due, DateTime(2026, 11, 1));
        expect(november.each, 4000000);
        expect(november.planned, 8000000);

        // Weekly: a month's amount is the month's bills, not one.
        final weekly = ledger(
          pay: [payOn(25, PayWeekend.keep)],
          plans: [
            plan(
              xmas,
              PlanKind.byDate,
              1000000,
              due: DateTime(2026, 11, 6),
              everyDays: 7,
              start: today,
            ),
          ],
        );
        november = line(weekly, 2026, 11);
        expect(november.each, 4000000);
        expect(november.planned, 7000000);

        // A plan edited late, its old date kept: 11.15 went by before it was
        // made and isn't asked for; the next is.
        final kept = ledger(
          pay: [payOn(25, PayWeekend.keep)],
          plans: [
            plan(
              xmas,
              PlanKind.byDate,
              4000000,
              due: DateTime(2026, 3, 15),
              every: 1,
              start: DateTime(2026, 11, 20),
            ),
          ],
        );
        november = line(kept, 2026, 11);
        expect(november.due, DateTime(2026, 12, 15));
        expect(november.planned, 4000000);

        // A weekend rule on the bill, 11.01 being a Sunday: paid Friday 10.30,
        // still November's bill, with or without a pay.
        final moved = ledger(
          plans: [
            plan(
              xmas,
              PlanKind.byDate,
              4000000,
              due: DateTime(2026, 11, 1),
              every: 1,
              start: today,
              weekend: PayWeekend.before,
            ),
          ],
        );
        november = line(moved, 2026, 11);
        expect(november.due, DateTime(2026, 10, 30));
        expect(november.each, 4000000);

        // A bill dated last month: this month asks for the next, 11.15.
        final last = bill(DateTime(2026, 10, 15), payOn(25, PayWeekend.keep));
        november = line(last, 2026, 11);
        expect(november.due, DateTime(2026, 11, 15));
        expect(november.each, 4000000);

        // Once only, dated last month and paid on its date: one bill to find.
        final once = ledger(
          rows: [move(DateTime(2026, 10, 15), checking, xmas, 4000000)],
          plans: [
            plan(
              xmas,
              PlanKind.byDate,
              4000000,
              due: DateTime(2026, 10, 15),
              start: today,
            ),
          ],
        );
        expect(line(once, 2026, 11).planned, 4000000);

        // Still ahead, with this month's pay after it: this month's bill too.
        final ahead = bill(DateTime(2026, 11, 15), payOn(25, PayWeekend.keep));
        november = line(ahead, 2026, 11);
        expect(november.due, DateTime(2026, 11, 15));
        expect(november.each, 4000000);
      },
    );

    test('a fortnightly goal counts the shifted payday exactly once', () {
      final pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.everyWeeks,
        weeks: 2,
        anchor: DateTime(2026, 10, 3), // Saturday, paid on Friday
        weekend: PayWeekend.before,
        definesPeriod: true,
      );
      final start = DateTime(2026, 10, 5);
      final span = budgetPeriod(start, pay);
      int each(DateTime due) {
        final data = ledger(
          pay: [pay],
          plans: [plan(coffee, PlanKind.byDate, 12000000, due: due)],
        );
        return Budget.of(
          data,
          start: span.start,
          end: span.end,
          today: start,
        ).lines[coffee]!.plan!.each;
      }

      // Oct 2, 16, 30 and Nov 13. A day before payday gets no share of it.
      expect(each(DateTime(2026, 10, 29)), 6000000);
      expect(each(DateTime(2026, 10, 30)), 4000000);
      expect(each(DateTime(2026, 11, 12)), 4000000);
      expect(each(DateTime(2026, 11, 13)), 3000000);
    });

    test('paid weekly, a date years ahead is still quick', () {
      final pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.everyWeeks,
        weeks: 1,
        anchor: DateTime(2024, 1, 5),
        weekend: PayWeekend.keep,
        definesPeriod: true,
      );
      final d = ledger(
        pay: [pay],
        plans: [
          plan(coffee, PlanKind.byDate, 520000000, due: DateTime(2046, 10, 16)),
        ],
      );
      final p = budgetPeriod(today, pay);
      final watch = Stopwatch()..start();
      final l = Budget.of(
        d,
        start: p.start,
        end: p.end,
        today: today,
      ).lines[coffee]!;
      // Loose enough for a busy machine: GitHub's took 289 and 311 ms where
      // a Mac takes well under 100 (#505), and its Windows 2578. A walk that redoes every week
      // for each week is many times past this.
      expect(
        watch.elapsedMilliseconds,
        lessThan(Platform.isWindows ? 8000 : 1500),
      );
      // Twenty years of weeks, about ₮5,000 each.
      expect(l.plan!.each, inInclusiveRange(490000, 500000));
    });

    test('an amount set aside and then spent stays set aside', () {
      final goal = plan(
        coffee,
        PlanKind.byDate,
        30000000,
        due: DateTime(2026, 12, 31),
      );
      final d = ledger(
        plans: [goal],
        amounts: [
          put(coffee, oct.start, 10000000),
          put(coffee, nov.start, 10000000),
          put(coffee, dec.start, 10000000),
        ],
        rows: [move(DateTime(2026, 12, 20), checking, coffee, 30000000)],
      );
      // December's amount completes it.
      expect(of(d, dec).lines[coffee]!.plan!.done, isTrue);
      final jan = (start: DateTime(2027, 1, 1), end: DateTime(2027, 1, 31));
      final j = of(d, jan).lines[coffee]!;
      expect(j.plan!.done, isTrue);
      expect(j.toAssign, 0);
      // Bought early instead: the part doesn't jump.
      final early = ledger(
        plans: [goal],
        amounts: [put(coffee, oct.start, 10000000)],
        rows: [move(DateTime(2026, 10, 25), checking, coffee, 10000000)],
      );
      expect(of(early, nov).lines[coffee]!.plan!.each, 10000000);
    });

    test('not carried over is from the plan on: the past is left alone', () {
      // September's ₮100,000 stays; chosen in October, it empties from
      // October on.
      final d = ledger(
        plans: [plan(food, PlanKind.each, 90000000, rollover: false)],
        amounts: [put(food, sep.start, 10000000)],
        rows: [move(DateTime(2026, 10, 3), checking, food, 8000000)],
      );
      final o = of(d, oct);
      expect(o.lines[food]!.fromBefore, 10000000);
      expect(o.lines[food]!.left, 2000000);
      expect(o.lines[food]!.plan!.wentBack, 0);
      expect(o.notAssigned, -10000000);
      expect(of(d, nov).lines[food]!.plan!.wentBack, 2000000);
    });

    test('a bill is short by one bill at most, and a minus is made up', () {
      final bill = plan(
        xmas,
        PlanKind.byDate,
        12000000,
        due: DateTime(2026, 10, 20),
        every: 1,
      );
      // October's in; three months skipped and never paid: February asks
      // for February's only.
      var d = ledger(plans: [bill], amounts: [put(xmas, oct.start, 12000000)]);
      final feb = (start: DateTime(2027, 2, 1), end: DateTime(2027, 2, 28));
      final f = of(d, feb).lines[xmas]!;
      expect(f.plan!.planned, 12000000);
      expect(f.short, 0);
      // November's bill came to more than was saved: December makes up
      // the ₮30,000.
      d = ledger(
        plans: [bill],
        amounts: [
          put(xmas, oct.start, 12000000),
          put(xmas, nov.start, 12000000),
        ],
        rows: [
          move(DateTime(2026, 10, 20), checking, xmas, 12000000),
          move(DateTime(2026, 11, 20), checking, xmas, 15000000),
        ],
      );
      expect(of(d, dec).lines[xmas]!.plan!.planned, 15000000);
    });

    test('a: what was held beyond one bill counts toward the next', () {
      final d = ledger(
        plans: [
          plan(
            xmas,
            PlanKind.byDate,
            10000000,
            due: DateTime(2026, 10, 20),
            every: 1,
          ),
        ],
        amounts: [put(xmas, sep.start, 25000000)],
      );
      expect(of(d, oct).lines[xmas]!.plan!.planned, 0);
      expect(of(d, nov).lines[xmas]!.plan!.planned, 0);
      expect(of(d, dec).lines[xmas]!.plan!.planned, 5000000);
    });

    test('counted by what was assigned, not what is left', () {
      // A gift bought in April counts toward the birthday in August: the
      // money went where it was for, so nothing more is asked.
      final bill = plan(
        xmas,
        PlanKind.byDate,
        120000000,
        due: DateTime(2027, 3, 15),
      );
      final amounts = [
        put(xmas, oct.start, 20000000),
        put(xmas, nov.start, 20000000),
      ];
      var n = of(ledger(plans: [bill], amounts: amounts), nov).lines[xmas]!;
      expect(n.toAssign, 0);
      n = of(
        ledger(
          plans: [bill],
          amounts: amounts,
          rows: [move(DateTime(2026, 11, 3), checking, xmas, 30000000)],
        ),
        nov,
      ).lines[xmas]!;
      expect(n.toAssign, 0);
      expect(
        of(
          ledger(plans: [bill], amounts: amounts),
          dec,
        ).lines[xmas]!.plan!.each,
        20000000,
      );
    });

    test('what was bought for the last date isn\'t saved for the next', () {
      // Firewood, ₮1,200,000 by 06.01 every year, the plan made in November
      // as ₮900,000 of last season's was bought, and covered since.
      final wood = CategoryPlan(
        categoryId: xmas,
        kind: PlanKind.byDate,
        amount: 120000000,
        start: DateTime(2026, 11, 5),
        due: DateTime(2026, 6, 1),
        everyMonths: 12,
      );
      ({DateTime start, DateTime end}) month(int y, int m) =>
          (start: DateTime(y, m), end: DateTime(y, m + 1, 0));
      LedgerData wooded({
        List<TxnData> rows = const [],
        List<BudgetAmount> amounts = const [],
      }) => ledger(
        plans: [wood],
        rows: [move(DateTime(2026, 11, 7), checking, xmas, 90000000), ...rows],
        amounts: [put(xmas, nov.start, 90000000), ...amounts],
      );
      // Seven months to 06.01, and all of it still to save.
      var l = of(wooded(), month(2026, 12)).lines[xmas]!.plan!;
      expect(l.each, 17142900);
      expect(l.toward, 0);
      // December's part in: January asks the same again, nothing short.
      final kept = [put(xmas, dec.start, 17142900)];
      l = of(wooded(amounts: kept), month(2027, 1)).lines[xmas]!.plan!;
      expect(l.each, 17142900);
      expect(l.overdue, 0);
      expect(l.toward, 17142900);
      // Bought in January out of it: nearer 06.01 coming than the one gone
      // by, so it is bought early, and what was set aside still counts.
      l = of(
        wooded(
          amounts: kept,
          rows: [move(DateTime(2027, 1, 20), checking, xmas, 10000000)],
        ),
        month(2027, 2),
      ).lines[xmas]!.plan!;
      expect(l.toward, 17142900);
    });

    test('a later year: money held for the date gone by pays for it first', () {
      final wood = CategoryPlan(
        categoryId: xmas,
        kind: PlanKind.byDate,
        amount: 120000000,
        start: DateTime(2026, 5, 1),
        due: DateTime(2026, 10, 1),
        everyMonths: 12,
      );
      PlanLine dec0(int spent, int cover) => of(
        ledger(
          plans: [wood],
          rows: [move(DateTime(2026, 11, 7), checking, xmas, spent)],
          amounts: [
            put(xmas, DateTime(2026, 9), 120000000),
            put(xmas, nov.start, cover),
          ],
        ),
        dec,
      ).lines[xmas]!.plan!;
      // All of it out of what was held: the next starts from nothing, and
      // November's own ₮100,000 is toward it.
      expect(dec0(120000000, 10000000).toward, 10000000);
      // ₮300,000 past it, covered in November: none of that is saved.
      expect(dec0(150000000, 30000000).toward, 0);
      expect(dec0(150000000, 40000000).toward, 10000000);
    });

    test('a missed part spreads over the periods left', () {
      // СӨХ, ₮270,000 due 01.10, made in October: four parts of ₮67,500.
      final fee = plan(
        xmas,
        PlanKind.byDate,
        27000000,
        due: DateTime(2027, 1, 10),
      );
      var d = ledger(plans: [fee], amounts: [put(xmas, oct.start, 6750000)]);
      expect(of(d, oct).lines[xmas]!.plan!.each, 6750000);
      // November skipped: December asks for ₮101,250, half of what's
      // missing, and names November's part as short.
      final dc = of(d, dec).lines[xmas]!;
      expect(dc.plan!.each, 10125000);
      expect(dc.toAssign, 10125000);
      expect(dc.short, 6750000);
      // December's in: on track, and January asks for the rest, with
      // nothing short, since what was asked was put in.
      d = ledger(
        plans: [fee],
        amounts: [
          put(xmas, oct.start, 6750000),
          put(xmas, dec.start, 10125000),
        ],
      );
      expect(
        (of(d, dec).lines[xmas]!.toAssign, of(d, dec).lines[xmas]!.short),
        (0, 0),
      );
      final jan = (start: DateTime(2027, 1, 1), end: DateTime(2027, 1, 31));
      final j = of(d, jan).lines[xmas]!;
      expect((j.plan!.each, j.short), (10125000, 0));
    });

    test('any time with a cap: stops asking once it holds the cap', () {
      final repairs = plan(xmas, PlanKind.each, 10000000, upTo: 30000000);
      // ₮250,000 held: October asks only for the ₮50,000 of room left.
      var d = ledger(
        plans: [repairs],
        amounts: [put(xmas, sep.start, 25000000)],
      );
      var o = of(d, oct).lines[xmas]!;
      expect((o.plan!.planned, o.plan!.done), (5000000, false));
      // Holding the cap: nothing asked, and the line says so.
      d = ledger(plans: [repairs], amounts: [put(xmas, sep.start, 30000000)]);
      o = of(d, oct).lines[xmas]!;
      expect((o.plan!.planned, o.plan!.done, o.toAssign), (0, true, 0));
      // A repair in October: asked for again from November, in full.
      d = ledger(
        plans: [repairs],
        amounts: [put(xmas, sep.start, 30000000)],
        rows: [move(DateTime(2026, 10, 12), checking, xmas, 18000000)],
      );
      o = of(d, oct).lines[xmas]!;
      expect((o.plan!.planned, o.plan!.done), (0, false));
      expect(of(d, nov).lines[xmas]!.plan!.planned, 10000000);
      // The cap is only for a category that carries over.
      d = ledger(
        plans: [
          plan(xmas, PlanKind.each, 10000000, upTo: 30000000, rollover: false),
        ],
        amounts: [put(xmas, sep.start, 30000000)],
      );
      expect(of(d, oct).lines[xmas]!.plan!.planned, 10000000);
    });

    test('any time, just for one month: that month asks for its own amount, '
        'and the next goes back to the plan (#100)', () {
      // ₮900,000 a month, ₮1,200,000 just for December, January skipped.
      final jan = (start: DateTime(2027, 1, 1), end: DateTime(2027, 1, 31));
      final feb = (start: DateTime(2027, 2, 1), end: DateTime(2027, 2, 28));
      final groceries = plan(
        food,
        PlanKind.each,
        90000000,
        once: {dec.start: 120000000, jan.start: 0},
      );
      final d = ledger(plans: [groceries]);
      final n = of(d, nov).lines[food]!;
      expect(
        (n.plan!.each, n.toAssign, n.plan!.once),
        (90000000, 90000000, false),
      );
      final c = of(d, dec).lines[food]!;
      expect(
        (c.plan!.each, c.toAssign, c.plan!.once),
        (120000000, 120000000, true),
      );
      final j = of(d, jan).lines[food]!;
      expect((j.plan!.each, j.toAssign, j.plan!.once), (0, 0, true));
      expect(of(d, feb).lines[food]!.toAssign, 90000000);
      // A cap still holds: with ₮1,000,000 in it and room for ₮300,000,
      // December asks for no more than the room.
      final capped = ledger(
        plans: [
          plan(
            xmas,
            PlanKind.each,
            10000000,
            upTo: 130000000,
            once: {dec.start: 120000000},
          ),
        ],
        amounts: [put(xmas, sep.start, 100000000)],
      );
      expect(of(capped, dec).lines[xmas]!.plan!.planned, 30000000);
      // Seen by a pay (the 10th and 25th): December's amount is said as
      // December's, and the pay's share comes from it (budget review).
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.twiceMonthly,
        day1: 10,
        day2: 25,
        weekend: PayWeekend.keep,
        definesPeriod: true,
      );
      final byPay = ledger(pay: [pay], plans: [groceries]);
      final p = of(byPay, (
        start: DateTime(2026, 12, 10),
        end: DateTime(2026, 12, 24),
      )).lines[food]!.plan!;
      expect((p.once, p.onceFrom, p.each), (true, dec.start, 120000000));
      expect(p.planned, greaterThan(0));
      final skipped = of(byPay, (
        start: DateTime(2027, 1, 10),
        end: DateTime(2027, 1, 24),
      )).lines[food]!.plan!;
      expect((skipped.once, skipped.each, skipped.planned), (true, 0, 0));
    });

    test('a bill the bank took a day early counts on its date', () {
      // Water, ₮45,000 on the 1st, paid from the plan's own scheduled
      // row. December's is taken 11.30: still December's bill.
      final water = plan(
        xmas,
        PlanKind.byDate,
        4500000,
        due: DateTime(2026, 11, 1),
        every: 1,
      );
      final amounts = [
        put(xmas, oct.start, 2250000),
        put(xmas, nov.start, 2250000),
      ];
      final d = ledger(
        plans: [water],
        amounts: amounts,
        rows: [
          move(DateTime(2026, 11, 1), checking, xmas, 4500000, plan: xmas),
          move(DateTime(2026, 11, 30), checking, xmas, 4500000, plan: xmas),
        ],
      );
      expect(of(d, dec).lines[xmas]!.plan!.planned, 4500000);
      // A row the user entered by hand on 11.30 is November's spending,
      // and December makes up what it took.
      final byHand = ledger(
        plans: [water],
        amounts: amounts,
        rows: [
          move(DateTime(2026, 11, 1), checking, xmas, 4500000, plan: xmas),
          move(DateTime(2026, 11, 30), checking, xmas, 4500000),
        ],
      );
      expect(of(byHand, dec).lines[xmas]!.plan!.planned, 9000000);
      // The nearest date, either side; far before the first, not this
      // plan's bill at all.
      expect(
        Budget.billDate(water, DateTime(2026, 12, 3)),
        DateTime(2026, 12, 1),
      );
      expect(
        Budget.billDate(water, DateTime(2026, 10, 20)),
        DateTime(2026, 11, 1),
      );
      expect(Budget.billDate(water, DateTime(2026, 10, 10)), isNull);
    });

    test('every two weeks: the bills inside a month are all asked for', () {
      // A cleaner every second Friday from 10.09: twice in October.
      final cleaner = plan(
        xmas,
        PlanKind.byDate,
        6000000,
        due: DateTime(2026, 10, 9),
        everyDays: 14,
        start: DateTime(2026, 10, 1),
      );
      final o = of(ledger(plans: [cleaner]), oct).lines[xmas]!;
      expect(o.plan!.due, DateTime(2026, 10, 9));
      expect(o.plan!.planned, 12000000);
      expect(Budget.dueAfter(cleaner, 3), DateTime(2026, 11, 20));
    });

    test('on these dates: taxes four times a year, uneven gaps', () {
      final tax = plan(
        xmas,
        PlanKind.byDate,
        40000000,
        due: DateTime(2027, 1, 15),
        onDates: [(4, 15), (6, 15), (9, 15), (1, 15)],
      );
      expect(Budget.dueAfter(tax, 0), DateTime(2027, 1, 15));
      expect(Budget.dueAfter(tax, 1), DateTime(2027, 4, 15));
      expect(Budget.dueAfter(tax, 3), DateTime(2027, 9, 15));
      expect(Budget.dueAfter(tax, 4), DateTime(2028, 1, 15));
      // October to January: four parts of ₮100,000; then three to April.
      final d = ledger(plans: [tax]);
      expect(of(d, oct).lines[xmas]!.plan!.each, 10000000);
      final feb = (start: DateTime(2027, 2, 1), end: DateTime(2027, 2, 28));
      final f = of(d, feb).lines[xmas]!;
      expect((f.plan!.due, f.plan!.each), (DateTime(2027, 4, 15), 13333400));
    });

    test('twice a month: both bills asked for in the month', () {
      final loan = plan(
        xmas,
        PlanKind.byDate,
        10000000,
        due: DateTime(2026, 10, 1),
        monthDays: [1, 15],
      );
      expect(loan.repeats, isTrue);
      expect(
        [for (var n = 0; n < 7; n++) Budget.dueAfter(loan, n)],
        [
          DateTime(2026, 10, 1),
          DateTime(2026, 10, 15),
          DateTime(2026, 11, 1),
          DateTime(2026, 11, 15),
          DateTime(2026, 12, 1),
          DateTime(2026, 12, 15),
          // Over the year's end.
          DateTime(2027, 1, 1),
        ],
      );
      expect(
        of(ledger(plans: [loan]), oct).lines[xmas]!.plan!.planned,
        20000000,
      );
    });

    test('twice a month that starts next month: no bill before it, and '
        'October saves toward it as for a monthly bill (#356)', () {
      // Made on 10.20 with Starts 11.01: October has neither bill.
      final later = plan(
        xmas,
        PlanKind.byDate,
        10000000,
        start: today,
        due: DateTime(2026, 11, 1),
        monthDays: [1, 15],
      );
      expect(Budget.dueAfter(later, 0), DateTime(2026, 11, 1));
      final monthly = plan(
        xmas,
        PlanKind.byDate,
        10000000,
        start: today,
        due: DateTime(2026, 11, 1),
        every: 1,
      );
      // Not both of October's bills (₮200,000): a share toward 11.01's,
      // the same as a monthly bill on that date asks.
      expect(
        of(ledger(plans: [later]), oct).lines[xmas]!.plan!.planned,
        of(ledger(plans: [monthly]), oct).lines[xmas]!.plan!.planned,
      );
    });

    test('twice a month: from its first date, and through short months', () {
      // Made after the 1st: the 15th is the first.
      final fromThe15th = plan(
        xmas,
        PlanKind.byDate,
        10000000,
        due: DateTime(2026, 10, 15),
        monthDays: [1, 15],
      );
      expect(Budget.dueAfter(fromThe15th, 0), DateTime(2026, 10, 15));
      expect(Budget.dueAfter(fromThe15th, 1), DateTime(2026, 11, 1));
      // A day February doesn't have lands on its last.
      final to31st = plan(
        xmas,
        PlanKind.byDate,
        10000000,
        due: DateTime(2027, 2, 15),
        monthDays: [15, 31],
      );
      expect(
        [for (var n = 0; n < 4; n++) Budget.dueAfter(to31st, n)],
        [
          DateTime(2027, 2, 15),
          DateTime(2027, 2, 28),
          DateTime(2027, 3, 15),
          DateTime(2027, 3, 31),
        ],
      );
      // Both past it meet there: one bill that month, as with pay.
      final meeting = plan(
        xmas,
        PlanKind.byDate,
        10000000,
        due: DateTime(2027, 1, 30),
        monthDays: [30, 31],
      );
      expect(
        [for (var n = 0; n < 4; n++) Budget.dueAfter(meeting, n)],
        [
          DateTime(2027, 1, 30),
          DateTime(2027, 1, 31),
          DateTime(2027, 2, 28),
          DateTime(2027, 3, 30),
        ],
      );
    });

    test('twice a month: a weekend rule and an end', () {
      // 2026.11.01 is a Sunday; the 15th too.
      final loan = plan(
        xmas,
        PlanKind.byDate,
        10000000,
        due: DateTime(2026, 11, 1),
        monthDays: [1, 15],
        weekend: PayWeekend.before,
        endCount: 3,
      );
      expect(Budget.dueAfter(loan, 0), DateTime(2026, 10, 30));
      expect(Budget.dueAfter(loan, 1), DateTime(2026, 11, 13));
      expect(Budget.lastDue(loan), DateTime(2026, 12, 1));
    });

    test('twice a month: two a weekend rule brings together are one bill', () {
      // 2026.08.01 and 02 are a Saturday and a Sunday.
      final loan = plan(
        xmas,
        PlanKind.byDate,
        10000000,
        due: DateTime(2026, 8, 1),
        monthDays: [1, 2],
        weekend: PayWeekend.after,
      );
      expect(
        [for (var n = 0; n < 3; n++) Budget.dueAfter(loan, n)],
        [DateTime(2026, 8, 3), DateTime(2026, 9, 1), DateTime(2026, 9, 2)],
      );
    });

    test('twice a month: the row names the bill still to pay, and says paid '
        'when both are', () {
      final loan = plan(
        housing,
        PlanKind.byDate,
        10000000,
        due: DateTime(2026, 10, 1),
        monthDays: [1, 15],
      );
      TxnData paid(int day) => move(
        DateTime(2026, 10, day),
        checking,
        housing,
        10000000,
        plan: housing,
      );
      final one = of(
        ledger(plans: [loan], rows: [paid(1)]),
        oct,
      ).lines[housing]!;
      expect((one.plan!.due, one.paidOn), (DateTime(2026, 10, 15), null));
      expect(one.plan!.planned, 20000000);
      final both = of(
        ledger(plans: [loan], rows: [paid(1), paid(15)]),
        oct,
      ).lines[housing]!;
      expect(
        (both.plan!.due, both.paidOn),
        (DateTime(2026, 10, 15), DateTime(2026, 10, 15)),
      );
    });

    test('the bill before this period’s, with no payment in, is named '
        'until it is paid or skipped (#764)', () {
      final rent = plan(
        housing,
        PlanKind.byDate,
        10000000,
        due: DateTime(2026, 10, 20),
        every: 1,
      );
      final given = [put(housing, oct.start, 10000000)];
      // October's page is about October's bill: nothing before it.
      expect(
        of(
          ledger(plans: [rent], amounts: given),
          oct,
        ).lines[housing]!.plan!.unpaidBefore,
        isNull,
      );
      // November's saves for 11.20, and October's has no payment in: it's
      // named, and its money is still in the category.
      final waiting = of(
        ledger(plans: [rent], amounts: given),
        nov,
      ).lines[housing]!;
      expect(waiting.plan!.due, DateTime(2026, 11, 20));
      expect(waiting.plan!.unpaidBefore, DateTime(2026, 10, 20));
      expect(waiting.left, 10000000);
      // Its row entered: November's page is about November's alone.
      final paid = of(
        ledger(
          plans: [rent],
          amounts: given,
          rows: [
            move(
              DateTime(2026, 10, 22),
              checking,
              housing,
              10000000,
              plan: housing,
            ),
          ],
        ),
        nov,
      ).lines[housing]!;
      expect(paid.plan!.unpaidBefore, isNull);
    });

    group('rent due before payday that last month did not fund (#922)', () {
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100000000,
        rule: PayRule.monthly,
        day1: 25,
        weekend: PayWeekend.keep,
      );
      // Due 10.22 and 11.22, before the 25th: each is the month before's.
      final rent = plan(
        housing,
        PlanKind.byDate,
        50000000,
        due: DateTime(2026, 9, 22),
        every: 1,
        start: DateTime(2026, 9, 1),
      );
      EnvelopeLine line({
        List<BudgetAmount> amounts = const [],
        List<TxnData> rows = const [],
      }) => of(
        ledger(plans: [rent], pay: const [pay], amounts: amounts, rows: rows),
        oct,
      ).lines[housing]!;
      TxnData bill({bool scheduled = true}) => move(
        DateTime(2026, 10, 22),
        checking,
        housing,
        50000000,
        scheduled: scheduled,
        plan: housing,
      );

      test('it stays on the page until it is paid, and is asked for', () {
        final l = line(rows: [bill()]);
        expect(l.plan!.unpaidBefore, DateTime(2026, 10, 22));
        // Its own ₮500,000, and November's.
        expect((l.plan!.owed, l.plan!.planned), (50000000, 100000000));
        expect(l.plan!.bills, [
          (date: DateTime(2026, 10, 22), amount: 50000000),
          (date: DateTime(2026, 11, 22), amount: 50000000),
        ]);
        final d = ledger(plans: [rent], pay: const [pay], rows: [bill()]);
        expect(readyOf(d, of(d, oct), housing), (
          ready: 0,
          whole: 50000000,
          unpaid: DateTime(2026, 10, 22),
        ));
      });

      test('once it is paid, the next one is still asked for', () {
        final l = line(
          amounts: [put(housing, oct.start, 50000000)],
          rows: [bill(scheduled: false)],
        );
        expect(l.left, 0);
        expect(l.toAssign, 50000000);
      });

      test('money set aside for it before is not asked for again', () {
        final whole = [put(housing, DateTime(2026, 9, 1), 50000000)];
        expect(line(amounts: whole, rows: [bill()]).plan!.owed, 0);
        final part = [put(housing, DateTime(2026, 9, 1), 20000000)];
        expect(line(amounts: part, rows: [bill()]).plan!.owed, 30000000);
      });

      test('paid late, and the next paid too, neither is still to pay', () {
        final next = move(
          DateTime(2026, 10, 30),
          checking,
          housing,
          50000000,
          plan: housing,
        );
        final l = of(
          ledger(
            plans: [rent],
            pay: const [pay],
            rows: [bill(scheduled: false), next],
            prefs: {billPaidKey(next.id): '999;;;2026-11-22'},
          ),
          oct,
        ).lines[housing]!;
        expect((l.plan!.owed, l.plan!.billsLeft), (50000000, false));
        expect(l.plan!.due, DateTime(2026, 11, 22));
        expect(l.plan!.unpaidHere, isEmpty);
      });

      test('with no payment waiting, nothing old is asked for', () {
        expect(line().plan!.owed, 0);
      });
    });

    group('a payment not every month, late and paid for later (#922)', () {
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100000000,
        rule: PayRule.monthly,
        day1: 25,
        weekend: PayWeekend.keep,
      );
      // Every 3 months: 10.22 was September's to set aside, 1.22 is
      // December's.
      final school = plan(
        housing,
        PlanKind.byDate,
        60000000,
        due: DateTime(2026, 7, 22),
        every: 3,
        start: DateTime(2026, 7, 1),
      );
      TxnData bill({required bool scheduled, DateTime? on}) => move(
        on ?? DateTime(2026, 10, 22),
        checking,
        housing,
        60000000,
        scheduled: scheduled,
        plan: housing,
      );
      LedgerData d(int october, {required bool paid}) => ledger(
        plans: [school],
        pay: const [pay],
        amounts: [
          // The budget began in July.
          put(food, DateTime(2026, 7, 1), 100),
          put(housing, oct.start, october),
        ],
        rows: [bill(scheduled: !paid)],
      );
      test('what October gave is the late one’s first', () {
        final o = of(d(0, paid: true), oct).lines[housing]!.plan!;
        expect((o.owed, o.planned), (60000000, 80000000));
        // All of it assigned: November has the next one's part to find.
        final n = of(d(80000000, paid: true), nov).lines[housing]!.plan!;
        expect((n.owed, n.planned), (0, 20000000));
        // Half of the late one: the rest is still to find.
        final h = of(d(30000000, paid: true), nov).lines[housing]!.plan!;
        expect((h.owed, h.planned), (30000000, 60000000));
      });
    });

    test('a card’s late payment for what was counted when bought lacks '
        'nothing (#922)', () {
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100000000,
        rule: PayRule.monthly,
        day1: 25,
        weekend: PayWeekend.keep,
      );
      final d = ledger(
        plans: [
          plan(
            housing,
            PlanKind.byDate,
            30000000,
            due: DateTime(2026, 9, 22),
            every: 1,
            start: DateTime(2026, 9, 1),
          ),
        ],
        pay: const [pay],
        amounts: [put(food, DateTime(2026, 9, 1), 100)],
        prefs: {'${BudgetKeys.loanPrefix}$visa': '$housing'},
        rows: [
          // What it owed from before, paid in September.
          move(DateTime(2026, 9, 5), checking, visa, 86000000),
          move(DateTime(2026, 9, 6), visa, food, 90000000),
          move(DateTime(2026, 10, 22), checking, visa, 30000000, plan: housing),
        ],
      );
      final l = of(d, oct).lines[housing]!;
      expect((l.spent, l.plan!.owed), (0, 0));
    });

    test('adding the payday gap preserves money for the later paycheck', () {
      const pay = PaySchedule(
        id: 1,
        accountId: checking,
        categoryId: salary,
        amount: 210000000,
        rule: PayRule.monthly,
        day1: 25,
      );
      final day = nov.start;
      final period = budgetPeriod(day, null);
      final later = DateTime(2026, 11, 25);
      for (final held in [0, 1000000]) {
        final d = ledger(
          pay: const [pay],
          plans: [plan(food, PlanKind.each, 12000000)],
          amounts: [
            put(food, day, 9000000),
            if (held > 0) put(food, later, held),
          ],
          rows: [move(day, salary, checking, 210000000)],
        );
        final b = Budget.of(d, start: day, end: nov.end, today: day);
        final c = d.accounts[food]!;
        for (final add in [if (held == 0) -100000, 300000, 600000]) {
          final rows = budgetRows(
            d,
            b,
            c,
            period,
            9000000 + held + add,
            today: day,
          );
          expect(rows, [
            (date: day, amount: 9000000 + add),
            if (held > 0) (date: later, amount: held),
          ]);
        }
      }
    });

    test(
      'payday progress counts rollover and keeps ordinary spending funded',
      () {
        const pay = PaySchedule(
          id: 1,
          accountId: checking,
          categoryId: salary,
          amount: 210000000,
          rule: PayRule.monthly,
          day1: 25,
        );
        final day = nov.start;
        final period = budgetPeriod(day, null);
        bool funded(int carried, int spent, {int later = 0}) {
          final d = ledger(
            pay: const [pay],
            plans: [plan(food, PlanKind.each, 93000000, rollover: true)],
            amounts: [
              put(food, oct.start, carried),
              put(food, day, 70000000),
              if (later > 0) put(food, DateTime(2026, 11, 25), later),
            ],
            rows: [
              move(oct.start, salary, checking, 210000000),
              if (spent > 0) move(day, checking, food, spent),
            ],
          );
          final b = Budget.of(d, start: day, end: nov.end, today: day);
          final progress = paydayProgress(
            d,
            b,
            period,
            d.categories,
            [],
            today: day,
          )!;
          expect(progress.through, DateTime(2026, 11, 24));
          return progress.gaps.values.single == 0;
        }

        expect(funded(4400000, 0), isTrue);
        expect(funded(4400000, 12000000), isTrue);
        expect(funded(4400000, 75000000), isFalse);
        expect(funded(0, 0, later: 4400000), isFalse);
      },
    );

    test(
      'day-to-day funding stops before payday and credits existing assignments',
      () {
        final day = DateTime(2026, 10, 23);
        final period = budgetPeriod(day, null);
        const pay = PaySchedule(
          id: 1,
          accountId: checking,
          categoryId: salary,
          amount: 210000000,
          rule: PayRule.monthly,
          day1: 25,
        );
        for (final rollover in [true, false]) {
          final d = ledger(
            pay: const [pay],
            plans: [plan(food, PlanKind.each, 93000000, rollover: rollover)],
            amounts: [
              put(food, oct.start, 93000000),
              put(food, nov.start, 10000000),
              if (rollover) put(food, DateTime(2026, 11, 25), 18600000),
            ],
            rows: [
              move(day, salary, checking, rollover ? 180000000 : 161400000),
            ],
          );
          final shares = paydayShares(d, period, d.categories, today: day);
          final s = shares.single;
          expect(
            (s.span.start, s.span.end, s.assigned, s.target),
            (nov.start, DateTime(2026, 11, 24), 10000000, 74400000),
          );
          final b = Budget.of(d, start: oct.start, end: oct.end, today: day);
          expect(b.notAssigned, 58400000);
          expect(
            paydayProgress(
              d,
              b,
              period,
              d.categories,
              shares,
              today: day,
            )!.gaps.values.single,
            64400000,
          );
          var added = 0;
          final now = assignPlannedWithin(
            d,
            b,
            period,
            Currency.mnt,
            [food],
            today: day,
            ahead: shares,
            reserve: (share, amount) => added += amount,
          );
          expect(now, isEmpty);
          expect(added, 58400000);
          final funded = d.withAmounts([put(food, nov.start, added)]);
          expect(
            Budget.of(
              funded,
              start: oct.start,
              end: oct.end,
              today: day,
            ).notAssigned,
            0,
          );
          final next = Budget.of(
            funded,
            start: nov.start,
            end: nov.end,
            today: nov.start,
          ).lines[food]!;
          expect(next.assigned, rollover ? 87000000 : 68400000);
          expect(next.fromBefore, rollover ? 93000000 : 0);
        }
      },
    );

    test('Fill categories gives what this month needs before next month’s '
        'rent (#929)', () {
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100000000,
        rule: PayRule.monthly,
        day1: 25,
        weekend: PayWeekend.keep,
      );
      // October finds 10.05's and 11.05's.
      final rent = plan(
        housing,
        PlanKind.byDate,
        50000000,
        due: DateTime(2026, 10, 5),
        every: 1,
      );
      final groceries = plan(food, PlanKind.each, 30000000);
      LedgerData d({Map<String, String> prefs = const {}}) =>
          ledger(plans: [rent, groceries], pay: const [pay], prefs: prefs);
      final b = of(d(), oct);
      expect(b.lines[housing]!.plan!.planned, 100000000);
      expect(b.lines[housing]!.plan!.later, 50000000);
      Map<int, int> fill(int free, {Importance Function(int)? importance}) =>
          assignWithin(b, [housing, food], free, importance: importance);
      expect(fill(80000000), {housing: 50000000, food: 30000000});
      expect(fill(90000000), {housing: 60000000, food: 30000000});
      // What can wait still comes after all of what is a must.
      expect(
        fill(
          80000000,
          importance: (id) =>
              id == food ? Importance.canWait : Importance.mustHave,
        ),
        {housing: 80000000},
      );
    });

    test('Custom…: every 2 weeks on Mondays and Thursdays', () {
      // From Wednesday 09.16: that week's Thursday, then the week after
      // next's Monday and Thursday.
      final gym = plan(
        xmas,
        PlanKind.byDate,
        1000000,
        due: DateTime(2026, 9, 16),
        everyDays: 14,
        weekdays: [1, 4],
      );
      expect(
        [for (var n = 0; n < 5; n++) Budget.dueAfter(gym, n)],
        [
          DateTime(2026, 9, 17),
          DateTime(2026, 9, 28),
          DateTime(2026, 10, 1),
          DateTime(2026, 10, 12),
          DateTime(2026, 10, 15),
        ],
      );
    });

    test('Custom…: the second Tuesday, and the last Friday, of the month', () {
      // September's second Tuesday (09.08) is before 09.16: October's is
      // the first.
      final club = plan(
        xmas,
        PlanKind.byDate,
        1000000,
        due: DateTime(2026, 9, 16),
        every: 1,
        nth: 2,
        nthWeekday: 2,
      );
      expect(Budget.dueAfter(club, 0), DateTime(2026, 10, 13));
      expect(Budget.dueAfter(club, 1), DateTime(2026, 11, 10));
      // September's last Friday is 09.25, still ahead; October's is 10.30.
      final payroll = plan(
        xmas,
        PlanKind.byDate,
        1000000,
        due: DateTime(2026, 9, 16),
        every: 1,
        nth: -1,
        nthWeekday: 5,
      );
      expect(Budget.dueAfter(payroll, 0), DateTime(2026, 9, 25));
      expect(Budget.dueAfter(payroll, 1), DateTime(2026, 10, 30));
      expect(Budget.dueAfter(payroll, 2), DateTime(2026, 11, 27));
      // Every year on the last Friday of September.
      final yearly = plan(
        xmas,
        PlanKind.byDate,
        1000000,
        due: DateTime(2026, 9, 16),
        every: 12,
        nth: -1,
        nthWeekday: 5,
      );
      expect(Budget.dueAfter(yearly, 1), DateTime(2027, 9, 24));
    });

    test('Custom…: an ended plan asks for no bill past its end', () {
      // Every week from 10.07, twice: October holds two bills, not four.
      final twice = plan(
        xmas,
        PlanKind.byDate,
        1000000,
        due: DateTime(2026, 10, 7),
        everyDays: 7,
        endCount: 2,
        start: DateTime(2026, 10, 1),
      );
      final o = of(ledger(plans: [twice]), oct).lines[xmas]!.plan!;
      expect(o.planned, 2000000);
      expect(o.ended, isFalse);
    });

    test('Custom…: Ends after so many times, or on a date', () {
      final threeTimes = plan(
        xmas,
        PlanKind.byDate,
        1000000,
        due: DateTime(2026, 10, 15),
        every: 1,
        endCount: 3,
        start: DateTime(2026, 10, 1),
      );
      expect(Budget.lastDue(threeTimes), DateTime(2026, 12, 15));
      expect(Budget.over(threeTimes, DateTime(2026, 12, 15)), isFalse);
      expect(Budget.over(threeTimes, DateTime(2027, 1, 15)), isTrue);
      final untilJan = plan(
        xmas,
        PlanKind.byDate,
        1000000,
        due: DateTime(2026, 10, 15),
        every: 1,
        endDate: DateTime(2027, 1, 20),
        start: DateTime(2026, 10, 1),
      );
      expect(Budget.lastDue(untilJan), DateTime(2027, 1, 15));
      // Past the last bill the line asks for nothing and says it ended.
      final feb = (start: DateTime(2027, 2, 1), end: DateTime(2027, 2, 28));
      final f = of(ledger(plans: [untilJan]), feb).lines[xmas]!.plan!;
      expect(f.ended, isTrue);
      expect(f.planned, 0);
      expect(f.due, DateTime(2027, 1, 15));
      // Before it, the bills count as ever.
      final nov = (start: DateTime(2026, 11, 1), end: DateTime(2026, 11, 30));
      final n = of(ledger(plans: [untilJan]), nov).lines[xmas]!.plan!;
      expect(n.ended, isFalse);
      expect(n.due, DateTime(2026, 11, 15));
      // No end: it goes on.
      expect(
        Budget.lastDue(
          plan(xmas, PlanKind.byDate, 1, due: DateTime(2026, 10, 15), every: 1),
        ),
        isNull,
      );
    });

    test('every payday: the pay schedule’s dates, days after if asked', () {
      const pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.twiceMonthly,
        day1: 10,
        day2: 25,
        weekend: PayWeekend.keep,
        definesPeriod: true,
      );
      final loan = plan(
        xmas,
        PlanKind.byDate,
        15000000,
        payScheduleId: 1,
        start: DateTime(2026, 10, 1),
      );
      final d = ledger(pay: [pay], plans: [loan]);
      expect(Budget.dueAfter(loan, 0, pay: pay), DateTime(2026, 10, 10));
      expect(Budget.dueAfter(loan, 1, pay: pay), DateTime(2026, 10, 25));
      // By pay period, each period has one: the whole amount.
      final period = budgetPeriod(DateTime(2026, 10, 12), pay);
      final l = Budget.of(
        d,
        start: period.start,
        end: period.end,
        today: today,
      ).lines[xmas]!;
      expect(l.plan!.planned, 15000000);
      // Two days after payday.
      final later = plan(
        xmas,
        PlanKind.byDate,
        15000000,
        payScheduleId: 1,
        daysAfterPay: 2,
        start: DateTime(2026, 10, 1),
      );
      expect(Budget.dueAfter(later, 0, pay: pay), DateTime(2026, 10, 12));
      // The schedule gone, the plan has one date: the day it was made.
      expect(Budget.dueAfter(loan, 1), DateTime(2026, 10, 1));
    });

    test('a monthly amount seen by pay periods: a share by days, as about', () {
      // Paid every 2 weeks from 09.11: the periods 10.09–10.22 and
      // 10.23–11.05 (owner, 2026-10-05: Jeff and Jenny).
      final pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.everyWeeks,
        weeks: 2,
        anchor: DateTime(2026, 9, 11),
        weekend: PayWeekend.keep,
        definesPeriod: true,
      );
      // ₮600,000 a month for groceries: its own period is the month.
      final groceries = plan(
        food,
        PlanKind.each,
        60000000,
        start: DateTime(2026, 10, 1),
      );
      final p = budgetPeriod(DateTime(2026, 10, 12), pay);
      expect((p.start, p.end), (DateTime(2026, 10, 9), DateTime(2026, 10, 22)));
      Budget at(LedgerData d, ({DateTime start, DateTime end}) span) =>
          Budget.of(d, start: span.start, end: span.end, today: today);
      final pp = (start: p.start, end: p.end);
      // Nothing in yet: its own 14 of October's 31 days, as about. The 8
      // days before it, never filled, aren't asked again (owner,
      // 2026-11-15, #468: the next paycheck asks only its own share).
      var l = at(ledger(pay: [pay], plans: [groceries]), pp).lines[food]!;
      expect(l.plan!.approx, isTrue);
      expect(l.plan!.each, 60000000);
      expect(l.plan!.planned, 42590000 - 15490000);
      expect(l.toAssign, 27100000);
      // ₮300,000 already in for October, more than its first 8 days'
      // ₮154,900: what's ahead counts toward this share.
      l = at(
        ledger(
          pay: [pay],
          plans: [groceries],
          amounts: [put(food, DateTime(2026, 10, 1), 30000000)],
        ),
        pp,
      ).lines[food]!;
      expect(l.plan!.planned, 27100000 - (30000000 - 15490000));
      // The share put in; the next pay period takes what's left of
      // October (its last 9 days, all of them) and November's first 5 of
      // 30. So the shares add up to the month.
      final next = nextBudgetPeriod(p, pay);
      l = at(
        ledger(
          pay: [pay],
          plans: [groceries],
          amounts: [
            put(food, DateTime(2026, 10, 1), 30000000),
            put(food, p.start, 18270000),
          ],
        ),
        (start: next.start, end: next.end),
      ).lines[food]!;
      expect(l.plan!.planned, 11730000 + 10000000);
      // Seen by the month (the pay no longer the view): exact, and
      // nothing is about.
      final monthView = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.everyWeeks,
        weeks: 2,
        anchor: DateTime(2026, 9, 11),
        weekend: PayWeekend.keep,
      );
      l = at(
        ledger(
          pay: [monthView],
          plans: [groceries],
          amounts: [put(food, DateTime(2026, 10, 1), 30000000)],
        ),
        oct,
      ).lines[food]!;
      expect(l.plan!.approx, isFalse);
      expect(l.plan!.planned, 60000000);
      expect(l.toAssign, 30000000);
    });

    test('a paycheck asks its days of each month still running, never a '
        'month that has ended, nor more than a month (#468)', () {
      // Paid every 2 weeks from 10.30: 10.30–11.12, then 11.13–11.26.
      final pay = PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.everyWeeks,
        weeks: 2,
        anchor: DateTime(2026, 10, 30),
        weekend: PayWeekend.keep,
        definesPeriod: true,
      );
      final groceries = plan(
        food,
        PlanKind.each,
        60000000,
        start: DateTime(2026, 9, 1),
      );
      final first = budgetPeriod(DateTime(2026, 11, 5), pay);
      final second = nextBudgetPeriod(first, pay);
      expect(first.start, DateTime(2026, 10, 30));
      expect(second.start, DateTime(2026, 11, 13));
      EnvelopeLine at(BudgetSpan p, List<BudgetAmount> amounts) => Budget.of(
        ledger(pay: [pay], plans: [groceries], amounts: amounts),
        start: p.start,
        end: p.end,
        today: DateTime(2026, 11, 5),
      ).lines[food]!;
      // November filled on its 1st, October never: October has ended, so
      // its last two days ask nothing (the owner's paycheck asked
      // October's whole plan again); November's 12 of 30 days are well
      // covered.
      final filled = [put(food, DateTime(2026, 11, 1), 60000000)];
      var l = at(first, filled);
      expect(l.plan!.shares.first.amount, 0);
      expect(l.plan!.planned, 24000000);
      expect(l.toAssign, 0);
      // The next paycheck: what went in ahead covers its 14 days.
      l = at(second, filled);
      expect(l.plan!.planned, 0);
      expect(l.toAssign, 0);
      // Nothing assigned in the first: the second asks only its own share,
      // not the first's too (owner's pick).
      l = at(second, const []);
      expect(l.plan!.planned, 52000000 - 24000000);
      // Never more than a month's amount, whatever is missing.
      expect(l.plan!.planned, lessThanOrEqualTo(60000000));
    });

    group('a month kept by paycheck (#468, code review)', () {
      PaySchedule pay({bool view = false}) => PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 100,
        rule: PayRule.everyWeeks,
        weeks: 2,
        anchor: DateTime(2026, 10, 30),
        weekend: PayWeekend.keep,
        definesPeriod: view,
      );
      final dec = (
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 31),
        label: '',
      );

      test('stored with the rounding a paycheck asks by: no stray Assign', () {
        // ₮800,000 doesn't divide by December's days.
        final groceries = plan(
          food,
          PlanKind.each,
          80000000,
          start: DateTime(2026, 9, 1),
        );
        final rows = Budget.byPaychecks(
          span: dec,
          pay: pay(),
          amount: 80000000,
          currency: Currency.mnt,
        );
        expect(rows.map((r) => r.date), [
          DateTime(2026, 12, 1),
          DateTime(2026, 12, 11),
          DateTime(2026, 12, 25),
        ]);
        expect(rows.fold(0, (s, r) => s + r.amount), 80000000);
        final d = ledger(
          pay: [pay(view: true)],
          plans: [groceries],
          amounts: [
            for (final r in rows) put(food, r.date, r.amount),
            // November's, so the first paycheck asks only December's.
            put(food, DateTime(2026, 11, 1), 80000000),
          ],
        );
        for (final day in [
          DateTime(2026, 12, 5),
          DateTime(2026, 12, 15),
          DateTime(2026, 12, 28),
        ]) {
          final q = budgetPeriod(day, pay(view: true));
          final l = Budget.of(
            d,
            start: q.start,
            end: q.end,
            today: DateTime(2026, 11, 20),
          ).lines[food]!;
          for (final (i, x) in l.plan!.shares.indexed) {
            if (x.date.month == 12) {
              expect(l.plan!.held[i], x.amount, reason: '$day');
            }
          }
        }
      });

      test('a dollar share rounds to \$1, not \$100', () {
        expect(Budget.byDays(50000, 14, 31, Currency.usd), 22600);
        expect(Budget.byDays(50000000, 14, 31, Currency.mnt), 22590000);
      });

      test('an amount per pay seen by the month: an ended pay period asks '
          'what it was given, so the running one is still asked for', () {
        final groceries = plan(
          food,
          PlanKind.each,
          30000000,
          payScheduleId: 1,
          start: DateTime(2026, 10, 30),
        );
        final l = Budget.of(
          ledger(
            pay: [pay()],
            plans: [groceries],
            amounts: [put(food, DateTime(2026, 11, 1), 30000000)],
          ),
          start: DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30),
          today: DateTime(2026, 11, 20),
        ).lines[food]!;
        // 10.30–11.12 ended with its ₮300,000; 11.13–11.26 asks its
        // ₮300,000; 11.27–12.10 its 4 of 14 days.
        expect(l.plan!.planned, 30000000 + 30000000 + 8580000);
        expect(l.toAssign, 30000000 + 8580000);
      });

      test('spent past a paycheck\'s part while the month still covers it '
          'is ahead, not over; past the month, over (owner, 2026-11-16)', () {
        final groceries = plan(
          food,
          PlanKind.each,
          60000000,
          start: DateTime(2026, 9, 1),
        );
        final nov = (
          start: DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30),
          label: '',
        );
        PhoneCategory at(int spent) => snapshotOf(
          ledger(
            pay: [pay(view: true)],
            plans: [groceries],
            amounts: [
              for (final r in Budget.byPaychecks(
                span: nov,
                pay: pay(),
                amount: 60000000,
                currency: Currency.mnt,
              ))
                put(food, r.date, r.amount),
            ],
            rows: [move(DateTime(2026, 11, 2), checking, food, spent)],
          ),
          today: DateTime(2026, 11, 5),
          madeAt: DateTime(2026, 11, 5),
        ).categories.firstWhere((c) => c.id == '$food');
        // 10.30–11.12 holds 12 of November's 30 days, ₮240,000.
        var c = at(40000000);
        expect(c.leftMinor, 24000000 - 40000000);
        expect(c.overAt(c.leftMinor), isFalse);
        expect(c.coverMonth, 11);
        c = at(70000000);
        expect(c.leftMinor, lessThan(0));
        expect(c.overAt(c.leftMinor), isTrue);
      });

      test('a phone category carries Assigned and Spent, and Spent counts '
          'what waits (#528)', () {
        final groceries = plan(
          food,
          PlanKind.each,
          60000000,
          start: DateTime(2026, 9, 1),
        );
        final c = snapshotOf(
          ledger(
            plans: [groceries],
            amounts: [put(food, DateTime(2026, 11, 1), 60000000)],
            rows: [move(DateTime(2026, 11, 2), checking, food, 10000000)],
          ),
          today: DateTime(2026, 11, 5),
          madeAt: DateTime(2026, 11, 5),
        ).categories.firstWhere((c) => c.id == '$food');
        expect(c.assignedMinor, 60000000);
        expect(c.spentMinor, 10000000);
        expect(spentNow(c, const []), 10000000);
        expect(c.leftMinor, 50000000);
      });

      test('a deleted pay splits nothing', () {
        expect(
          splitScheduleOf(ledger(prefs: {BudgetKeys.splitBy: '1'})),
          isNull,
        );
        expect(splitScheduleOf(ledger(pay: [pay()]))?.id, 1);
      });
    });

    test(
      'an amount per pay period seen by the month: emptied at each payday',
      () {
        // ₮200,000 each 2-week pay period (09.25, 10.09, 10.23), not carried
        // over; the pay doesn't set the view.
        PaySchedule pay({bool view = false}) => PaySchedule(
          id: 1,
          categoryId: salary,
          accountId: checking,
          amount: 100,
          rule: PayRule.everyWeeks,
          weeks: 2,
          anchor: DateTime(2026, 9, 11),
          weekend: PayWeekend.keep,
          definesPeriod: view,
        );
        final groceries = plan(
          food,
          PlanKind.each,
          20000000,
          rollover: false,
          payScheduleId: 1,
          start: DateTime(2026, 9, 25),
        );
        LedgerData d({bool view = false}) => ledger(
          pay: [pay(view: view)],
          plans: [groceries],
          amounts: [
            put(food, DateTime(2026, 9, 25), 20000000),
            put(food, DateTime(2026, 10, 9), 20000000),
          ],
          rows: [
            move(DateTime(2026, 9, 30), checking, food, 5000000),
            move(DateTime(2026, 10, 12), checking, food, 8000000),
          ],
        );
        // October, by the month, today 10.20: it began with 09.25's
        // ₮150,000 left, which went back on 10.09. The 10.23 payday hasn't
        // come, so what 10.09's holds (less what was spent) is still Left,
        // as the top line counts it (both reviews, 2026-10-05).
        final o = of(d(), oct);
        final l = o.lines[food]!;
        expect(l.fromBefore, 15000000);
        expect(l.assigned, 20000000);
        expect(l.spent, 8000000);
        expect(l.left, 12000000);
        expect(l.plan!.wentBack, 15000000);
        expect(l.plan!.wentBackOn, DateTime(2026, 10, 9));
        // ₮130,000 spent and ₮120,000 held; the ₮1 pay still to come on
        // 10.23 isn't money yet.
        expect(o.notAssigned, -13000000 - 12000000);
        expect(o.pools.first.toCome, 100);
        // Its plan by the month: 10.09's ₮200,000 whole, 10.23's 9 of 14
        // days (to ₮100), and 09.25's already in before the month; each
        // own period's share dated where it meets the month.
        expect(l.plan!.approx, isTrue);
        expect(l.plan!.planned, 20000000 + 12860000);
        expect(l.plan!.shares, [
          (date: DateTime(2026, 10, 1), amount: 0),
          (date: DateTime(2026, 10, 9), amount: 20000000),
          (date: DateTime(2026, 10, 23), amount: 12860000),
        ]);
        // Assigning what's planned from the month view puts each period's
        // share in that period, so none of it is emptied at 10.09 (both
        // reviews, 2026-10-05: one row dated 10.01 was, and took the
        // 10.09 row with it).
        expect(
          Budget.spread(
            span: (start: oct.start, end: oct.end, label: ''),
            own: pay(),
            shares: l.plan!.shares,
            delta: l.plan!.planned,
          ),
          [
            (date: DateTime(2026, 10, 9), amount: 20000000),
            (date: DateTime(2026, 10, 23), amount: 12860000),
          ],
        );
        // Nothing planned (or more than the plan): by days, the rounding
        // on the last.
        expect(
          Budget.spread(
            span: (start: oct.start, end: oct.end, label: ''),
            own: pay(),
            shares: const [],
            delta: 3100000,
          ),
          [
            (date: DateTime(2026, 10, 1), amount: 800000),
            (date: DateTime(2026, 10, 9), amount: 1400000),
            (date: DateTime(2026, 10, 23), amount: 900000),
          ],
        );
        // Once both of October's paydays have come, the month ends at zero.
        final l2 = Budget.of(
          d(),
          start: oct.start,
          end: oct.end,
          today: DateTime(2026, 11, 1),
        ).lines[food]!;
        expect(l2.left, 0);
        expect(l2.plan!.wentBack, 27000000);
        expect(l2.plan!.wentBackOn, DateTime(2026, 10, 23));
        // By its own pay period (10.09–10.22): exact.
        final p = budgetPeriod(today, pay());
        final own = Budget.of(
          d(view: true),
          start: p.start,
          end: p.end,
          today: today,
        ).lines[food]!;
        expect(own.fromBefore, 0);
        expect(own.left, 12000000);
        expect(own.plan!.approx, isFalse);
        expect(own.plan!.planned, 20000000);
        expect(own.plan!.wentBack, 15000000);
      },
    );

    test('a plan moved off a stopped pay: to another pay, or to the month', () {
      final each = plan(food, PlanKind.each, 60000000, payScheduleId: 1);
      expect(each.movedToPay(2, nextPayday: today).payScheduleId, 2);
      expect(each.movedToPay(null, nextPayday: today).payScheduleId, isNull);
      // A bill 2 days after every payday: another pay's paydays, or
      // monthly from the stopped pay's next payday plus those days.
      final bill = plan(
        xmas,
        PlanKind.byDate,
        15000000,
        payScheduleId: 1,
        daysAfterPay: 2,
        start: DateTime(2026, 10, 1),
      );
      expect(bill.movedToPay(2, nextPayday: today).payScheduleId, 2);
      expect(bill.movedToPay(2, nextPayday: today).daysAfterPay, 2);
      final monthly = bill.movedToPay(null, nextPayday: DateTime(2026, 10, 23));
      expect(monthly.payScheduleId, isNull);
      expect(monthly.due, DateTime(2026, 10, 25));
      expect(monthly.everyMonths, 1);
      expect(monthly.daysAfterPay, 0);
      expect(monthly.amount, 15000000);
      // A bill on a date of its own has no pay to move.
      final dated = plan(xmas, PlanKind.byDate, 1, due: DateTime(2026, 11, 1));
      expect(dated.movedToPay(2, nextPayday: today).payScheduleId, isNull);
    });

    test('a weekend rule moves a bill off Saturday and Sunday', () {
      // 2026.10.10 is a Saturday.
      final before = plan(
        xmas,
        PlanKind.byDate,
        100,
        due: DateTime(2026, 10, 10),
        every: 1,
        weekend: PayWeekend.before,
      );
      expect(Budget.dueAfter(before, 0), DateTime(2026, 10, 9));
      final after = plan(
        xmas,
        PlanKind.byDate,
        100,
        due: DateTime(2026, 10, 10),
        every: 1,
        weekend: PayWeekend.after,
      );
      expect(Budget.dueAfter(after, 0), DateTime(2026, 10, 12));
      // November 10th is a Tuesday: untouched either way.
      expect(Budget.dueAfter(before, 1), DateTime(2026, 11, 10));
    });

    test('every three years', () {
      final cert = plan(
        xmas,
        PlanKind.byDate,
        36000000,
        due: DateTime(2027, 4, 1),
        every: 36,
      );
      // October to April: seven parts.
      final d = ledger(plans: [cert]);
      expect(of(d, oct).lines[xmas]!.plan!.each, 5142900);
      final may = (start: DateTime(2027, 5, 1), end: DateTime(2027, 5, 31));
      final m = of(d, may).lines[xmas]!;
      expect(m.plan!.due, DateTime(2030, 4, 1));
      expect(m.plan!.each, 1000000);
    });

    test('the budget’s start moved on: a bill counts from there', () {
      // Made on 09.20, then "start the budget on 10.01 instead".
      final d = ledger(
        prefs: {BudgetKeys.began: '2026-10-01'},
        plans: [
          plan(
            xmas,
            PlanKind.byDate,
            200000000,
            due: DateTime(2027, 1, 15),
            start: DateTime(2026, 9, 20),
          ),
        ],
        amounts: [put(xmas, oct.start, 50000000)],
      );
      // October to January: four parts of ₮500,000, none short.
      final o = of(d, oct).lines[xmas]!;
      expect(o.plan!.each, 50000000);
      expect((o.toAssign, o.short), (0, 0));
    });
  });

  group('a bill\'s line', () {
    test('has no ring, and says the day this period\'s bill was paid', () {
      // Rent on the 1st, from September on.
      final rent = CategoryPlan(
        categoryId: housing,
        kind: PlanKind.byDate,
        amount: 180000000,
        start: DateTime(2026, 9, 1),
        due: DateTime(2026, 9, 1),
        everyMonths: 1,
        rollover: true,
      );
      final d = ledger(
        plans: [rent],
        amounts: [put(housing, oct.start, 180000000)],
        rows: [
          move(
            DateTime(2026, 10, 1),
            checking,
            housing,
            180000000,
            plan: housing,
          ),
        ],
      );
      final o = of(d, oct).lines[housing]!;
      expect(o.paidOn, DateTime(2026, 10, 1));
      // Nothing tied to the bill in November yet.
      expect(of(d, nov).lines[housing]!.paidOn, isNull);
      // A row in the category not tied to the bill says nothing.
      final loose = ledger(
        plans: [rent],
        rows: [move(DateTime(2026, 10, 1), checking, housing, 180000000)],
      );
      expect(of(loose, oct).lines[housing]!.paidOn, isNull);
      // Rent for 11.01 paid on 10.30 is November's, as its spending is
      // counted: November's line says paid 10.30, October's still 10.01.
      final early = ledger(
        plans: [rent],
        rows: [
          move(
            DateTime(2026, 10, 1),
            checking,
            housing,
            180000000,
            plan: housing,
          ),
          move(
            DateTime(2026, 10, 30),
            checking,
            housing,
            180000000,
            plan: housing,
          ),
        ],
      );
      expect(of(early, oct).lines[housing]!.paidOn, DateTime(2026, 10, 1));
      expect(of(early, nov).lines[housing]!.paidOn, DateTime(2026, 10, 30));
      // And a bill paid a day late: on the bill's month, not the row's.
      final late = ledger(
        plans: [rent],
        rows: [
          move(
            DateTime(2026, 11, 2),
            checking,
            housing,
            180000000,
            plan: housing,
          ),
        ],
      );
      expect(of(late, oct).lines[housing]!.paidOn, isNull);
      expect(of(late, nov).lines[housing]!.paidOn, DateTime(2026, 11, 2));
      // Two payments of one: the later day.
      final twice = ledger(
        plans: [rent],
        rows: [
          move(
            DateTime(2026, 10, 1),
            checking,
            housing,
            180000000,
            plan: housing,
          ),
          move(
            DateTime(2026, 10, 3),
            checking,
            housing,
            180000000,
            plan: housing,
          ),
        ],
      );
      expect(of(twice, oct).lines[housing]!.paidOn, DateTime(2026, 10, 3));
    });
  });

  group('currencies and accounts', () {
    const insurance = 40, savings = 41;
    final usd = acct(
      insurance,
      'Car insurance',
      AccountType.expense,
      currency: Currency.usd,
    );

    test('a dollar category draws on the dollar accounts', () {
      final d = ledger(
        more: [usd],
        amounts: [
          put(insurance, oct.start, 12000),
          put(food, oct.start, 90000000),
        ],
        rows: [
          move(
            DateTime(2026, 10, 9),
            dollars,
            insurance,
            9000,
            currency: Currency.usd,
          ),
        ],
      );
      final o = of(d, oct);
      final l = o.lines[insurance]!;
      expect(l.currency, Currency.usd);
      expect((l.assigned, l.spent, l.left), (12000, 9000, 3000));
      // Two pools, never added together: in dollars, $120 given out with
      // no dollar income.
      expect(o.pools.map((p) => p.currency), [Currency.mnt, Currency.usd]);
      expect(o.pools[1].notAssigned, -12000);
      expect(o.notAssigned, -90000000);
    });

    test('a row in the other currency is named, not counted', () {
      final d = ledger(
        more: [usd],
        amounts: [put(insurance, oct.start, 12000)],
        rows: [move(DateTime(2026, 10, 9), checking, insurance, 30000000)],
      );
      final l = of(d, oct).lines[insurance]!;
      expect((l.spent, l.left), (0, 12000));
      expect(
        (l.otherRows, l.otherAmount, l.otherCurrency),
        (1, 30000000, Currency.mnt),
      );
      // Nothing of the kind on a line in its own currency.
      expect(of(d, oct).lines[food]!.otherRows, 0);
    });

    test('with only tugrik there is one pool', () {
      final o = of(
        LedgerData(
          accounts: [
            acct(checking, 'Checking', AccountType.asset),
            acct(food, 'Groceries', AccountType.expense),
          ],
          txns: const [],
        ),
        oct,
      );
      expect(o.pools.single.currency, Currency.mnt);
    });

    test('any account in its currency may pay it: counted, nothing said', () {
      // Paid from Savings, and paid from checking and the card too.
      final d = ledger(
        more: [acct(savings, 'Savings', AccountType.asset)],
        paidFrom: {food: savings},
        amounts: [put(food, oct.start, 90000000)],
        rows: [
          move(DateTime(2026, 8, 1), opening, savings, 100000000),
          move(DateTime(2026, 10, 3), checking, food, 10000000),
          move(DateTime(2026, 10, 4), visa, food, 5000000),
        ],
      );
      final l = of(d, oct).lines[food]!;
      expect(l.spent, 15000000);
    });

    test('dollars assigned first don\'t start the tugrik budget', () {
      // Only Car insurance's $120 is assigned, in October: its own start.
      final d = ledger(
        more: [usd],
        amounts: [put(insurance, oct.start, 12000)],
        prefs: {BudgetKeys.beganIn(Currency.usd): '2026-10-01'},
        rows: [move(DateTime(2026, 10, 3), checking, food, 27665050)],
      );
      final o = of(d, oct);
      // Tugrik hasn't begun: Groceries' spending counts against nothing.
      expect(o.began, isNull);
      expect(o.lines[food]!.left, 0);
      expect(o.lines[food]!.spent, 27665050);
      expect(o.lines[insurance]!.left, 12000);
    });

    test('changed to dollars, it counts from that period on', () {
      final rows = [
        move(
          DateTime(2026, 9, 9),
          dollars,
          insurance,
          60000,
          currency: Currency.usd,
        ),
        move(
          DateTime(2026, 10, 9),
          dollars,
          insurance,
          9000,
          currency: Currency.usd,
        ),
      ];
      final amounts = [put(food, DateTime(2026, 9, 1), 90000000)];
      // A ledger from before each currency had its own day: the budget's
      // counts for dollars too.
      const began = {BudgetKeys.began: '2026-09-01'};
      // Without a day of its own, September's $600 would count.
      expect(
        of(
          ledger(more: [usd], amounts: amounts, rows: rows, prefs: began),
          oct,
        ).lines[insurance]!.left,
        -69000,
      );
      final o = of(
        ledger(
          more: [usd],
          amounts: amounts,
          rows: rows,
          prefs: {...began, '${BudgetKeys.fromPrefix}$insurance': '2026-10-01'},
        ),
        oct,
      );
      expect(o.lines[insurance]!.left, -9000);
      // The $90 was spent with nothing behind it: it comes off, and is
      // said. September's $600, from before the category counts, went
      // out too: no category holds it, and October starts $600 short.
      expect(o.pools[1].overspent, 9000);
      expect(o.pools[1].fromBefore, -60000);
      expect(o.pools[1].notAssigned, -69000);
    });

    test('a row in the other currency stays named until it is fixed', () {
      final d = ledger(
        more: [usd],
        amounts: [put(insurance, oct.start, 12000)],
        rows: [move(DateTime(2026, 10, 9), checking, insurance, 30000000)],
      );
      expect(of(d, nov).lines[insurance]!.otherRows, 1);
    });

    test('money in still in Not categorized is said, not counted (#182)', () {
      final d = ledger(
        rows: [
          move(DateTime(2026, 10, 10), waiting, checking, 250000000),
          move(DateTime(2026, 10, 12), salary, checking, 100000000),
          // Money out of it isn't money in.
          move(DateTime(2026, 10, 13), checking, waiting, 500000),
        ],
      );
      final o = of(d, oct);
      expect(o.cameInUncategorized, {Currency.mnt: 250000000});
      expect(o.cameIn[salary], {Currency.mnt: 100000000});
      expect(of(d, nov).cameInUncategorized, isEmpty);
    });

    test('money moved between own accounts, or paid to a card, is not said to '
        'be income (#928)', () {
      const savings = 40;
      final d = ledger(
        more: [acct(savings, 'Savings', AccountType.asset)],
        rows: [
          // From Savings, each side by its own bank file.
          move(DateTime(2026, 10, 10), waiting, checking, 30000000),
          move(DateTime(2026, 10, 9), savings, waiting, 30000000),
          // A payment the card's file has.
          move(DateTime(2026, 10, 11), waiting, visa, 20000000),
          // A gift, with nothing gone from another account for it.
          move(DateTime(2026, 10, 12), waiting, checking, 5000000),
        ],
      );
      expect(of(d, oct).cameInUncategorized, {Currency.mnt: 5000000});
    });

    test('pay in dollars came in, in dollars', () {
      final d = ledger(
        rows: [
          move(
            DateTime(2026, 10, 10),
            salary,
            dollars,
            300000,
            currency: Currency.usd,
          ),
        ],
      );
      expect(of(d, oct).cameIn[salary], {Currency.usd: 300000});
    });
  });

  group('database', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('setting an amount replaces it, undo puts it back', () async {
      final food = await db.createCategory('Groceries');
      await db.setBudgetAmount(food, oct.start, oct.end, 90000000);
      final before = await db.setBudgetAmount(
        food,
        oct.start,
        oct.end,
        95000000,
      );
      expect(before.single.amount, 90000000);
      var d = await db.loadLedger();
      expect(d.budgetAmounts.single.amount, 95000000);
      await db.restoreBudgetAmounts(food, oct.start, oct.end, before);
      d = await db.loadLedger();
      expect(d.budgetAmounts.single.amount, 90000000);
      // Zero clears it.
      await db.setBudgetAmount(food, oct.start, oct.end, 0);
      expect((await db.loadLedger()).budgetAmounts, isEmpty);
    });

    test('an amount anywhere in the period is replaced or cleared', () async {
      final food = await db.createCategory('Groceries');
      // Assigned by month, then viewed by a pay period 09.25–10.09.
      await db.setBudgetAmount(food, oct.start, oct.end, 50000000);
      final p = (start: DateTime(2026, 9, 25), end: DateTime(2026, 10, 9));
      final before = await db.setBudgetAmount(food, p.start, p.end, 30000000);
      var d = await db.loadLedger();
      expect(d.budgetAmounts.single.amount, 30000000);
      expect(d.budgetAmounts.single.date, p.start);
      // Undo puts the old one back on its own day.
      await db.restoreBudgetAmounts(food, p.start, p.end, before);
      d = await db.loadLedger();
      expect(d.budgetAmounts.single.date, oct.start);
      await db.setBudgetAmount(food, p.start, p.end, 0);
      expect((await db.loadLedger()).budgetAmounts, isEmpty);
    });

    test(
      'starting next period moves the amounts, undo moves them back',
      () async {
        final food = await db.createCategory('Groceries');
        await db.setBudgetAmount(food, oct.start, oct.end, 50000000);
        final moved = await db.moveBudgetAmounts(oct.start, oct.end, nov.start);
        expect((await db.loadLedger()).budgetAmounts.single.date, nov.start);
        await db.unmoveBudgetAmounts(moved);
        expect((await db.loadLedger()).budgetAmounts.single.date, oct.start);
      },
    );

    test('a plan is kept, replaced and taken away', () async {
      final food = await db.createCategory('Groceries');
      final plan = CategoryPlan(
        categoryId: food,
        kind: PlanKind.byDate,
        amount: 120000000,
        start: DateTime(2026, 10, 5),
        due: DateTime(2027, 3, 15),
        everyMonths: 12,
      );
      expect(await db.setCategoryPlan(food, plan), isNull);
      expect((await db.loadLedger()).plans[food], plan);
      final other = CategoryPlan(
        categoryId: food,
        kind: PlanKind.each,
        amount: 90000000,
        start: DateTime(2026, 10, 6),
        rollover: false,
      );
      expect(await db.setCategoryPlan(food, other), plan);
      expect((await db.loadLedger()).plans[food], other);
      expect(await db.setCategoryPlan(food, null), other);
      expect((await db.loadLedger()).plans, isEmpty);
      // A new ledger clears them, and the category can go afterwards.
      await db.setCategoryPlan(food, plan);
      await db.startNewLedger(today, keepCategories: false);
      expect((await db.loadLedger()).plans, isEmpty);
    });

    test(
      'a card’s payment bill is scheduled as a transfer to the card',
      () async {
        final payment = await db.createCategory('Visa payment');
        final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
        final card = await db.addAccount(
          name: 'Visa',
          type: AccountType.liability,
        );
        await db.setPreference('${BudgetKeys.loanPrefix}$card', '$payment');
        await db.setCategoryPlan(
          payment,
          CategoryPlan(
            categoryId: payment,
            kind: PlanKind.byDate,
            amount: 64020000,
            start: today,
            due: DateTime(2027, 1, 10),
            everyMonths: 1,
            paidFrom: bank,
          ),
        );
        await db.ensurePlanBills(today);
        final bill = (await db.loadLedger()).txns.singleWhere(
          (x) => x.planCategoryId == payment && x.scheduled,
        );
        expect(
          {for (final e in bill.entries) e.accountId: e.amount},
          {bank: -64020000, card: 64020000},
        );
      },
    );

    group('a bill typed for a day gone by (#342)', () {
      late int fee, bank;
      final due = DateTime(today.year, today.month, today.day - 1);
      final next = DateTime(due.year, due.month + 1, due.day);
      CategoryPlan plan({
        DateTime? first,
        int amount = 4000000,
        int? every = 1,
        DateTime? start,
      }) => CategoryPlan(
        categoryId: fee,
        kind: PlanKind.byDate,
        amount: amount,
        start: start ?? today,
        due: first ?? due,
        everyMonths: every,
        paidFrom: bank,
      );
      Future<List<TxnData>> bills() async =>
          (await db.loadLedger()).txns
              .where((x) => x.planCategoryId == fee)
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      Future<List<DateTime>> dates() async => [
        for (final x in await bills()) x.date,
      ];

      setUp(() async {
        fee = await db.createCategory('Utilities');
        bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
      });

      test('is scheduled there, with the next beside it, once', () async {
        final change = await db.changeCategoryPlan(fee, plan(), today);
        expect(await dates(), [due, next]);
        expect(change.made, hasLength(2));
        // Later sweeps add nothing.
        expect(await db.ensurePlanBills(today), isEmpty);
        // Undo takes both away; redo brings both back.
        await db.undoPlanChange(fee, change);
        expect(await dates(), isEmpty);
        await db.redoPlanChange(fee, plan(), change);
        expect(await dates(), [due, next]);
      });

      test(
        'twice a month: every day gone by this month has its bill',
        () async {
          final twice = CategoryPlan(
            categoryId: fee,
            kind: PlanKind.byDate,
            amount: 5000000,
            start: today,
            due: DateTime(today.year, today.month, 1),
            monthDays: [1, today.day - 1],
            paidFrom: bank,
          );
          final change = await db.changeCategoryPlan(fee, twice, today);
          expect(await dates(), [
            DateTime(today.year, today.month, 1),
            DateTime(today.year, today.month, today.day - 1),
            DateTime(today.year, today.month + 1, 1),
          ]);
          await db.undoPlanChange(fee, change);
          expect(await dates(), isEmpty);
          await db.redoPlanChange(fee, twice, change);
          expect(await dates(), hasLength(3));
        },
      );

      test('paid ahead in the same month, both bills are still asked for; '
          'a bill that won\'t come isn\'t', () async {
        final first = DateTime(today.year, today.month, 1);
        final twice = CategoryPlan(
          categoryId: fee,
          kind: PlanKind.byDate,
          amount: 50000000,
          start: first,
          due: first,
          monthDays: const [1, 15],
          paidFrom: bank,
        );
        await db.changeCategoryPlan(fee, twice, today);
        final month = (
          start: first,
          end: DateTime(today.year, today.month + 1, 0),
        );
        final nextMonth = (
          start: DateTime(today.year, today.month + 1, 1),
          end: DateTime(today.year, today.month + 2, 0),
        );
        EnvelopeLine line(LedgerData d, ({DateTime start, DateTime end}) p) =>
            of(d, p).lines[fee]!;
        final bill = (await bills()).first;
        expect(line(await db.loadLedger(), month).plan!.planned, 100000000);

        // ₮1,000,000 in one payment, taken as both.
        final row = await db.postSimple(
          date: first,
          today: today,
          payee: 'School',
          accountId: bank,
          counterAccountId: fee,
          amount: -100000000,
        );
        final paid = await db.payBill(
          billId: bill.id,
          billAccountId: bank,
          foundId: row,
          today: today,
          planCategoryId: fee,
          bills: 2,
        );
        expect(paid.skipped, hasLength(1));
        var data = await db.loadLedger();
        final both = line(data, month);
        expect(both.plan!.planned, 100000000);
        // And the line says it's paid, with nothing still to pay.
        expect(both.plan!.billsLeft, isFalse);
        expect(both.paidOn, first);
        // Assigned what it asked, the next month is an ordinary one.
        await db.setBudgetAmount(fee, month.start, month.end, 100000000);
        data = await db.loadLedger();
        expect(line(data, month).left, 0);
        expect(line(data, nextMonth).plan!.planned, 100000000);

        // "No payment this time" on a: that one isn't asked for.
        final ledger = await db.loadLedger();
        expect(Budget.skippedBills(ledger, twice), {
          DateTime(today.year, today.month, 15),
        });
        await db.setPreference(
          billSkippedKey(999),
          '$fee;${dateKey(DateTime(today.year, today.month + 1, 15))}',
        );
        expect(line(await db.loadLedger(), nextMonth).plan!.planned, 50000000);
      });

      test('a row in Not categorized that paid it is filed under it, and '
          'undo puts it back (#558)', () async {
        final none = await db.createCategory('Not categorized');
        await db.changeCategoryPlan(fee, plan(), today);
        final bill = (await bills()).first;
        final row = await db.postSimple(
          date: due.add(const Duration(days: 4)),
          today: today,
          payee: 'POS Purchase',
          accountId: bank,
          counterAccountId: none,
          amount: -4000000,
        );
        Future<int> categoryOf() async => (await db.loadLedger()).txns
            .singleWhere((x) => x.id == row)
            .entries
            .singleWhere((e) => e.accountId != bank)
            .accountId;
        final paid = await db.payBill(
          billId: bill.id,
          billAccountId: bank,
          foundId: row,
          today: today,
          planCategoryId: fee,
          file: (accountId: bank, from: none),
        );
        expect(paid.filed, {row: none});
        expect(await categoryOf(), fee);
        // The payment is gone; the row is tied to the plan in its place.
        expect(await dates(), [due.add(const Duration(days: 4)), next]);
        await db.restoreCategories(paid.filed, bank);
        expect(await categoryOf(), none);
      });

      test('replaces the bill the old date had scheduled', () async {
        await db.changeCategoryPlan(fee, plan(first: next), today);
        expect(await dates(), [next]);
        await db.changeCategoryPlan(fee, plan(), today);
        expect(await dates(), [due, next]);
      });

      test('a new amount keeps the overdue bill, at the amount', () async {
        await db.changeCategoryPlan(fee, plan(), today);
        await db.changeCategoryPlan(fee, plan(amount: 5000000), today);
        expect(await dates(), [due, next]);
        final bill = (await bills()).first;
        expect(
          bill.entries.singleWhere((e) => e.accountId == bank).amount,
          -5000000,
        );
        // Once only: it would otherwise go altogether.
        await db.changeCategoryPlan(fee, null, today);
        await db.changeCategoryPlan(fee, plan(every: null), today);
        expect(await dates(), [due]);
        await db.changeCategoryPlan(
          fee,
          plan(every: null, amount: 6000000),
          today,
        );
        expect(await dates(), [due]);
      });

      test('deleted or confirmed, it does not come back', () async {
        await db.changeCategoryPlan(fee, plan(every: null), today);
        final bill = (await bills()).single;
        // Paid a day before its date.
        final paid = DateTime(due.year, due.month, due.day - 1);
        await db.editTransaction(
          transactionId: bill.id,
          accountId: bank,
          date: paid,
          today: today,
          confirm: true,
        );
        expect(await db.ensurePlanBills(today), isEmpty);
        expect((await bills()).single.date, paid);
        expect((await bills()).single.scheduled, isFalse);
      });

      test('paid early, a date moved onto it isn\'t a second bill', () async {
        final ahead = DateTime(today.year, today.month, today.day + 3);
        await db.changeCategoryPlan(fee, plan(first: ahead), today);
        final bill = (await bills()).single;
        await db.editTransaction(
          transactionId: bill.id,
          accountId: bank,
          date: DateTime(today.year, today.month, today.day - 4),
          today: today,
          confirm: true,
        );
        await db.changeCategoryPlan(fee, plan(), today);
        expect(
          (await bills()).where((x) => x.scheduled && x.date == due),
          isEmpty,
        );
      });

      test('a date only kept schedules nothing from before', () async {
        // An old plan, its date long gone, given a new amount or an account.
        final old = DateTime(today.year, today.month - 3, 10);
        await db.setCategoryPlan(fee, plan(first: old, start: old));
        await db.changeCategoryPlan(
          fee,
          plan(first: old, amount: 5000000),
          today,
        );
        final d = await dates();
        expect(d, hasLength(1));
        expect(d.single.isBefore(today), isFalse);
      });

      test('a date past the plan\'s end schedules nothing', () async {
        final ended = CategoryPlan(
          categoryId: fee,
          kind: PlanKind.byDate,
          amount: 4000000,
          start: today,
          due: due,
          everyMonths: 1,
          endDate: DateTime(due.year, due.month, due.day - 1),
          paidFrom: bank,
        );
        await db.changeCategoryPlan(fee, ended, today);
        expect(await dates(), isEmpty);
      });
    });

    test(
      'a dated plan paid from an account keeps its bill scheduled',
      () async {
        final fee = await db.createCategory('СӨХ');
        final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
        CategoryPlan plan({int amount = 27000000, bool paid = true}) =>
            CategoryPlan(
              categoryId: fee,
              kind: PlanKind.byDate,
              amount: amount,
              start: today,
              due: DateTime(2027, 1, 10),
              everyMonths: 3,
              paidFrom: paid ? bank : null,
            );
        Future<List<TxnData>> coming() async => (await db.loadLedger()).txns
            .where((x) => x.planCategoryId == fee && x.scheduled)
            .toList();
        await db.setCategoryPlan(fee, plan());
        expect(await db.ensurePlanBills(today), hasLength(1));
        var bill = (await coming()).single;
        expect(bill.date, DateTime(2027, 1, 10));
        expect(
          bill.entries.singleWhere((e) => e.accountId == bank).amount,
          -27000000,
        );
        // Named by its category in the register.
        final d = await db.loadLedger();
        expect(d.registerFor(bank).scheduled.single.payee, 'СӨХ');
        // Asked again, nothing more. Confirmed early, the next is scheduled.
        expect(await db.ensurePlanBills(today), isEmpty);
        final jan8 = DateTime(2027, 1, 8);
        await db.editTransaction(
          transactionId: bill.id,
          accountId: bank,
          date: jan8,
          today: jan8,
          confirm: true,
        );
        final next = await db.ensurePlanBills(jan8, only: fee);
        expect(next, hasLength(1));
        expect((await coming()).single.date, DateTime(2027, 4, 10));
        // Undoing the confirm takes it away; redo brings it back.
        await db.dropPlanBills(next);
        expect(await coming(), isEmpty);
        await db.bringBackPlanBills(next, fee);
        expect(await coming(), hasLength(1));
        // A changed bill starts over: the scheduled one goes, a new one comes.
        await db.setCategoryPlan(fee, plan(amount: 30000000));
        await db.ensurePlanBills(jan8, only: fee);
        bill = (await coming()).single;
        expect(
          bill.entries.singleWhere((e) => e.accountId == bank).amount,
          -30000000,
        );
        // With no account, nothing is scheduled; the confirmed one stays.
        await db.setCategoryPlan(fee, plan(paid: false));
        await db.ensurePlanBills(jan8, only: fee);
        expect(await coming(), isEmpty);
        expect(
          (await db.loadLedger()).txns.where(
            (x) => x.planCategoryId == fee && !x.scheduled,
          ),
          hasLength(1),
        );
      },
    );

    test('one split row pays the bill of each category it is split over, '
        'and each can be taken back alone (#714)', () async {
      final tithing = await db.createCategory('Tithing');
      final offering = await db.createCategory('Fast offering');
      final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
      final due = DateTime(2027, 1, 10);
      for (final (id, amount) in [(tithing, 90000000), (offering, 10000000)]) {
        await db.setCategoryPlan(
          id,
          CategoryPlan(
            categoryId: id,
            kind: PlanKind.byDate,
            amount: amount,
            start: today,
            due: due,
            everyMonths: 1,
            paidFrom: bank,
          ),
        );
      }
      await db.ensurePlanBills(today);
      final paid = await db.postSplit(
        accountId: bank,
        date: due,
        today: due,
        payee: 'Church',
        splits: [
          (categoryId: tithing, amount: -90000000),
          (categoryId: offering, amount: -10000000),
        ],
      );
      var d = await db.loadLedger();
      final asked = billPayments(d, due).values.toList();
      expect(asked.map((p) => (p.row.txnId, p.fit, billPaidPart(p))).toSet(), {
        (paid, BillFit.paid, -90000000),
        (paid, BillFit.paid, -10000000),
      });
      // Tied one at a time, from the same first look, as a save does.
      final onRow = <bool>[];
      for (final p in asked) {
        final done = await db.payBill(
          billId: p.bill.txnId,
          billAccountId: bank,
          foundId: paid,
          today: due,
          planCategoryId: p.bill.planCategoryId,
        );
        onRow.add(done.onRow);
      }
      expect(onRow, [true, false]);
      RegisterRow row(LedgerData d) =>
          d.registerFor(bank).posted.singleWhere((r) => r.txnId == paid);
      Future<List<(int?, DateTime)>> coming() async => [
        for (final x in (await db.loadLedger()).txns)
          if (x.scheduled) (x.planCategoryId, x.date),
      ];
      d = await db.loadLedger();
      expect(billPayments(d, due), isEmpty);
      final feb = DateTime(2027, 2, 10);
      expect((await coming()).toSet(), {(tithing, feb), (offering, feb)});
      final ties = billTies(d.prefs, row(d));
      expect(ties.map((t) => (t.category, t.part)).toSet(), {
        (asked.first.bill.planCategoryId, false),
        (asked.last.bill.planCategoryId, true),
      });
      // Both categories say January's was paid.
      final budget = Budget.of(
        d,
        start: DateTime(2027, 1, 1),
        end: DateTime(2027, 1, 31),
        today: due,
      );
      expect(budget.lines[tithing]!.paidOn, due);
      expect(budget.lines[offering]!.paidOn, due);

      // "Not the … payment" on one leaves the other paid.
      final second = ties.singleWhere((t) => t.part);
      await db.notTheBill(
        rowId: paid,
        planCategoryId: second.category,
        today: due,
        part: true,
      );
      d = await db.loadLedger();
      expect(billTies(d.prefs, row(d)).single.part, isFalse);
      expect(row(d).planCategoryId, asked.first.bill.planCategoryId);
      expect((await coming()), contains((second.category, due)));
      // And it isn't asked about that row again.
      expect(billPayments(d, due), isEmpty);
    });

    test('a bill confirmed as a split is that bill while a line is in its category', () async {
      final fee = await db.createCategory('СӨХ');
      final repairs = await db.createCategory('Repairs');
      final gifts = await db.createCategory('Gifts');
      final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
      await db.setCategoryPlan(
        fee,
        CategoryPlan(
          categoryId: fee,
          kind: PlanKind.byDate,
          amount: 27000000,
          start: today,
          due: DateTime(2027, 1, 10),
          everyMonths: 3,
          paidFrom: bank,
        ),
      );
      await db.ensurePlanBills(today);
      Future<List<TxnData>> coming() async => (await db.loadLedger()).txns
          .where((x) => x.planCategoryId == fee && x.scheduled)
          .toList();
      final bill = (await coming()).single;
      final jan8 = DateTime(2027, 1, 8);
      // Confirmed as the fee and a repair on one payment.
      await db.editTransaction(
        transactionId: bill.id,
        accountId: bank,
        date: jan8,
        today: jan8,
        confirm: true,
        amount: -30000000,
        splits: [
          (categoryId: fee, amount: -27000000),
          (categoryId: repairs, amount: -3000000),
        ],
      );
      RegisterRow row(LedgerData d) =>
          d.registerFor(bank).posted.singleWhere((r) => r.txnId == bill.id);
      expect(row(await db.loadLedger()).planCategoryId, fee);
      // It counts as January's: the next is April's.
      final next = await db.ensurePlanBills(jan8, only: fee);
      expect(next, hasLength(1));
      expect((await coming()).single.date, DateTime(2027, 4, 10));

      // Its fee line moved elsewhere: it's no longer the bill.
      await db.editTransaction(
        transactionId: bill.id,
        accountId: bank,
        date: jan8,
        today: jan8,
        splits: [
          (categoryId: gifts, amount: -27000000),
          (categoryId: repairs, amount: -3000000),
        ],
      );
      final d = await db.loadLedger();
      expect(row(d).planCategoryId, isNull);
      // So January's bill is still to pay, once April's is out of the way.
      await db.dropPlanBills(next);
      final again = await db.ensurePlanBills(jan8, only: fee);
      expect(again, hasLength(1));
      expect((await coming()).single.date, DateTime(2027, 1, 10));
    });

    test('a plan change brings back the very bill undo took away', () async {
      final fee = await db.createCategory('СӨХ');
      final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
      CategoryPlan plan(int amount) => CategoryPlan(
        categoryId: fee,
        kind: PlanKind.byDate,
        amount: amount,
        start: today,
        due: DateTime(2027, 1, 10),
        everyMonths: 3,
        paidFrom: bank,
      );
      Future<List<TxnData>> coming() async => (await db.loadLedger()).txns
          .where((x) => x.planCategoryId == fee && x.scheduled)
          .toList();
      final first = await db.changeCategoryPlan(fee, plan(27000000), today);
      expect(first.before, isNull);
      expect(first.removed, isEmpty);
      final x = first.made.single;
      // The user types on the scheduled row; a changed amount replaces it.
      await db.editTransaction(
        transactionId: x,
        accountId: bank,
        date: DateTime(2027, 1, 10),
        today: today,
        memo: 'winter rate',
      );
      final second = await db.changeCategoryPlan(fee, plan(30000000), today);
      expect(second.removed, [x]);
      final y = second.made.single;
      expect((await coming()).single.id, y);
      // Undo: the same row, memo and all; redo: the new one again.
      await db.undoPlanChange(fee, second);
      var rows = await coming();
      expect((rows.single.id, rows.single.memo), (x, 'winter rate'));
      expect((await db.loadLedger()).plans[fee]!.amount, 27000000);
      await db.redoPlanChange(fee, plan(30000000), second);
      rows = await coming();
      expect(rows.single.id, y);
      expect((await db.loadLedger()).plans[fee]!.amount, 30000000);
    });

    test(
      'a one-time plan given a new date reaches the forecast again',
      () async {
        // Tuition $2,000 on 01.15, paid; then $1,800 on 08.20.
        final tuition = await db.createCategory('Tuition');
        final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
        final jan = DateTime(2027, 1, 15);
        await db.setCategoryPlan(
          tuition,
          CategoryPlan(
            categoryId: tuition,
            kind: PlanKind.byDate,
            amount: 200000000,
            start: today,
            due: jan,
            paidFrom: bank,
          ),
        );
        final made = await db.ensurePlanBills(today);
        await db.editTransaction(
          transactionId: made.single,
          accountId: bank,
          date: jan,
          today: jan,
          confirm: true,
        );
        expect(await db.ensurePlanBills(jan), isEmpty);
        await db.setCategoryPlan(
          tuition,
          CategoryPlan(
            categoryId: tuition,
            kind: PlanKind.byDate,
            amount: 180000000,
            start: DateTime(2027, 1, 16),
            due: DateTime(2027, 8, 20),
            paidFrom: bank,
          ),
        );
        final next = await db.ensurePlanBills(DateTime(2027, 1, 16));
        expect(next, hasLength(1));
        final row = (await db.loadLedger()).txns.singleWhere(
          (x) => x.id == next.single,
        );
        expect((row.date, row.scheduled), (DateTime(2027, 8, 20), true));
      },
    );

    test('a bill every payday is scheduled on the paydays', () async {
      final loan = await db.createCategory('Loan');
      final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
      final pay = await db.savePaySchedule(
        accountId: bank,
        amount: 210000000,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
      );
      await db.setCategoryPlan(
        loan,
        CategoryPlan(
          categoryId: loan,
          kind: PlanKind.byDate,
          amount: 15000000,
          start: today,
          payScheduleId: pay.after.id,
          daysAfterPay: 1,
          paidFrom: bank,
        ),
      );
      final made = await db.ensurePlanBills(today);
      expect(made, hasLength(1));
      final row = (await db.loadLedger()).txns.singleWhere(
        (x) => x.id == made.single,
      );
      // The day after the 10.25 payday (a Sunday, moved before: 10.23).
      expect(row.date, DateTime(2026, 10, 24));
    });

    test('a bill skipped, twice a month, payday by payday, or moved off a '
        'weekend, is passed over and not scheduled (#357, #363)', () async {
      final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
      Future<DateTime> scheduledAfterSkipping(
        int category,
        DateTime skip,
      ) async {
        await db.setPreference(
          billSkippedDayKey(category, skip),
          billSkippedValue(category, skip),
        );
        await db.ensurePlanBills(today, only: category);
        final coming = [
          for (final x in (await db.loadLedger()).txns)
            if (x.planCategoryId == category && x.scheduled) x.date,
        ];
        expect(coming, hasLength(1));
        return coming.single;
      }

      // Twice a month, on the 1st and the 15th: the 1st is skipped.
      final school = await db.createCategory('School');
      await db.setCategoryPlan(
        school,
        CategoryPlan(
          categoryId: school,
          kind: PlanKind.byDate,
          amount: 5000000,
          start: DateTime(2026, 10, 1),
          due: DateTime(2026, 10, 1),
          monthDays: const [1, 15],
          paidFrom: bank,
        ),
      );
      expect(
        await scheduledAfterSkipping(school, DateTime(2026, 11, 1)),
        DateTime(2026, 11, 15),
      );

      // Payday by payday: the 25th is a Sunday, so the day after it is
      // the 24th; skipping that date leaves the next payday's.
      final loan = await db.createCategory('Loan');
      final pay = await db.savePaySchedule(
        accountId: bank,
        amount: 210000000,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
      );
      await db.setCategoryPlan(
        loan,
        CategoryPlan(
          categoryId: loan,
          kind: PlanKind.byDate,
          amount: 15000000,
          start: today,
          payScheduleId: pay.after.id,
          daysAfterPay: 1,
          paidFrom: bank,
        ),
      );
      final moved = DateTime(2026, 10, 24);
      final after = await scheduledAfterSkipping(loan, moved);
      expect(after.isAfter(moved), isTrue);
    });

    test('an amount wanted once is scheduled once', () async {
      final gift = await db.createCategory('Birthday');
      final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
      await db.setCategoryPlan(
        gift,
        CategoryPlan(
          categoryId: gift,
          kind: PlanKind.byDate,
          amount: 10000000,
          start: today,
          due: DateTime(2027, 8, 20),
          paidFrom: bank,
        ),
      );
      final made = await db.ensurePlanBills(today);
      expect(made, hasLength(1));
      // Deleted by the user: skipped, it doesn't come back.
      await db.softDeleteMany(made);
      expect(await db.ensurePlanBills(today), isEmpty);
      // A date already gone isn't scheduled.
      final past = await db.createCategory('Was due');
      await db.setCategoryPlan(
        past,
        CategoryPlan(
          categoryId: past,
          kind: PlanKind.byDate,
          amount: 10000000,
          start: today,
          due: DateTime(2026, 9, 1),
          paidFrom: bank,
        ),
      );
      expect(await db.ensurePlanBills(today), isEmpty);
    });

    test(
      'a plan stays with a deleted category; starting over erases it',
      () async {
        final food = await db.createCategory('Groceries');
        final plan = CategoryPlan(
          categoryId: food,
          kind: PlanKind.each,
          amount: 90000000,
          start: DateTime(2026, 10, 5),
        );
        await db.setCategoryPlan(food, plan);
        final gone = await db.deleteCategory(food);
        // Gone from the budget, kept for undo.
        var d = await db.loadLedger();
        expect(
          Budget.of(
            d,
            start: oct.start,
            end: oct.end,
            today: today,
          ).lines[food],
          isNull,
        );
        await db.undeleteCategory(gone);
        d = await db.loadLedger();
        expect(
          Budget.of(
            d,
            start: oct.start,
            end: oct.end,
            today: today,
          ).lines[food]!.plan!.planned,
          90000000,
        );
        await db.startNewLedger(today, keepCategories: true);
        d = await db.loadLedger();
        expect(d.plans, isEmpty);
        expect(d.categories.map((c) => c.name), contains('Groceries'));
      },
    );

    test('a category’s currency and Paid from, and back', () async {
      final bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
      final food = await db.createCategory('Groceries');
      final other = await db.addAccount(
        name: 'Golomt',
        type: AccountType.asset,
      );
      // Made with none said: the currency's first account (no pay yet).
      var d = await db.loadLedger();
      expect(d.paidFrom[food], bank);
      await db.setBudgetAmount(food, oct.start, oct.end, 90000000);
      final plan = CategoryPlan(
        categoryId: food,
        kind: PlanKind.each,
        amount: 90000000,
        start: DateTime(2026, 10, 5),
      );
      await db.setCategoryPlan(food, plan);
      // A new Paid from keeps the amounts and the plan.
      var before = await db.setCategoryMoney(
        food,
        currency: Currency.mnt,
        paidFrom: other,
      );
      d = await db.loadLedger();
      expect(d.paidFrom[food], other);
      expect(d.budgetAmounts, hasLength(1));
      expect(before.paidFrom, bank);
      // A change of currency takes both away; undo brings them back.
      before = await db.setCategoryMoney(
        food,
        currency: Currency.usd,
        paidFrom: null,
      );
      d = await db.loadLedger();
      expect(d.accounts[food]!.currency, Currency.usd);
      expect(d.budgetAmounts, isEmpty);
      expect(d.plans, isEmpty);
      expect(d.paidFrom[food], isNull);
      await db.restoreCategoryMoney(food, before);
      d = await db.loadLedger();
      expect(d.accounts[food]!.currency, Currency.mnt);
      expect(d.budgetAmounts.single.amount, 90000000);
      expect(d.plans[food], plan);
      expect(d.paidFrom[food], other);
      // Pay set up: a category made after starts where pay goes in.
      await db.savePaySchedule(
        accountId: other,
        amount: 250000000,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
      );
      final fun = await db.createCategory('Fun');
      expect((await db.loadLedger()).paidFrom[fun], other);
      // Merged into a category in the other currency, its amounts don't
      // become that currency's: they go back to not assigned.
      final usd = await db.createCategory('Fun US', currency: Currency.usd);
      final gone = await db.deleteCategory(food, into: usd);
      d = await db.loadLedger();
      expect(
        Budget.of(
          d,
          start: oct.start,
          end: oct.end,
          today: today,
        ).lines[usd]!.assigned,
        0,
      );
      await db.undeleteCategory(gone);
      d = await db.loadLedger();
      expect(
        Budget.of(
          d,
          start: oct.start,
          end: oct.end,
          today: today,
        ).lines[food]!.assigned,
        90000000,
      );
      // A new category is made in the currency asked for.
      final ins = await db.createCategory('Insurance', currency: Currency.usd);
      expect((await db.loadLedger()).accounts[ins]!.currency, Currency.usd);
      await db.startNewLedger(today, keepCategories: true);
      expect((await db.loadLedger()).paidFrom, isEmpty);
    });

    test('a bill moves with its Paid from, and back with undo', () async {
      final a = await db.addAccount(name: 'Bank', type: AccountType.asset);
      final b = await db.addAccount(name: 'Golomt', type: AccountType.asset);
      final rent = await db.createCategory('Rent', paidFrom: a);
      final plan = CategoryPlan(
        categoryId: rent,
        kind: PlanKind.byDate,
        amount: 80000000,
        start: today,
        due: DateTime(2026, 11, 20),
        everyMonths: 1,
      );
      // Saved with no account of its own: it takes the category's.
      await db.changeCategoryPlan(rent, plan, today);
      Future<Set<int>> billedIn() async => {
        for (final t in (await db.loadLedger()).txns)
          if (t.scheduled && t.planCategoryId == rent)
            for (final e in t.entries)
              if (e.accountId != rent) e.accountId,
      };
      expect(await billedIn(), {a});
      expect((await db.loadLedger()).plans[rent]!.paidFrom, a);
      // Edit: Paid from Golomt, and the plan saved with it, as Edit does.
      final money = await db.setCategoryMoney(
        rent,
        currency: Currency.mnt,
        paidFrom: b,
      );
      final change = await db.changeCategoryPlan(
        rent,
        plan.withPaidFrom(b),
        today,
      );
      expect(await billedIn(), {b});
      // ⌘Z, in the order the screen undoes them: exactly as it was.
      await db.undoPlanChange(rent, change);
      await db.restoreCategoryMoney(rent, money);
      final d = await db.loadLedger();
      expect(d.paidFrom[rent], a);
      expect(d.plans[rent]!.paidFrom, a);
      expect(await billedIn(), {a});
    });

    test('a Safety net left to every account is given no Paid from', () async {
      await db.addAccount(name: 'Bank', type: AccountType.asset);
      final net = await db.safetyNetCategory(
        name: 'Safety net',
        currency: Currency.mnt,
      );
      await db.fillPaidFrom();
      // Where it's kept is the person's to say.
      expect((await db.loadLedger()).paidFrom[net], isNull);
    });

    test('several amounts in one write, and back', () async {
      final food = await db.createCategory('Groceries');
      final fun = await db.createCategory('Fun');
      await db.setBudgetAmount(food, oct.start, oct.end, 50000000);
      final before = await db.setBudgetAmounts(
        {
          food: [(date: oct.start, amount: 90000000)],
          fun: [(date: oct.start, amount: 10000000)],
        },
        oct.start,
        oct.end,
      );
      var d = await db.loadLedger();
      expect(
        {for (final b in d.budgetAmounts) b.categoryId: b.amount},
        {food: 90000000, fun: 10000000},
      );
      await db.restoreBudgetAmountsOf(before, oct.start, oct.end);
      d = await db.loadLedger();
      expect(
        {for (final b in d.budgetAmounts) b.categoryId: b.amount},
        {food: 50000000},
      );
      // Rows dated in the span, one per own period, keep their dates;
      // one outside the span is refused.
      await db.setBudgetAmount(
        food,
        oct.start,
        oct.end,
        0,
        rows: [
          (date: DateTime(2026, 10, 9), amount: 20000000),
          (date: DateTime(2026, 10, 23), amount: 12860000),
        ],
      );
      d = await db.loadLedger();
      expect(
        [
          for (final b in d.budgetAmounts)
            if (b.categoryId == food) (b.date, b.amount),
        ],
        [(DateTime(2026, 10, 9), 20000000), (DateTime(2026, 10, 23), 12860000)],
      );
      await expectLater(
        db.setBudgetAmount(
          food,
          oct.start,
          oct.end,
          0,
          rows: [(date: DateTime(2026, 11, 1), amount: 1)],
        ),
        throwsArgumentError,
      );
    });

    test('a new ledger clears the amounts', () async {
      final food = await db.createCategory('Groceries');
      await db.setBudgetAmount(food, oct.start, oct.end, 50000000);
      await db.startNewLedger(today, keepCategories: true);
      expect((await db.loadLedger()).budgetAmounts, isEmpty);
    });

    test('a merge moves the amounts, undo moves them back', () async {
      final food = await db.createCategory('Groceries');
      final snacks = await db.createCategory('Snacks');
      await db.setBudgetAmount(food, oct.start, oct.end, 90000000);
      await db.setBudgetAmount(snacks, oct.start, oct.end, 5000000);
      final gone = await db.deleteCategory(snacks, into: food);
      var d = await db.loadLedger();
      final o = Budget.of(d, start: oct.start, end: oct.end, today: today);
      expect(o.lines[food]!.assigned, 95000000);
      // Setting it again makes one amount of the two.
      final before = await db.setBudgetAmount(
        food,
        oct.start,
        oct.end,
        96000000,
      );
      expect(before, hasLength(2));
      await db.restoreBudgetAmounts(food, oct.start, oct.end, before);
      await db.undeleteCategory(gone);
      d = await db.loadLedger();
      final back = Budget.of(d, start: oct.start, end: oct.end, today: today);
      expect(back.lines[food]!.assigned, 90000000);
      expect(back.lines[snacks]!.assigned, 5000000);
    });
  });

  // The top card's result below zero, named by what made it (#470).
  group('what made the result short', () {
    BudgetPool pool({
      int income = 1000000,
      int fromBefore = 0,
      required int assigned,
      int overspent = 0,
      int loose = 0,
    }) => BudgetPool(
      currency: Currency.mnt,
      income: income,
      fromBefore: fromBefore,
      overspent: overspent,
      loose: loose,
      notAssigned: income + fromBefore - assigned - overspent - loose,
    );

    test('nothing short', () {
      expect(pool(assigned: 900000).shortBy(), const ShortBy());
    });
    test('assigning: more given out than came in', () {
      expect(
        pool(assigned: 1300000).shortBy(),
        const ShortBy(assigned: 300000),
      );
    });
    test('overspending: what was assigned fits, the spending past it not', () {
      // The first-time reader's case: ₮900,000 assigned of ₮1,000,000,
      // ₮1,200,000 overspent. Not "assigned too much".
      final p = pool(assigned: 900000, overspent: 1200000);
      expect(p.shortBy(), const ShortBy(spent: 1100000));
      expect(p.shortBy().causes, 1);
    });
    test('money out with no category is its own cause', () {
      expect(
        pool(assigned: 1000000, loose: 50000).shortBy(),
        const ShortBy(loose: 50000),
      );
      // The money not assigned covers the overspent categories first.
      expect(
        pool(assigned: 900000, overspent: 80000, loose: 70000).shortBy(),
        const ShortBy(loose: 50000),
      );
    });
    test('more than one, and the parts add up to the figure', () {
      final p = pool(assigned: 1300000, overspent: 800000, loose: 20000);
      expect(
        p.shortBy(),
        const ShortBy(assigned: 300000, spent: 800000, loose: 20000),
      );
      expect(p.shortBy().total, -p.notAssigned);
      expect(p.shortBy().causes, 3);
    });
    test('short from before: income pays it off first', () {
      // Nothing assigned and no income yet: it's the month before's, not
      // assigning (budget review).
      expect(
        pool(income: 0, fromBefore: -200000, assigned: 0).shortBy(),
        const ShortBy(carried: 200000),
      );
      // Income makes it up; assigning past what's left is too much.
      expect(
        pool(fromBefore: -200000, assigned: 900000).shortBy(),
        const ShortBy(assigned: 100000),
      );
      // Short from before by more than came in, and assigning besides.
      final p = pool(income: 100000, fromBefore: -300000, assigned: 50000);
      expect(p.shortBy(), const ShortBy(carried: 200000, assigned: 50000));
      expect(p.shortBy().total, -p.notAssigned);
    });
    test('spent ahead counts with Assigned', () {
      // ₮150,000 of the overspending is a paycheck's month still covering
      // it: the page shows it under Assigned.
      expect(
        pool(assigned: 900000, overspent: 250000).shortBy(ahead: 150000),
        const ShortBy(assigned: 50000, spent: 100000),
      );
    });
  });

  test('How important a category is: Must have until it is changed, and Fill '
      'categories and Fix over-allocation go by it (#901)', () {
    AccountInfo cat(int id, String name) =>
        AccountInfo(id: id, name: name, type: AccountType.expense);
    final xs = [cat(1, 'Dining out'), cat(2, 'Groceries'), cat(3, 'Transport')];
    LedgerData ledger(Map<String, String> prefs) =>
        LedgerData(accounts: xs, txns: const [], prefs: prefs);
    List<String> order(LedgerData d) => [
      for (final x in byImportance(d, xs)) x.name,
    ];
    final fresh = ledger(const {});
    expect(importanceOf(fresh, 1), Importance.mustHave);
    expect(order(fresh), ['Dining out', 'Groceries', 'Transport']);
    final said = ledger({
      BudgetKeys.importance(1): 'canWait',
      BudgetKeys.importance(3): 'important',
    });
    expect(order(said), ['Groceries', 'Transport', 'Dining out']);
    // One this version doesn't know is the default, never an error.
    expect(Importance.read('later'), Importance.mustHave);
    expect(Importance.mustHave.stored, isNull);
  });
}
