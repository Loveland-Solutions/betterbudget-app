// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/ledger.dart' show Cleared, LedgerData;
import 'package:betterbudget/domain/payee_rules.dart'
    show PayeeMatch, PayeeSpelling;
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/spending.dart';
import 'package:betterbudget/domain/sync.dart' show MadeHow;
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  testWidgets('Spending: every category most first from the line under '
      'Budget\'s sum and from Accounts; a tap opens one (#704)', (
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
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    await toBudget(tester);

    // The line under the sum opens it on this month.
    await tester.tap(find.byKey(const ValueKey('sum-line')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sum-spent-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('spending-page')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('spending-span'))).data,
      'October 2026',
    );
    final lines = spendingOf(
      data,
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 10, 31),
      today: phoneNow,
    ).first.lines;
    expect(lines.length, greaterThan(1));
    double top(int id) =>
        tester.getTopLeft(find.byKey(ValueKey('spending-line-$id'))).dy;
    expect(top(lines[0].id), lessThan(top(lines[1].id)));
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_spending.png'),
    );

    // Nothing after today is spent yet; earlier is a month back.
    await tester.tap(find.byKey(const ValueKey('spending-later')));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('spending-kind-quarter')));
    await tester.pumpAndSettle();
    expect(find.text('August – October 2026'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('spending-kind-month')));
    await tester.pumpAndSettle();

    // A category on a page of its own, on the same month.
    await tester.tap(find.byKey(ValueKey('spending-line-${lines[0].id}')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('spending-title'))).data,
      lines[0].name,
    );
    expect(
      find.text('Spent on ${lines[0].name} in October 2026'),
      findsOneWidget,
    );
    expect(find.text('1–7'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_spending_category.png'),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // And from Accounts, under Payees.
    await tester.tap(find.byKey(const ValueKey('to-accounts')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('to-spending')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('to-spending')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('spending-page')), findsOneWidget);
  }, tags: 'picture');

  testWidgets('Reports as a pie on the phone: the five biggest a slice each, '
      'the rest opened from their line, a category a pie of its payees '
      '(#704)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('sum-line')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sum-spent-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('spending-view-pie')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('spending-pie-MNT')), findsOneWidget);
    final lines = spendingOf(
      data,
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 10, 31),
      today: phoneNow,
    ).first.lines;
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_spending_pie.png'),
    );
    if (lines.length > 6) {
      expect(
        find.byKey(ValueKey('spending-line-${lines[5].id}')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('spending-rest-MNT')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('spending-line-${lines[5].id}')),
        findsOneWidget,
      );
    }
    await tester.tap(find.byKey(ValueKey('spending-line-${lines[0].id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('spending-payee-pie')), findsOneWidget);
    expect(find.text('Where it went'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_spending_category_pie.png'),
    );
  }, tags: 'picture');

  testWidgets('Reports over time on the phone: columns over the list '
      '(#704)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('sum-line')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sum-spent-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('spending-view-time')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('spending-kind-quarter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('spending-time-MNT')), findsOneWidget);
    expect(find.text('Aug'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_spending_time.png'),
    );
  }, tags: 'picture');

  testWidgets('Payees: a page from Accounts, a card with Save pinned, and the '
      'offer to file what waits in Not categorized (#532)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int checking, groceries, fuel, holding;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      checking = data.accounts.values
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      groceries = data.categories.firstWhere((c) => c.name == 'Groceries').id;
      fuel = await db.createCategory('Fuel');
      holding = await db.createCategory('Not categorized');
      await db.addPayeeRule(
        spellings: const [PayeeSpelling(PayeeMatch.contains, 'NOMIN')],
        shownAs: 'Nomin Supermarket',
        categoryId: groceries,
        accountIds: {checking},
      );
      await db.addPayeeRule(
        spellings: const [PayeeSpelling(PayeeMatch.starts, 'TENGIS')],
        shownAs: 'Tengis Gas Station',
        categoryId: fuel,
        accountIds: {checking},
      );
      await db.postTransaction(
        date: DateTime(2026, 10, 5),
        payee: 'TENGIS GAS 0412',
        how: MadeHow.imported,
        lines: [
          (accountId: checking, amount: -2000000, cleared: Cleared.uncleared),
          (accountId: holding, amount: 2000000, cleared: Cleared.uncleared),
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
    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('to-accounts')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('to-payees')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('to-payees')));
    await tester.pumpAndSettle();
    expect(find.text('Nomin Supermarket'), findsOneWidget);
    expect(find.text('Tengis Gas Station'), findsOneWidget);
    expect(
      find.text('1 row in Not categorized this period fits a payee here'),
      findsOneWidget,
    );
    // Where it goes is said before the button is pressed.
    expect(find.textContaining('Tengis Gas Station: 1 row, '), findsOneWidget);
    expect(find.textContaining(', to Fuel'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_payees.png'),
    );

    // The offer files the one waiting row, with an Undo.
    await tester.tap(find.byKey(const ValueKey('payees-file')));
    await settle();
    expect(find.text('Filed 1 row'), findsOneWidget);
    expect(find.byKey(const ValueKey('payees-file')), findsNothing);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(find.byKey(const ValueKey('payees-file')), findsOneWidget);

    // A payee's card: the name as its heading, the ways, Cancel and Save.
    await tester.tap(
      find.byKey(
        ValueKey(
          'payee-${data.payeeRules.firstWhere((r) => r.shownAs == 'Nomin Supermarket').id}',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payee-card')), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_payee_card.png'),
    );
    // Each way says what it looks at, as the computer's list does (#488).
    String says() =>
        tester.widget<Text>(find.byKey(const ValueKey('way-says-0'))).data!;
    expect(says(), 'anywhere in the payee or memo');
    await tester.tap(find.byKey(const ValueKey('way-0-starts')));
    await tester.pumpAndSettle();
    expect(says(), 'the payee begins with it, not the memo');
    await tester.enterText(
      find.byKey(const ValueKey('payee-name')),
      'Nomin Hyper',
    );
    await tester.tap(find.byKey(const ValueKey('payee-save')));
    await settle();
    expect(find.text('Nomin Hyper'), findsOneWidget);
    expect(
      data.payeeRules
          .firstWhere((r) => r.shownAs == 'Nomin Hyper')
          .spellings
          .first
          .how,
      PayeeMatch.starts,
    );
    await tester.tap(find.text('Undo'));
    await settle();
    expect(find.text('Nomin Supermarket'), findsOneWidget);

    // Save with nothing picked says what is missing and stays.
    await tester.tap(find.byKey(const ValueKey('add-payee')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('payee-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payee-missing')), findsOneWidget);
    expect(find.byKey(const ValueKey('payee-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payee-cancel')));
    await tester.pumpAndSettle();

    // Delete from the ⋯, with an Undo.
    await tester.tap(find.text('Tengis Gas Station'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('payee-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('payee-delete')));
    await settle();
    expect(find.text('Tengis Gas Station'), findsNothing);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(find.text('Tengis Gas Station'), findsOneWidget);

    // Its card offers its name on the row brought in under the bank's
    // words, as the computer's does; one Undo.
    await tester.tap(find.text('Tengis Gas Station'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('payee-show-name')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('payee-show-name')));
    await settle();
    expect(find.text('1 row now shows «Tengis Gas Station»'), findsOneWidget);
    expect(
      data.registerAll().posted.where(
        (r) => r.txnPayee == 'Tengis Gas Station',
      ),
      hasLength(1),
    );
    await tester.tap(find.text('Undo'));
    await settle();
    expect(
      data.registerAll().posted.where((r) => r.txnPayee == 'TENGIS GAS 0412'),
      hasLength(1),
    );
  }, tags: 'picture');
}
