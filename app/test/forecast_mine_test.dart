import 'package:betterbudget/domain/forecast.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:flutter_test/flutter_test.dart';

/// How much of the forecast's balance is money the account has today, and
/// the day that money is all spent (#803).
void main() {
  RegisterRow row(DateTime date, int amount) => RegisterRow(
    txnId: 0,
    entryId: 0,
    date: date,
    payee: '',
    memo: '',
    amount: amount,
    cleared: Cleared.uncleared,
    scheduled: true,
    kind: RowKind.simple,
    categoryLabel: '',
    categoryId: null,
    splitLines: const [],
  );

  Forecast forecast(
    int start,
    List<(int day, int by)> moves, {
    bool owed = false,
  }) {
    var balance = start;
    final steps = <ForecastStep>[
      for (final (day, by) in moves)
        (
          date: DateTime(2026, 12, day),
          balance: balance += by,
          label: '',
          row: row(DateTime(2026, 12, day), by),
          spending: false,
        ),
    ];
    return Forecast(
      start: DateTime(2026, 12, 1),
      startBalance: start,
      end: DateTime(2026, 12, 31),
      steps: steps,
      payday: null,
      low: start,
      lowDate: DateTime(2026, 12, 1),
      firstShort: null,
      billTotal: 0,
      billCount: 0,
      inTotal: 0,
      owed: owed,
    );
  }

  // 100,000 today. 30,000 out on the 3rd, pay of 50,000 on the 5th, 60,000
  // out on the 8th and 40,000 on the 12th.
  final whole = forecast(100000, [
    (3, -30000),
    (5, 50000),
    (8, -60000),
    (12, -40000),
  ]);

  test('money going out comes from what the account has today first', () {
    expect(whole.mineLeft(), [70000, 70000, 10000, 0]);
    expect(whole.steps.map((s) => s.balance), [70000, 120000, 60000, 20000]);
  });

  test('pay never adds to it, so the money is spent on the 12th', () {
    expect(whole.mineSpentBy, DateTime(2026, 12, 12));
  });

  test('a forecast that never spends it all names no day', () {
    expect(forecast(100000, [(3, -30000)]).mineSpentBy, isNull);
  });

  test('a zoomed stretch carries what was left on its first day', () {
    final z = whole.zoomed(DateTime(2026, 12, 6), DateTime(2026, 12, 31));
    expect(z.startBalance, 120000);
    expect(z.mineAtStart, 70000);
    expect(z.mineLeft(), [10000, 0]);
    expect(z.mineSpentBy, DateTime(2026, 12, 12));
    final after = whole.zoomed(DateTime(2026, 12, 13), DateTime(2026, 12, 31));
    expect(after.mineLeft(), isEmpty);
    expect(after.mineSpentBy, isNull);
  });

  test('two rows on the day it runs out: the one that spends the last', () {
    final f = forecast(10000, [(12, -5000), (12, -20000)]);
    expect(f.mineSpentAt, 1);
    expect(f.mineSpentBy, DateTime(2026, 12, 12));
  });

  test('what goes out on a payday comes from that day\'s pay first', () {
    // 400,000 today; rent of 300,000 on the 10th; on the 15th pay of
    // 1,500,000 and 500,000 moved to savings, whichever the walk puts first.
    for (final day in [
      [(15, -500000), (15, 1500000)],
      [(15, 1500000), (15, -500000)],
    ]) {
      final f = forecast(400000, [(10, -300000), ...day]);
      expect(f.mineLeft(), [100000, 100000, 100000]);
      expect(f.mineSpentBy, isNull);
    }
  });

  test('money moved in or refunded never adds to it', () {
    final f = forecast(50000, [(4, 200000), (6, -30000), (9, -30000)]);
    expect(f.mineLeft(), [50000, 20000, 0]);
    expect(f.mineSpentBy, DateTime(2026, 12, 9));
  });

  test('none on a card, or an account with nothing in it today', () {
    expect(forecast(100000, [(3, -30000)], owed: true).mineLeft(), isEmpty);
    expect(forecast(-5000, [(3, 50000), (8, -10000)]).mineLeft(), isEmpty);
    expect(forecast(0, [(3, 50000)]).mineSpentBy, isNull);
  });
}
