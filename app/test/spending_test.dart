import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/spending.dart';
import 'package:betterbudget/ui/spending_words.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<LedgerData> demo(DateTime today) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await seedDemoIfEmpty(db, today);
    return db.loadLedger();
  }

  test('a month on the Spending page is the Budget page\'s "Spent in …", '
      'to the tugrik (#704)', () async {
    final today = DateTime(2026, 10, 20);
    final data = await demo(today);
    final period = budgetPeriod(today, null);
    final budget = Budget.of(
      data,
      start: period.start,
      end: period.end,
      today: today,
    );
    final spending = [
      for (final a in data.accounts.values)
        if (a.type == AccountType.expense && !a.deleted) a,
    ];
    final pools = spendingOf(
      data,
      start: period.start,
      end: period.end,
      today: today,
    );
    expect(pools, isNotEmpty);
    for (final p in pools) {
      final pool = budget.pools.firstWhere((x) => x.currency == p.currency);
      final sum = BudgetSum.of(
        pool,
        budget: budget,
        spending: spending,
        saved: const {},
        aheadBy: const {},
      );
      expect(p.total, sum.spent);
      expect(p.loose, pool.loose);
      // Most spent first, and nothing that spent nothing.
      for (var i = 1; i < p.lines.length; i++) {
        expect(p.lines[i - 1].amount >= p.lines[i].amount, isTrue);
      }
      expect(p.lines.every((l) => l.amount != 0), isTrue);
      expect(p.largest >= p.lines.first.amount, isTrue);
    }
  });

  test(
    'a category\'s weeks and payees add up to what it spent (#704)',
    () async {
      final today = DateTime(2026, 10, 20);
      final data = await demo(today);
      final start = DateTime(2026, 10, 1), end = DateTime(2026, 10, 31);
      final pools = spendingOf(data, start: start, end: end, today: today);
      var checked = 0;
      for (final line in pools.first.lines) {
        final c = categorySpendingOf(
          data,
          line.id,
          start: start,
          end: end,
          today: today,
        )!;
        expect(c.amount, line.amount);
        expect(c.parts.fold(0, (s, p) => s + p.amount), c.amount);
        expect(c.payees.fold(0, (s, p) => s + p.amount), c.amount);
        expect(c.parts, hasLength(5));
        expect(c.parts.every((p) => !p.byMonth), isTrue);
        checked++;
      }
      expect(checked, greaterThan(0));
    },
  );

  test(
    'a month is cut in weeks from its first day, a longer span by month',
    () {
      final weeks = spendingCuts(DateTime(2026, 11, 1), DateTime(2026, 11, 30));
      expect(weeks.map((c) => (c.start.day, c.end.day)), [
        (1, 7),
        (8, 14),
        (15, 21),
        (22, 28),
        (29, 30),
      ]);
      final months = spendingCuts(DateTime(2026, 9, 1), DateTime(2026, 11, 30));
      expect(months.map((c) => c.start.month), [9, 10, 11]);
      expect(months.every((c) => c.byMonth), isTrue);
      expect(months.last.end, DateTime(2026, 11, 30));
      // A custom span starting mid-month keeps its own first and last days.
      final odd = spendingCuts(DateTime(2026, 9, 15), DateTime(2026, 11, 10));
      expect(odd.first.start, DateTime(2026, 9, 15));
      expect(odd.first.end, DateTime(2026, 9, 30));
      expect(odd.last.end, DateTime(2026, 11, 10));
    },
  );

  test('a category not in the open budget has no figures', () async {
    final today = DateTime(2026, 10, 20);
    final data = await demo(today);
    expect(
      categorySpendingOf(
        data,
        -1,
        start: DateTime(2026, 10, 1),
        end: DateTime(2026, 10, 31),
        today: today,
      ),
      isNull,
    );
  });

  test('an archived category\'s spending counts, on Reports and in '
      'Budget\'s "Spent in …" alike (#704 review)', () async {
    final today = DateTime(2026, 10, 20);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await seedDemoIfEmpty(db, today);
    final start = DateTime(2026, 10, 1), end = DateTime(2026, 10, 31);
    var data = await db.loadLedger();
    final before = spendingOf(data, start: start, end: end, today: today);
    final first = before.first.lines.first;
    await db.setArchived(first.id, true);
    data = await db.loadLedger();
    expect(data.categories.any((c) => c.id == first.id), isFalse);
    final after = spendingOf(data, start: start, end: end, today: today);
    expect(after.first.total, before.first.total);
    expect(after.first.lines.any((l) => l.id == first.id), isTrue);
    // The Budget page's line, from the categories it lists.
    final budget = Budget.of(data, start: start, end: end, today: today);
    final pool = budget.pools.first;
    final sum = BudgetSum.of(
      pool,
      budget: budget,
      spending: data.categories,
      saved: const {},
      aheadBy: const {},
    );
    expect(sum.spent, after.first.total);
  });

  test('a span reaching back before the budget began starts on its first '
      'day; one wholly before it has no figures (#704 reviews)', () async {
    final today = DateTime(2026, 10, 20);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await seedDemoIfEmpty(db, today);
    // The budget began mid-October; the demo has rows before it.
    await db.setPreference(BudgetKeys.began, dateKey(DateTime(2026, 10, 5)));
    final data = await db.loadLedger();
    final began = spendingFrom(data)!;
    final end = DateTime(2026, 10, 31);
    final fromBegan = spendingOf(data, start: began, end: end, today: today);
    final fromJanuary = spendingOf(
      data,
      start: DateTime(2026, 1, 1),
      end: end,
      today: today,
    );
    expect(fromJanuary.first.total, fromBegan.first.total);
    final before = DateTime(began.year, began.month, began.day - 1);
    expect(
      spendingOf(
        data,
        start: DateTime(before.year - 1, 1, 1),
        end: before,
        today: today,
      ),
      isEmpty,
    );
    final id = fromBegan.first.lines.first.id;
    expect(
      categorySpendingOf(
        data,
        id,
        start: DateTime(before.year - 1, 1, 1),
        end: before,
        today: today,
      ),
      isNull,
    );
    // A year's category is cut by month, from the budget's first day.
    final year = categorySpendingOf(
      data,
      id,
      start: DateTime(2026, 1, 1),
      end: DateTime(2026, 12, 31),
      today: today,
    )!;
    expect(year.parts.first.start, began);
    expect(year.parts.every((p) => p.byMonth), isTrue);
    expect(year.parts.fold(0, (s, p) => s + p.amount), year.amount);
  });

  test('three months across a new year, and Custom… moved by its own '
      'length', () {
    final q = spendingSpan(SpendingSpanKind.quarter, DateTime(2027, 1, 15));
    expect(q.start, DateTime(2026, 11, 1));
    expect(q.end, DateTime(2027, 1, 31));
    final back = spendingSpan(
      SpendingSpanKind.custom,
      DateTime(2026, 9, 1),
      from: DateTime(2026, 9, 30),
      to: DateTime(2026, 9, 10),
    );
    expect(back.start, DateTime(2026, 9, 10));
    expect(back.end, DateTime(2026, 9, 30));
    final moved = spendingShift(back.start, back.end, -1);
    expect(moved.start, DateTime(2026, 8, 20));
    expect(moved.end, DateTime(2026, 9, 9));
    // Across a clock change the days still follow on (a Mac in a country
    // with summer time).
    final spring = spendingShift(
      DateTime(2026, 3, 1),
      DateTime(2026, 3, 31),
      1,
    );
    expect(spring.start, DateTime(2026, 4, 1));
  });

  test(
    'the Safety net\'s spending is set apart, a dollar row under a '
    'tugrik category is that category\'s in dollars (owner, 2026-12-02)',
    () async {
      final today = DateTime(2026, 10, 20);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      final checking = data.accounts.values
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      final groceries = data.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      final net = await db.safetyNetCategory(
        name: 'Safety net',
        currency: Currency.mnt,
      );
      final dollars = await db.createAccount(
        name: 'Dollar card',
        type: AccountType.asset,
        currency: Currency.usd,
      );
      await db.postTransaction(
        date: DateTime(2026, 10, 12),
        payee: 'Hospital',
        lines: [
          (accountId: checking, amount: -150000000, cleared: Cleared.cleared),
          (accountId: net, amount: 150000000, cleared: Cleared.cleared),
        ],
      );
      await db.postTransaction(
        date: DateTime(2026, 10, 14),
        payee: 'Seoul Mart',
        lines: [
          (accountId: dollars, amount: -4000, cleared: Cleared.cleared),
          (accountId: groceries, amount: 4000, cleared: Cleared.cleared),
        ],
      );
      data = await db.loadLedger();
      final start = DateTime(2026, 10, 1), end = DateTime(2026, 10, 31);
      final pools = spendingOf(data, start: start, end: end, today: today);
      final tugrik = pools.firstWhere((p) => p.currency == Currency.mnt);
      expect(tugrik.saved.single.id, net);
      expect(tugrik.saved.single.amount, 150000000);
      expect(tugrik.lines.any((l) => l.id == net), isFalse);
      // The hospital bill doesn't set the scale for the groceries.
      expect(tugrik.largest, lessThan(150000000));
      final dollar = pools.firstWhere((p) => p.currency == Currency.usd);
      final line = dollar.lines.single;
      expect(line.id, groceries);
      expect(line.otherCurrency, isTrue);
      expect(line.amount, 4000);
      expect(dollar.loose, 0);
      final one = categorySpendingOf(
        data,
        groceries,
        start: start,
        end: end,
        today: today,
        currency: Currency.usd,
      )!;
      expect(one.currency, Currency.usd);
      expect(one.amount, 4000);
      expect(one.rows, 1);
      expect(one.payees.single.name, 'Seoul Mart');
      expect(one.parts.fold(0, (s, p) => s + p.amount), 4000);
      // The tugrik Groceries is as it was: its own rows only.
      final own = categorySpendingOf(
        data,
        groceries,
        start: start,
        end: end,
        today: today,
      )!;
      expect(own.currency, Currency.mnt);
      expect(own.payees.any((p) => p.name == 'Seoul Mart'), isFalse);
      // Over time stacks the Safety net's on top of everyday spending, and
      // adds up to the month.
      final weeks = spendingOverTime(
        data,
        start: start,
        end: end,
        today: today,
      )[Currency.mnt]!;
      expect(weeks.fold(0, (n, w) => n + w.saved), 150000000);
      expect(weeks.fold(0, (n, w) => n + w.total), tugrik.total);
    },
  );

  test('a pie: five slices and the rest together, or six when the rest is '
      'one; a refund has no slice', () {
    int id(int x) => x;
    final six = pieOf([60, 50, 40, 30, 20, 10], id);
    expect(six.top, [60, 50, 40, 30, 20, 10]);
    expect(six.rest, isEmpty);
    final seven = pieOf([60, 50, 40, 30, 20, 10, 5], id);
    expect(seven.top, [60, 50, 40, 30, 20]);
    expect(seven.rest, [10, 5]);
    final refund = pieOf([60, -5], id);
    expect(refund.top, [60]);
    expect(refund.rest, [-5]);
  });

  test('over time stops at today, and a year is its months', () async {
    final today = DateTime(2026, 10, 20);
    final data = await demo(today);
    final year = spendingOverTime(
      data,
      start: DateTime(2026, 1, 1),
      end: DateTime(2026, 12, 31),
      today: today,
    );
    final months = year.values.first;
    expect(months.every((m) => m.byMonth), isTrue);
    expect(months.last.end, DateTime(2026, 10, 20));
    final whole = spendingOf(
      data,
      start: DateTime(2026, 1, 1),
      end: DateTime(2026, 10, 20),
      today: today,
    ).first;
    expect(months.fold(0, (n, m) => n + m.total), whole.total);
  });
}
