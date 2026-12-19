import 'package:betterbudget/domain/forecast.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:flutter_test/flutter_test.dart';

/// A stretch of the forecast, as the chart draws it after a drag (#805).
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
  // Each step's row carries what it moved the balance by, as
  // [buildForecast]'s do.
  final last = <int>[100000];
  ForecastStep step(int day, int balance, {bool spending = false}) {
    final by = balance - last.last;
    last.add(balance);
    return (
      date: DateTime(2026, 12, day),
      balance: balance,
      label: '',
      row: row(DateTime(2026, 12, day), by),
      spending: spending,
    );
  }

  // 100,000 on the 1st; a day's spending of 10,000 on the 3rd and the 12th;
  // a bill takes it to −20,000 on the 10th, pay brings it back on the 20th.
  final whole = Forecast(
    start: DateTime(2026, 12, 1),
    startBalance: 100000,
    end: DateTime(2026, 12, 31),
    steps: [
      step(3, 90000, spending: true),
      step(10, -20000),
      step(12, -30000, spending: true),
      step(20, 170000),
    ],
    payday: null,
    low: -30000,
    lowDate: DateTime(2026, 12, 12),
    firstShort: DateTime(2026, 12, 10),
    firstShortBalance: -20000,
    billTotal: 110000,
    billCount: 1,
    inTotal: 200000,
    spendingTotal: 20000,
    heldBack: [row(DateTime(2026, 12, 31), 50000)],
  );

  test('starts at the balance its first day begins with', () {
    final z = whole.zoomed(DateTime(2026, 12, 5), DateTime(2026, 12, 15));
    expect(z.start, DateTime(2026, 12, 5));
    expect(z.end, DateTime(2026, 12, 15));
    expect(z.startBalance, 90000);
    expect(z.steps.map((s) => s.date.day), [10, 12]);
    expect(z.endBalance, -30000);
  });

  test('its lowest point and first shortfall are the ones in view', () {
    final z = whole.zoomed(DateTime(2026, 12, 15), DateTime(2026, 12, 25));
    expect(z.low, -30000);
    expect(z.lowDate, DateTime(2026, 12, 15));
    expect(z.firstShort, DateTime(2026, 12, 15));
    final after = whole.zoomed(DateTime(2026, 12, 21), DateTime(2026, 12, 31));
    expect(after.low, 170000);
    expect(after.isShort, isFalse);
  });

  test('rows held back past the end only when it runs to the end', () {
    expect(
      whole.zoomed(DateTime(2026, 12, 5), DateTime(2026, 12, 15)).heldBack,
      isEmpty,
    );
    expect(
      whole.zoomed(DateTime(2026, 12, 5), DateTime(2026, 12, 31)).heldBack,
      hasLength(1),
    );
  });

  test('the band keeps what the budget spent before the first day', () {
    expect(whole.bandBefore(DateTime(2026, 12, 1)), 0);
    expect(whole.bandBefore(DateTime(2026, 12, 5)), -10000);
    expect(whole.bandBefore(DateTime(2026, 12, 15)), -20000);
  });

  test('steps on its first and last day are in it', () {
    final z = whole.zoomed(DateTime(2026, 12, 10), DateTime(2026, 12, 20));
    expect(z.steps.map((s) => s.date.day), [10, 12, 20]);
    expect(z.startBalance, 90000);
    expect(z.firstShort, DateTime(2026, 12, 10));
    expect(z.firstShortBalance, -20000);
  });

  test('the key counts only the days in view', () {
    final z = whole.zoomed(DateTime(2026, 12, 5), DateTime(2026, 12, 15));
    expect(z.billTotal, 110000);
    expect(z.billCount, 1);
    expect(z.spendingTotal, 10000);
    expect(z.inTotal, 0);
    final pay = whole.zoomed(DateTime(2026, 12, 15), DateTime(2026, 12, 31));
    expect(pay.billTotal, 0);
    expect(pay.inTotal, 200000);
  });

  test('today at exactly nothing is not short until it goes lower', () {
    final f = Forecast(
      start: DateTime(2026, 12, 1),
      startBalance: 0,
      end: DateTime(2026, 12, 31),
      steps: [
        (
          date: DateTime(2026, 12, 20),
          balance: -5000,
          label: '',
          row: row(DateTime(2026, 12, 20), -5000),
          spending: false,
        ),
      ],
      payday: null,
      low: -5000,
      lowDate: DateTime(2026, 12, 20),
      firstShort: DateTime(2026, 12, 20),
      billTotal: 5000,
      billCount: 1,
      inTotal: 0,
    );
    expect(
      f.zoomed(DateTime(2026, 12, 1), DateTime(2026, 12, 10)).isShort,
      isFalse,
    );
    // A later day at nothing is short: that is what the bills left.
    expect(
      f.zoomed(DateTime(2026, 12, 2), DateTime(2026, 12, 10)).isShort,
      isTrue,
    );
  });

  test('a card keeps its low at the start, and its band runs its way', () {
    final card = Forecast(
      start: DateTime(2026, 12, 1),
      startBalance: 50000,
      end: DateTime(2026, 12, 31),
      steps: [
        (
          date: DateTime(2026, 12, 4),
          balance: 60000,
          label: '',
          row: row(DateTime(2026, 12, 4), -10000),
          spending: true,
        ),
        (
          date: DateTime(2026, 12, 8),
          balance: 80000,
          label: '',
          row: row(DateTime(2026, 12, 8), -20000),
          spending: false,
        ),
      ],
      payday: null,
      low: 50000,
      lowDate: DateTime(2026, 12, 1),
      firstShort: null,
      billTotal: 20000,
      billCount: 1,
      inTotal: 0,
      owed: true,
    );
    final z = card.zoomed(DateTime(2026, 12, 6), DateTime(2026, 12, 20));
    expect(z.startBalance, 60000);
    expect(z.low, 60000);
    expect(z.lowDate, DateTime(2026, 12, 6));
    expect(z.isShort, isFalse);
    // Owed goes up as the budget is spent: the dashed line starts below.
    expect(card.bandBefore(DateTime(2026, 12, 6)), 10000);
  });
}
