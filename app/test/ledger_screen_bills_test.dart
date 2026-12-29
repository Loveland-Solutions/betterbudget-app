import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/phone_sync.dart' show PhoneBillPaid, tieBill;
import 'package:betterbudget/domain/budget.dart'
    show Budget, BudgetKeys, billPayments;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/pay.dart' show PayRule;
import 'package:betterbudget/ui/data_words.dart' show billsOwedWords;
import 'package:betterbudget/ui/language.dart' show lookupWords;
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/register.dart' show CategoryChip;
import 'package:betterbudget/ui/theme.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  testWidgets('monthly bill coverage keeps a paid bill green', (tester) async {
    final db = await pumpLedger(tester);
    final today = DateTime(2026, 9, 16);
    final due = DateTime(2026, 9, 20);
    final rent = await billPlan(tester, db, 'Test rent', 4000000, due);
    final id = rent.category;
    await settle(tester);
    await openBudget(tester);
    final meter = find.byKey(const ValueKey('bills-progress'));
    String label() => tester.widget<Text>(meter).data!;
    final before = label();
    await tester.runAsync(
      () => db.setBudgetAmount(
        id,
        DateTime(2026, 9),
        DateTime(2026, 9, 30),
        4000000,
      ),
    );
    await settle(tester);
    final funded = label();
    expect(funded, isNot(before));
    expect(amountOf(tester, 'left-$id'), '₮40,000 ready');
    await tester.runAsync(() async {
      final bill = (await db.loadLedger()).txns.firstWhere(
        (x) => x.scheduled && x.planCategoryId == id && x.date == due,
      );
      await db.editTransaction(
        transactionId: bill.id,
        accountId: rent.checking,
        date: today,
        today: today,
        confirm: true,
      );
    });
    await settle(tester);
    expect(label(), funded);
    await tidy(tester, db);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('paid rent and the next assignment share one category', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final due = DateTime(2026, 9, 15);
    final today = DateTime(2026, 9, 16);
    final rent = await billPlan(tester, db, 'Home rent', 80000000, due);
    final id = rent.category;
    Future<void> fund(int amount) async {
      await tester.runAsync(
        () => db.setBudgetAmount(
          id,
          DateTime(2026, 9),
          DateTime(2026, 9, 30),
          amount,
        ),
      );
      await settle(tester);
    }

    await tester.runAsync(() async {
      await db.savePaySchedule(
        accountId: rent.checking,
        amount: 210000000,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
      );
      final bill = (await db.loadLedger()).txns.firstWhere(
        (x) => x.scheduled && x.planCategoryId == id && x.date == due,
      );
      await db.editTransaction(
        transactionId: bill.id,
        accountId: rent.checking,
        date: due,
        today: today,
        confirm: true,
      );
    });
    await fund(80000000);
    await openBudget(tester);
    expect(
      find.text('₮800,000 still to set aside for October'),
      findsOneWidget,
    );
    final paid = find.byKey(ValueKey('paid-bill-$id'));
    await reveal(tester, find.byKey(ValueKey('assigned-$id')));
    expect(
      find.descendant(of: paid, matching: find.text('Paid')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: paid, matching: find.text('09.15')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: paid, matching: find.text('₮800,000')),
      findsNWidgets(2),
    );
    expect(amountOf(tester, 'assigned-$id'), '₮0');
    await assignOnRow(tester, id, '100000');
    expect(amountOf(tester, 'assigned-$id'), '₮100,000');
    expect(
      find.text('₮700,000 still to set aside for October'),
      findsOneWidget,
    );
    expect(await septemberLeft(tester, db, id), 0);
    Future<int> nextRent() async {
      final data = (await tester.runAsync(db.loadLedger))!;
      return Budget.of(
        data,
        start: DateTime(2026, 10),
        end: DateTime(2026, 10, 31),
        today: today,
      ).lines[id]!.left;
    }

    expect(await nextRent(), 10000000);
    await chord(tester, LogicalKeyboardKey.keyZ, meta: true);
    await settle(tester);
    expect(amountOf(tester, 'assigned-$id'), '₮0');
    // Existing combined assignments are separated on Clear. Undo
    // restores their previous dates, including the combined entry.
    await fund(160000000);
    await tester.tap(find.byKey(const ValueKey('period-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('clear-assigned')));
    await tester.pumpAndSettle();
    await tapAndWrite(
      tester,
      find.byKey(const ValueKey('clear-assigned-confirm')),
    );
    expect(await nextRent(), 80000000);
    expect(await septemberLeft(tester, db, id), -80000000);
    await chord(tester, LogicalKeyboardKey.keyZ, meta: true);
    await settle(tester);
    expect(await septemberLeft(tester, db, id), 80000000);
    await fund(60000000);
    expect(paid, findsNothing);
    expect(
      find.text('₮200,000 still to set aside in September'),
      findsOneWidget,
    );
    expect(
      find.text('₮800,000 still to set aside for October'),
      findsOneWidget,
    );
    expect(await septemberLeft(tester, db, id), -20000000);
    await tidy(tester, db);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a late bill\'s note goes onto a second line in a narrow '
      'window, never cut (#556)', (tester) async {
    final db = await pumpLedger(tester, size: const Size(1000, 800));
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'Mobicom Corporation monthly plan',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    final note = find.text('due 7 days ago · not in your balance yet');
    expect(note, findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(note);
    expect(paragraph.didExceedMaxLines, isFalse);
    final name = tester.getRect(find.text('Mobicom Corporation monthly plan'));
    final said = tester.getRect(note);
    // Under the name, not beside it, and all of it before the category.
    expect(said.top, greaterThanOrEqualTo(name.bottom));
    expect(
      said.right,
      lessThanOrEqualTo(
        tester.getRect(find.text('Phone & internet').last).left,
      ),
    );
    await tidy(tester, db);
  });

  testWidgets('old items say why Working may be off', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      // Uncleared for 34 days, and a bill 7 days past due, not confirmed.
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 8, 13),
        today: DateTime(2026, 9, 16),
        payee: 'Skytel',
        counterAccountId: phone,
        amount: -2500000,
        memo: 'Prepaid',
      );
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'Mobicom',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      // What each account holds an uncleared row against: its statement
      // and its age (a card's holds sit longer), and cash nothing.
      UnclearedCheck? check(String name) => ledger.unclearedCheck(
        ledger.balanceSheetAccounts.firstWhere((a) => a.name == name).id,
      );
      expect(check('TDB Checking'), (
        statement: DateTime(2026, 9, 10),
        owed: false,
      ));
      expect(check('Khan Savings'), (statement: null, owed: false));
      expect(check('Golomt Visa'), (statement: null, owed: true));
      expect(check('Cash wallet'), isNull);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('due 7 days ago · not in your balance yet'),
      findsOneWidget,
    );
    expect(find.text('Mobicom'), findsOneWidget); // now the next scheduled
    // The only late one: no count.
    expect(find.byKey(const ValueKey('overdue-count')), findsNothing);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/overdue_row.png'),
    );

    // Unitel is from today: no note. Skytel is old enough to question.
    final skytel = find.text('Skytel', skipOffstage: false);
    await tester.scrollUntilVisible(
      find.text('Skytel'),
      120,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await reveal(tester, skytel);
    await tester.pumpAndSettle();
    // The 09.10 reconcile passed over it: that, not its age, is the doubt.
    expect(
      find.textContaining(' · not on the 09.10 statement', findRichText: true),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/stale_rows.png'),
    );

    // Confirming it keeps its due date, when auto-pay really left.
    await tester.drag(find.text('Skytel'), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.pump();
    expect(find.widgetWithText(TextField, '2026.09.09'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('Mobicom confirmed · ₮40,000'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Undo'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // Confirmed, the list followed the bill down to its date (#546).
    await tester.drag(
      find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .last,
      const Offset(0, 4000),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('due 7 days ago · not in your balance yet'),
      findsOneWidget,
    );
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a late bill counts the other late ones, and its row asks '
      'about the row already in that may have paid it', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      for (final (payee, day) in [('Mobicom', 9), ('Univision', 12)]) {
        await db.postTransaction(
          date: DateTime(2026, 9, day),
          payee: payee,
          scheduled: true,
          lines: [
            (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
            (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
          ],
        );
      }
      // Typed from the bank app the day after it was due, never confirmed.
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 10),
        today: DateTime(2026, 9, 16),
        payee: 'Mobicom',
        counterAccountId: phone,
        amount: -4150000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('due 7 days ago · not in your balance yet'),
      findsOneWidget,
    );
    expect(find.text('· 1 more overdue'), findsOneWidget);

    // Asked on the bill's row, without opening it, and under the sum
    // of the first bar (below).
    expect(find.text('Paid on 09.10? Mobicom, −₮41,500.00'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/looks_paid.png'),
    );
    await openBar(tester);
    expect(
      find.text(
        "A payment may already be made. It's counted until you say yes.",
      ),
      findsOneWidget,
    );
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-back')));
    // Opening it to confirm asks the same.
    await tapAndWait(tester, find.text('Confirm'));
    expect(find.byKey(const ValueKey('looks-paid')), findsOneWidget);
    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Mobicom paid.'), findsOneWidget);
    // Univision is the next, and the only late one left.
    expect(
      find.text('due 4 days ago · not in your balance yet'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('overdue-count')), findsNothing);
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);

    await tapAndWait(tester, find.text('Undo'));
    expect(
      find.text('due 7 days ago · not in your balance yet'),
      findsOneWidget,
    );
    expect(find.text('· 1 more overdue'), findsOneWidget);
    await redo(tester);
    expect(
      find.text('due 4 days ago · not in your balance yet'),
      findsOneWidget,
    );

    // Nothing like it in the account: Confirm opens with no such line.
    await tapAndWait(tester, find.text('Confirm'));
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('an open Edit scrolled far out of sight keeps what was typed', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final taxi = ledger.categories.firstWhere((c) => c.name == 'Transport');
      for (var i = 0; i < 60; i++) {
        await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 8, 1),
          today: DateTime(2026, 9, 16),
          payee: 'Taxi $i',
          counterAccountId: taxi.id,
          amount: -500000,
        );
      }
    });
    await settle(tester);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Unitel'),
      'Unitel postpaid plan',
    );
    // The register's list: the open row's fields scroll sideways.
    final list = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    await tester.scrollUntilVisible(
      find.text('Taxi 59'),
      400,
      scrollable: list,
    );
    // Out of sight, the row isn't built at all; what was typed is kept.
    expect(find.byType(EntryRow, skipOffstage: false), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Unitel postpaid plan'),
      -400,
      scrollable: list,
    );
    expect(
      find.widgetWithText(TextField, 'Unitel postpaid plan'),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('the Paid on line scrolls to a row far down the list', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'Mobicom',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      // Paid six days early: a dozen rows down, past the foot of the window.
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 3),
        today: DateTime(2026, 9, 16),
        payee: 'Mobicom',
        counterAccountId: phone,
        amount: -4000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    final row = find.byWidgetPredicate(
      (w) => w is Text && w.data == 'Mobicom' && w.style?.fontSize == 14.5,
    );
    await tapAndWait(tester, find.text('Confirm'));
    expect(find.text('Paid on 09.03? Mobicom, −₮40,000.00'), findsOneWidget);
    expect(row.hitTestable(), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('looks-paid-text')));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
    await settle(tester);
    expect(row.hitTestable(), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a category’s bill paid by a row in that category: Yes ties '
      'it and schedules the next; Not this payment brings it back', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'СӨХ',
      27000000,
      DateTime(2026, 9, 12),
    );
    final fee = plan.category;
    late int paid;
    await tester.runAsync(() async {
      // The bank's row for it: its own payee, filed under the category.
      paid = await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 16),
        payee: 'IB TRANSFER 0412',
        counterAccountId: fee,
        amount: -27000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    // The plan's bills still scheduled, and what the bank's row is tied to.
    Future<void> expectState(List<DateTime> coming, int? tied) async {
      final ledger = (await tester.runAsync(db.loadLedger))!;
      expect(
        [
          for (final x in ledger.txns)
            if (x.planCategoryId == fee && x.scheduled) x.date,
        ]..sort(),
        coming,
      );
      expect(ledger.txns.firstWhere((x) => x.id == paid).planCategoryId, tied);
    }

    // Late, so October's is scheduled too.
    await expectState([DateTime(2026, 9, 12), DateTime(2026, 10, 12)], null);
    expect(
      find.text('due 4 days ago · not in your balance yet'),
      findsOneWidget,
    );

    const line = 'Paid on 09.14? IB TRANSFER 0412, −₮270,000.00';
    int outlined() =>
        tester.widgetList<Container>(find.byType(Container)).where((c) {
          final d = c.decoration;
          return d is BoxDecoration &&
              d.border is Border &&
              (d.border! as Border).top.color == Mid.blueEdge;
        }).length;
    expect(find.text(line), findsOneWidget);
    await tapAndWait(tester, find.text('Confirm'));
    expect(find.text(line), findsOneWidget);
    // The line leads to the row it names.
    final before = outlined();
    await tapAndWait(tester, find.byKey(const ValueKey('looks-paid-text')));
    expect(outlined(), before + 1);
    expect(find.text('IB TRANSFER 0412').hitTestable(), findsOneWidget);
    await tapAndWait(tester, find.text('Cancel'));
    expect(outlined(), before - 1); // the open row's outline went too

    // The Scheduled tab lists no rows already in: it is drawn under the line.
    await tapAndWait(tester, find.text('Scheduled').first);
    expect(find.text(line), findsOneWidget);
    expect(find.byKey(const ValueKey('already-in-row')), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/looks_paid_scheduled.png'),
    );

    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('СӨХ paid. Next due 10.12.'), findsOneWidget);
    // The row is the bill paid, and October's is the one waiting.
    await expectState([DateTime(2026, 10, 12)], fee);

    await tapAndWait(tester, find.text('Undo'));
    await expectState([DateTime(2026, 9, 12), DateTime(2026, 10, 12)], null);
    await redo(tester);
    await expectState([DateTime(2026, 10, 12)], fee);

    // It wasn't: the row's own bar says so, and September's comes back.
    await tapAndWait(tester, find.text('All').first);
    await tapAndWait(tester, find.text('IB TRANSFER 0412'));
    await tapAndWrite(tester, find.byKey(const ValueKey('not-this-bill')));
    expect(
      find.text("Not the СӨХ payment. It's still due 09.12."),
      findsOneWidget,
    );
    await expectState([DateTime(2026, 9, 12), DateTime(2026, 10, 12)], null);
    // And it doesn't ask about that row again.
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    await tapAndWait(tester, find.text('Undo'));
    await expectState([DateTime(2026, 10, 12)], fee);
    await tidy(tester, db);
  }, tags: 'picture');

  group('a row filed elsewhere after it paid a payment (#824)', () {
    // Two payments of the same amount, and the bank's row that paid the
    // first.
    Future<({AppDatabase db, int fee, int water, int paid})> paidFee(
      WidgetTester tester,
    ) async {
      final db = await pumpLedger(tester);
      final fee = await billPlan(
        tester,
        db,
        'СӨХ',
        9000000,
        DateTime(2026, 9, 12),
      );
      final water = await billPlan(
        tester,
        db,
        'Water',
        9000000,
        DateTime(2026, 9, 14),
      );
      late int paid;
      await tester.runAsync(() async {
        final today = DateTime(2026, 9, 16);
        paid = await db.postSimple(
          accountId: fee.checking,
          date: DateTime(2026, 9, 14),
          today: today,
          payee: 'IB TRANSFER 0412',
          counterAccountId: fee.category,
          amount: -9000000,
        );
        final p = billPayments(await db.loadLedger(), today).values.single;
        await tieBill(db, PhoneBillPaid(p.bill, p.row), today);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      return (db: db, fee: fee.category, water: water.category, paid: paid);
    }

    Future<List<DateTime>> coming(
      WidgetTester tester,
      AppDatabase db,
      int category,
    ) async => [
      for (final x in (await tester.runAsync(db.loadLedger))!.txns)
        if (x.planCategoryId == category && x.scheduled) x.date,
    ]..sort();

    final september12 = DateTime(2026, 9, 12);
    final september14 = DateTime(2026, 9, 14);
    final october12 = DateTime(2026, 10, 12);
    final october14 = DateTime(2026, 10, 14);

    testWidgets('from its Category list: the first payment is due again, the '
        'row pays the second, and one popup says both', (tester) async {
      final (:db, :fee, :water, :paid) = await paidFee(tester);
      expect(await coming(tester, db, fee), [october12]);
      expect(await coming(tester, db, water), [september14, october14]);

      await tester.tap(find.widgetWithText(CategoryChip, 'СӨХ'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Water');
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      await settle(tester);
      // The payment it makes is written after the row's own save.
      await settle(tester);
      await settle(tester);
      expect(
        find.text(
          "Water paid. Next due 10.14. · Not the СӨХ payment. It's still due "
          '09.12.',
        ),
        findsOneWidget,
      );
      expect(await coming(tester, db, fee), [september12, october12]);
      expect(await coming(tester, db, water), [october14]);

      await tapAndWrite(tester, find.text('Undo'));
      expect(await coming(tester, db, water), [september14, october14]);
      expect(await coming(tester, db, fee), [september12, october12]);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await coming(tester, db, fee), [october12]);
      expect(find.widgetWithText(CategoryChip, 'СӨХ'), findsOneWidget);
      await redo(tester);
      expect(await coming(tester, db, fee), [september12, october12]);
      // By the ledger: the payments asking above it push the row out of
      // sight.
      final row = (await tester.runAsync(db.loadLedger))!
          .registerAll()
          .posted
          .singleWhere((r) => r.txnId == paid);
      expect(row.categoryId, water);
      await tidy(tester, db);
    });

    testWidgets('by Bulk actions: the payment is due again and the popup says '
        'so, in the one Undo', (tester) async {
      final (:db, :fee, water: _, :paid) = await paidFee(tester);
      final x = tester.getCenter(find.byKey(const ValueKey('check-all'))).dx;
      final y = tester.getCenter(find.text('IB TRANSFER 0412').last).dy;
      await tester.tapAt(Offset(x, y));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('bulk-actions')));
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.text('Categorize 1 transaction…'));
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Groceries'),
        ),
      );
      expect(
        find.text(
          '1 transaction filed under Groceries · Not the СӨХ payment. '
          "It's still due 09.12.",
        ),
        findsOneWidget,
      );
      expect(await coming(tester, db, fee), [september12, october12]);
      await tapAndWrite(tester, find.text('Undo'));
      expect(await coming(tester, db, fee), [october12]);
      final row = (await tester.runAsync(db.loadLedger))!.txns
          .singleWhere((t) => t.id == paid);
      expect(row.planCategoryId, fee);
      await tidy(tester, db);
    });

    testWidgets('filed under Not categorized, no window asks whether it was '
        'that payment; the payment\'s own line does', (tester) async {
      final (:db, :fee, water: _, paid: _) = await paidFee(tester);
      await tester.runAsync(() async {
        await db.createCategory('Not categorized');
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CategoryChip, 'СӨХ'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Not categorized');
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      for (var i = 0; i < 4; i++) {
        await settle(tester);
      }
      expect(
        find.text(
          "Filed under Not categorized · Not the СӨХ payment. It's still due "
          '09.12.',
        ),
        findsOneWidget,
      );
      expect(await coming(tester, db, fee), [september12, october12]);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const ValueKey('looks-paid')), findsWidgets);
      await tidy(tester, db);
    });

    test('the popup names one or two payments, counts more, and says the '
        'earlier ones stay paid', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fee = await db.createCategory('Internet');
      final data = await db.loadLedger();
      BillsOwed owed(int count, {bool earlier = false}) => (
        bills: [
          for (var i = 0; i < count; i++)
            (bill: i, category: fee, date: DateTime(2026, 10 + i, 5)),
        ],
        earlierPaid: earlier,
        undo: () async {},
        redo: () async {},
      );
      final en = lookupWords(const Locale('en'));
      final mn = lookupWords(const Locale('mn'));
      expect(billsOwedWords(en, data, owed(0)), isEmpty);
      expect(billsOwedWords(en, data, owed(1, earlier: true)), [
        "Not the Internet payment. It's still due 10.05.",
        'Earlier payments stay paid.',
      ]);
      expect(billsOwedWords(en, data, owed(2)), hasLength(2));
      expect(billsOwedWords(en, data, owed(3)), ['3 payments are still due.']);
      expect(billsOwedWords(mn, data, owed(3, earlier: true)), [
        '3 төлбөр төлөгдөөгүй хэвээр байна.',
        'Өмнөх төлбөрүүд төлөгдсөн хэвээр.',
      ]);
    });

    testWidgets('in its Edit: the payment is due again, in the one Undo', (
      tester,
    ) async {
      final (:db, :fee, water: _, paid: _) = await paidFee(tester);
      await tapAndWait(tester, find.text('IB TRANSFER 0412'));
      await tapAndWait(tester, find.text('Edit'));
      await tester.enterText(
        find.widgetWithText(TextField, 'СӨХ'),
        'Groceries',
      );
      await tester.pumpAndSettle();
      await tapAndWrite(tester, find.text('Save'));
      expect(
        find.text("Changes saved · Not the СӨХ payment. It's still due 09.12."),
        findsOneWidget,
      );
      expect(await coming(tester, db, fee), [september12, october12]);
      await tapAndWrite(tester, find.text('Undo'));
      expect(await coming(tester, db, fee), [october12]);
      await redo(tester);
      expect(await coming(tester, db, fee), [september12, october12]);
      await tidy(tester, db);
    });
  });

  testWidgets('a split saved over two categories pays both their payments, '
      'with one Undo (#714)', (tester) async {
    final db = await pumpLedger(tester);
    final due = DateTime(2026, 9, 12);
    final fee = await billPlan(tester, db, 'СӨХ', 9000000, due);
    final water = await billPlan(tester, db, 'Water', 1000000, due);
    late int paid;
    await tester.runAsync(() async {
      paid = await db.postSplit(
        accountId: fee.checking,
        date: DateTime(2026, 9, 16),
        today: DateTime(2026, 9, 16),
        payee: 'IB TRANSFER 0412',
        splits: [
          (categoryId: fee.category, amount: -9000000),
          (categoryId: water.category, amount: -1000000),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    // Each bill's row asks, with its own part of the row.
    expect(
      find.text('Paid on 09.16? IB TRANSFER 0412, −₮90,000.00'),
      findsOneWidget,
    );
    expect(
      find.text('Paid on 09.16? IB TRANSFER 0412, −₮10,000.00'),
      findsOneWidget,
    );
    Future<List<(int?, DateTime)>> coming() async => [
      for (final x in (await tester.runAsync(db.loadLedger))!.txns)
        if (x.scheduled &&
            (x.planCategoryId == fee.category ||
                x.planCategoryId == water.category))
          (x.planCategoryId, x.date),
    ];
    final before = (await coming()).toSet();

    // Saved from its editor: both are paid, without asking.
    await tapAndWait(tester, find.text('IB TRANSFER 0412'));
    await tapAndWait(tester, find.text('Edit'));
    await tester.enterText(
      find.widgetWithText(TextField, 'IB TRANSFER 0412'),
      'Church',
    );
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
    });
    await settle(tester);
    expect(find.text('СӨХ and Water payments made.'), findsOneWidget);
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    expect((await coming()).toSet(), {
      (fee.category, DateTime(2026, 10, 12)),
      (water.category, DateTime(2026, 10, 12)),
    });

    await tapAndWait(tester, find.text('Undo'));
    expect((await coming()).toSet(), before);
    await redo(tester);
    expect(await coming(), hasLength(2));

    // The row's bar, still open on it, names each, and taking one back
    // leaves the other.
    expect(find.text('Not the СӨХ payment'), findsOneWidget);
    expect(find.text('Not the Water payment'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/split_pays_two.png'),
    );
    await tapAndWrite(
      tester,
      find.byKey(ValueKey('not-this-bill-${water.category}')),
    );
    expect((await coming()).toSet(), {
      (fee.category, DateTime(2026, 10, 12)),
      (water.category, due),
      (water.category, DateTime(2026, 10, 12)),
    });
    final ledger = (await tester.runAsync(db.loadLedger))!;
    expect(
      ledger.txns.singleWhere((x) => x.id == paid).planCategoryId,
      fee.category,
    );
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a payment from another account names that account', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      final golomt = await db.createAccount(
        name: 'Golomt',
        type: AccountType.asset,
      );
      await db.postTransaction(
        date: DateTime(2026, 9, 15),
        payee: 'Mobicom',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      await db.postSimple(
        accountId: golomt,
        date: DateTime(2026, 9, 13),
        today: DateTime(2026, 9, 16),
        payee: 'Mobicom',
        counterAccountId: phone,
        amount: -4000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Paid on 09.13? Mobicom, −₮40,000.00, from Golomt'),
      findsOneWidget,
    );
    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Mobicom paid.'), findsOneWidget);
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('No asks no more about that row, with undo', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'Mobicom',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 10),
        today: DateTime(2026, 9, 16),
        payee: 'Mobicom',
        counterAccountId: phone,
        amount: -4000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('looks-paid')), findsOneWidget);
    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-no')));
    expect(
      find.text("Not the Mobicom payment. It's still due 09.09."),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    expect(
      find.text('due 7 days ago · not in your balance yet'),
      findsOneWidget,
    );
    await tapAndWait(tester, find.text('Undo'));
    expect(find.byKey(const ValueKey('looks-paid')), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a bill paid in part: the window asks, and the rest stays '
      'scheduled on its date for the second payment', (tester) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Интернэт',
      12000000,
      DateTime(2026, 9, 12),
    );
    await tester.runAsync(() async {
      // Half from the flatmate's share.
      await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 12),
        today: DateTime(2026, 9, 16),
        payee: 'Univision',
        counterAccountId: plan.category,
        amount: -6000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    Future<List<(DateTime, int)>> coming() async {
      final ledger = (await tester.runAsync(db.loadLedger))!;
      return [
        for (final x in ledger.txns)
          if (x.planCategoryId == plan.category && x.scheduled)
            (
              x.date,
              x.entries.firstWhere((e) => e.accountId == plan.checking).amount,
            ),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
    }

    expect(find.text('Paid on 09.12? Univision, −₮60,000.00'), findsOneWidget);
    await tapAndWait(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Is ₮60,000 still to pay?'), findsOneWidget);
    expect(
      find.text('You paid ₮60,000 of the ₮120,000 Интернэт payment.'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(Dialog),
      matchesGoldenFile('goldens/bill_question_part.png'),
    );
    await tapAndWrite(tester, find.text('Yes, pay the rest by 09.12'));
    expect(
      find.text('Интернэт: ₮60,000 still to pay, due 09.12.'),
      findsOneWidget,
    );
    expect(await coming(), [
      (DateTime(2026, 9, 12), -6000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);
    await tapAndWait(tester, find.text('Undo'));
    expect(await coming(), [
      (DateTime(2026, 9, 12), -12000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);
    await redo(tester);
    expect(await coming(), [
      (DateTime(2026, 9, 12), -6000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);
    // Not this payment on the half puts the whole bill back, and undo the rest.
    await tapAndWait(tester, find.text('All').first);
    await tapAndWait(tester, find.text('Univision').first);
    await reveal(tester, find.byKey(const ValueKey('not-this-bill')));
    await tester.pumpAndSettle();
    await tapAndWrite(tester, find.byKey(const ValueKey('not-this-bill')));
    expect(await coming(), [
      (DateTime(2026, 9, 12), -12000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);
    await tapAndWait(tester, find.text('Undo'));
    expect(await coming(), [
      (DateTime(2026, 9, 12), -6000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);

    // The second half pays what was still to pay.
    await tester.runAsync(() async {
      await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 15),
        today: DateTime(2026, 9, 16),
        payee: 'Univision',
        counterAccountId: plan.category,
        amount: -6000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Paid on 09.15? Univision, −₮60,000.00'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Paid on 09.15? Univision, −₮60,000.00'), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('looks-paid-yes')));
    await tester.pumpAndSettle();
    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Интернэт paid. Next due 10.12.'), findsOneWidget);
    expect(await coming(), [(DateTime(2026, 10, 12), -12000000)]);

    // Not this payment on one of the two leaves what the other didn't pay
    // (#826).
    Future<void> notThis() async {
      await reveal(tester, find.text('Univision').first);
      await tapAndWait(tester, find.text('Univision').first);
      await reveal(tester, find.byKey(const ValueKey('not-this-bill')));
      await tester.pumpAndSettle();
      await tapAndWrite(tester, find.byKey(const ValueKey('not-this-bill')));
    }

    await notThis();
    expect(
      find.text("Not the Интернэт payment. It's still due 09.12."),
      findsOneWidget,
    );
    expect(await coming(), [
      (DateTime(2026, 9, 12), -6000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);
    await tapAndWait(tester, find.text('Undo'));
    expect(await coming(), [(DateTime(2026, 10, 12), -12000000)]);

    // With no payment to come for September any more, it says no day.
    final ledger = (await tester.runAsync(db.loadLedger))!;
    final bill = ledger.prefs.entries
        .where((e) => e.key.startsWith(billPaidPrefix))
        .map((e) => decodeBillPaid(e.value)!.bill)
        .toSet()
        .single;
    await tester.runAsync(() async {
      await db.setPreference(
        billSkippedKey(bill),
        billSkippedValue(plan.category, DateTime(2026, 9, 12)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await notThis();
    expect(find.text('Not the Интернэт payment.'), findsOneWidget);
    expect(await coming(), [(DateTime(2026, 10, 12), -12000000)]);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('one payment for two months pays both bills', (tester) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Цахилгаан',
      8750000,
      DateTime(2026, 8, 20),
      scheduledOn: DateTime(2026, 8, 10),
    );
    await tester.runAsync(() async {
      await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 16),
        payee: 'УБЦТС',
        counterAccountId: plan.category,
        amount: -17500000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    Future<List<DateTime>> coming() async {
      final ledger = (await tester.runAsync(db.loadLedger))!;
      return [
        for (final x in ledger.txns)
          if (x.planCategoryId == plan.category && x.scheduled) x.date,
      ]..sort();
    }

    expect(await coming(), [DateTime(2026, 8, 20), DateTime(2026, 9, 20)]);
    await tapAndWait(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Did this cover 2 Цахилгаан payments?'), findsOneWidget);
    expect(
      find.text('The payments due 08.20 and 09.20 are ₮87,500 each.'),
      findsOneWidget,
    );
    await tapAndWrite(tester, find.text('Yes, both payments'));
    expect(
      find.text('2 Цахилгаан payments made. Next due 10.20.'),
      findsOneWidget,
    );
    expect(await coming(), [DateTime(2026, 10, 20)]);
    await tapAndWait(tester, find.text('Undo'));
    expect(await coming(), [DateTime(2026, 8, 20), DateTime(2026, 9, 20)]);
    await redo(tester);
    expect(await coming(), [DateTime(2026, 10, 20)]);
    // Not this payment brings back both months it paid.
    await tapAndWait(tester, find.text('УБЦТС'));
    await tapAndWrite(tester, find.byKey(const ValueKey('not-this-bill')));
    expect(await coming(), [
      DateTime(2026, 8, 20),
      DateTime(2026, 9, 20),
      DateTime(2026, 10, 20),
    ]);
    await tidy(tester, db);
  });

  testWidgets('a bill confirmed as usual has no Not this payment', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Netflix',
      2000000,
      DateTime(2026, 9, 16),
    );
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final bill = ledger.txns.firstWhere(
        (x) =>
            x.planCategoryId == plan.category &&
            x.scheduled &&
            x.date == DateTime(2026, 9, 16),
      );
      await db.editTransaction(
        transactionId: bill.id,
        accountId: plan.checking,
        date: DateTime(2026, 9, 16),
        today: DateTime(2026, 9, 16),
        confirm: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.text('Netflix').first);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.byKey(const ValueKey('not-this-bill')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets(
    'No payment this time: the next is scheduled and its money stays',
    (tester) async {
      final db = await pumpLedger(tester);
      final plan = await billPlan(
        tester,
        db,
        'Netflix',
        2000000,
        DateTime(2026, 9, 20),
      );
      Future<List<DateTime>> coming() async {
        final ledger = (await tester.runAsync(db.loadLedger))!;
        return [
          for (final x in ledger.txns)
            if (x.planCategoryId == plan.category && x.scheduled) x.date,
        ]..sort();
      }

      await tester.pumpAndSettle();
      await tapAndWait(tester, find.text('Scheduled').first);
      await tapAndWait(tester, find.text('Netflix').first);
      expect(find.byKey(const ValueKey('no-bill')), findsOneWidget);
      await tapAndWrite(tester, find.byKey(const ValueKey('no-bill')));
      expect(
        find.text('No Netflix payment on 09.20. The next one is due 10.20.'),
        findsOneWidget,
      );
      expect(await coming(), [DateTime(2026, 10, 20)]);
      await tapAndWait(tester, find.text('Undo'));
      expect(await coming(), [DateTime(2026, 9, 20)]);
      await tidy(tester, db);
    },
  );

  testWidgets('a bill is one line, and skipping it is a switch in its Edit, '
      'this month and further ahead, and switching it back on (#357, #365)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Netflix',
      2000000,
      DateTime(2026, 9, 20),
    );
    final id = plan.category;
    Future<List<DateTime>> coming() async {
      final ledger = (await tester.runAsync(db.loadLedger))!;
      return [
        for (final x in ledger.txns)
          if (x.planCategoryId == id && x.scheduled) x.date,
      ]..sort();
    }

    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await settle(tester);
    // One line: no sentence under the name, no Skip link on it.
    expect(find.text('Skip this bill'), findsNothing);
    expect(find.byKey(ValueKey('category-row-$id')), findsOneWidget);

    // This month's has a row: No payment this time. Nothing was set aside, so
    // the popup doesn't say any stays.
    await flipBill(tester, id);
    expect(
      find.text('No Netflix payment on 09.20. The next one is due 10.20.'),
      findsOneWidget,
    );
    expect(await coming(), [DateTime(2026, 10, 20)]);
    await tapAndWait(tester, find.text('Undo'));
    expect(await coming(), [DateTime(2026, 9, 20)]);

    // November's has no row yet.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await tester.pumpAndSettle();
    }
    await flipBill(tester, id);
    expect(
      find.text('No Netflix payment on 11.20. The next one is due 12.20.'),
      findsOneWidget,
    );
    await settle(tester);
    // The row says so in its one spot; November asks nothing now.
    expect(find.byKey(ValueKey('plan-state-$id')), findsOneWidget);
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.textContaining('Assign ₮'), findsNothing);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_bill_skipped.png'),
    );
    expect(await coming(), [DateTime(2026, 9, 20)]);
    final ledger = (await tester.runAsync(db.loadLedger))!;
    expect(Budget.skippedBills(ledger, ledger.plans[id]!), {
      DateTime(2026, 11, 20),
    });

    Future<Set<DateTime>> skipped() async {
      final l = (await tester.runAsync(db.loadLedger))!;
      return Budget.skippedBills(l, l.plans[id]!);
    }

    Future<void> keys(LogicalKeyboardKey key) async {
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    // Undo takes the skip back, redo skips again (#363).
    await keys(LogicalKeyboardKey.keyZ);
    expect(await skipped(), isEmpty);
    await keys(LogicalKeyboardKey.keyY);
    expect(await skipped(), {DateTime(2026, 11, 20)});

    await flipBill(tester, id);
    expect(find.text('The Netflix payment on 11.20 is back.'), findsOneWidget);
    await settle(tester);
    expect(find.text('Skipped'), findsNothing);
    expect(await skipped(), isEmpty);
    // Undo of Bring it back skips it again; redo brings it back.
    await keys(LogicalKeyboardKey.keyZ);
    expect(await skipped(), {DateTime(2026, 11, 20)});
    await keys(LogicalKeyboardKey.keyY);
    expect(await skipped(), isEmpty);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a payment saved for over three months says how much of it is '
      'set aside, and whether this month’s part is in (#764, #856)', (
    tester,
  ) async {
    // The owner's window: a narrower one keeps the bar and drops words.
    final db = await pumpLedger(tester, size: const Size(1728, 1000));
    final (id, groceries) = (await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final id = await db.createCategory('Rent');
      await db.setCategoryPlan(
        id,
        CategoryPlan(
          categoryId: id,
          kind: PlanKind.byDate,
          amount: 150000000,
          start: DateTime(2026, 9, 1),
          due: DateTime(2026, 11, 20),
          everyMonths: 3,
          paidFrom: checking,
        ),
      );
      await db.ensurePlanBills(DateTime(2026, 9, 16), only: id);
      return (
        id,
        ledger.categories.firstWhere((c) => c.name == 'Groceries').id,
      );
    }))!;
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await settle(tester);

    // The list builds only the rows in sight.
    Future<void> show([Finder? f]) async {
      await tester.scrollUntilVisible(
        f ?? find.byKey(ValueKey('category-row-$id')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
    }

    Future<void> assign(int category, String amount) async {
      await show(find.byKey(ValueKey('assigned-$category')));
      await reveal(tester, find.byKey(ValueKey('assigned-$category')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('assigned-$category')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        amount,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
    }

    // Nothing in yet: none of the payment is set aside, and September asks
    // a third of it. Both are gold (#856).
    await show();
    expect(amountOf(tester, 'left-$id'), '₮0 of ₮1,500,000');
    expect(amountOf(tester, 'assigned-$id'), '₮0 of ₮500,000');
    expect(toneIn(tester, 'left-$id'), Mid.gold);
    expect(toneIn(tester, 'assigned-$id'), Mid.gold);

    // September's part is in: green, with most of the payment still to come.
    await assignOnRow(tester, id, '500000');
    expect(amountOf(tester, 'left-$id'), '₮500,000 of ₮1,500,000');
    expect(amountOf(tester, 'assigned-$id'), '₮500,000 of ₮500,000');
    expect(toneIn(tester, 'left-$id'), Mid.green);
    expect(toneIn(tester, 'assigned-$id'), Mid.green);
    expect(find.byKey(ValueKey('fix-$id')), findsNothing);

    // Its amount ends where a day-to-day category's does.
    await assign(groceries, '900000');
    await show();
    expect(
      tester.getTopRight(find.byKey(ValueKey('left-$id'))).dx,
      closeTo(
        tester.getTopRight(find.byKey(ValueKey('left-$groceries'))).dx,
        1,
      ),
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_ready.png'),
    );

    // The whole payment. It takes more than September brought in, so nothing
    // is green while the budget is over-allocated.
    await assign(id, '1500000');
    await show();
    expect(amountOf(tester, 'left-$id'), '₮1,500,000 of ₮1,500,000');
    expect(find.text('Over-allocated'), findsOneWidget);
    expect(toneIn(tester, 'left-$id'), Mid.ink2);

    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a payment whose date passed with no row entered: the next '
      'month’s row stays on it, “not paid yet” '
      '(#764)', (tester) async {
    final db = await pumpLedger(tester, size: const Size(1728, 1000));
    // Water, ₮100,000 on the 20th of each month from August; today is
    // 09.16 and August's was never entered.
    final plan = await billPlan(
      tester,
      db,
      'Water',
      10000000,
      DateTime(2026, 8, 20),
      scheduledOn: DateTime(2026, 8, 10),
    );
    final id = plan.category;
    await tester.runAsync(
      () => db.setBudgetAmount(
        id,
        DateTime(2026, 8, 1),
        DateTime(2026, 8, 31),
        10000000,
      ),
    );
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await settle(tester);
    final words = find.byKey(ValueKey('category-row-$id'));
    await tester.scrollUntilVisible(
      words,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    String text(String key) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(ValueKey('$key-$id')),
            matching: find.byType(Text),
            matchRoot: true,
          ),
        )
        .data!;
    // September's row is still August's payment: its date, all of it set
    // aside, and what it's waiting on.
    expect(tester.widget<Text>(find.byKey(ValueKey('due-$id'))).data, '08.20');
    expect(amountOf(tester, 'left-$id'), '₮100,000 of ₮100,000');
    expect(text('plan-state'), 'not paid yet');
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_not_paid_yet.png'),
    );
    // Its row entered: the row moves on to September's.
    await tester.runAsync(
      () => db.postTransaction(
        date: DateTime(2026, 8, 22),
        planCategoryId: id,
        lines: [
          (
            accountId: plan.checking,
            amount: -10000000,
            cleared: Cleared.uncleared,
          ),
          (accountId: id, amount: 10000000, cleared: Cleared.uncleared),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey('period-next')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('period-prev')));
    await settle(tester);
    await tester.scrollUntilVisible(
      words,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(ValueKey('due-$id'))).data, '09.20');
    expect(amountOf(tester, 'left-$id'), '₮0 of ₮100,000');
    expect(find.byKey(ValueKey('plan-state-$id')), findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a bill’s switch turned and Edit cancelled skips nothing, and '
      'its Edit shows the bill as skipped once it is (#365)', (tester) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Netflix',
      2000000,
      DateTime(2026, 9, 20),
    );
    final id = plan.category;
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await settle(tester);
    await openEdit(tester, id);
    final flip = find.descendant(
      of: find.byKey(ValueKey('category-editor-$id')),
      matching: find.byType(Switch),
    );
    await reveal(tester, flip);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(flip).value, isTrue);
    await tester.tap(flip);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(flip).value, isFalse);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    final ledger = (await tester.runAsync(db.loadLedger))!;
    expect(Budget.skippedBills(ledger, ledger.plans[id]!), isEmpty);
    expect(find.text('Skipped'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('a card’s payment skipped says the balance is still owed, and '
      'a bill still waiting from a month that is over can be skipped (#363)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Visa card',
      2000000,
      DateTime(2026, 9, 20),
    );
    final id = plan.category;
    await tester.runAsync(() async {
      final card = await db.addAccount(
        name: 'Visa',
        type: AccountType.liability,
      );
      await db.setPreference('${BudgetKeys.loanPrefix}$card', '$id');
    });
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await settle(tester);
    await flipBill(tester, id);
    expect(
      find.text(
        'No Visa card payment on 09.20. The balance is still owed. '
        'The next one is due 10.20.',
      ),
      findsOneWidget,
    );

    // A bill still waiting from August, which is over, can be skipped on
    // August's page.
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final late = await db.createCategory('Water');
      await db.setCategoryPlan(
        late,
        CategoryPlan(
          categoryId: late,
          kind: PlanKind.byDate,
          amount: 1000000,
          start: DateTime(2026, 8, 1),
          due: DateTime(2026, 8, 20),
          everyMonths: 1,
          paidFrom: checking,
        ),
      );
      await db.postTransaction(
        date: DateTime(2026, 8, 20),
        scheduled: true,
        planCategoryId: late,
        lines: [
          (accountId: checking, amount: -1000000, cleared: Cleared.uncleared),
          (accountId: late, amount: 1000000, cleared: Cleared.uncleared),
        ],
      );
    });
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('period-prev')));
    await tester.pumpAndSettle();
    final water = find.byKey(
      ValueKey(
        'category-${(await tester.runAsync(db.loadLedger))!.categories.firstWhere((c) => c.name == 'Water').id}',
      ),
    );
    await tester.scrollUntilVisible(
      water,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    // Its Edit holds the switch for August's bill.
    final waterId = (await tester.runAsync(db.loadLedger))!.categories
        .firstWhere((c) => c.name == 'Water')
        .id;
    await openEdit(tester, waterId);
    expect(
      find.descendant(
        of: find.byKey(ValueKey('category-editor-$waterId')),
        matching: find.byType(Switch),
      ),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('a row filed under a bill’s category pays it, with no question', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Airtime',
      4150000,
      DateTime(2026, 9, 20),
    );
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final groceries = ledger.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 16),
        today: DateTime(2026, 9, 16),
        payee: 'MOBICOM CORP',
        counterAccountId: groceries,
        amount: -4150000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.text('MOBICOM CORP'));
    await tester.tap(find.text('Categorize'));
    await tester.pumpAndSettle();
    await tapAndWrite(
      tester,
      find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Airtime'),
      ),
    );
    expect(find.text('Airtime paid. Next due 10.20.'), findsOneWidget);
    // On the Budget page it sits under Bills, and its line
    // says the day it was paid (#274, #241).
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('budget-section-bill')), findsOneWidget);
    expect(find.text('paid 09.16'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a bill typed by hand, paid in part: the rest keeps its payee '
      'and memo, and the row that paid part isn’t asked about again', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    late int bill;
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      bill = await db.postTransaction(
        date: DateTime(2026, 9, 14),
        payee: 'Univision',
        memo: 'Flat 4',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -12000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 12000000, cleared: Cleared.uncleared),
        ],
      );
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 16),
        payee: 'Univision',
        counterAccountId: phone,
        amount: -6000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.byKey(const ValueKey('looks-paid-yes')));
    await tapAndWrite(tester, find.text('Yes, pay the rest by 09.14'));
    expect(
      find.text('Univision: ₮60,000 still to pay, due 09.14.'),
      findsOneWidget,
    );
    final ledger = (await tester.runAsync(db.loadLedger))!;
    final rest = ledger.txns.firstWhere((x) => x.id == bill);
    expect(
      (rest.payee, rest.memo, rest.scheduled),
      ('Univision', 'Flat 4', true),
    );
    expect(rest.entries.map((e) => e.amount.abs()).toSet(), {6000000});
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets(
    'confirming a scheduled transfer still names the one already in',
    (tester) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final ledger = await db.loadLedger();
        final accounts = ledger.balanceSheetAccounts;
        final checking = accounts.first.id;
        final savings = accounts.firstWhere((a) => a.name == 'Khan Savings').id;
        await db.postTransaction(
          date: DateTime(2026, 9, 14),
          payee: '',
          scheduled: true,
          lines: [
            (
              accountId: checking,
              amount: -10000000,
              cleared: Cleared.uncleared,
            ),
            (accountId: savings, amount: 10000000, cleared: Cleared.uncleared),
          ],
        );
        await db.postTransaction(
          date: DateTime(2026, 9, 14),
          payee: '',
          lines: [
            (
              accountId: checking,
              amount: -10000000,
              cleared: Cleared.uncleared,
            ),
            (accountId: savings, amount: 10000000, cleared: Cleared.uncleared),
          ],
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      // Not on its row: a transfer is no bill.
      expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
      // The soonest scheduled row, so its Confirm is the first.
      await tapAndWait(tester, find.text('Confirm').first);
      expect(find.byKey(const ValueKey('looks-paid')), findsOneWidget);
      await tidy(tester, db);
    },
  );

  testWidgets('a late salary is named and not counted', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    // The seed's salary is due 10.10; open the app on 10.12, before it's
    // confirmed. Rent (09.20), the card payment and childcare are overdue too.
    await tester.runAsync(() async {
      await seedDemoIfEmpty(db, DateTime(2026, 9, 16));
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: LedgerScreen(
            demo: true,
            db: db,
            clock: () => DateTime(2026, 10, 12, 10),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await openBar(tester);
    // In no bar until it arrives; the rent is counted today, and says how
    // late it is.
    expect(find.textContaining('+₮2,500,000'), findsNothing);
    expect(
      find.textContaining('due 22 days ago', findRichText: true),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/forecast_late_income.png'),
    );

    // Clicking the note opens the salary, ready to confirm.
    await tester.tap(find.byKey(const ValueKey('forecast-late')));
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Sakura Coffee'), findsNothing); // Scheduled tab
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a salary confirmed short keeps the rest owed, undone as one', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Scheduled'));
    await tester.pumpAndSettle();

    // A bill that came in lower asks nothing.
    await tester.tap(find.text('Confirm').first);
    await tester.pump();
    await tester.pump();
    tester.testTextInput.enterText('1700000');
    await tester.pump();
    expect(find.byKey(const ValueKey('owed-line')), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // The salary (last scheduled) came in at half.
    await tester.tap(find.text('Confirm').last);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('owed-line')), findsNothing); // as planned
    tester.testTextInput.enterText('1250000');
    await tester.pump();
    expect(find.text('₮1,250,000 less than planned:'), findsOneWidget);
    expect(find.text('Still owed, due 10.10'), findsOneWidget);
    await tester.pump(
      const Duration(milliseconds: 200),
    ); // row finishes growing
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/confirm_short.png'),
    );
    await drawing(tester, 'confirm_short', after: const Duration(seconds: 1));
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.text(
        'Altan Gadas LLC confirmed early · ₮1,250,000 · ₮1,250,000 still owed, due 10.10 · entered today, 09.16',
      ),
      findsOneWidget,
    );
    Future<List<int>> salaries() async => (await tester.runAsync(
      () async => [
        for (final r in checking(await db.loadLedger()).scheduled)
          if (r.payee == 'Altan Gadas LLC') r.amount,
      ],
    ))!;
    expect(await salaries(), [125000000]);

    await tester.runAsync(() async {
      await tester.tap(find.text('Undo'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(await salaries(), [250000000]);
    // Redo brings back both halves.
    await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
    await settle(tester);
    expect(await salaries(), [125000000]);
    await chord(tester, LogicalKeyboardKey.keyZ);
    await settle(tester);
    expect(await salaries(), [250000000]);

    // Paid in full: nothing kept.
    await tester.tap(find.text('Confirm').last);
    await tester.pump();
    await tester.pump();
    tester.testTextInput.enterText('2400000');
    await tester.pump();
    // ₮100,000 short is a small difference: Paid in full is chosen.
    expect(
      tester
          .widget<Icon>(
            find.descendant(
              of: find.byKey(const ValueKey('owed-full')),
              matching: find.byType(Icon),
            ),
          )
          .icon,
      Icons.radio_button_checked_rounded,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Confirm').last);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.textContaining('₮2,400,000, planned ₮2,500,000'),
      findsOneWidget,
    );
    expect(await salaries(), isEmpty);
    await tidy(tester, db);
  }, tags: 'picture');
}
