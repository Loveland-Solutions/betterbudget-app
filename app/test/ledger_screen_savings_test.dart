import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/budget.dart' show Budget, BudgetKeys;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/readiness.dart';
import 'package:betterbudget/ui/brand.dart';
import 'package:betterbudget/ui/fit_window.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  testWidgets('savings: the steps, the fund account, answers and undo', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    expect(find.text('Build a safety net'), findsOneWidget);
    expect(find.text('Eliminate debt'), findsOneWidget);
    expect(find.text('Build three to six months of savings'), findsOneWidget);
    expect(find.text('Save for the future'), findsOneWidget);
    expect(find.byType(SavingsPicture), findsNWidgets(4));
    // Which of three to six, whether or not it's the current step.
    expect(find.byKey(const ValueKey('months-3')), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    // Safety net is built in: the ledger has it without being asked.
    var data = (await tester.runAsync(db.loadLedger))!;
    final net = data.accounts.values.where(isSafetyNet).single;
    expect(net.name, 'Safety net');
    await settle(tester);
    await tester.pumpAndSettle();

    // Type a month, so the numbers don't hang on the demo's dates.
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('month-field')),
      '2000000',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs[ReadyKeys.month], 'MNT:200000000');

    // What isn't assigned in the budget is offered, as much as fills it.
    expect(find.text('Assign ₮2,000,000 to Safety net'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fund-assign-oneMonth')));
    await settle(tester);
    await settle(tester);
    data = (await tester.runAsync(db.loadLedger))!;
    final r = Readiness.of(data, DateTime(2026, 9, 16));
    expect(r.fund, 200000000);
    expect(r.isDone(ReadyStep.oneMonth), isTrue);
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fund-assign-oneMonth')), findsNothing);

    // Retirement is a quiet answer; ⌘Z takes it back.
    await tester.tap(find.byKey(const ValueKey('answer-retirement-yes')));
    await settle(tester);
    expect(
      (await tester.runAsync(db.loadLedger))!.prefs[ReadyKeys.retirement],
      'yes',
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/savings.png'),
    );
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs[ReadyKeys.retirement], isNull);
    // Redo puts it back.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs[ReadyKeys.retirement], 'yes');

    // A step can be set aside, and brought back.
    await tester.tap(find.byKey(const ValueKey('step-future-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('step-future-aside')));
    await settle(tester);
    await settle(tester);
    expect(find.text('Skipped for now'), findsOneWidget);
    // ⌘Z brings it back.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('Skipped for now'), findsNothing);
    expect(
      (await tester.runAsync(db.loadLedger))!.prefs[ReadyKeys.setAside],
      isNull,
    );
    await tidy(tester, db);
  });

  testWidgets(
    'savings: a debt takes its interest rate, there or on Add account',
    (tester) async {
      final db = await pumpLedger(tester);
      Future<Map<String, String>> prefs() async =>
          (await tester.runAsync(db.loadLedger))!.prefs;
      Future<void> undo() async {
        await tester.runAsync(() async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      final visa = (await tester.runAsync(db.loadLedger))!.accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa');
      final key = ReadyKeys.rate(visa.id);
      await tester.tap(find.text('Savings'));
      await tester.pumpAndSettle();
      final rate = find.byKey(ValueKey('debt-${visa.id}-rate'));
      final field = find.byKey(ValueKey('debt-${visa.id}-rate-field'));
      expect(
        find.descendant(of: rate, matching: find.text('Add interest rate')),
        findsOneWidget,
      );
      expect(find.byKey(ValueKey('debt-${visa.id}-rate-tip')), findsOneWidget);
      expect(find.byKey(ValueKey('debt-${visa.id}-interest')), findsNothing);
      // The course's line under the steps is gone (owner, 2026-10-14).
      expect(find.textContaining('Self-Reliance'), findsNothing);

      // Esc closes it with nothing saved.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.enterText(field, '9');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect((await prefs())[key], isNull);

      // A year's rate typed as a month's is warned about, not refused.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.enterText(field, '21.6');
      await tester.pump();
      expect(
        find.text(
          '21.6% a month is 259.2% a year. If your bank’s 21.6% is a '
          'year’s rate, pick a year.',
        ),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // A tugrik card's rate starts as a month's.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.enterText(field, '2');
      await tester.tap(find.byKey(ValueKey('debt-${visa.id}-rate-save')));
      await settle(tester);
      expect((await prefs())[key], '2 month');
      expect(find.text('2% a month'), findsOneWidget);
      expect(find.byKey(ValueKey('debt-${visa.id}-interest')), findsOneWidget);
      expect(find.textContaining('a month in interest'), findsOneWidget);

      // Switched to a year's, saved with Enter; ⌘Z puts the month's back.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('rate-per-year')));
      await tester.enterText(field, '24');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect((await prefs())[key], '24 year');
      expect(find.text('24% a year'), findsOneWidget);
      await undo();
      expect((await prefs())[key], '2 month');

      // Empty takes it off.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.enterText(field, '');
      await tester.tap(find.byKey(ValueKey('debt-${visa.id}-rate-save')));
      await settle(tester);
      expect((await prefs())[key], isNull);

      // On Add account, only for a card or loan.
      await tester.tap(find.text('Ledger'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-account')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-account-rate')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('new-account-name')),
        'Khan card',
      );
      await tester.tap(find.byKey(const ValueKey('kind-liability')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('new-account-rate')),
        '1,8',
      );
      await tester.tap(find.byKey(const ValueKey('new-account-create')));
      await settle(tester);
      await settle(tester);
      final data = (await tester.runAsync(db.loadLedger))!;
      final card = data.accounts.values.firstWhere(
        (a) => a.name == 'Khan card',
      );
      expect(data.prefs[ReadyKeys.rate(card.id)], '1.8 month');
      await tidy(tester, db);
    },
  );

  testWidgets('budget: a month that is over says what was spent, in the card '
      'beside the sum (#753)', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final groceries = ledger.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 8, 10),
        lines: [
          (accountId: checking, amount: -5000000, cleared: Cleared.cleared),
          (accountId: groceries, amount: 5000000, cleared: Cleared.cleared),
        ],
      );
    });
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    // September has things to offer: the card holds them, and what was
    // spent is the sentence under the sum.
    expect(find.byKey(const ValueKey('budget-next')), findsOneWidget);
    expect(find.byKey(const ValueKey('budget-spent')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('period-prev')));
    await tester.pumpAndSettle();
    // August is over, with nothing left to offer: the card says what was
    // spent, and the sentence under the sum is gone.
    final card = find.byKey(const ValueKey('budget-spent'));
    expect(card, findsOneWidget);
    expect(find.byKey(const ValueKey('budget-next')), findsNothing);
    expect(
      find.descendant(of: card, matching: find.text('Spent in August')),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('spent-figure'))).data,
      '₮50,000',
    );
    // The same figure as the Total row's Spent.
    expect(
      tester
          .widget<Money>(
            find.descendant(
              of: find.byKey(const ValueKey('total-spent-MNT')),
              matching: find.byType(Money),
            ),
          )
          .minor,
      5000000,
    );
    // Beside the sum, not under it.
    final sum = tester.getRect(find.byKey(const ValueKey('budget-sum')));
    final beside = tester.getRect(card);
    expect(beside.left, greaterThan(sum.right));
    expect(beside.top, lessThan(sum.bottom));
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_spent_card.png'),
    );
    // Its link opens August's rows.
    await tester.tap(find.byKey(const ValueKey('sum-spent')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('period-chip')), findsOneWidget);
    expect(find.text('August 2026'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('budget: the step band says the step, assigns what is spare '
      'and opens Savings (#487)', (tester) async {
    final db = await pumpLedger(tester);
    final day = DateTime(2026, 9, 16);
    // A month typed on Savings, so the numbers don't hang on the demo's
    // dates.
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    await settle(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('month-field')),
      '2000000',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);

    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    // The step they're on, by its name and marks, in the card beside the
    // sum.
    final band = find.byKey(const ValueKey('step-band'));
    expect(band, findsOneWidget);
    expect(
      find.descendant(of: band, matching: find.text('Build a safety net')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: band, matching: find.byType(SavingsPicture)),
      findsOneWidget,
    );
    // Nothing is assigned yet, so no plan has spoken for rent: the step
    // and its progress, and no button.
    expect(find.byKey(const ValueKey('step-band-assign')), findsNothing);
    var data = (await tester.runAsync(db.loadLedger))!;
    final groceries = data.categories.firstWhere((c) => c.name == 'Groceries');
    await tester.tap(find.byKey(ValueKey('assigned-${groceries.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('assign-field')),
      '300000',
    );
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await settle(tester);
    // The first amount asks when the budget starts; one thing is asked at
    // a time, so the band waits under it.
    expect(find.byKey(const ValueKey('start-offer')), findsOneWidget);
    expect(band, findsNothing);
    await tester.tap(find.byKey(const ValueKey('start-keep')));
    await settle(tester);
    expect(band, findsOneWidget);
    // The popup from the month typed on Savings has gone by now.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    var r = Readiness.of(data, day);
    expect(r.current, ReadyStep.oneMonth);
    // What's spare after every plan has its share, no more than fills it:
    // the same figure Savings offers.
    final offer = r.offerFor(ReadyStep.oneMonth);
    expect(offer, greaterThan(0));
    expect(offer, lessThanOrEqualTo(r.notAssigned - r.spokenFor));
    final words =
        'Assign ${formatShort(offer, currency: Currency.mnt)} to Safety net';
    expect(find.descendant(of: band, matching: find.text(words)), findsOne);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_step_band.png'),
    );

    final had = r.fund;
    await tester.tap(find.byKey(const ValueKey('step-band-assign')));
    await settle(tester);
    await settle(tester);
    await settle(tester);
    await settle(tester);
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    r = Readiness.of(data, day);
    expect(r.fund, had + offer);
    // Nothing more is spare, or it's full: the button goes.
    expect(find.byKey(const ValueKey('step-band-assign')), findsNothing);

    // One ⌘Z takes it back, and the offer with it.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    expect(Readiness.of(data, day).fund, had);
    expect(find.text(words), findsOneWidget);

    // A month that's over only shows what happened: no band.
    await tester.tap(find.byKey(const ValueKey('period-prev')));
    await tester.pumpAndSettle();
    expect(band, findsNothing);
    // Nothing was spent in it either, so there's no card beside the sum.
    expect(find.byKey(const ValueKey('budget-next')), findsNothing);
    expect(find.byKey(const ValueKey('budget-spent')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('period-today')));
    await tester.pumpAndSettle();
    // The month after: the step and its progress, with nothing to click
    // but its name, since the step counts what the net holds today.
    await tester.tap(find.byKey(const ValueKey('period-next')));
    await tester.pumpAndSettle();
    expect(band, findsOneWidget);
    expect(find.byKey(const ValueKey('step-band-assign')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('period-today')));
    await tester.pumpAndSettle();

    // Its name opens Savings.
    await tester.tap(find.byKey(const ValueKey('step-band-title')));
    await tester.pumpAndSettle();
    expect(find.text('Now'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('budget: on step 2 the band offers the month\'s extra to the '
      'category that pays the debt (#487)', (tester) async {
    final db = await pumpLedger(tester);
    final day = DateTime(2026, 9, 16);
    // A month of ₮1,000,000, so one click on the band fills the net.
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    await settle(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('month-field')),
      '1000000',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    var data = (await tester.runAsync(db.loadLedger))!;
    final groceries = data.categories.firstWhere((c) => c.name == 'Groceries');
    final gifts = data.categories.firstWhere((c) => c.name == 'Gifts');
    await tester.tap(find.byKey(ValueKey('assigned-${groceries.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('assign-field')),
      '300000',
    );
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('start-keep')));
    await settle(tester);
    expect(find.text('Assign ₮1,000,000 to Safety net'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('step-band-assign')));
    for (var i = 0; i < 4; i++) {
      await settle(tester);
    }
    // It filled the step: said once, as a fact, and the app notes what the
    // net covered.
    expect(
      find.text('Safety net is full: ₮1,000,000, a month of expenses.'),
      findsOneWidget,
    );
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs[ReadyKeys.reached(ReadyStep.oneMonth)], '100000000');
    var r = Readiness.of(data, day);
    expect(r.current, ReadyStep.consumerDebt);

    // The band is on step 2 now: what is owed, and nothing to click but
    // its name while no extra is typed.
    final band = find.byKey(const ValueKey('step-band'));
    expect(
      find.descendant(of: band, matching: find.text('Eliminate debt')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('step-band-assign')), findsNothing);
    expect(find.byKey(const ValueKey('step-band-extra')), findsNothing);

    // ₮100,000 extra a month; the first debt is paid ₮200,000 a month out
    // of Gifts' row.
    final debt = r.debtsInOrder.first;
    await tester.runAsync(() async {
      await db.setPreference(ReadyKeys.extra, 'MNT:10000000');
      await db.setPreference(ReadyKeys.pay(debt.account.id), '20000000');
      await db.setPreference(
        '${BudgetKeys.loanPrefix}${debt.account.id}',
        '${gifts.id}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    for (var i = 0; i < 3; i++) {
      await settle(tester);
    }
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    r = Readiness.of(data, day);
    final offer = r.extraOffer!;
    expect(offer.category.id, gifts.id);
    expect(
      find.descendant(
        of: band,
        matching: find.text(
          'Assign ${formatShort(offer.offer, currency: Currency.mnt)} to Gifts',
        ),
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_step_band_debt.png'),
    );
    await tester.tap(find.byKey(const ValueKey('step-band-extra')));
    for (var i = 0; i < 4; i++) {
      await settle(tester);
    }
    data = (await tester.runAsync(db.loadLedger))!;
    expect(
      Budget.of(
        data,
        start: DateTime(2026, 9),
        end: DateTime(2026, 9, 30),
        today: day,
      ).lines[gifts.id]!.assigned,
      offer.total,
    );
    await tidy(tester, db);
  });

  testWidgets('savings: an open rate field stays with its debt as lines move', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    late int visa, loan;
    await tester.runAsync(() async {
      visa = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
      loan = await db.createAccount(
        name: 'Khan loan',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: loan,
        date: DateTime(2026, 9, 1),
        balance: -500000000,
      );
      // Highest rate first: Visa leads until the loan's rate is raised.
      await db.setPreference(ReadyKeys.method, 'rate');
      await db.setPreference(ReadyKeys.rate(visa), '5 month');
      await db.setPreference(ReadyKeys.rate(loan), '0.1 month');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.tap(find.text('Savings'));
    await settle(tester);
    double top(int id) =>
        tester.getTopLeft(find.byKey(ValueKey('debt-line-$id'))).dy;
    expect(top(visa), lessThan(top(loan)));

    // Visa's field is open with 9 typed when the loan's 6% moves it up.
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('debt-$visa-rate-field')), '9');
    await tester.tap(find.byKey(ValueKey('debt-$loan-rate')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('debt-$loan-rate-field')), '6');
    await tester.tap(find.byKey(ValueKey('debt-$loan-rate-save')));
    await settle(tester);
    expect(top(loan), lessThan(top(visa)));
    final field = find.descendant(
      of: find.byKey(ValueKey('debt-line-$visa')),
      matching: find.byKey(ValueKey('debt-$visa-rate-field')),
    );
    expect(field, findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, '9');
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate-save')));
    await settle(tester);
    final prefs = (await tester.runAsync(db.loadLedger))!.prefs;
    expect(prefs[ReadyKeys.rate(visa)], '9 month');
    expect(prefs[ReadyKeys.rate(loan)], '6 month');
    await tidy(tester, db);
  });

  testWidgets('savings: what a debt counts as, and a field it leaves behind', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    late int visa, loan;
    await tester.runAsync(() async {
      visa = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
      loan = await db.createAccount(
        name: 'Khan loan',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: loan,
        date: DateTime(2026, 9, 1),
        balance: -500000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.tap(find.text('Savings'));
    await settle(tester);
    double shown(int id) => tester
        .widget<Opacity>(
          find.descendant(
            of: find.byKey(ValueKey('debt-$id-role')),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;

    // "Debt to pay off" is every line's: said only on the line the pointer
    // is on, and its menu opens from there.
    expect(shown(visa), 0);
    expect(shown(loan), 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(
      tester.getTopLeft(find.byKey(ValueKey('debt-line-$loan'))) +
          const Offset(20, 14),
    );
    await tester.pumpAndSettle();
    expect(shown(loan), 1);
    expect(shown(visa), 0);

    // The loan's payment field is open with 7 typed when it's marked paid in
    // full each month: brought back to debt to pay off, the field is closed.
    await tester.tap(find.byKey(ValueKey('debt-$loan-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('pay-$loan-field')), '7');
    await tester.tap(find.byKey(ValueKey('debt-$loan-role')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('debt-$loan-paidMonthly')));
    await settle(tester);
    expect(shown(loan), 1); // not the default: said on its line
    await tester.tap(find.byKey(ValueKey('debt-$loan-role')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('debt-$loan-consumer')));
    await settle(tester);
    expect(find.byKey(ValueKey('debt-line-$loan')), findsOneWidget);
    expect(find.byKey(ValueKey('pay-$loan-field')), findsNothing);
    expect(
      (await tester.runAsync(db.loadLedger))!.prefs[ReadyKeys.pay(loan)],
      isNull,
    );
    await mouse.removePointer();
    await tidy(tester, db);
  });

  testWidgets('savings: two ways to pay off debt, side by side', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    late int visa, loan;
    await tester.runAsync(() async {
      visa = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
      loan = await db.createAccount(
        name: 'Khan loan',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: loan,
        date: DateTime(2026, 9, 1),
        balance: -500000000,
      );
      // Smallest first is Visa; highest rate first is the loan.
      await db.setPreference(ReadyKeys.rate(visa), '3 month');
      await db.setPreference(ReadyKeys.rate(loan), '4 month');
      await db.setPreference(ReadyKeys.pay(loan), '25000000');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.tap(find.text('Savings'));
    await settle(tester);
    Future<Map<String, String>> prefs() async =>
        (await tester.runAsync(db.loadLedger))!.prefs;
    double top(int id) =>
        tester.getTopLeft(find.byKey(ValueKey('debt-line-$id'))).dy;

    // No dates while a debt's payment isn't known; it says which.
    expect(
      find.text(
        'To see when it’s all paid off, add what you pay a month on '
        'Golomt Visa.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('method-smallest')), findsNothing);
    await tester.tap(find.byKey(ValueKey('debt-$visa-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('pay-$visa-field')), '60000');
    await tester.tap(find.byKey(ValueKey('pay-$visa-save')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.pay(visa)], '6000000');
    expect(find.text('Pays ₮60,000 a month'), findsOneWidget);

    // Extra on top, then both ways side by side, smallest first marked.
    await tester.tap(find.byKey(const ValueKey('extra-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('extra-field')), '100000');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect((await prefs())[ReadyKeys.extra], 'MNT:10000000');
    expect(find.byKey(const ValueKey('method-smallest')), findsOneWidget);
    expect(find.byKey(const ValueKey('method-highestRate')), findsOneWidget);
    expect(find.byKey(const ValueKey('payoff-difference')), findsOneWidget);
    expect(top(visa), lessThan(top(loan)));
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/savings_payoff.png'),
    );

    // A click picks highest rate first: the list follows; ⌘Z takes it back.
    await tester.tap(find.byKey(const ValueKey('method-highestRate')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.method], 'rate');
    expect(top(loan), lessThan(top(visa)));
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect((await prefs())[ReadyKeys.method], isNull);

    // A debt picked by hand: the cards stay, neither marked; a click on one
    // follows it and clears the pick, and one ⌘Z brings both back.
    await tester.runAsync(() async {
      await db.setPreference(ReadyKeys.target, '$loan');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(top(loan), lessThan(top(visa)));
    expect(find.byKey(const ValueKey('method-smallest')), findsOneWidget);
    expect(find.byKey(const ValueKey('payoff-picked')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('method-smallest')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.target], isNull);
    expect(top(visa), lessThan(top(loan)));
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect((await prefs())[ReadyKeys.target], '$loan');

    // Esc closes a payment field without saving.
    await tester.tap(find.byKey(ValueKey('debt-$visa-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('pay-$visa-field')), '1');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('pay-$visa-field')), findsNothing);
    expect((await prefs())[ReadyKeys.pay(visa)], '6000000');

    // Emptied, a typed payment is taken off.
    await tester.tap(find.byKey(ValueKey('debt-$visa-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('pay-$visa-field')), '');
    await tester.tap(find.byKey(ValueKey('pay-$visa-save')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.pay(visa)], isNull);
    await tidy(tester, db);
  });

  testWidgets('savings: the fields by mouse alone and by keys', (tester) async {
    final db = await pumpLedger(tester);
    late int visa;
    await tester.runAsync(() async {
      visa = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
    });
    await tester.tap(find.text('Savings'));
    await settle(tester);
    Future<Map<String, String>> prefs() async =>
        (await tester.runAsync(db.loadLedger))!.prefs;
    final monthField = find.byKey(const ValueKey('month-field'));

    // Cancel closes the month without saving; focus is back on its button.
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(monthField, '1500000');
    await tester.tap(find.byKey(const ValueKey('month-cancel')));
    await settle(tester);
    expect(monthField, findsNothing);
    expect((await prefs())[ReadyKeys.month], isNull);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'month-edit');

    // A click away closes it when nothing was typed, and keeps it when
    // something was.
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(1200, 40));
    await tester.pumpAndSettle();
    expect(monthField, findsNothing);
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(monthField, 'abc');
    await tester.tapAt(const Offset(1200, 40));
    await tester.pumpAndSettle();
    expect(monthField, findsOneWidget);

    // A wrong amount is said in words, and the words go with the next key.
    await tester.tap(find.byKey(const ValueKey('month-save')));
    await tester.pumpAndSettle();
    expect(find.text('Type an amount, like 2,000,000.'), findsOneWidget);
    await tester.enterText(monthField, '1500000');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-wrong')), findsNothing);

    // What's typed is still there after another page.
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(monthField).controller!.text, '1,500,000');
    await tester.tap(find.byKey(const ValueKey('month-save')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.month], 'MNT:150000000');

    // On a rate, a click on "a year" keeps the cursor in the field, so
    // Enter still saves.
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('debt-$visa-rate-field')), '24');
    await tester.tap(find.byKey(const ValueKey('rate-per-year')));
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect((await prefs())[ReadyKeys.rate(visa)], '24 year');
    // Clicking the link again closes the field once, not twice.
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('debt-$visa-rate-field')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('debt-$visa-rate-field')), findsNothing);

    // Esc closes it after a click on its switch.
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rate-per-year')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('debt-$visa-rate-field')), findsNothing);

    // A step's menu works by keys: Enter opens it, Enter picks.
    final menu = find.byKey(const ValueKey('step-future-menu'));
    await reveal(tester, menu);
    await tester.pumpAndSettle();
    Focus.of(
      tester.element(
        find.descendant(of: menu, matching: find.byType(Container)).first,
      ),
    ).requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect((await prefs())[ReadyKeys.setAside], 'future');
    await tidy(tester, db);
  });

  testWidgets('savings: a goal added, opened in Edit and undone', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Savings'));
    await settle(tester);
    Future<LedgerData> load() async => (await tester.runAsync(db.loadLedger))!;
    final panel = find.byKey(const ValueKey('goal-panel'));
    final add = find.byKey(const ValueKey('goal-add'));
    await tester.scrollUntilVisible(
      add,
      300,
      scrollable: find
          .ancestor(
            of: find.byKey(const ValueKey('step-oneMonth')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    Future<void> press(Finder f) async {
      await reveal(tester, f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    // Esc closes it, focus back on Add a goal; Cancel does too.
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'goal-name');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'goal-add');
    await tester.tap(add);
    await tester.pumpAndSettle();
    await press(find.byKey(const ValueKey('goal-cancel')));
    expect(panel, findsNothing);

    // What's missing is said under its field, in order.
    await tester.tap(add);
    await tester.pumpAndSettle();
    await press(find.byKey(const ValueKey('goal-save')));
    expect(find.text('Type a name'), findsOneWidget);
    await drawing(tester, 'goal_new_errors');
    // An example fills the name only.
    await press(find.byKey(const ValueKey('goal-example-0')));
    expect(find.byKey(const ValueKey('goal-wrong-name')), findsNothing);
    final amount = find.byKey(const ValueKey('goal-amount'));
    expect(tester.widget<TextField>(amount).controller!.text, isEmpty);
    await tester.enterText(amount, '3000000');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('goal-date')),
        matching: find.byType(TextField),
      ),
      '2026.12.31',
    );
    await tester.pumpAndSettle();
    // September to December: four months of ₮750,000, as Budget asks.
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('goal-will-ask'))).data,
      contains('₮750,000 a month'),
    );
    await drawing(tester, 'goal_new');
    await press(find.byKey(const ValueKey('goal-save')));
    await settle(tester);
    expect(panel, findsNothing);
    var data = await load();
    final wedding = data.accounts.values.firstWhere((a) => a.name == 'Wedding');
    expect(data.prefs[ReadyKeys.goal(wedding.id)], 'yes');
    expect(data.prefs[ReadyKeys.leftOut(wedding.id)], 'yes');
    expect(data.plans[wedding.id]!.due, DateTime(2026, 12, 31));
    final card = find.byKey(ValueKey('goal-${wedding.id}'));
    expect(card, findsOneWidget);
    expect(find.byKey(ValueKey('goal-asks-${wedding.id}')), findsOneWidget);
    // One goal: no total.
    expect(find.byKey(const ValueKey('goals-total-0')), findsNothing);

    // Two: what they ask together, under the heading.
    await press(add);
    await tester.enterText(find.byKey(const ValueKey('goal-name')), 'Car');
    await tester.enterText(amount, '1200000');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('goal-date')),
        matching: find.byType(TextField),
      ),
      '2026.12.31',
    );
    await tester.pumpAndSettle();
    await press(find.byKey(const ValueKey('goal-save')));
    await settle(tester);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('goals-total-0'))).data,
      '₮1,050,000 this month to your goals',
    );
    await drawing(tester, 'goals_two');
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('goals-total-0')), findsNothing);

    // Edit opens its Edit on Budget, where it's asked as a goal.
    await press(find.byKey(ValueKey('goal-edit-${wedding.id}')));
    await settle(tester);
    // On the Goal card: its date is the one it's ready by.
    expect(find.text('Ready by'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // ⌘Z takes the goal away, its mark too.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    data = await load();
    expect(data.accounts[wedding.id]?.deleted ?? true, isTrue);
    expect(data.prefs[ReadyKeys.goal(wedding.id)], isNull);

    // A name another category has opens that one's Edit on Budget.
    await tester.tap(find.text('Savings'));
    await settle(tester);
    await tester.scrollUntilVisible(
      add,
      300,
      scrollable: find
          .ancestor(
            of: find.byKey(const ValueKey('step-oneMonth')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('goal-name')),
      'Groceries',
    );
    await tester.enterText(amount, '3000000');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('goal-date')),
        matching: find.byType(TextField),
      ),
      '2026.12.31',
    );
    await tester.pumpAndSettle();
    await press(find.byKey(const ValueKey('goal-save')));
    await settle(tester);
    // Its Edit is open, on its own card, not Goal's.
    expect(find.byKey(const ValueKey('category-note')), findsOneWidget);
    expect(find.text('Ready by'), findsNothing);
    expect(
      (await load()).accounts.values.where((a) => a.name == 'Groceries'),
      hasLength(1),
    );
    await tidy(tester, db);
  });

  testWidgets('savings: a month of expenses comes from the budget', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final groceries = (await db.loadLedger()).accounts.values.firstWhere(
        (a) => a.name == 'Groceries',
      );
      await db.restoreBudgetAmounts(
        groceries.id,
        DateTime(2026, 9),
        DateTime(2026, 9, 30),
        [
          BudgetAmount(
            categoryId: groceries.id,
            date: DateTime(2026, 9),
            amount: 240000000,
          ),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    expect(
      find.text('A month of expenses: ₮2,400,000, from your budget'),
      findsOneWidget,
    );
    // Still theirs to change.
    expect(find.text('Type your own amount'), findsOneWidget);

    // On Budget it sits apart, under Saved, and can't be deleted.
    final data = (await tester.runAsync(db.loadLedger))!;
    final net = data.accounts.values.where(isSafetyNet).single;
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    final heading = find.byKey(const ValueKey('budget-saved'));
    final row = find.byKey(ValueKey('category-${net.id}'));
    await reveal(tester, row);
    await tester.pumpAndSettle();
    expect(heading, findsOneWidget);
    // Saved is named above its row, the two starting level (#489).
    expect(
      tester.getTopLeft(row).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(heading).dy),
    );
    expect(tester.getTopLeft(row).dx, tester.getTopLeft(heading).dx);
    final groceries = find.byKey(
      ValueKey(
        'category-${data.categories.firstWhere((c) => c.name == 'Groceries').id}',
      ),
    );
    expect(groceries, findsOneWidget);
    await tester.tap(row, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-delete')), findsNothing);
    // Its Edit doesn't ask about a month of expenses: it's never in one.
    await tester.tap(find.byKey(const ValueKey('category-edit')));
    await tester.pumpAndSettle();
    expect(find.text('In a month of expenses?'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // Another category's Edit does (owner, 2026-10-26): No leaves it out,
    // and ⌘Z puts it back.
    final gid = data.categories.firstWhere((c) => c.name == 'Groceries').id;
    await reveal(tester, find.byKey(ValueKey('category-menu-$gid')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('category-menu-$gid')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-edit')));
    await tester.pumpAndSettle();
    expect(find.text('In a month of expenses?'), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('plan-in-month-no')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('plan-in-month-no')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('edit-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-save')));
    await settle(tester);
    Future<String?> leftOut() async =>
        (await tester.runAsync(db.loadLedger))!.prefs[ReadyKeys.leftOut(gid)];
    expect(await leftOut(), 'yes');
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    expect(
      find.text('A month of expenses: ₮2,400,000, from your budget'),
      findsNothing,
    );
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(await leftOut(), isNull);
    expect(
      find.text('A month of expenses: ₮2,400,000, from your budget'),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('Safety net is built in: a ledger without one gets it, and a '
      'category already called that becomes it', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final theirs in [false, true]) {
      final db = AppDatabase(NativeDatabase.memory());
      int? made;
      await tester.runAsync(() async {
        await db.createAccount(name: 'Bank', type: AccountType.asset);
        if (theirs) made = await db.createCategory('Safety net');
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            debugShowCheckedModeBanner: false,
            theme: appTheme(),
            builder: (context, child) => FitWindow(child: child!),
            home: LedgerScreen(db: db, clock: () => DateTime(2026, 9, 16, 10)),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await settle(tester);
      final data = (await tester.runAsync(db.loadLedger))!;
      final net = data.accounts.values.where(isSafetyNet).single;
      expect(net.name, 'Safety net');
      expect(
        data.categories.where((c) => c.name == 'Safety net'),
        hasLength(1),
      );
      if (theirs) expect(net.id, made);
      await tidy(tester, db);
    }
  });
}
