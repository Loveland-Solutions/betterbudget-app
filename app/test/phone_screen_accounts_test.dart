// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/forecast.dart'
    show ForecastSpan, forecastOf;
import 'package:betterbudget/domain/ledger.dart'
    show
        AccountInfo,
        AccountType,
        CategoryPlan,
        Cleared,
        LedgerData,
        PlanKind,
        RegisterRow;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  testWidgets('a card paid past what was owed says the bank owes you, in the '
      'list and on its page (#837)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int card;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      card = await db.addAccount(name: 'Overpaid', type: AccountType.liability);
      final checking = (await db.loadLedger()).balanceSheetAccounts.first.id;
      await db.postTransaction(
        date: phoneNow,
        lines: [
          (accountId: checking, amount: -5000000, cleared: Cleared.uncleared),
          (accountId: card, amount: 5000000, cleared: Cleared.uncleared),
        ],
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    await toBudget(tester);
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ValueKey('open-account-$card')));
    await tester.pumpAndSettle();
    expect(find.text('Bank owes you ₮50,000.00'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('open-account-$card')));
    await tester.pumpAndSettle();
    expect(find.text('Bank owes you'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('account-working'))).data,
      '₮50,000.00',
    );
  });

  testWidgets('a card cleared past what was owed has no minus on Cleared; '
      'before it clears, the lines still add up', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int card;
    late int payment;
    Future<void> show() async {
      await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      await toBudget(tester);
      await tester.tap(find.text('Accounts'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(ValueKey('open-account-$card')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('open-account-$card')));
      await tester.pumpAndSettle();
    }

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      card = await db.addAccount(name: 'Overpaid', type: AccountType.liability);
      final checking = (await db.loadLedger()).balanceSheetAccounts.first.id;
      Future<void> move(int amount, Cleared cleared) => db.postTransaction(
        date: phoneNow,
        lines: [
          (accountId: checking, amount: -amount, cleared: Cleared.uncleared),
          (accountId: card, amount: amount, cleared: cleared),
        ],
      );
      // ₮10,000 owed, then ₮60,000 paid.
      await move(-1000000, Cleared.cleared);
      await move(6000000, Cleared.uncleared);
      data = await db.loadLedger();
      payment = data
          .registerFor(card)
          .posted
          .firstWhere((r) => r.cleared == Cleared.uncleared)
          .entryId;
    });
    addTearDown(() => tester.runAsync(db.close));

    Finder says(String key, String amount) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.textContaining(amount),
      matchRoot: true,
    );
    await show();
    expect(find.text('Bank owes you'), findsOneWidget);
    expect(says('account-cleared', '₮10,000'), findsOneWidget);
    expect(says('account-uncleared', '−₮60,000'), findsOneWidget);

    await tester.runAsync(() async {
      await db.setClearedMany({payment: Cleared.cleared});
      data = await db.loadLedger();
    });
    await tester.pumpWidget(const SizedBox());
    await show();
    expect(find.text('Bank owes you'), findsOneWidget);
    expect(says('account-cleared', '₮50,000'), findsOneWidget);
    expect(says('account-cleared', '−'), findsNothing);
  });

  testWidgets(
    'Accounts shows Net worth and which account runs out; a tap opens '
    'the Ledger on it with its header, which says so too (#529)',
    (tester) async {
      late AppDatabase db;
      late LedgerData data;
      late int tight;
      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, phoneNow);
        tight = await db.addAccount(name: 'Tight', type: AccountType.asset);
        final rent = await db.createCategory('Rent');
        // A bill ten days ahead the account can't meet.
        await db.postTransaction(
          date: DateTime(2026, 10, 17),
          scheduled: true,
          lines: [
            (accountId: tight, amount: -50000000, cleared: Cleared.uncleared),
            (accountId: rent, amount: 50000000, cleared: Cleared.uncleared),
          ],
        );
        data = await db.loadLedger();
      });
      addTearDown(() => tester.runAsync(db.close));
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = (act) => source.act(act);
      await toBudget(tester);
      await tester.tap(find.text('Accounts'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('net-worth')), findsOneWidget);
      expect(find.byKey(const ValueKey('net-worth-MNT')), findsOneWidget);
      expect(find.text('Bank'), findsOneWidget);
      expect(find.byKey(ValueKey('runs-out-$tight')), findsOneWidget);
      expect(find.text('Runs out on 10.17'), findsOneWidget);
      // A tap opens the Ledger on that account, its header over its rows.
      await tester.tap(find.byKey(ValueKey('open-account-$tight')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('account-header-$tight')), findsOneWidget);
      expect(find.byKey(const ValueKey('account-working')), findsOneWidget);
      expect(find.byKey(const ValueKey('account-cleared')), findsOneWidget);
      expect(find.text('Never reconciled'), findsOneWidget);
      expect(find.textContaining('10.17'), findsWidgets);
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_account.png'),
      );
    },
    tags: 'picture',
  );

  /// A wallet with ₮1,000,000 in it, ₮500,000 to come and ₮1,200,000 to
  /// pay after it: a wallet keeps the forecast's line (a bank account has
  /// Projected Balance, `phone_projected_balance_test.dart`).
  Future<int> wallet(AppDatabase db) async {
    final id = await db.createAccount(
      name: 'Pocket',
      type: AccountType.asset,
      currency: Currency.mnt,
      cash: true,
    );
    final gifts = await db.createCategory('Presents');
    for (final (date, amount, scheduled) in [
      (DateTime(2026, 10, 1), 100000000, false),
      (DateTime(2026, 10, 20), 50000000, true),
      (DateTime(2026, 11, 3), -120000000, true),
    ]) {
      await db.postTransaction(
        date: date,
        scheduled: scheduled,
        lines: [
          (accountId: id, amount: amount, cleared: Cleared.uncleared),
          (accountId: gifts, amount: -amount, cleared: Cleared.uncleared),
        ],
      );
    }
    return id;
  }

  testWidgets('a wallet\'s Forecast opens its line, and keeps the range '
      'chosen', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int pocket;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      pocket = await wallet(db);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    store.registerRequest.value = pocket;
    await tester.pumpAndSettle();
    expect(find.text('Projected Balance*'), findsNothing);
    expect(find.byKey(const ValueKey('forecast-chart')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('account-forecast-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('forecast-chart')), findsOneWidget);
    // A sideways drag across the chart looks closer at those days
    // (#807); Zoom out, between the dates under it, goes back.
    final chart = find.byKey(const ValueKey('forecast-chart-drag'));
    final zoomOut = find.byKey(const ValueKey('forecast-zoom-out'));
    final box = tester.getRect(chart);
    Future<void> drag() async {
      await tester.dragFrom(
        box.centerLeft + Offset(box.width * 0.1, 0),
        Offset(box.width * 0.5, 0),
      );
      await tester.pumpAndSettle();
    }

    expect(zoomOut, findsNothing);
    await drag();
    expect(zoomOut, findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_forecast_zoomed.png'),
    );
    await tester.tap(zoomOut);
    await tester.pumpAndSettle();
    expect(zoomOut, findsNothing);
    // Another range drops the zoom.
    await drag();
    expect(zoomOut, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forecast-span-days90')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(data.prefs['forecast.span'], 'days90');
    expect(zoomOut, findsNothing);
  }, tags: 'picture');

  testWidgets('the forecast\'s chart is gray for the money the account has '
      'today and blue for what comes in after, with a gold dot on the day '
      'today\'s money is all spent, each named under it (#811)', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    late int pocket;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      pocket = await wallet(db);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final checking = data.accounts[pocket]!;
    final f = forecastOf(
      data,
      checking,
      today: phoneNow,
      span: ForecastSpan.days30,
    );
    // The day the forecast itself works out, with the budget's
    // day-to-day spending counted too.
    final day = f.mineSpentBy!;
    String two(int v) => v.toString().padLeft(2, '0');
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    await toBudget(tester);
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-account-${checking.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-forecast-toggle')));
    await tester.pumpAndSettle();
    String part(String key) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(ValueKey('forecast-part-$key')),
            matching: find.byType(Text),
          ),
        )
        .data!;
    expect(part('mine'), 'Money you have today');
    expect(part('to-come'), 'Money in after today');
    expect(
      part('spent'),
      'Today\'s money spent ${two(day.month)}.${two(day.day)}',
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_forecast_parts.png'),
    );
  }, tags: 'picture');

  testWidgets('the Forecast\'s day-to-day line opens the worst case, the '
      'computer\'s two boxes on a sheet (#760)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int checking;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      checking = await wallet(db);
      final food = data.categories.firstWhere((c) => c.name == 'Groceries');
      await db.setCategoryPlan(
        food.id,
        CategoryPlan(
          categoryId: food.id,
          kind: PlanKind.each,
          amount: 120000000,
          start: DateTime(2026, 9, 1),
        ),
      );
      await db.setCategoryMoney(
        food.id,
        currency: Currency.mnt,
        paidFrom: checking,
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    await toBudget(tester);
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-account-$checking')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-forecast-toggle')));
    await tester.pumpAndSettle();
    final line = find.byKey(const ValueKey('forecast-worst-chip'));
    await tester.ensureVisible(line);
    await tester.pumpAndSettle();
    expect(find.textContaining('all at once'), findsNothing);
    await tester.tap(line);
    await tester.pumpAndSettle();
    expect(find.text("Spend what's left today"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forecast-worst-at-once')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(data.prefs['forecast.atOnce'], 'yes');
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_worst_case.png'),
    );
    await tester.tap(find.byKey(const ValueKey('forecast-worst-done')));
    await tester.pumpAndSettle();
    expect(find.textContaining('all at once'), findsOneWidget);
  }, tags: 'picture');

  testWidgets('the phone\'s Funds box spends a Fund today too, and the line '
      'says so (#760)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int checking;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      checking = await wallet(db);
      final food = data.categories.firstWhere((c) => c.name == 'Groceries');
      await db.setCategoryPlan(
        food.id,
        CategoryPlan(
          categoryId: food.id,
          kind: PlanKind.each,
          amount: 120000000,
          start: DateTime(2026, 9, 1),
        ),
      );
      await db.setCategoryMoney(
        food.id,
        currency: Currency.mnt,
        paidFrom: checking,
      );
      final car = await db.createCategory('Car repairs');
      await db.setCategoryPlan(
        car,
        CategoryPlan(
          categoryId: car,
          kind: PlanKind.each,
          amount: 30000000,
          start: DateTime(2026, 9, 1),
          spentEach: false,
        ),
      );
      await db.setCategoryMoney(
        car,
        currency: Currency.mnt,
        paidFrom: checking,
      );
      await db.setBudgetAmount(
        car,
        DateTime(2026, 10, 1),
        DateTime(2026, 10, 31),
        30000000,
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    await toBudget(tester);
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-account-$checking')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-forecast-toggle')));
    await tester.pumpAndSettle();
    final line = find.byKey(const ValueKey('forecast-worst-chip'));
    await tester.ensureVisible(line);
    await tester.pumpAndSettle();
    expect(find.textContaining('Money put aside −'), findsNothing);
    // What the Fund holds is said under the chart (#417).
    expect(find.byKey(const ValueKey('forecast-put-aside')), findsOneWidget);
    await tester.tap(line);
    await tester.pumpAndSettle();
    expect(
      find.text('Count the money put aside as spent today'),
      findsOneWidget,
    );
    expect(find.text('Car repairs: ₮300,000.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forecast-worst-funds')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(data.prefs['forecast.funds'], 'yes');
    expect(data.prefs['forecast.atOnce'], isNull);
    await tester.tap(find.byKey(const ValueKey('forecast-worst-done')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Money put aside −'), findsOneWidget);
    // Counted as spent now, so not said to be there as well.
    expect(find.byKey(const ValueKey('forecast-put-aside')), findsNothing);
  });

  group('reconcile on the phone (#530)', () {
    /// A bank account, Statement, with ₮100,000 in and ₮30,000 out cleared
    /// and ₮8,000 out not cleared: ₮70,000 cleared here.
    Future<({AppDatabase db, int bank, int cash})> ledger(
      WidgetTester tester,
    ) async {
      late AppDatabase db;
      late int bank, cash;
      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, phoneNow);
        bank = await db.addAccount(name: 'Statement', type: AccountType.asset);
        cash = await db.createAccount(
          name: 'Pocket',
          type: AccountType.asset,
          currency: Currency.mnt,
          cash: true,
        );
        final food = await db.createCategory('Food');
        Future<int> row(int day, String payee, int amount, Cleared c) =>
            db.postTransaction(
              date: DateTime(2026, 10, day),
              payee: payee,
              lines: [
                (accountId: bank, amount: amount, cleared: c),
                (accountId: food, amount: -amount, cleared: Cleared.uncleared),
              ],
            );
        await row(1, 'Pay', 10000000, Cleared.cleared);
        await row(2, 'Nomin', -3000000, Cleared.cleared);
        await row(3, 'Unitel', -800000, Cleared.uncleared);
        await db.postTransaction(
          date: DateTime(2026, 10, 4),
          payee: 'Taxi',
          lines: [
            (accountId: cash, amount: -500000, cleared: Cleared.uncleared),
            (accountId: food, amount: 500000, cleared: Cleared.uncleared),
          ],
        );
        await db.postCount(
          accountId: cash,
          date: DateTime(2026, 10, 5),
          counted: 2000000,
          categoryId: food,
        );
      });
      addTearDown(() => tester.runAsync(db.close));
      return (db: db, bank: bank, cash: cash);
    }

    /// Types the bank's balance and puts the keyboard away, as Done does.
    /// The Food category's id.
    int data0(LedgerData d) =>
        d.categories.firstWhere((c) => c.name == 'Food').id;

    Future<void> typeBalance(WidgetTester tester, String typed) async {
      await tester.enterText(
        find.byKey(const ValueKey('reconcile-balance')),
        typed,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }

    testWidgets('Reconcile in the header: the bank\'s balance typed, a row '
        'cleared by its symbol until it matches, Lock with Undo, and Undo '
        'this reconcile on a locked row', (tester) async {
      final made = await ledger(tester);
      final db = made.db, bank = made.bank;
      late LedgerData data;
      await tester.runAsync(() async => data = await db.loadLedger());
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = (act) => source.act(act);
      Future<void> settle() async {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
      }

      List<RegisterRow> rows() => data.registerFor(bank).posted;
      store.registerRequest.value = bank;
      await tester.pumpAndSettle();
      expect(find.text('Never reconciled'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('account-reconcile')));
      await tester.pumpAndSettle();
      // The card takes the header's place, and Cancel and Lock the tabs'.
      expect(find.byKey(ValueKey('reconcile-card-$bank')), findsOneWidget);
      expect(find.byKey(ValueKey('account-header-$bank')), findsNothing);
      expect(find.byKey(const ValueKey('to-budget')), findsNothing);
      // Nothing typed: the bank's number is asked for, and nothing locks.
      expect(find.text('Not the “available” balance'), findsOneWidget);
      expect(find.text('Not reconciled, through 10.07'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('reconcile-lock')))
            .onPressed,
        isNull,
      );
      // While the number is being typed no way out is offered: every digit
      // on the way is a difference.
      await tester.enterText(
        find.byKey(const ValueKey('reconcile-balance')),
        '62',
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('reconcile-adjust')), findsNothing);
      expect(find.byKey(const ValueKey('reconcile-lock')), findsOneWidget);
      await typeBalance(tester, '62000');
      expect(find.text('Bank is lower'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('reconcile-off'))).data,
        '₮8,000',
      );
      expect(
        find.text('Unitel on 10.03 is ₮8,000 and isn’t cleared'),
        findsOneWidget,
      );
      // Not matching: the way out is named, with its amount.
      expect(find.text('Take ₮8,000 off the balance and lock'), findsOneWidget);
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_reconcile.png'),
      );
      // A cleared row says the cleared balance after it; an uncleared one
      // has none until its symbol is tapped.
      final unitel = rows().firstWhere((r) => r.txnPayee == 'Unitel');
      expect(
        find.byKey(ValueKey('reconcile-balance-${unitel.entryId}')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(ValueKey('reconcile-tick-${unitel.entryId}')),
      );
      await settle();
      expect(
        find.byKey(ValueKey('reconcile-balance-${unitel.entryId}')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('reconcile-matches')), findsOneWidget);
      // No snack bar for a tick: the symbol changing says it.
      expect(find.byKey(const ValueKey('row-acted')), findsNothing);
      // A second tap takes it back, and a third clears it again.
      await tester.tap(
        find.byKey(ValueKey('reconcile-tick-${unitel.entryId}')),
      );
      await settle();
      expect(find.byKey(const ValueKey('reconcile-matches')), findsNothing);
      expect(find.byKey(const ValueKey('row-refused')), findsNothing);
      await tester.tap(
        find.byKey(ValueKey('reconcile-tick-${unitel.entryId}')),
      );
      await settle();
      expect(find.byKey(const ValueKey('reconcile-matches')), findsOneWidget);
      // Add is still there, for a row the bank shows and the ledger lacks.
      expect(find.byKey(const ValueKey('add-transaction')), findsOneWidget);
      expect(find.text('Lock 3 transactions'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reconcile-lock')));
      await settle();
      expect(rows().every((r) => r.cleared == Cleared.reconciled), isTrue);
      expect(
        find.text('Statement reconciled through 10.07 · 3 locked'),
        findsOneWidget,
      );
      // The header and the tabs are back.
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      expect(find.text('Last reconciled on 10.07'), findsOneWidget);
      // Its Undo takes the locks off.
      await tester.tap(find.text('Undo'));
      await settle();
      expect(rows().every((r) => r.cleared == Cleared.cleared), isTrue);
      expect(find.text('Never reconciled'), findsOneWidget);

      // Locked again, then taken back from a locked row, whenever.
      await tester.tap(find.byKey(const ValueKey('account-reconcile')));
      await tester.pumpAndSettle();
      await typeBalance(tester, '62000');
      await tester.tap(find.byKey(const ValueKey('reconcile-lock')));
      await settle();
      expect(rows().every((r) => r.cleared == Cleared.reconciled), isTrue);
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nomin'));
      await tester.pumpAndSettle();
      expect(
        find.text('Reconciled on 10.07 · date and amount locked'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('row-unreconcile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('row-unreconcile')));
      await settle();
      expect(rows().every((r) => r.cleared == Cleared.cleared), isTrue);
      expect(
        find.text('Reconcile of 10.07 undone · 3 rows back to cleared'),
        findsOneWidget,
      );
    }, tags: 'picture');

    testWidgets('a difference nobody can find goes in as an adjustment, and '
        'Cancel leaves the reconcile with the rows as they are', (
      tester,
    ) async {
      final made = await ledger(tester);
      final db = made.db, bank = made.bank;
      late LedgerData data;
      await tester.runAsync(() async => data = await db.loadLedger());
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = (act) => source.act(act);
      Future<void> settle() async {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
      }

      store.registerRequest.value = bank;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account-reconcile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reconcile-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('account-header-$bank')), findsOneWidget);
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      // Back leaves the reconcile too, not the app.
      await tester.tap(find.byKey(const ValueKey('account-reconcile')));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('account-header-$bank')), findsOneWidget);
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('account-reconcile')));
      await tester.pumpAndSettle();
      await typeBalance(tester, '75000');
      expect(find.text('Bank is higher'), findsOneWidget);
      // No one row is ₮5,000.
      expect(
        find.text(
          '₮8,000 of your transactions aren’t cleared yet. If the bank shows '
          'them, mark them cleared first.',
        ),
        findsOneWidget,
      );
      // Unitel is still uncleared: what the adjustment does is said first,
      // with the numbers, and Cancel leaves everything as it is.
      await tester.tap(find.byKey(const ValueKey('reconcile-adjust')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          '1 transaction through 10.07 isn’t cleared, and stays that way.',
        ),
        findsOneWidget,
      );
      await drawing(tester, 'phone_reconcile_adjust_ask');
      expect(find.text('Working Balance will be ₮67,000.'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('reconcile-adjust-ask-cancel')),
      );
      await tester.pumpAndSettle();
      expect(data.registerFor(bank).posted, hasLength(3));
      expect(find.byKey(ValueKey('reconcile-card-$bank')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reconcile-adjust')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reconcile-adjust-ask-go')));
      await settle();
      expect(
        find.text(
          'Statement reconciled through 10.07 · 2 locked · '
          '₮5,000 adjustment added',
        ),
        findsOneWidget,
      );
      final rows = data.registerFor(bank).posted;
      expect(rows, hasLength(4));
      expect(rows.where((r) => r.cleared == Cleared.reconciled), hasLength(3));
      expect(data.summaryFor(bank).cleared, 7500000);
      await tester.tap(find.text('Undo'));
      await settle();
      expect(data.registerFor(bank).posted, hasLength(3));
      expect(data.summaryFor(bank).cleared, 7000000);
    });

    testWidgets('the reconcile fits a small phone with large text', (
      tester,
    ) async {
      final made = await ledger(tester);
      late LedgerData data;
      await tester.runAsync(() async => data = await made.db.loadLedger());
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
        size: const Size(360, 640),
      );
      store.registerRequest.value = made.bank;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account-reconcile')));
      await tester.pumpAndSettle();
      // The long way out, on two lines, and the hint under the card's sum.
      // With the keyboard up there is still room for the bar.
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.enterText(
        find.byKey(const ValueKey('reconcile-balance')),
        '62000',
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('reconcile-cancel')), findsOneWidget);
      tester.view.resetViewInsets();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reconcile-adjust')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a card is reconciled by what the bank says is owed', (
      tester,
    ) async {
      final made = await ledger(tester);
      final db = made.db;
      late LedgerData data;
      late int card;
      await tester.runAsync(() async {
        card = await db.addAccount(name: 'Card', type: AccountType.liability);
        final food = data0(await db.loadLedger());
        Future<int> row(int day, String payee, int amount, Cleared c) =>
            db.postTransaction(
              date: DateTime(2026, 10, day),
              payee: payee,
              lines: [
                (accountId: card, amount: amount, cleared: c),
                (accountId: food, amount: -amount, cleared: Cleared.uncleared),
              ],
            );
        // ₮40,000 spent and cleared, ₮6,000 spent and not: ₮40,000 owed.
        await row(1, 'Emart', -4000000, Cleared.cleared);
        await row(2, 'Shell', -600000, Cleared.uncleared);
        data = await db.loadLedger();
      });
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = (act) => source.act(act);
      Future<void> settle() async {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
      }

      store.registerRequest.value = card;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account-reconcile')));
      await tester.pumpAndSettle();
      expect(find.text('Bank says you owe'), findsOneWidget);
      // What is owed is typed as the bank shows it, positive.
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('reconcile-cleared')))
            .data,
        '₮40,000',
      );
      await typeBalance(tester, '46000');
      expect(find.text('Bank says you owe more'), findsOneWidget);
      expect(
        find.text('Shell on 10.02 is ₮6,000 and isn’t cleared'),
        findsOneWidget,
      );
      expect(find.text('Add ₮6,000 to what you owe and lock'), findsOneWidget);
      final shell = data
          .registerFor(card)
          .posted
          .firstWhere((r) => r.txnPayee == 'Shell');
      await tester.tap(find.byKey(ValueKey('reconcile-tick-${shell.entryId}')));
      await settle();
      // The cleared balance after it, as owed.
      expect(
        tester
            .widget<Text>(
              find.byKey(ValueKey('reconcile-balance-${shell.entryId}')),
            )
            .data,
        '₮46,000',
      );
      await tester.tap(find.byKey(const ValueKey('reconcile-lock')));
      await settle();
      expect(
        data
            .registerFor(card)
            .posted
            .every((r) => r.cleared == Cleared.reconciled),
        isTrue,
      );
      expect(data.reconciliations.last.balance, -4600000);
    });

    testWidgets('a cash account\'s header says its newest count and has '
        'Count the cash where Reconcile is', (tester) async {
      final made = await ledger(tester);
      late LedgerData data;
      await tester.runAsync(() async => data = await made.db.loadLedger());
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      store.registerRequest.value = made.cash;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('account-reconcile')), findsNothing);
      expect(find.text('Counted on 10.05'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('account-counted'))).data,
        '₮20,000',
      );
      await tester.tap(find.byKey(const ValueKey('account-count')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('count-save')), findsOneWidget);
    });
  });

  testWidgets('Add account makes an account with what it starts with, and the '
      'Ledger\'s ⋯ edits, archives and deletes it, each said first where it '
      'leaves something behind and each with an Undo (#529)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    AccountInfo? named(String n) => data.accounts.values
        .where((a) => a.name == n && !a.deleted)
        .firstOrNull;

    await toBudget(tester);
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('add-account')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('add-account')));
    await tester.pumpAndSettle();
    // A balance that can't be read is said, not stopped at the door.
    await tester.enterText(
      find.byKey(const ValueKey('account-name')),
      'Golomt Savings',
    );
    await tester.enterText(
      find.byKey(const ValueKey('account-balance')),
      '500000',
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_new_account.png'),
    );
    await tester.tap(find.byKey(const ValueKey('new-account-create')));
    await settle();
    final made = named('Golomt Savings')!;
    expect(data.summaryFor(made.id).working, 50000000);
    expect(find.byKey(const ValueKey('account-done')), findsOneWidget);
    // The Ledger shows the new account, its header over its rows.
    expect(find.byKey(ValueKey('account-header-${made.id}')), findsOneWidget);
    // Undo takes it away while it is still empty.
    await tester.tap(find.text('Undo'));
    await settle();
    expect(named('Golomt Savings'), isNull);

    // Again, then Rename from the ⋯.
    await tester.tap(find.byKey(const ValueKey('to-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('add-account')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('add-account')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('account-name')),
      'Golomt Savings',
    );
    await tester.enterText(
      find.byKey(const ValueKey('account-balance')),
      '500000',
    );
    await tester.tap(find.byKey(const ValueKey('new-account-create')));
    await settle();
    final id = named('Golomt Savings')!.id;
    await tester.tap(find.byKey(const ValueKey('account-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-act-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('edit-account-name')),
      'Golomt Main',
    );
    // A changed Type says what it does before Save, with the numbers.
    await tester.tap(find.byKey(const ValueKey('edit-kind-owed')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('edit-account-says')), findsOneWidget);
    expect(find.textContaining('becomes ₮500,000 owed'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_edit_account.png'),
    );
    await tester.tap(find.byKey(const ValueKey('edit-account-save')));
    await settle();
    expect(data.accounts[id]!.name, 'Golomt Main');
    expect(data.accounts[id]!.isOwed, isTrue);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.accounts[id]!.name, 'Golomt Savings');
    expect(data.accounts[id]!.isOwed, isFalse);

    // Archive: it holds money, so it says so first, then goes ahead.
    await tester.tap(find.byKey(const ValueKey('account-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-act-archive')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('account-ask')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('account-ask-cancel')));
    await tester.pumpAndSettle();
    expect(data.accounts[id]!.archived, isFalse);
    await tester.tap(find.byKey(const ValueKey('account-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-act-archive')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-ask-go')));
    await settle();
    expect(data.accounts[id]!.archived, isTrue);
    // Gone from view: the Ledger shows every account again.
    expect(find.byKey(ValueKey('account-header-$id')), findsNothing);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.accounts[id]!.archived, isFalse);
  }, tags: 'picture');

  testWidgets('an archived account is listed on Accounts, with what it holds, '
      'and Show again brings it back (#529)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int old;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      old = await db.addAccount(name: 'Old savings', type: AccountType.asset);
      await db.postOpeningBalance(
        accountId: old,
        date: DateTime(2026, 9, 1),
        balance: 30000000,
      );
      await db.setArchived(old, true);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('to-accounts')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('archived-$old')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Archived accounts'), findsOneWidget);
    await drawing(tester, 'phone_accounts_archived');
    expect(find.text('₮300,000'), findsWidgets);
    await tester.tap(find.byKey(ValueKey('show-again-$old')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(data.accounts[old]!.archived, isFalse);
    expect(find.byKey(ValueKey('archived-$old')), findsNothing);
    expect(find.byKey(ValueKey('account-$old')), findsOneWidget);
  });

  testWidgets('Accounts lists balances, a card as Owed', (tester) async {
    await pumpPhone(tester);
    await toBudget(tester);
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    expect(find.text('₮2,431,800.00'), findsOneWidget);
    expect(find.text('Owed ₮312,000.00'), findsOneWidget);
  });

  group('counting cash (#119)', () {
    Future<void> openCount(WidgetTester tester) async {
      await toBudget(tester);
      await tester.tap(find.text('Accounts'));
      await tester.pumpAndSettle();
      // Only the cash account is counted.
      expect(find.byKey(const ValueKey('count-tdb')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('count-cash')));
      await tester.pumpAndSettle();
    }

    Future<void> type(WidgetTester tester, String digits) async {
      for (final d in digits.split('')) {
        await tester.tap(find.byKey(ValueKey('pad-$d')));
        await tester.pump();
      }
    }

    testWidgets('the count says the rows and the difference, and waits', (
      tester,
    ) async {
      final store = await pumpPhone(tester);
      await openCount(tester);
      expect(find.text('The rows say ₮86,000.'), findsOneWidget);
      // Nothing counted, nothing saved: it says what's missing.
      await tester.tap(find.byKey(const ValueKey('count-save')));
      await tester.pump();
      expect(find.text('Type how much cash you counted'), findsOneWidget);
      expect(store.counts, isEmpty);

      await type(tester, '50000');
      expect(
        find.text('The rows say ₮86,000. You counted ₮50,000.'),
        findsOneWidget,
      );
      expect(find.text('₮36,000 less than the rows'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/phone_count.png'),
      );
      expect(
        find.text('Put −₮36,000 in Not categorized and save the count'),
        findsOneWidget,
      );

      // The difference can go to a category the person picks.
      await tester.tap(find.byKey(const ValueKey('count-category')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-category')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('menu-groceries')).last);
      await tester.pumpAndSettle();
      expect(
        find.text('Put −₮36,000 in Groceries and save the count'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('count-save')));
      await tester.pumpAndSettle();
      final count = store.counts.single;
      expect(count.accountId, 'cash');
      expect(count.countedMinor, 5000000);
      expect(count.categoryId, 'groceries');
      expect(count.date, DateTime(2026, 10, 7));
      expect(
        find.text('Cash wallet counted · −₮36,000 to Groceries'),
        findsOneWidget,
      );
      // The wallet holds what was counted now.
      expect(find.text('₮50,000.00'), findsOneWidget);

      // Undo takes it back.
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(store.counts, isEmpty);
      expect(find.text('₮86,000.00'), findsOneWidget);
    }, tags: 'picture');

    test('a count measures the rows through its day, as the computer\'s '
        'does: a row dated ahead isn\'t in the wallet yet', () {
      final wallet = PhoneAccount(
        id: 'cash',
        name: 'Cash wallet',
        balanceMinor: 6000000,
        cash: true,
        ahead: [(date: DateTime(2026, 10, 9), amountMinor: -2000000)],
      );
      PhoneEntry typed(String id, DateTime date) => PhoneEntry(
        id: id,
        categoryId: 'groceries',
        accountId: 'cash',
        payee: 'Market',
        amountMinor: -500000,
        date: date,
        madeAt: phoneNow,
      );
      final waiting = [
        typed('today', DateTime(2026, 10, 7)),
        typed('ahead', DateTime(2026, 10, 12)),
      ];
      // The balance shown has every row; the count leaves out the 9th's
      // and the 12th's.
      expect(balanceNow(wallet, waiting), 5000000);
      expect(
        balanceNow(wallet, waiting, const [], DateTime(2026, 10, 7)),
        7500000,
      );
      // Once the 9th has come, its row is in.
      expect(
        balanceNow(wallet, waiting, const [], DateTime(2026, 10, 9)),
        5500000,
      );
    });

    testWidgets('with the phone’s storage full a count isn’t saved, and the '
        'page keeps it (#298)', (tester) async {
      final store = await pumpPhone(tester);
      await openCount(tester);
      await type(tester, '50000');
      fillStorage(store);
      await tester.tap(find.byKey(const ValueKey('count-save')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This count wasn’t saved because the phone’s storage is full. Keep '
          'the app open, free up some space, then try again.',
        ),
        findsOneWidget,
      );
      expect(store.counts, isEmpty);
      expect(find.textContaining('You counted ₮50,000.'), findsOneWidget);
      store.keepIn = null;
      await tester.tap(find.byKey(const ValueKey('count-save')));
      await tester.pumpAndSettle();
      expect(store.counts.single.countedMinor, 5000000);
    });

    testWidgets('a count waits with the entries, and can be deleted', (
      tester,
    ) async {
      final store = await pumpPhone(tester);
      store.addCount(
        PhoneCount(
          id: 'count-1',
          accountId: 'cash',
          countedMinor: 8600000,
          date: DateTime(2026, 10, 7),
          madeAt: phoneNow,
          heldMinor: 8600000,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 entry isn’t on your computer yet'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('waiting-link')));
      await tester.pumpAndSettle();
      expect(find.text('Cash wallet counted'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('waiting-count-1')),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();
      expect(store.counts, isEmpty);
    });

    test('a balance holds the count, then what was typed after it', () {
      const wallet = PhoneAccount(
        id: 'cash',
        name: 'Cash wallet',
        balanceMinor: 100,
        cash: true,
      );
      PhoneEntry spent(int minute, int amount) => PhoneEntry(
        id: 'e$minute',
        categoryId: 'groceries',
        accountId: 'cash',
        payee: 'Market',
        amountMinor: amount,
        date: DateTime(2026, 10, 7),
        madeAt: DateTime(2026, 10, 7, 9, minute),
      );
      // Counted 60 when the phone said 80: 20 missing.
      final count = PhoneCount(
        id: 'c',
        accountId: 'cash',
        countedMinor: 60,
        date: DateTime(2026, 10, 7),
        madeAt: DateTime(2026, 10, 7, 9, 30),
        heldMinor: 80,
      );
      expect(balanceNow(wallet, [spent(10, -20)]), 80);
      expect(balanceNow(wallet, [spent(10, -20), spent(40, -5)], [count]), 55);
      // A newer copy arrives with the purchase before the count in it (an
      // older computer took it): still counted, not frozen.
      const newer = PhoneAccount(
        id: 'cash',
        name: 'Cash wallet',
        balanceMinor: 80,
        cash: true,
      );
      expect(balanceNow(newer, [spent(40, -5)], [count]), 55);
    });

    test('what is typed after a count waits on the phone until the count '
        'is taken; an earlier day\'s purchase goes with it', () {
      PhoneEntry typed(
        String id,
        int minute, {
        int day = 7,
        String at = 'cash',
      }) => PhoneEntry(
        id: id,
        categoryId: 'groceries',
        accountId: at,
        payee: 'Market',
        amountMinor: -100,
        date: DateTime(2026, 10, day),
        madeAt: DateTime(2026, 10, 7, 9, minute),
      );
      PhoneCount count(String id, int minute, {String at = 'cash'}) =>
          PhoneCount(
            id: id,
            accountId: at,
            countedMinor: 0,
            date: DateTime(2026, 10, 7),
            madeAt: DateTime(2026, 10, 7, 9, minute),
            heldMinor: 0,
          );
      final inbox = PhoneInbox(
        device: 'ab12',
        entries: [
          typed('before', 10),
          typed('lunch', 40),
          typed('sunday', 50, day: 6),
          typed('card', 45, at: 'tdb'),
        ],
        counts: [count('first', 30), count('second', 60)],
      );
      final send = sendingOf(inbox, (id) => id == 'cash');
      expect(send.entries.map((e) => e.id), ['before', 'sunday', 'card']);
      expect(send.counts.map((c) => c.id), ['first']);
      // A count the computer won't take holds nothing back.
      expect(identical(sendingOf(inbox, (_) => false), inbox), isTrue);
    });
  });
}
