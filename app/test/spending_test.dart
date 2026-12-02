import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/spending.dart';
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
}
