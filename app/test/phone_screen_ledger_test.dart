// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/phone_sync.dart';
import 'package:betterbudget/domain/setup.dart' show SetupKeys;
import 'package:betterbudget/domain/ledger.dart'
    show
        AccountType,
        Cleared,
        CategoryPlan,
        LedgerData,
        PlanKind,
        RegisterRow,
        spentAsKey,
        RowKind;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/sync.dart' show MadeHow;
import 'package:betterbudget/import/mapping.dart' show ImportRow, importKeys;
import 'package:betterbudget/phone_preview.dart';
import 'package:betterbudget/ui/budget_figures.dart' show LeftBar;
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:betterbudget/ui/schemes.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  testWidgets('the title is whole on a narrow phone, beside All accounts and '
      'beside an account with its menu (#883)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int long;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      long = await db.addAccount(
        name: 'Khan Bank everyday spending',
        type: AccountType.asset,
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      size: const Size(360, 720),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    void whole() => expect(
      tester
          .renderObject<RenderParagraph>(find.text('Ledger').first)
          .didExceedMaxLines,
      isFalse,
    );
    RenderParagraph picked(String name) => tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byKey(const ValueKey('register-account')),
        matching: find.text(name),
      ),
    );
    await tester.tap(find.text('Ledger').last);
    await tester.pumpAndSettle();
    whole();
    expect(picked('All accounts').didExceedMaxLines, isFalse);
    store.registerRequest.value = long;
    await tester.pumpAndSettle();
    whole();
    expect(picked('Khan Bank everyday spending').didExceedMaxLines, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with two budgets the phone has the switcher above its tabs: '
      'Business opens on its own setup, and Household '
      'comes back (#675 piece 5)', (tester) async {
    late AppDatabase db;
    late PhoneSnapshot first;
    late int business;
    Future<PhoneSnapshot> again() async {
      final data = await db.loadLedger();
      data.viewing = (id: data.openHere);
      return snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    }

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      business = await db.createBudget('Business');
      first = await again();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(tester, snapshot: first);
    store.actRowIn = (act) => switch (act) {
      PhoneOpenBudget() => actOnOpenBudget(db, act, again),
      _ => throw UnsupportedError('$act'),
    };
    String openName() => tester
        .widget<Text>(find.byKey(const ValueKey('phone-budget-open-name')))
        .data!;
    Future<void> pick(int i) async {
      await tester.tap(find.byKey(const ValueKey('phone-budget-switcher')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('phone-budget-pick-$i')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    expect(openName(), 'Household');
    expect(find.byKey(const ValueKey('to-savings')), findsOneWidget);

    await pick(1);
    expect(openName(), 'Business');
    // A budget with no accounts yet opens on its own setup.
    expect(find.byKey(const ValueKey('setup-step-accounts')), findsOneWidget);
    expect(find.byKey(const ValueKey('to-savings')), findsNothing);

    await pick(0);
    expect(openName(), 'Household');
    expect(find.byKey(const ValueKey('to-savings')), findsOneWidget);

    // Business set up: its tabs, with no Savings, the first budget's only.
    await tester.runAsync(() async {
      await db.createAccount(
        name: 'Business bank',
        type: AccountType.asset,
        budget: business,
      );
      await db.setPreference('budgets.$business.${SetupKeys.done}', '1');
      store.snapshot = await again();
    });
    await tester.pumpAndSettle();
    await pick(1);
    expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
    expect(find.byKey(const ValueKey('to-savings')), findsNothing);
  });

  testWidgets("Settings has the computer's Budgets card: New budget… makes "
      'one and opens it on its own setup, and a name is typed in place '
      '(#691)', (tester) async {
    late AppDatabase db;
    late PhoneSnapshot first;
    Future<PhoneSnapshot> again() async {
      final data = await db.loadLedger();
      data.viewing = (id: data.openHere);
      return snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    }

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      first = await again();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(tester, snapshot: first);
    store.actRowIn = (act) => switch (act) {
      PhoneOpenBudget() => actOnOpenBudget(db, act, again),
      PhoneNewBudget() || PhoneRenameBudget() => actOnBudgets(db, act, again),
      _ => throw UnsupportedError('$act'),
    };
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('to-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-budgets')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('phone-budget-name-first')),
      findsOneWidget,
    );

    // The first budget's name, typed in place and saved on Enter.
    await tester.enterText(
      find.byKey(const ValueKey('phone-budget-name-first')),
      'Home',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle();
    expect((await tester.runAsync(db.loadLedger))!.budgets.first.name, 'Home');

    final button = find.byKey(const ValueKey('phone-budget-new'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('phone-new-budget-name')),
      'Business',
    );
    await drawing(tester, 'phone_new_budget');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('phone-new-budget-add')));
    await settle();
    final data = (await tester.runAsync(db.loadLedger))!;
    expect(data.budgets.last.name, 'Business');
    expect(data.openHere, data.budgets.last.id);
    // Settings closed: the new budget's own setup shows.
    expect(find.byKey(const ValueKey('settings-budgets')), findsNothing);
    expect(find.byKey(const ValueKey('setup-step-accounts')), findsOneWidget);
  });

  group('the amount pad', () {
    test('digits build a tugrik amount, with at most two after the point', () {
      var typed = '';
      for (final k in '12500.759'.split('')) {
        typed = pressAmountKey(typed, k, Currency.mnt);
      }
      expect(typed, '12500.75');
      expect(typedAmountMinor(typed, Currency.mnt), 1250075);
      expect(typedAmountShown(typed, Currency.mnt), '₮12,500.75');
    });

    test('rupiah reads as Indonesians write it, its point a comma (#621)', () {
      final idr = Currency.fromCode('IDR');
      var typed = '';
      for (final k in '1000000.95'.split('')) {
        typed = pressAmountKey(typed, k, idr);
      }
      expect(typedAmountMinor(typed, idr), 100000095);
      expect(typedAmountShown(typed, idr), 'Rp 1.000.000,95');
      expect(typedAmountShown('50000', idr), 'Rp 50.000');
    });

    test('delete takes the last key back, and a second point is ignored', () {
      expect(pressAmountKey('12.', '.', Currency.mnt), '12.');
      expect(pressAmountKey('12.5', '<', Currency.mnt), '12.');
      expect(pressAmountKey('', '<', Currency.mnt), '');
      expect(pressAmountKey('', '.', Currency.mnt), '0.');
      expect(pressAmountKey('0', '7', Currency.mnt), '7');
      expect(typedAmountMinor('12.5', Currency.mnt), 1250);
      expect(typedAmountMinor('', Currency.mnt), 0);
    });

    test('the pad adds, takes away, times and divides (#547)', () {
      String press(String keys, [Currency c = Currency.mnt]) {
        var typed = '';
        for (final k in keys.split('')) {
          typed = pressAmountKey(typed, k, c);
        }
        return typed;
      }

      final sum = press('22000+2000');
      expect(sum, '22000+2000');
      expect(typedAmountMinor(sum, Currency.mnt), 2400000);
      // The big figure is what's saved; the line under the pad's top is the
      // sum as pressed.
      expect(typedAmountShown(sum, Currency.mnt), '₮24,000');
      expect(padSumShown(sum, Currency.mnt), '22,000 + 2,000');
      expect(padSumShown('22000', Currency.mnt), isNull);
      // Times and divide before add and take away.
      expect(padAnswer(press('100000-2500*2'), Currency.mnt), 9500000);
      expect(padSumShown('3*4500/2', Currency.mnt), '3 × 4,500 ÷ 2');
      expect(padAnswer('10000/3', Currency.mnt), 333333);
      expect(padSumShown('12.5-2', Currency.mnt), '12.5 − 2');
      // A sign last pressed waits for its number.
      expect(padAnswer('22+', Currency.mnt), 2200);
      // Each number keeps one amount's rules.
      expect(press('12.5+0.759'), '12.5+0.75');
      expect(press('5+07'), '5+7');
      expect(press('5+.'), '5+0.');
      // A sign needs a number before it; a second takes the first's place.
      expect(press('+5'), '5');
      expect(press('5+*3'), '5*3');
      expect(press('5.+'), '5+');
      expect(press('5+<'), '5');
      // What doesn't work out is nothing to save.
      expect(padAnswer('5/0', Currency.mnt), isNull);
      expect(padAnswer('5/0.0', Currency.mnt), isNull);
      expect(padAnswer('5-8', Currency.mnt), isNull);
      expect(typedAmountMinor('5/0', Currency.mnt), 0);
      expect(padProblem('5/0', Currency.mnt), PadProblem.byZero);
      expect(padProblem('5-8', Currency.mnt), PadProblem.belowZero);
      expect(
        padProblem('999999999999*999999999999', Currency.mnt),
        PadProblem.tooBig,
      );
      expect(padProblem('5+8', Currency.mnt), isNull);
      final idr = Currency.fromCode('IDR');
      expect(padSumShown(press('12000+8500', idr), idr), '12.000 + 8.500');
      expect(typedAmountShown('12000+8500', idr), 'Rp 20.500');
    });

    test('a currency with no cents takes no point', () {
      final yen = Currency.fromCode('JPY');
      expect(pressAmountKey('12', '.', yen), '12');
      expect(typedAmountMinor('1250', yen), 1250);
    });
  });

  test('what is left counts the entries the Mac has not taken in', () {
    const groceries = PhoneCategory(
      id: 'g',
      name: 'Groceries',
      leftMinor: 14800000,
    );
    final waiting = [
      PhoneEntry(
        id: 'a',
        categoryId: 'g',
        accountId: 'x',
        payee: 'Nomin',
        amountMinor: -1250000,
        date: phoneNow,
        madeAt: phoneNow,
      ),
      PhoneEntry(
        id: 'b',
        categoryId: 'other',
        accountId: 'x',
        payee: 'UB Cab',
        amountMinor: -800000,
        date: phoneNow,
        madeAt: phoneNow,
      ),
    ];
    expect(leftNow(groceries, waiting), 13550000);
  });

  test('the phone keeps dark Blue eclipse for now', () {
    usePhoneColors();
    expect(Mid.palette, same(Palette.of(blueEclipseScheme, Brightness.dark)));
  });

  testWidgets('opens on Ledger with nothing chosen', (tester) async {
    await pumpPhone(tester);
    expect(find.text('−₮0'), findsOneWidget);
    // Payee is above Category (owner, 2026-10-08).
    expect(
      tester.getTopLeft(find.text('Payee')).dy,
      lessThan(tester.getTopLeft(find.text('Category')).dy),
    );
    // Paid from is theirs to choose, like Payee: nothing is filled in.
    expect(find.text('Paid from'), findsOneWidget);
    expect(find.text('TDB Checking'), findsNothing);
    // Date says Today; no category, so nothing is said about what is left.
    expect(find.text('Today'), findsOneWidget);
    expect(find.byKey(const ValueKey('left-line')), findsNothing);
    // Nothing is typed or waiting, so neither is offered.
    expect(find.text('Clear'), findsNothing);
    expect(find.byKey(const ValueKey('waiting-link')), findsNothing);
  });

  for (final (name, size, top, bottom, :scrolls) in phones) {
    for (final text in [1.0, 1.3]) {
      testWidgets('Save and the pad fit on $name (${size.width.toInt()} × '
          '${size.height.toInt()}), text ×$text', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
        tester.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
        tester.platformDispatcher.textScaleFactorTestValue = text;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          PhoneApp(
            store: PhoneStore(previewSnapshot(DateTime(2026, 10, 7, 8, 10))),
            now: () => phoneNow,
          ),
        );
        await tester.pumpAndSettle();
        final save = find.widgetWithText(FilledButton, 'Save');
        double barTop() =>
            tester.getTopLeft(find.byKey(const ValueKey('to-ledger'))).dy;
        expect(tester.getBottomLeft(save).dy, lessThanOrEqualTo(barTop()));
        expect(
          tester.getSize(find.byKey(const ValueKey('pad-1'))).height,
          greaterThanOrEqualTo(44),
        );
        final rows = tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;
        if (!scrolls && text == 1.0) expect(rows.maxScrollExtent, 0);
        if (name == 'Galaxy S zoomed') {
          if (text == 1.0) {
            await expectLater(
              find.byType(PhoneApp),
              matchesGoldenFile('goldens/phone_short.png'),
            );
          }
          // Her phone, text turned up: nothing above the pad scrolls.
          expect(rows.maxScrollExtent, 0);
        }
        // What's missing is said above Save, which stays in sight.
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(find.text('Enter an amount'), findsOneWidget);
        expect(tester.getBottomLeft(save).dy, lessThanOrEqualTo(barTop()));
      }, tags: 'picture');
    }
  }

  testWidgets('Budget lists what is left, with the cents where there is room', (
    tester,
  ) async {
    await pumpPhone(tester);
    // Up to date: the Ledger page says nothing about it (#765).
    await toLedger(tester);
    expect(find.byKey(const ValueKey('from-mac')), findsNothing);
    await toBudget(tester);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('From your computer today 08:10'), findsOneWidget);
    expect(find.text('₮148,000'), findsOneWidget);
    expect(find.text('₮18,400 overspent'), findsOneWidget);
    expect(find.byType(LeftBar), findsWidgets);
    // No + on the rows (owner, 2026-10-08).
    expect(find.byIcon(Icons.add), findsNothing);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_budget.png'),
    );
  }, tags: 'picture');

  testWidgets("the register's rows a bank's file has show the small bank "
      'before the cleared mark, as on the computer (#557)', (tester) async {
    final data = (await tester.runAsync(() async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final d = await db.loadLedger();
      final bank = d.accounts.values
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      final groceries = d.accounts.values
          .firstWhere((a) => a.name == 'Groceries')
          .id;
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 10, 7),
        today: phoneNow,
        payee: 'Zzz typed',
        counterAccountId: groceries,
        amount: -43210,
      );
      final rows = [
        ImportRow(
          sourceRow: 0,
          date: DateTime(2026, 10, 7),
          amount: -43210,
          payee: 'ZZZ POS',
        ),
        ImportRow(
          sourceRow: 1,
          date: DateTime(2026, 10, 7),
          amount: -1200,
          payee: 'Zzz fee',
        ),
      ];
      final plan = await db.planImport(bank, rows, importKeys(bank, rows));
      await db.applyImport(
        accountId: bank,
        plan: plan.rows,
        uncategorizedNames: ['Not categorized'],
      );
      final out = await db.loadLedger();
      await db.close();
      return out;
    }))!;
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    expect(find.byType(BankGlyph), findsNWidgets(2));
    expect(
      find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == "Brought in from the bank's file.",
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_register_bank.png'),
    );
  }, tags: 'picture');

  testWidgets('Ledger says so, above the rows, when the phone hasn’t brought '
      'anything in for more than a day, and nothing when it has (#765)', (
    tester,
  ) async {
    final (data, _) = await stepLedger(tester);
    const behind =
        'This phone hasn’t been able to bring in changes from your other '
        'phones and computers since 10.05. Its amounts may leave some out.';
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(
        data,
        today: phoneNow,
        madeAt: phoneNow.subtract(const Duration(days: 2)),
      ),
    );
    expect(find.byKey(const ValueKey('register-list')), findsOneWidget);
    expect(find.text(behind), findsOneWidget);
    expect(
      tester.widget<Text>(find.text(behind)).style!.color,
      isNot(Mid.gold),
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_register_behind.png'),
    );
    // The look goes through: the line goes.
    store.snapshot = snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    await tester.pumpAndSettle();
    expect(find.text(behind), findsNothing);
    // Under a day: still nothing on Ledger.
    store.snapshot = snapshotOf(
      data,
      today: phoneNow,
      madeAt: phoneNow.subtract(const Duration(hours: 20)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('from-mac')), findsNothing);
  }, tags: 'picture');

  testWidgets('Ledger is the register: rows, an account, a search, and Add '
      'opens the pad (#527)', (tester) async {
    final (data, _) = await stepLedger(tester);
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    // Rows of every account, and the chip says so.
    expect(find.byKey(const ValueKey('register-list')), findsOneWidget);
    expect(find.text('All accounts'), findsOneWidget);
    final rows = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('register-row-'),
    );
    expect(rows, findsWidgets);
    // A tapped row opens where it is, and closes on a second tap.
    await tester.tap(rows.first);
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('register-open-'),
      ),
      findsOneWidget,
    );
    // A search with nothing in it leaves no row.
    await tester.tap(find.byKey(const ValueKey('register-search-open')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('register-search')),
      'zzzzqq',
    );
    await tester.pumpAndSettle();
    expect(rows, findsNothing);
    await tester.tap(find.byKey(const ValueKey('register-search-close')));
    await tester.pumpAndSettle();
    expect(rows, findsWidgets);
    // The open row closes, and Add is back.
    final close = find.byKey(const ValueKey('row-cancel'));
    await tester.ensureVisible(close);
    await tester.pumpAndSettle();
    await tester.tap(close);
    await tester.pumpAndSettle();
    // Add opens the amount pad, and Back comes home to the register.
    await tester.tap(find.byKey(const ValueKey('add-transaction')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-row')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pad-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('register-list')), findsOneWidget);
  });

  testWidgets('back from the pad, a row this phone added there lights up; '
      'one another phone sent in meanwhile does not (#546)', (tester) async {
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
    await tester.tap(find.byKey(const ValueKey('add-transaction')));
    await tester.pumpAndSettle();
    // While the pad is open: one row from this phone, one from a computer.
    late int mine, theirs;
    await tester.runAsync(() async {
      final account = data.accounts.values.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      final category = data.categories.firstWhere(
        (c) => c.name == 'Dining out',
      );
      mine = await db.postSimple(
        accountId: account.id,
        date: phoneNow,
        today: phoneNow,
        payee: 'Modern Nomads',
        counterAccountId: category.id,
        amount: -42000,
        how: MadeHow.phone,
        on: store.device,
      );
      theirs = await db.postSimple(
        accountId: account.id,
        date: phoneNow,
        today: phoneNow,
        payee: 'E-Mart',
        counterAccountId: category.id,
        amount: -18000,
        how: MadeHow.phone,
        on: 'another phone',
      );
      data = await db.loadLedger();
    });
    store.snapshot = snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    Finder rowOf(int txn) => find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('register-row-$txn-'),
    );
    expect(
      find.ancestor(of: rowOf(mine), matching: litGlowFinder),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: rowOf(theirs), matching: litGlowFinder),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(litGlowFinder, findsNothing);
  });

  testWidgets('money moved to another budget\'s account is filed on the '
      'phone with its Category, saved into the ledger (#691, #719)', (
    tester,
  ) async {
    late AppDatabase db;
    late int txn, groceries;
    Future<PhoneSnapshot> again() async {
      final data = await db.loadLedger();
      data.viewing = (id: data.openHere);
      return snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    }

    late PhoneSnapshot first;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final business = await db.createBudget('Business');
      final theirs = await db.createAccount(
        name: 'Business bank',
        type: AccountType.asset,
        budget: business,
      );
      final data = await db.loadLedger();
      final checking = data.accounts.values
          .singleWhere((a) => a.name == 'TDB Checking')
          .id;
      groceries = data.accounts.values
          .singleWhere((a) => a.name == 'Groceries')
          .id;
      txn = await db.postTransaction(
        date: phoneNow,
        lines: [
          (accountId: checking, amount: -500000, cleared: Cleared.uncleared),
          (accountId: theirs, amount: 500000, cleared: Cleared.uncleared),
        ],
      );
      first = await again();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(tester, snapshot: first);
    store.actRowIn = (act) => switch (act) {
      PhoneSetPrefs() => actOnPrefs(db, act, phoneNow, again),
      _ => throw UnsupportedError('$act'),
    };
    final row = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('register-row-$txn-'),
    );
    await tester.ensureVisible(row.first);
    await tester.tap(row.first);
    await tester.pumpAndSettle();
    final chip = find.byKey(const ValueKey('row-spent-as'));
    expect(chip, findsOneWidget);
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries').last);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    final kept = await tester.runAsync(() => db.preference(spentAsKey(txn)));
    expect(kept, '$groceries');
    expect(
      find.descendant(of: chip, matching: find.text('Groceries')),
      findsOneWidget,
    );
  });

  testWidgets('money exchanged into dollars is spent from a category picked '
      'in the open row on the phone, and Not from a category puts it back '
      '(#497)', (tester) async {
    late AppDatabase db;
    late int txn, groceries;
    Future<PhoneSnapshot> again() async {
      final data = await db.loadLedger();
      return snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    }

    late PhoneSnapshot first;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final usd = await db.createAccount(
        name: 'Dollar account',
        type: AccountType.asset,
        currency: Currency.usd,
      );
      final data = await db.loadLedger();
      final checking = data.accounts.values
          .singleWhere((a) => a.name == 'TDB Checking')
          .id;
      groceries = data.accounts.values
          .singleWhere((a) => a.name == 'Groceries')
          .id;
      txn = await db.postExchange(
        fromAccountId: checking,
        toAccountId: usd,
        date: phoneNow,
        today: phoneNow,
        sent: 35000000,
        received: 100000,
      );
      first = await again();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(tester, snapshot: first);
    store.actRowIn = (act) => switch (act) {
      PhoneSetPrefs() => actOnPrefs(db, act, phoneNow, again),
      _ => throw UnsupportedError('$act'),
    };
    // The tugrik side: the row's key ends in its entry, the side shown.
    final row = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('register-row-$txn-'),
    );
    await tester.ensureVisible(row.first);
    await tester.tap(row.first);
    await tester.pumpAndSettle();
    final chip = find.byKey(const ValueKey('row-spent-as'));
    expect(chip, findsOneWidget);
    expect(
      find.descendant(of: chip, matching: find.text('Transfer')),
      findsOneWidget,
    );
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries').last);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(
      await tester.runAsync(() => db.preference(spentAsKey(txn))),
      '$groceries',
    );

    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not from a category').last);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(await tester.runAsync(() => db.preference(spentAsKey(txn))), isNull);
  });

  testWidgets('a row opened in the register is saved into the ledger and '
      'taken back by Undo (#527)', (tester) async {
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
    store.editRowIn = (edit) async => await (() async {
      final before = await db.snapshot(edit.txn);
      await db.editTransaction(
        transactionId: edit.txn,
        accountId: edit.account,
        date: edit.date,
        today: phoneNow,
        payee: edit.payee,
        memo: edit.memo,
        counterAccountId: edit.counter,
        amount: edit.amount,
      );
      final after = await db.snapshot(edit.txn);
      data = await db.loadLedger();
      return (
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
        before: before,
        after: after,
        remembered: null,
        owed: null,
      );
    })();
    store.undoEditIn = (done) async => await (() async {
      await db.restoreSnapshot(done.before);
      data = await db.loadLedger();
      return snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    })();
    // The first row that is a plain one and not locked.
    final all = data.registerAll().posted.reversed.where(
      (r) => r.kind == RowKind.simple && !r.locked,
    );
    final row = all.first;
    final key = '${row.txnId}-${row.entryId}';
    final add = find.byKey(const ValueKey('add-transaction'));
    expect(add, findsOneWidget);
    await tester.tap(find.byKey(ValueKey('register-row-$key')));
    await tester.pumpAndSettle();
    // Not over the row being edited (owner, 2026-12-26).
    expect(add, findsNothing);
    await tester.enterText(find.byKey(const ValueKey('row-memo')), 'Gift');
    await tester.ensureVisible(find.byKey(const ValueKey('row-save')));
    await tester.tap(find.byKey(const ValueKey('row-save')));
    await tester.pump();
    // The ledger is a real file's worth of work: let it finish.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    // Saved, the row lands lit in gold, brought into sight, then fades
    // (#546). The scroll waits on frames from the save's own (real) time.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    // An edit gives the row's lines new ids: found by its transaction.
    final saved = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith(
            'register-row-${row.txnId}-',
          ),
    );
    expect(find.ancestor(of: saved, matching: litGlowFinder), findsOneWidget);
    expect(litGlowFinder, findsOneWidget);
    await tester.pumpAndSettle();
    expect(litGlowFinder, findsNothing);
    expect(find.byKey(const ValueKey('row-save')), findsNothing);
    expect(find.byKey(const ValueKey('row-saved')), findsOneWidget);
    RegisterRow now() => data.registerAll().posted.firstWhere(
      (r) => r.txnId == row.txnId && r.entryId == row.entryId,
    );
    expect(now().memo, 'Gift');
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(now().memo, row.memo);
  });

  testWidgets('a row filed elsewhere after it paid a payment: the popup says '
      'the payment is still due, and Undo gives it back (#824)', (
    tester,
  ) async {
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
    final row = data.registerAll().posted.reversed.firstWhere(
      (r) => r.kind == RowKind.simple && !r.locked && r.amount < 0,
    );
    final before = (await tester.runAsync(() => db.snapshot(row.txnId)))!;
    PhoneEdited? undone;
    store.editRowIn = (edit) async => (
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      before: before,
      after: before,
      remembered: null,
      owed: (
        bills: [
          (bill: 1, category: row.categoryId!, date: DateTime(2026, 10, 5)),
        ],
        earlierPaid: false,
        undo: () async {},
        redo: () async {},
      ),
    );
    store.undoEditIn = (done) async {
      undone = done;
      return snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    };
    await tester.tap(
      find.byKey(ValueKey('register-row-${row.txnId}-${row.entryId}')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('row-memo')), 'Gift');
    await tester.ensureVisible(find.byKey(const ValueKey('row-save')));
    await tester.tap(find.byKey(const ValueKey('row-save')));
    await tester.pumpAndSettle();
    final name = data.accounts[row.categoryId]!.name;
    expect(
      find.textContaining("Not the $name payment. It's still due 10.05."),
      findsOneWidget,
    );
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(undone?.owed?.bills, hasLength(1));
  });

  testWidgets('a split row opened in the register has its lines on the split '
      'page, and a sum that is off is said before Save (#527)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int txn;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      final account = data.accounts.values.firstWhere(
        (a) => a.type == AccountType.asset && a.currency == Currency.mnt,
      );
      final cats = data.accounts.values
          .where(
            (a) => a.type == AccountType.expense && a.currency == Currency.mnt,
          )
          .take(2)
          .toList();
      txn = await db.postSplit(
        accountId: account.id,
        date: DateTime(2026, 10, 5),
        today: phoneNow,
        payee: 'Emart',
        splits: [
          (categoryId: cats[0].id, amount: -3000000),
          (categoryId: cats[1].id, amount: -2000000),
        ],
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    var saved = <SplitPart>[];
    store.editRowIn = (edit) async => await (() async {
      saved = edit.splits ?? [];
      final before = await db.snapshot(edit.txn);
      await db.editTransaction(
        transactionId: edit.txn,
        accountId: edit.account,
        date: edit.date,
        today: phoneNow,
        payee: edit.payee,
        memo: edit.memo,
        splits: edit.splits,
      );
      final after = await db.snapshot(edit.txn);
      data = await db.loadLedger();
      return (
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
        before: before,
        after: after,
        remembered: null,
        owed: null,
      );
    })();
    final row = data.registerAll().posted.firstWhere((r) => r.txnId == txn);
    await tester.tap(find.byKey(ValueKey('register-row-$txn-${row.entryId}')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('row-lines')));
    expect(find.text('Split · 2 categories'), findsOneWidget);
    // Lines changed on the page so they no longer add up: said, not saved.
    await tester.tap(find.byKey(const ValueKey('row-lines')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pad-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('split-done')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('row-save')));
    await tester.tap(find.byKey(const ValueKey('row-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('row-said')), findsOneWidget);
    expect(saved, isEmpty);
    // Back to as it was on the page: the lines are saved, adding up.
    await tester.ensureVisible(find.byKey(const ValueKey('row-lines')));
    await tester.drag(
      find.byKey(const ValueKey('register-list')),
      const Offset(0, 150),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('row-lines')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pad-<')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('split-done')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('row-save')));
    await tester.tap(find.byKey(const ValueKey('row-save')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(saved.length, 2);
    expect(saved.fold(0, (s, p) => s + p.amount), -5000000);
    expect(find.byKey(const ValueKey('row-saved')), findsOneWidget);
  });

  testWidgets('a row’s ⋯ marks it cleared, moves it and deletes it, each with '
      'Undo (#527)', (tester) async {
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

    final row = data.registerAll().posted.reversed.firstWhere(
      (r) => r.kind == RowKind.simple && !r.locked && !r.scheduled,
    );
    RegisterRow? now() => data
        .registerAll()
        .posted
        .where((r) => r.txnId == row.txnId && r.entryId == row.entryId)
        .firstOrNull;
    final key = '${row.txnId}-${row.entryId}';
    Future<void> menu(String item) async {
      await tester.drag(
        find.byKey(const ValueKey('register-list')),
        const Offset(0, 2000),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('register-row-$key')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('row-more')));
      await tester.tap(find.byKey(const ValueKey('row-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await settle();
    }

    await menu(
      row.cleared == Cleared.uncleared ? 'Mark cleared' : 'Mark uncleared',
    );
    expect(now()!.cleared, isNot(row.cleared));
    expect(find.byKey(const ValueKey('row-acted')), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(now()!.cleared, row.cleared);

    await menu('Delete');
    expect(now(), isNull);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(now(), isNotNull);
  });

  testWidgets('a scheduled bill opened in the register has Confirm and No bill '
      'this time, and Confirm makes it real, with Undo (#527)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int rent;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final bank = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      rent = await db.createCategory('Rent');
      await db.setCategoryPlan(
        rent,
        CategoryPlan(
          categoryId: rent,
          kind: PlanKind.byDate,
          amount: 80000000,
          start: phoneNow,
          due: DateTime(2026, 10, 9),
          everyMonths: 1,
          paidFrom: bank,
        ),
      );
      await db.ensurePlanBills(phoneNow);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    store.confirmRowIn = (c) async => await (() async {
      final before = await db.snapshot(c.edit.txn);
      await db.editTransaction(
        transactionId: c.edit.txn,
        accountId: c.edit.account,
        date: c.edit.date,
        today: phoneNow,
        payee: c.edit.payee,
        memo: c.edit.memo,
        amount: c.edit.amount,
        confirm: true,
      );
      data = await db.loadLedger();
      return (
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
        undo: () async {
          await db.restoreSnapshot(before);
          data = await db.loadLedger();
          return snapshotOf(data, today: phoneNow, madeAt: phoneNow);
        },
        redo: () async => snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
    })();
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    final bill = data.registerAll().scheduled.firstWhere(
      (r) => r.planCategoryId == rent,
    );
    await tester.tap(find.byKey(const ValueKey('register-tab-scheduled')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('register-row-${bill.txnId}-${bill.entryId}')),
    );
    await tester.pumpAndSettle();
    // Confirm in place of Save; the ⋯ has No payment this time, not Delete.
    expect(find.text('Confirm'), findsOneWidget);
    expect(find.byKey(const ValueKey('row-save')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('row-more')));
    await tester.tap(find.byKey(const ValueKey('row-more')));
    await tester.pumpAndSettle();
    expect(find.text('No payment this time'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('row-save')));
    await tester.tap(find.byKey(const ValueKey('row-save')));
    await settle();
    expect(find.byKey(const ValueKey('row-confirmed')), findsOneWidget);
    expect(data.registerAll().posted.any((r) => r.txnId == bill.txnId), isTrue);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(
      data.registerAll().scheduled.any((r) => r.txnId == bill.txnId),
      isTrue,
    );
  });

  testWidgets('a payment in a bill’s category is asked about under the bill '
      'and under the payment, and No stops asking (#527)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int rent;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final bank = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      rent = await db.createCategory('Rent');
      await db.setCategoryPlan(
        rent,
        CategoryPlan(
          categoryId: rent,
          kind: PlanKind.byDate,
          amount: 80000000,
          start: phoneNow,
          due: DateTime(2026, 10, 7),
          everyMonths: 1,
          paidFrom: bank,
        ),
      );
      await db.ensurePlanBills(phoneNow);
      await db.postSimple(
        accountId: bank,
        date: phoneNow,
        today: phoneNow,
        payee: 'Landlord',
        counterAccountId: rent,
        amount: -79000000,
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    PhoneRowAct? asked;
    store.actRowIn = (act) async {
      asked = act;
      return (
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
        undo: () async => snapshotOf(data, today: phoneNow, madeAt: phoneNow),
        redo: () async => snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
    };
    // Under the row that may have paid it, on the All tab.
    expect(find.text('Was this the Rent payment?'), findsOneWidget);
    await drawing(tester, 'phone_paid_ask_line');
    // Under the bill, on the Scheduled tab.
    await tester.tap(find.byKey(const ValueKey('register-tab-scheduled')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Paid on'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('paid-no')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(asked, isA<PhoneNotIt>());
  });

  testWidgets('a payday confirmed for less offers Still owed or Paid in full, '
      'and the box under a row remembers its category (#527, #403)', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      final bank = data.accounts.values
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      final income = data.accounts.values
          .firstWhere((a) => a.type == AccountType.income)
          .id;
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 10, 9),
        today: phoneNow,
        payee: 'Employer',
        counterAccountId: income,
        amount: 100000000,
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    PhoneRowConfirm? confirmed;
    store.confirmRowIn = (c) async {
      confirmed = c;
      return (
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
        undo: () async => snapshotOf(data, today: phoneNow, madeAt: phoneNow),
        redo: () async => snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
    };
    final pay = data.registerAll().scheduled.firstWhere(
      (r) => r.payee == 'Employer',
    );
    await tester.tap(find.byKey(const ValueKey('register-tab-scheduled')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('register-row-${pay.txnId}-${pay.entryId}')),
    );
    await tester.pumpAndSettle();
    // At the planned amount: nothing is owed.
    expect(find.byKey(const ValueKey('owed-line')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('row-amount')), '600,000');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('owed-line')), findsOneWidget);
    expect(find.textContaining('less than planned'), findsOneWidget);
    // More than a tenth is missing: the rest is still owed, as on the computer.
    await tester.ensureVisible(find.byKey(const ValueKey('owed-paid')));
    await tester.tap(find.byKey(const ValueKey('owed-paid')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('row-save')));
    await tester.tap(find.byKey(const ValueKey('row-save')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(confirmed, isNotNull);
    expect(confirmed!.keepOwed, isFalse);
  });

  testWidgets('a row whose category isn’t remembered for its payee has the '
      'box, off until ticked, and Save carries it (#403)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      final bank = data.accounts.values
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      final food = data.accounts.values
          .firstWhere((a) => a.name == 'Groceries')
          .id;
      await db.postSimple(
        accountId: bank,
        date: phoneNow,
        today: phoneNow,
        payee: 'Nomin Supermarket',
        counterAccountId: food,
        amount: -1250000,
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    PhoneRowEdit? saved;
    store.editRowIn = (edit) async {
      saved = edit;
      final before = await db.snapshot(edit.txn);
      return (
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
        before: before,
        after: before,
        remembered: null,
        owed: null,
      );
    };
    final row = data.registerAll().posted.firstWhere(
      (r) => r.payee == 'Nomin Supermarket',
    );
    await tester.tap(
      find.byKey(ValueKey('register-row-${row.txnId}-${row.entryId}')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('remember-line')));
    expect(find.byKey(const ValueKey('remember-line')), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outline_blank_rounded), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('remember-line')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('row-save')));
    await tester.tap(find.byKey(const ValueKey('row-save')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(saved?.remember, row.categoryId);
  });

  testWidgets('on the amount screen the box to remember the category shows '
      'once there is a payee, a category and an account, off until ticked, '
      'and Save carries it (#403)', (tester) async {
    final store = await pumpPhone(tester);
    expect(find.byKey(const ValueKey('remember-line')), findsNothing);
    await typePayee(tester, 'Nomin');
    await pickCategory(tester, 'Groceries');
    await tester.tap(find.byKey(const ValueKey('account-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TDB Checking').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('remember-line')), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outline_blank_rounded), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('remember-line')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_box_rounded), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pad-5')));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.waiting.single.remember, isTrue);
    // The next entry starts with the box off.
    expect(find.byKey(const ValueKey('remember-line')), findsNothing);
  });

  testWidgets('Memo on the amount screen is typed in a box, shown on its row, '
      'saved with the entry, back when it is opened to fix, and gone after '
      'Clear (#386)', (tester) async {
    final store = await pumpPhone(tester);
    expect(find.byKey(const ValueKey('clear')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('memo-row')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('memo-field')), 'АИ-92');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('memo-row')),
        matching: find.text('АИ-92'),
      ),
      findsOneWidget,
    );
    // Something to clear now, a memo alone.
    expect(find.byKey(const ValueKey('clear')), findsOneWidget);
    await typePayee(tester, 'Nomin');
    await pickCategory(tester, 'Groceries');
    await tester.tap(find.byKey(const ValueKey('account-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TDB Checking').last);
    await tester.pumpAndSettle();
    await typeOnPad(tester, '48000');
    // A long memo is cut short on its half of the row.
    await tester.tap(find.byKey(const ValueKey('memo-row')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('memo-field')),
      'АИ-92, 40 литр, QPay-ээр',
    );
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_memo.png'),
    );
    await tester.tap(find.byKey(const ValueKey('memo-row')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('memo-field')), 'АИ-92');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.waiting.single.memo, 'АИ-92');
    // Undo on the toast brings the form back with its memo; saved again,
    // it keeps it.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.waiting, isEmpty);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('memo-row')),
        matching: find.text('АИ-92'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.waiting.single.memo, 'АИ-92');
    // The waiting list says it, after the date: what tells two alike apart.
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    expect(find.textContaining('· АИ-92'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // The next entry starts with none.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('memo-row')),
        matching: find.text('АИ-92'),
      ),
      findsNothing,
    );

    // A memo typed then emptied is none.
    await tester.tap(find.byKey(const ValueKey('memo-row')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('memo-field')), 'x');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('memo-row')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('memo-field')), '  ');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('clear')), findsNothing);
  }, tags: 'picture');

  testWidgets("the phone's budget picker has a trash icon beside each "
      'budget but Household; typing the name deletes it, and Undo brings '
      'it back (#788)', (tester) async {
    late AppDatabase db;
    late PhoneSnapshot first;
    late int business;
    Future<PhoneSnapshot> again() async {
      final data = await db.loadLedger();
      data.viewing = (id: data.openHere);
      return snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    }

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      business = await db.createBudget('Side Work');
      first = await again();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(tester, snapshot: first);
    store.actRowIn = (act) => switch (act) {
      PhoneDeleteBudget() => actOnBudgets(db, act, again),
      _ => throw UnsupportedError('$act'),
    };
    await tester.tap(find.byKey(const ValueKey('phone-budget-switcher')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('phone-budget-trash-null')), findsNothing);
    await drawing(tester, 'phone_budget_switcher');
    await tester.tap(find.byKey(ValueKey('phone-budget-trash-$business')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Side Work?'), findsOneWidget);
    await drawing(tester, 'phone_budget_delete');
    // Delete works only once the name is typed.
    await tester.tap(find.byKey(const ValueKey('budget-delete-go')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Side Work?'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('budget-delete-name')),
      'Side Work',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('budget-delete-go')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Delete Side Work?'), findsNothing);
    expect((await tester.runAsync(db.loadLedger))!.budgets.length, 1);
    // With one budget left, the picker goes.
    expect(find.byKey(const ValueKey('phone-budget-switcher')), findsNothing);
    expect(find.text('Side Work deleted'), findsOneWidget);
  });
}
