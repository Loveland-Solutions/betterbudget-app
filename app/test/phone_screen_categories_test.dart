// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.

import 'package:betterbudget/domain/ledger.dart' show CategoryPlan, PlanKind;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/phone_preview.dart';
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  testWidgets('Money in makes a return money in, and Save puts it back in its '
      'category', (tester) async {
    final store = await pumpPhone(tester);
    Color? amountColor(String text) =>
        tester.widget<Text>(find.text(text)).style?.color;

    // Money out until Money in, above the amount, is tapped.
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await tester.pump();
    expect(find.text('+₮0'), findsOneWidget);
    expect(find.text('Paid into'), findsOneWidget);
    expect(find.text('Paid from'), findsNothing);
    // And back.
    await tester.tap(find.byKey(const ValueKey('money-out')));
    await tester.pump();
    expect(find.text('−₮0'), findsOneWidget);
    expect(find.text('Paid from'), findsOneWidget);
    expect(find.text('Clear'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('money-in')));
    await tester.pump();
    // Clear takes money in back too.
    expect(find.text('Clear'), findsOneWidget);
    await pickCategory(tester, 'Groceries');
    await typeOnPad(tester, '12500');
    expect(amountColor('+₮12,500'), Mid.green);
    // A refund puts money back in the category.
    expect(
      find.text('₮148,000.00 left now · ₮160,500.00 after this'),
      findsOneWidget,
    );
    await typePayee(tester, 'Walmart');
    await pickPaidFrom(tester, 'TDB Checking');
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_money_in.png'),
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final entry = store.waiting.single;
    expect(entry.amountMinor, 1250000);
    expect(entry.categoryId, 'groceries');
    expect(entry.accountId, 'tdb');
    expect(find.text('Saved · Walmart +₮12,500.00'), findsOneWidget);
    expect(find.text('Groceries · ₮160,500.00 left'), findsOneWidget);
    // The next entry is money out again: a refund isn't carried over.
    expect(find.text('−₮0'), findsOneWidget);
    expect(find.text('Paid from'), findsOneWidget);

    // Undo brings it back as money in.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.waiting, isEmpty);
    expect(find.text('+₮12,500'), findsOneWidget);
    expect(find.text('Paid into'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // The account has it, and the waiting list shows it as money in.
    expect(balanceNow(store.snapshot.accounts.first, store.waiting), 244430000);
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    expect(amountColor('+₮12,500.00'), Mid.green);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await toBudget(tester);
    expect(find.text('₮160,500.00'), findsOneWidget);
  });

  testWidgets('an account picked in the Category list makes a transfer: '
      'cash from an ATM, and a card paid', (tester) async {
    final store = await pumpPhone(tester);
    PhoneAccount account(String id) =>
        store.snapshot.accounts.singleWhere((a) => a.id == id);
    Future<void> to(String name) async {
      // The accounts are the dropdown's last rows.
      await pickCategory(tester, name);
    }

    // The accounts are at the foot of the Category list, under a heading.
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(inCategoryMenu('→ Golomt Visa'));
    await tester.pumpAndSettle();
    expect(find.text('Move to an account'), findsOneWidget);
    expect(find.text('→ Cash wallet'), findsOneWidget);
    expect(find.text('Owed ₮312,000.00'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_transfer_list.png'),
    );
    await tester.tap(find.text('→ Cash wallet'));
    await tester.pumpAndSettle();

    // No payee to ask for, no sign to turn, and the account row reads From.
    expect(find.byKey(const ValueKey('payee-row')), findsNothing);
    expect(find.byKey(const ValueKey('money-in')), findsNothing);
    expect(find.text('→ Cash wallet'), findsOneWidget);
    expect(find.text('From'), findsOneWidget);
    expect(find.text('Paid from'), findsNothing);
    await typeOnPad(tester, '100000');
    expect(find.text('₮100,000'), findsOneWidget);
    expect(tester.widget<Text>(find.text('₮100,000')).style?.color, Mid.ink);
    // Nothing is said until the account it leaves is known.
    expect(find.byKey(const ValueKey('left-line')), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Choose an account'), findsOneWidget);
    // The account it goes to isn't offered to take it from.
    await tester.tap(find.byKey(const ValueKey('account-row')));
    await tester.pumpAndSettle();
    expect(find.text('Cash wallet'), findsNothing);
    await tester.tap(find.text('TDB Checking'));
    await tester.pumpAndSettle();
    expect(
      find.text('TDB Checking · ₮2,331,800.00 after this'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_transfer.png'),
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final atm = store.waiting.single;
    expect(atm.categoryId, 'cash');
    expect(atm.accountId, 'tdb');
    expect(atm.amountMinor, -10000000);
    expect(atm.payee, '');
    expect(
      find.text('Saved · TDB Checking → Cash wallet ₮100,000.00'),
      findsOneWidget,
    );
    expect(find.text('Cash wallet · ₮186,000.00 now'), findsOneWidget);
    expect(balanceNow(account('tdb'), store.waiting), 233180000);
    expect(balanceNow(account('cash'), store.waiting), 18600000);
    // The next entry is spending again, with its payee row.
    expect(find.byKey(const ValueKey('payee-row')), findsOneWidget);
    expect(find.text('−₮0'), findsOneWidget);

    // Undo brings the transfer back as it was typed.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.waiting, isEmpty);
    expect(find.text('→ Cash wallet'), findsOneWidget);
    expect(find.text('₮100,000'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // A card paid: what is owed on it goes down.
    await pickPaidFrom(tester, 'TDB Checking');
    await to('→ Golomt Visa');
    await typeOnPad(tester, '200000');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Saved · TDB Checking → Golomt Visa ₮200,000.00'),
      findsOneWidget,
    );
    expect(find.text('Golomt Visa · ₮112,000.00 owed now'), findsOneWidget);
    expect(balanceNow(account('visa'), store.waiting), 11200000);

    // The waiting list names a transfer by its two accounts, in plain ink.
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    expect(find.text('TDB Checking → Cash wallet'), findsOneWidget);
    expect(find.text('Transfer · 2026.10.07'), findsNWidgets(2));
    expect(tester.widget<Text>(find.text('₮100,000.00')).style?.color, Mid.ink);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // With an account already chosen, it isn't in the list to move to; and
    // money in is never a transfer.
    await pickPaidFrom(tester, 'Cash wallet');
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    expect(inCategoryMenu('→ Golomt Visa'), findsOneWidget);
    expect(inCategoryMenu('→ Cash wallet'), findsNothing);
    expect(inCategoryMenu('→ TDB Checking'), findsOneWidget);
    await closeMenu(tester);
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    expect(inCategoryMenu('Move to an account'), findsNothing);
    expect(find.text('Move to an account'), findsNothing);
    await closeMenu(tester);
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    // A payee typed before the transfer was picked isn't kept out of sight.
    await typePayee(tester, 'Nomin');
    await to('→ Cash wallet');
    await pickCategory(tester, 'Groceries');
    expect(find.text('Nomin'), findsNothing);
    expect(find.byKey(const ValueKey('payee-row')), findsOneWidget);
  });

  testWidgets('an account with no other in its currency is not offered to '
      'move money to', (tester) async {
    final base = previewSnapshot(DateTime(2026, 10, 7, 8, 10));
    await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: base.madeAt,
        categories: base.categories,
        accounts: [
          ...base.accounts.take(2),
          const PhoneAccount(
            id: 'usd',
            name: 'Dollars',
            balanceMinor: 50000,
            currency: Currency.usd,
          ),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('→ Cash wallet'), findsOneWidget);
    expect(find.text('→ Dollars'), findsNothing);
  });

  testWidgets('a new category is in the currency of the account it is paid '
      'from (owner, 2026-12-24)', (tester) async {
    final base = previewSnapshot(DateTime(2026, 10, 7, 8, 10));
    final store = await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: base.madeAt,
        categories: base.categories,
        accounts: [
          ...base.accounts.take(2),
          const PhoneAccount(
            id: 'usd',
            name: 'Dollars',
            balanceMinor: 50000,
            currency: Currency.usd,
          ),
        ],
      ),
    );
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('money-currency')), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Trip',
    );
    await scrollTo(tester, const ValueKey('money-accounts'));
    await tester.tap(find.byKey(const ValueKey('money-accounts')));
    await tester.pumpAndSettle();
    expect(find.text('TDB Checking · MNT'), findsOneWidget);
    await tester.tap(find.text('Dollars · USD'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('plan-amount')), '20');
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    expect(store.made.single.currency, Currency.usd);
    expect(store.made.single.plan!.amount, 2000);
  });

  testWidgets('a refund to an overspent category says what it leaves', (
    tester,
  ) async {
    await pumpPhone(tester);
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await pickCategory(tester, 'Eating out');
    await typeOnPad(tester, '10000');
    expect(
      find.text('Overspent by ₮18,400.00 · by ₮8,400.00 after this'),
      findsOneWidget,
    );
    await typeOnPad(tester, '0');
    final line = tester.widget<Text>(find.byKey(const ValueKey('left-line')));
    expect(line.data, 'Overspent by ₮18,400.00 · ₮81,600.00 left after this');
    // No longer overspent once this is in, so not in red.
    expect(line.style?.color, Mid.ink2);
  });

  testWidgets('Income is offered for money in and never for money out', (
    tester,
  ) async {
    final store = await pumpPhone(tester);
    // Money out: Income isn't in the list, and its name can't be made
    // into a category of their own.
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    expect(find.text('Income'), findsNothing);
    await closeMenu(tester);

    // Money in: Income is the list's first line, with no figure beside it.
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(inCategoryMenu('Income')).dy,
      lessThan(tester.getTopLeft(inCategoryMenu('Groceries')).dy),
    );
    await tester.tap(inCategoryMenu('Income'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '50000');
    // Income holds no budget: nothing is said about what is left.
    expect(find.byKey(const ValueKey('left-line')), findsNothing);
    await typePayee(tester, 'Bat');
    await pickPaidFrom(tester, 'Cash wallet');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final entry = store.waiting.single;
    expect(entry.categoryId, phoneIncomeId);
    expect(entry.accountId, 'cash');
    expect(entry.amountMinor, 5000000);
    expect(find.text('Saved · Bat +₮50,000.00'), findsOneWidget);
    expect(find.textContaining('Income ·'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    expect(find.text('Income · 2026.10.07'), findsOneWidget);
    expect(find.text('+₮50,000.00'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Chosen, then the entry is turned back to money out: Income goes.
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await pickCategory(tester, 'Income');
    expect(find.text('Income'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('money-out')));
    await tester.pump();
    expect(find.text('Income'), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Enter an amount'), findsOneWidget);

    // Nor does Budget make a category called that.
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Income',
    );
    await tester.tap(find.text('Add'));
    await tester.pump();
    expect(find.text('Income is already a category'), findsOneWidget);
    expect(store.made, isEmpty);
  });

  testWidgets('each pay is offered by name for money in, into its own '
      'account (#187)', (tester) async {
    final store = await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        accounts: const [
          PhoneAccount(id: 'khan', name: 'Khan', balanceMinor: 0),
          PhoneAccount(id: 'golomt', name: 'Golomt', balanceMinor: 0),
        ],
        pays: [
          PhonePay(
            id: phonePayId(4),
            accountId: 'khan',
            name: 'Loveland Solutions',
          ),
        ],
        categories: const [
          PhoneCategory(id: 'g', name: 'Groceries', leftMinor: 14800000),
        ],
      ),
    );
    const named = 'Income · Loveland Solutions';
    await pickPaidFrom(tester, 'Golomt');
    // Money out: no pay.
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    expect(find.text(named), findsNothing);
    await closeMenu(tester);

    // Money in: under Income, above the categories.
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(inCategoryMenu('Income')).dy,
      lessThan(tester.getTopLeft(inCategoryMenu(named)).dy),
    );
    expect(
      tester.getTopLeft(inCategoryMenu(named)).dy,
      lessThan(tester.getTopLeft(inCategoryMenu('Groceries')).dy),
    );
    await tester.tap(inCategoryMenu(named));
    await tester.pumpAndSettle();
    // The pay goes into Khan: the only account it can come into.
    expect(find.text('Khan'), findsOneWidget);
    expect(find.text('Golomt'), findsNothing);
    await typeOnPad(tester, '2050000');
    await typePayee(tester, 'Loveland Solutions');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final entry = store.waiting.single;
    expect(entry.categoryId, phonePayId(4));
    expect(entry.accountId, 'khan');
    expect(entry.amountMinor, 205000000);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    expect(find.text('$named · 2026.10.07'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Turned to money out, the pay goes, as Income does.
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await pickCategory(tester, named);
    await tester.tap(find.byKey(const ValueKey('money-out')));
    await tester.pump();
    expect(find.text(named), findsNothing);

    // Split from a pay: its share is plain Income, since only a whole
    // paycheck stands in for its payday.
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await pickCategory(tester, named);
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split-option')));
    await tester.pumpAndSettle();
    expect(find.text('Income'), findsWidgets);
    expect(find.text(named), findsNothing);
  });

  testWidgets('an account a category rules out is let go, and Income takes '
      'the currency of the account it is paid into', (tester) async {
    final dollars = Currency.fromCode('USD');
    final store = await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        accounts: [
          const PhoneAccount(id: 'khan', name: 'Khan', balanceMinor: 0),
          const PhoneAccount(id: 'golomt', name: 'Golomt', balanceMinor: 0),
          PhoneAccount(
            id: 'usd',
            name: 'Dollar',
            balanceMinor: 0,
            currency: dollars,
          ),
        ],
        categories: const [
          PhoneCategory(id: 'g', name: 'Groceries', leftMinor: 14800000),
        ],
      ),
    );
    await pickPaidFrom(tester, 'Dollar');
    await typeOnPad(tester, '500');
    expect(find.text(r'−$500'), findsOneWidget);
    // Groceries is in tugrik: the dollar account can't pay for it, so
    // Paid from is empty again.
    await pickCategory(tester, 'Groceries');
    expect(find.text('−₮500'), findsOneWidget);
    expect(find.text('Dollar'), findsNothing);
    // And it doesn't come back by itself once Income would allow it.
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await pickCategory(tester, 'Income');
    expect(find.text('+₮500'), findsOneWidget);
    expect(find.text('Dollar'), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Enter a payee'), findsOneWidget);

    // Chosen by hand, the income is in that account's currency.
    await pickPaidFrom(tester, 'Dollar');
    expect(find.text(r'+$500'), findsOneWidget);
    await typePayee(tester, 'Bat');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final entry = store.waiting.single;
    expect(entry.categoryId, phoneIncomeId);
    expect(entry.accountId, 'usd');
    expect(entry.amountMinor, 50000);
    expect(find.text(r'Saved · Bat +$500.00'), findsOneWidget);

    // Undo brings an income entry back whole.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.waiting, isEmpty);
    expect(find.text(r'+$500'), findsOneWidget);
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('Dollar'), findsOneWidget);
    expect(find.text('Paid into'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    expect(find.text(r'+$500.00'), findsOneWidget);
  });

  testWidgets('deleting a category made here says what was spent in it, '
      'less what came back', (tester) async {
    final store = await pumpPhone(tester);
    await newCategory(tester, 'Coffee');
    await pickPaidFrom(tester, 'Cash wallet');
    await typeOnPad(tester, '4500');
    await typePayee(tester, 'Tom N Toms');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // ₮1,500 of it comes back.
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await pickCategory(tester, 'Coffee');
    await pickPaidFrom(tester, 'Cash wallet');
    await typeOnPad(tester, '1500');
    await typePayee(tester, 'Tom N Toms');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.waiting, hasLength(2));

    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Delete Coffee and the 2 entries in it (₮3,000.00)?'),
      findsOneWidget,
    );
  });

  testWidgets('a category still waiting opens filled in, and Save changes '
      'it with its entries kept in it', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = DateTime(2026, 10, 7);
    final snapshot = previewSnapshot(DateTime(2026, 10, 7, 8, 10));
    final account = snapshot.accounts.firstWhere((a) => !a.owes);
    // ₮450,000 typed for ₮45,000 (#243).
    final store = PhoneStore(
      snapshot,
      made: [
        PhoneCategory(
          id: 'new-1',
          name: 'Mobicom',
          leftMinor: 0,
          currency: account.currency,
          madeHere: true,
          plan: CategoryPlan(
            categoryId: -1,
            kind: PlanKind.byDate,
            amount: 45000000,
            start: day,
            due: DateTime(2026, 10, 15),
            everyMonths: 1,
          ),
          due: DateTime(2026, 10, 15),
        ),
      ],
      waiting: [
        PhoneEntry(
          id: 'e1',
          categoryId: 'new-1',
          accountId: account.id,
          payee: 'Mobicom',
          amountMinor: -4500000,
          date: day,
          madeAt: day,
        ),
      ],
    );
    await tester.pumpWidget(PhoneApp(store: store, now: () => phoneNow));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('waiting-category-new-1')));
    await tester.pumpAndSettle();
    expect(find.text('Edit Mobicom'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.byKey(const ValueKey('new-category-another')), findsNothing);
    // An entry is filed in it: its currency stays.
    expect(find.byKey(const ValueKey('money-currency')), findsNothing);
    // Its own name isn't "taken".
    expect(find.byKey(const ValueKey('new-category-note')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('plan-amount')), '45000');
    // Made on a phone before 0.62.0, it has no Paid from yet.
    await openPaidFrom(tester);
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    expect(find.text('Edit Mobicom'), findsNothing);
    final c = store.made.single;
    expect(c.id, 'new-1');
    expect(c.plan!.amount, 4500000);
    expect(c.plan!.due, DateTime(2026, 10, 15));
    expect(c.plan!.everyMonths, 1);
    expect(store.waiting.single.categoryId, 'new-1');

    // Taken in by the computer while the page is open: its own name isn't
    // called taken, and Save says it went.
    await tester.tap(find.byKey(const ValueKey('waiting-category-new-1')));
    await tester.pumpAndSettle();
    store.removeCategory('new-1');
    await tester.pump();
    expect(find.byKey(const ValueKey('new-category-note')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The computer took in Mobicom while this was open, so these changes '
        'weren’t kept. Change it on the computer’s Budget page.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Mobicom'), findsNothing);
  });

  testWidgets('an overspent category is said in words, not with a minus', (
    tester,
  ) async {
    await pumpPhone(tester);
    await pickCategory(tester, 'Eating out');
    expect(find.text('Overspent by ₮18,400.00'), findsOneWidget);
    await typeOnPad(tester, '12500');
    expect(
      find.text('Overspent by ₮18,400.00 · by ₮30,900.00 after this'),
      findsOneWidget,
    );
    await tester.tap(find.text('Clear'));
    await tester.pump();

    // Money now, and this entry would go past it.
    await pickCategory(tester, 'Transport');
    await typeOnPad(tester, '70000');
    expect(
      find.text('₮61,500.00 left now · overspent by ₮8,500.00 after this'),
      findsOneWidget,
    );
  });

  testWidgets('money waiting for a bill is listed apart, under Bills', (
    tester,
  ) async {
    await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        periodEnd: DateTime(2026, 10, 14),
        accounts: const [
          PhoneAccount(id: 'a', name: 'TDB Checking', balanceMinor: 0),
        ],
        categories: [
          // First in the ledger's order, and still shown after the money
          // that is free to spend.
          PhoneCategory(
            id: 'r',
            name: 'Rent',
            leftMinor: 180000000,
            due: DateTime(2026, 10, 20),
          ),
          const PhoneCategory(
            id: 'g',
            name: 'Groceries',
            leftMinor: 14800000,
            hadMinor: 90000000,
          ),
        ],
      ),
    );
    await toBudget(tester);
    // A budget that runs by pay periods says when this one ends.
    expect(find.text('Left until 10.14'), findsOneWidget);
    expect(find.text('Due 10.20'), findsOneWidget);
    // The ring before Groceries: ₮148,000 of ₮900,000 left, in gold since
    // some is spent (#465); a bill has none (#241).
    expect(find.byKey(const ValueKey('used-g')), findsOneWidget);
    final ring = tester.widget<UsedRing>(find.byKey(const ValueKey('used-g')));
    expect(ring.left, closeTo(14800000 / 90000000, 1e-9));
    expect(ring.over, isFalse);
    expect(usedColor(left: ring.left, over: ring.over), Mid.gold);
    expect(usedColor(left: 1, over: false), Mid.green);
    expect(usedColor(left: 0, over: false), Mid.gold);
    expect(usedColor(left: 0, over: true), Mid.coral);
    // Nothing had this period: no ring, spent from or not (#465).
    const bare = PhoneCategory(
      id: 'b',
      name: 'Bank fees',
      leftMinor: -40000,
      hadMinor: 0,
    );
    expect(usedShareNow(bare, -40000), isNull);
    // Over what it had: all of it used, and the ring whole and coral.
    const over = PhoneCategory(
      id: 'd',
      name: 'Dining out',
      leftMinor: -3000000,
      hadMinor: 20000000,
    );
    expect(usedShareNow(over, -3000000), 1);
    expect(over.overAt(-3000000), isTrue);
    expect(find.byKey(const ValueKey('used-r')), findsNothing);
    final groceries = tester.getTopLeft(find.text('Groceries')).dy;
    final add = tester.getTopLeft(find.text('+ New category')).dy;
    final heading = tester.getTopLeft(find.text('Recurring payments')).dy;
    final rent = tester.getTopLeft(find.text('Rent')).dy;
    expect(groceries, lessThan(add));
    expect(add, lessThan(heading));
    expect(heading, lessThan(rent));
    // Both are green, money that is there (#327); a bill's is lighter.
    final spend = tester.widget<Text>(find.text('₮148,000.00')).style!;
    final bill = tester.widget<Text>(find.text('₮1,800,000.00')).style!;
    expect(spend.color, Mid.green);
    expect(bill.color, Mid.green);
    expect(bill.fontWeight, isNot(spend.fontWeight));

    // It can still be paid from here.
    await addIn(tester, 'Rent');
    expect(find.text('₮1,800,000.00 left now'), findsOneWidget);
  });

  testWidgets('with one account there is nothing to choose: it is shown', (
    tester,
  ) async {
    final store = await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        accounts: const [
          PhoneAccount(id: 'a', name: 'TDB Checking', balanceMinor: 0),
        ],
        categories: const [
          PhoneCategory(id: 'g', name: 'Groceries', leftMinor: 14800000),
        ],
      ),
    );
    expect(find.text('TDB Checking'), findsOneWidget);
    await pickCategory(tester, 'Groceries');
    await typeOnPad(tester, '500');
    await typePayee(tester, 'Nomin');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.waiting.single.accountId, 'a');
  });

  testWidgets('with no bills there is no Bills heading', (tester) async {
    await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        accounts: const [
          PhoneAccount(id: 'a', name: 'TDB Checking', balanceMinor: 0),
        ],
        categories: const [
          PhoneCategory(id: 'g', name: 'Groceries', leftMinor: 14800000),
        ],
      ),
    );
    await toBudget(tester);
    expect(find.byKey(const ValueKey('bills-heading')), findsNothing);
  });

  testWidgets('with no account to pay from, Save says so', (tester) async {
    final store = await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        accounts: const [
          PhoneAccount(id: 'a', name: 'TDB Checking', balanceMinor: 0),
        ],
        categories: const [
          PhoneCategory(
            id: 't',
            name: 'Travel',
            leftMinor: 50000,
            currency: Currency.usd,
            recentPayees: ['Delta'],
          ),
        ],
      ),
    );
    await pickCategory(tester, 'Travel');
    // The tugrik account isn't offered for a dollar category.
    expect(find.text('TDB Checking'), findsNothing);
    await typeOnPad(tester, '20');
    await typePayee(tester, 'Delta');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Choose an account'), findsOneWidget);
    expect(store.waiting, isEmpty);
  });

  testWidgets('figures from an earlier day are marked, and Accounts counts '
      'what is waiting', (tester) async {
    await pumpPhone(
      tester,
      snapshot: previewSnapshot(DateTime(2026, 10, 1, 21, 40)),
    );
    // ₮12,500 of groceries on TDB Checking, ₮30,000 of eating out on the Visa.
    await spendEntry(tester, 'Groceries', '12500', 'no', pick: 'Nomin');
    await spendEntry(
      tester,
      'Eating out',
      '30000',
      'Rosewood',
      from: 'Golomt Visa',
    );
    // Already overspent, and more so now: the card says by how much.
    expect(find.text('Eating out · overspent by ₮48,400.00'), findsOneWidget);

    await toBudget(tester);
    // More than a day old (#765): said as what it means, in ordinary ink,
    // not an old date in gold.
    const behind =
        'This phone hasn’t been able to bring in changes from your other '
        'phones and computers since 10.01. Its amounts may leave some out.';
    final line = tester.widget<Text>(find.byKey(const ValueKey('from-mac')));
    expect(line.data, behind);
    expect(line.style!.color, isNot(Mid.gold));
    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    expect(find.text('₮2,419,300.00'), findsOneWidget);
    expect(find.text('Owed ₮342,000.00'), findsOneWidget);
    expect(find.text(behind), findsOneWidget);
  });

  testWidgets('cents a category’s currency can’t hold are cut, and a saved '
      'line’s Undo goes once another entry is begun', (tester) async {
    final yen = Currency.fromCode('JPY');
    final store = await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        accounts: [
          const PhoneAccount(
            id: 'u',
            name: 'Dollars',
            balanceMinor: 0,
            currency: Currency.usd,
          ),
          PhoneAccount(id: 'y', name: 'Yen', balanceMinor: 0, currency: yen),
        ],
        categories: [
          PhoneCategory(id: 't', name: 'Trip', leftMinor: 50000, currency: yen),
          const PhoneCategory(
            id: 'f',
            name: 'Food',
            leftMinor: 5000,
            currency: Currency.usd,
          ),
        ],
      ),
    );
    // Typed in dollars, then filed from Budget in a yen category.
    await typeOnPad(tester, '12.50');
    await toBudget(tester);
    await addIn(tester, 'Trip');
    expect(find.text('−¥12'), findsOneWidget);
    await typePayee(tester, 'Lawson');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.waiting.single.amountMinor, -12);
    expect(find.text('Undo'), findsOneWidget);

    // The next entry is begun from Budget: Undo would write over it.
    await toBudget(tester);
    await addIn(tester, 'Food');
    expect(find.text('Undo'), findsNothing);
    expect(store.waiting, hasLength(1));
  });

  testWidgets('on a short phone the entry scrolls instead of running off', (
    tester,
  ) async {
    final store = await pumpPhone(tester, size: const Size(360, 640));
    store.categoryCalled('Coffee', Currency.mnt);
    expect(tester.takeException(), isNull);
    await pickCategory(tester, 'Groceries');
    await typePayee(tester, 'no', pick: 'Nomin');
    await pickPaidFrom(tester, 'TDB Checking');
    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '12500');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(store.waiting.single.amountMinor, -1250000);
    await tester.ensureVisible(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    expect(
      find.text('1 entry and 1 new category aren’t on your computer yet'),
      findsOneWidget,
    );
  });

  test('the category list fits what is typed, whatever its capitals', () {
    const all = [
      PhoneCategory(id: 'g', name: 'Groceries', leftMinor: 0),
      PhoneCategory(id: 'e', name: 'Eating out', leftMinor: 0),
      PhoneCategory(id: 'r', name: 'Rent', leftMinor: 0),
    ];
    expect(categoriesMatching(all, '  ').map((c) => c.id), ['g', 'e', 'r']);
    expect(categoriesMatching(all, 'R').map((c) => c.id), ['r', 'g']);
    expect(categoriesMatching(all, 'vet'), isEmpty);
    expect(categoryNamed(all, ' rent ')!.id, 'r');
    expect(categoryNamed(all, 'Ren'), isNull);
  });

  test('a card paid past what was owed is in credit', () {
    const visa = PhoneAccount(
      id: 'v',
      name: 'Visa',
      balanceMinor: -500000,
      owes: true,
    );
    expect(balanceNow(visa, const []), -500000);
    expect(
      balanceNow(visa, [
        PhoneEntry(
          id: 'a',
          categoryId: 'c',
          accountId: 'v',
          payee: 'x',
          amountMinor: -800000,
          date: phoneNow,
          madeAt: phoneNow,
        ),
      ]),
      300000,
    );
  });
}
