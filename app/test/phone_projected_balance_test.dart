// Projected Balance on the phone's Ledger (owner, 2026-12-25): the
// computer's bars on lines, a bar's sum under it, and the two parts of the
// header that collapse. The figures themselves are in
// `forecast_bars_test.dart`.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/forecast_bars.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/sync.dart' show SyncKeys;
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  Finder key(String k) => find.byKey(ValueKey(k));

  /// A household paid twice a month, with groceries, transport and rent,
  /// amounts as long as a real household's; the Ledger open on its bank
  /// account, or its [savings]. [tuition] is a payment the account can't meet;
  /// [latePay] was due two days ago and isn't confirmed.
  Future<({AppDatabase db, int bank, LedgerData Function() data})> open(
    WidgetTester tester, {
    DateTime? tuition,
    bool pay = true,
    bool savings = false,
    bool latePay = false,
  }) async {
    late AppDatabase db;
    late LedgerData data;
    late int bank;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      bank = data.openAccounts.firstWhere((a) => a.name == 'TDB Checking').id;
      int category(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      await db.softDeleteMany([
        for (final r in data.registerFor(bank).scheduled) r.txnId,
      ]);
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 10, 6),
        today: phoneNow,
        payee: 'Altan Gadas LLC',
        counterAccountId: await db.incomeCategory(),
        amount: 1500000000,
      );
      if (pay) {
        await db.savePaySchedule(
          accountId: bank,
          amount: 640000000,
          payee: 'Altan Gadas LLC',
          rule: PayRule.twiceMonthly,
          day1: 10,
          day2: 25,
          today: phoneNow,
        );
      }
      for (final (name, amount) in [
        ('Groceries', 420000000),
        ('Transport', 180000000),
      ]) {
        await db.setCategoryPlan(
          category(name),
          CategoryPlan(
            categoryId: category(name),
            kind: PlanKind.each,
            amount: amount,
            start: DateTime(2026, 10),
            spentEach: true,
            paidFrom: bank,
          ),
        );
      }
      await db.setCategoryPlan(
        category('Housing'),
        CategoryPlan(
          categoryId: category('Housing'),
          kind: PlanKind.byDate,
          amount: 580000000,
          start: DateTime(2026, 10),
          due: DateTime(2026, 10, 20),
          everyMonths: 1,
          paidFrom: bank,
        ),
      );
      await db.ensurePlanBills(phoneNow, only: category('Housing'));
      if (tuition != null) {
        await db.postTransaction(
          date: tuition,
          scheduled: true,
          payee: 'School tuition',
          lines: [
            (accountId: bank, amount: -4000000000, cleared: Cleared.uncleared),
            (
              accountId: category('Tuition'),
              amount: 4000000000,
              cleared: Cleared.uncleared,
            ),
          ],
        );
      }
      if (latePay) {
        await db.postTransaction(
          date: DateTime(2026, 10, 5),
          scheduled: true,
          payee: 'Altan Gadas LLC',
          lines: [
            (accountId: bank, amount: 250000000, cleared: Cleared.uncleared),
            (
              accountId: await db.incomeCategory(),
              amount: -250000000,
              cleared: Cleared.uncleared,
            ),
          ],
        );
      }
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    store.registerRequest.value = savings
        ? data.openAccounts.firstWhere((a) => a.name == 'Khan Savings').id
        : bank;
    await tester.pumpAndSettle();
    return (db: db, bank: bank, data: () => data);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await settle(tester);
  }

  /// The top of the page, for a picture.
  Future<void> top(WidgetTester tester) async {
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 900));
    await tester.pumpAndSettle();
  }

  String said(WidgetTester tester, String k) =>
      tester.widget<Text>(key(k)).data!;

  testWidgets('every bar has its whole amount beside it, the computer\'s own '
      'figures; the dropdown looks a year ahead, for the computer too', (
    tester,
  ) async {
    final it = await open(tester, tuition: DateTime(2027, 5, 3));
    void same() {
      final data = it.data(), today = dateOnly(phoneNow);
      final ahead = BarsAhead.parse(data.prefs[BarsAhead.prefKey], today);
      final bars = forecastBars(
        data,
        data.accounts[it.bank]!,
        today: today,
        until: ahead.endFrom(today),
      ).view(ahead);
      for (final (i, b) in bars.indexed) {
        expect(said(tester, 'projected-amount-$i'), formatRounded(b.left));
      }
      expect(key('projected-amount-${bars.length}'), findsNothing);
    }

    expect(find.text('Projected Balance*'), findsOneWidget);
    expect(find.text('*Based on budgeted spending'), findsOneWidget);
    expect(find.text('3 months'), findsOneWidget);
    // Its chevron is right under the balance's (owner, 2026-12-25).
    expect(
      tester.getCenter(key('projected-toggle')).dx,
      tester
          .getCenter(
            find.descendant(
              of: key('account-balance-toggle'),
              matching: find.byType(Icon),
            ),
          )
          .dx,
    );
    expect(said(tester, 'projected-says'), 'Runs out on 05.03');
    same();
    // A tap on the warning, about a day past the bars drawn: its sum.
    await tap(tester, 'projected-says');
    expect(key('projected-sum'), findsOneWidget);
    expect(find.textContaining('School tuition'), findsOneWidget);
    await tap(tester, 'projected-says');
    expect(key('projected-sum'), findsNothing);

    await tap(tester, 'projected-ahead');
    await tap(tester, 'projected-ahead-12');
    expect(it.data().prefs[BarsAhead.prefKey], '12');
    expect(find.text('1 year'), findsOneWidget);
    expect(find.text('May'), findsOneWidget);
    same();
    await top(tester);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_projected_year.png'),
    );
  }, tags: 'picture');

  testWidgets('a tap on a bar opens its sum under it, and a dated line opens '
      'its row in the list', (tester) async {
    final it = await open(tester);
    await top(tester);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_projected.png'),
    );
    // Nothing to warn about: nothing is said.
    expect(key('projected-says'), findsNothing);
    await tap(tester, 'projected-bar-0');
    expect(find.text('Working Balance today'), findsOneWidget);
    await top(tester);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_projected_sum.png'),
    );
    // Another bar takes its place, the same one again closes it.
    await tap(tester, 'projected-bar-1');
    expect(find.text('Working Balance today'), findsNothing);
    expect(key('projected-sum'), findsOneWidget);
    final data = it.data();
    final bar = forecastBars(
      data,
      data.accounts[it.bank]!,
      today: phoneNow,
    ).view(BarsAhead.usual)[1];
    final rent = bar.lines.indexWhere((l) => l.row != null && l.amount < 0);
    await tap(tester, 'projected-line-$rent');
    // The scheduled row, open on its own tab.
    expect(find.text('Confirm'), findsWidgets);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 3000));
    await tester.pumpAndSettle();
    // Its sum was kept open meanwhile.
    expect(key('projected-sum'), findsOneWidget);
    await tap(tester, 'projected-bar-1');
    expect(key('projected-sum'), findsNothing);
  }, tags: 'picture');

  testWidgets('the balances and Projected Balance collapse, each by itself, '
      'and the phone keeps them so', (tester) async {
    final it = await open(tester, tuition: DateTime(2027, 5, 3));
    await tap(tester, 'account-balance-toggle');
    expect(key('account-working'), findsOneWidget);
    expect(key('account-cleared'), findsNothing);
    expect(key('account-reconcile'), findsNothing);
    expect(key('account-import'), findsNothing);
    expect(key('projected-amount-0'), findsOneWidget);
    await tap(tester, 'projected-toggle');
    expect(key('projected-amount-0'), findsNothing);
    expect(key('projected-ahead'), findsNothing);
    // The danger is still said.
    expect(said(tester, 'projected-says'), 'Runs out on 05.03');
    // This phone's own, never sent to a computer.
    expect(SyncKeys.balanceShut, startsWith(SyncKeys.prefix));
    expect(it.data().prefs[SyncKeys.balanceShut], '1');
    expect(it.data().prefs[SyncKeys.projectedShut], '1');
    await top(tester);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_projected_collapsed.png'),
    );
    // Opened afresh, from what was kept.
    await tester.pumpWidget(const SizedBox());
    final again = await pumpPhone(
      tester,
      snapshot: snapshotOf(it.data(), today: phoneNow, madeAt: phoneNow),
    );
    again.registerRequest.value = it.bank;
    await tester.pumpAndSettle();
    expect(key('account-cleared'), findsNothing);
    expect(key('projected-amount-0'), findsNothing);
    await tester.tap(key('account-balance-toggle'));
    await tester.tap(key('projected-toggle'));
    await tester.pump();
    expect(key('account-cleared'), findsOneWidget);
    expect(key('projected-amount-0'), findsOneWidget);
    await tester.pumpAndSettle();
  }, tags: 'picture');

  testWidgets('late pay is said in every bar, which are all without it '
      '(#874)', (tester) async {
    await open(tester, latePay: true);
    for (final i in [0, 1, 3]) {
      await tap(tester, 'projected-bar-$i');
      expect(
        find.text(
          'Altan Gadas LLC, ₮2,500,000, was due on 10.05. It isn’t counted '
          'until you confirm that it arrived.',
        ),
        findsOneWidget,
        reason: 'bar $i',
      );
      await tap(tester, 'projected-bar-$i');
    }
  });

  testWidgets('Accounts says the day it runs out, as Ledger does; there is no '
      'Warn under (#874)', (tester) async {
    final it = await open(tester, tuition: DateTime(2027, 5, 3));
    expect(said(tester, 'projected-says'), 'Runs out on 05.03');
    await tap(tester, 'projected-bar-0');
    expect(find.textContaining('Warn under'), findsNothing);
    await toBudget(tester);
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    expect(said(tester, 'runs-out-${it.bank}'), 'Runs out on 05.03');
  });

  testWidgets('with no regular income yet, an account that holds up asks for '
      'it', (tester) async {
    final it = await open(tester, pay: false, savings: true);
    expect(it.data().paySchedules, isEmpty);
    expect(said(tester, 'projected-says'), 'Add your regular income');
    await tap(tester, 'projected-says');
    expect(key('pay-page'), findsOneWidget);
  });

  testWidgets(
    'a card\'s header collapses too, its forecast\'s line as it was',
    (tester) async {
      final it = await open(tester);
      final card = it.data().openAccounts.firstWhere((a) => a.isOwed);
      await tester.tap(key('register-account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(card.name).last);
      await tester.pumpAndSettle();
      expect(key('projected-toggle'), findsNothing);
      await tap(tester, 'account-balance-toggle');
      expect(key('account-working'), findsOneWidget);
      expect(key('account-reconcile'), findsNothing);
      await tap(tester, 'account-forecast-toggle');
      expect(key('forecast-chart'), findsOneWidget);
    },
  );
}
