import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

// Recurring payments grouped by how often they come on the Budget page
// (owner, 2026-12-02, sketch A).
void main() {
  CategoryPlan plan({
    DateTime? due,
    int? everyMonths,
    int? everyDays,
    List<int>? monthDays,
    List<(int, int)>? onDates,
    int? pay,
  }) => CategoryPlan(
    categoryId: 1,
    kind: PlanKind.byDate,
    amount: 100,
    start: DateTime(2026, 1, 1),
    due: due,
    everyMonths: everyMonths,
    everyDays: everyDays,
    monthDays: monthDays,
    onDates: onDates,
    payScheduleId: pay,
  );

  test('each repeat falls in its group', () {
    expect(repeatOf(plan(everyMonths: 1)).group, RepeatGroup.month);
    expect(repeatOf(plan(monthDays: [1, 15])).group, RepeatGroup.twice);
    expect(repeatOf(plan(everyDays: 14)), (
      group: RepeatGroup.days,
      n: 14,
      pay: null,
    ));
    expect(repeatOf(plan(everyMonths: 3)).group, RepeatGroup.months);
    expect(repeatOf(plan(everyMonths: 12)), (
      group: RepeatGroup.years,
      n: 1,
      pay: null,
    ));
    expect(
      repeatOf(plan(onDates: [(3, 15), (6, 15)])).group,
      RepeatGroup.dates,
    );
    expect(repeatOf(plan(pay: 7)).group, RepeatGroup.payday);
    expect(repeatOf(plan(due: DateTime(2026, 12, 20))).group, RepeatGroup.once);
  });

  test('every month comes first and once last; shorter repeats first', () {
    final keys = [
      repeatOf(plan(due: DateTime(2026, 12, 20))),
      repeatOf(plan(everyMonths: 12)),
      repeatOf(plan(everyMonths: 3)),
      repeatOf(plan(monthDays: [1, 15])),
      repeatOf(plan(everyMonths: 1)),
      repeatOf(plan(everyMonths: 6)),
    ]..sort(compareRepeat);
    expect(keys.map((k) => (k.group, k.n)), [
      (RepeatGroup.month, 1),
      (RepeatGroup.twice, 2),
      (RepeatGroup.months, 3),
      (RepeatGroup.months, 6),
      (RepeatGroup.years, 1),
      (RepeatGroup.once, 1),
    ]);
  });

  test('every month sits by its day, which the month going on never moves', () {
    final first = plan(everyMonths: 1, due: DateTime(2026, 1, 1));
    final fifteenth = plan(everyMonths: 1, due: DateTime(2026, 1, 15));
    // On the 2nd, the 1st's payment is due next on 01.01, the 15th's on
    // 12.15: the 1st still comes first.
    expect(
      repeatPlace(
        first,
        due: DateTime(2027, 1, 1),
      ).isBefore(repeatPlace(fifteenth, due: DateTime(2026, 12, 15))),
      isTrue,
    );
    // A yearly one sits by the date this period waits on.
    final yearly = plan(everyMonths: 12, due: DateTime(2026, 3, 15));
    expect(
      repeatPlace(yearly, due: DateTime(2027, 3, 15)),
      DateTime(2027, 3, 15),
    );
  });

  test('the phone carries each recurring payment\'s group from the '
      'computer, and knows a goal (code review)', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final today = DateTime(2026, 10, 7);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await seedDemoIfEmpty(db, today);
    // Two recurring payments, every month and every year, made on the
    // computer.
    final rent = await db.createCategory('Rent');
    final insurance = await db.createCategory('Insurance');
    await db.setCategoryPlan(
      rent,
      CategoryPlan(
        categoryId: rent,
        kind: PlanKind.byDate,
        amount: 100000000,
        start: DateTime(2026, 10, 1),
        due: DateTime(2026, 10, 20),
        everyMonths: 1,
      ),
    );
    await db.setCategoryPlan(
      insurance,
      CategoryPlan(
        categoryId: insurance,
        kind: PlanKind.byDate,
        amount: 120000000,
        start: DateTime(2026, 10, 1),
        due: DateTime(2027, 3, 15),
        everyMonths: 12,
      ),
    );
    final data = await db.loadLedger();
    final snap = snapshotOf(data, today: today, madeAt: today);
    final dated = snap.categories.where((c) => c.due != null).toList();
    expect(dated, isNotEmpty);
    for (final c in dated) {
      final id = int.parse(c.id);
      final type = typeOf(data, id);
      expect(c.goal, type == CategoryType.goal);
      if (type == CategoryType.bill) {
        expect(c.repeat, repeatOf(data.plans[id]!));
        expect(c.repeatAt, isNotNull);
      }
    }
    final groups = {
      for (final c in dated)
        if (c.repeat case final k?) k.group,
    };
    expect(groups, containsAll([RepeatGroup.month, RepeatGroup.years]));
  });

  test('the phone says building up where the computer does: not when what is '
      'left goes back each month, and not for the Safety net', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final today = DateTime(2026, 10, 7);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await seedDemoIfEmpty(db, today);
    Future<int> made(
      String name, {
      required bool spentEach,
      bool rollover = true,
    }) async {
      final id = await db.createCategory(name);
      await db.setCategoryPlan(
        id,
        CategoryPlan(
          categoryId: id,
          kind: PlanKind.each,
          amount: 5000000,
          start: DateTime(2026, 10, 1),
          spentEach: spentEach,
          rollover: rollover,
        ),
      );
      return id;
    }

    final repairs = await made('Car repairs', spentEach: false);
    final swept = await made('Swept', spentEach: false, rollover: false);
    final food = await made('Food', spentEach: true);
    final data = await db.loadLedger();
    final snap = snapshotOf(data, today: today, madeAt: today);
    bool said(int id) =>
        snap.categories.firstWhere((c) => c.id == '$id').buildingUp;
    expect(said(repairs), isTrue);
    expect(said(swept), isFalse);
    expect(said(food), isFalse);
    for (final c in snap.categories.where((c) => c.saved)) {
      expect(c.buildingUp, isFalse);
    }
  });
}
