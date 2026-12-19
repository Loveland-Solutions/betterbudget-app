import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/forecast.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

// The amount an account's forecast warns under (#407).
void main() {
  final today = DateTime(2026, 9, 16);

  test('the first day under the amount, and none with none set', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await seedDemoIfEmpty(db, today);
    var data = await db.loadLedger();
    final checking = data.balanceSheetAccounts.first;
    expect(ForecastFloor.of(data, checking), 0);
    expect(underSoon(data, checking, today: today), isNull);
    // ₮4,182,450 today; ₮1,800,000 of rent on 09.20 leaves ₮2,382,450,
    // and the card's ₮640,200 on 09.25 takes it under ₮2,000,000.
    await db.setPreference(ForecastFloor.keyOf(checking.id), '200000000');
    data = await db.loadLedger();
    final f = forecastOf(data, checking, today: today);
    expect(f.floor, 200000000);
    expect(f.firstUnder(f.floor)?.date, DateTime(2026, 9, 25));
    expect(
      underSoon(data, checking, today: today)?.date,
      DateTime(2026, 9, 25),
    );
    // Already under it: the balance says so, not a date.
    await db.setPreference(ForecastFloor.keyOf(checking.id), '500000000');
    data = await db.loadLedger();
    expect(
      forecastOf(data, checking, today: today).firstUnder(500000000)?.date,
      today,
    );
    expect(underSoon(data, checking, today: today), isNull);
  });

  test('a card and a wallet have none', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await seedDemoIfEmpty(db, today);
    final data = await db.loadLedger();
    for (final a in data.balanceSheetAccounts.where(
      (a) => a.isOwed || a.isCash,
    )) {
      await db.setPreference(ForecastFloor.keyOf(a.id), '100000000');
    }
    final after = await db.loadLedger();
    for (final a in after.balanceSheetAccounts.where(
      (a) => a.isOwed || a.isCash,
    )) {
      expect(ForecastFloor.of(after, a), 0);
      expect(forecastOf(after, a, today: today).floor, 0);
    }
  });
}
