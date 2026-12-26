// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/income_ask.dart';
import 'package:betterbudget/domain/ledger.dart' show LedgerData, PlanKind;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  testWidgets('a long name beside a large amount drops the cents', (
    tester,
  ) async {
    await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 6, 21, 40),
        accounts: const [
          PhoneAccount(id: 'a', name: 'TDB Checking', balanceMinor: 0),
        ],
        categories: const [
          PhoneCategory(
            id: 'c',
            name: 'Apartment renovation',
            leftMinor: 123456789000,
          ),
        ],
      ),
    );
    await toBudget(tester);
    expect(find.text('₮1,234,567,890'), findsOneWidget);
    expect(find.text('From your computer 2026.10.06 21:40'), findsOneWidget);
  });

  testWidgets('a sum on the pad shows what it comes to, and saves that '
      '(#547)', (tester) async {
    final store = await pumpPhone(tester);
    await pickCategory(tester, 'Groceries');
    await pickPaidFrom(tester, 'TDB Checking');
    await typeOnPad(tester, '10000+2500');
    // The big figure is what's saved; the sum as pressed is above it.
    expect(find.text('−₮12,500'), findsOneWidget);
    expect(find.text('10,000 + 2,500'), findsOneWidget);
    expect(
      find.text('₮148,000.00 left now · ₮135,500.00 after this'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_pad_sum.png'),
    );
    // One that doesn't work out says why, and isn't an amount to save.
    await typeOnPad(tester, '/0');
    expect(find.text('A number can’t be divided by 0.'), findsOneWidget);
    await typeOnPad(tester, '<<+3*');
    expect(find.text('10,000 + 2,500 + 3 ×'), findsOneWidget);
    await typeOnPad(tester, '<<<');
    expect(find.text('10,000 + 2,500'), findsOneWidget);
    await typePayee(tester, 'Nomin');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.waiting.single.amountMinor, -1250000);
  }, tags: 'picture');

  testWidgets('a category is picked from the list, and Save takes it from '
      'what is left', (tester) async {
    final store = await pumpPhone(tester);
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    // Every category with what is left in it, the bills apart.
    expect(find.text('₮148,000.00'), findsOneWidget);
    expect(find.text('Recurring payments'), findsOneWidget);
    expect(find.text('+ New category'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_category.png'),
    );
    await tester.tap(inCategoryMenu('Groceries'));
    await tester.pumpAndSettle();
    expect(find.text('₮148,000.00 left now'), findsOneWidget);

    await typeOnPad(tester, '12500');
    expect(find.text('−₮12,500'), findsOneWidget);
    expect(
      find.text('₮148,000.00 left now · ₮135,500.00 after this'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_ledger.png'),
    );

    await tester.tap(find.text('Save'));
    await tester.pump();
    // No payee is filled in ahead, and none is offered until one is typed.
    expect(find.text('Enter a payee'), findsOneWidget);
    expect(find.text('Nomin'), findsNothing);
    expect(store.waiting, isEmpty);
    await tester.tap(find.byKey(const ValueKey('payee-row')));
    await tester.pumpAndSettle();
    expect(find.text('Nomin'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('payee-field')), 'n');
    await tester.pump();
    // This category's own payee that begins with it comes first; one that
    // only holds the letter comes after.
    final offered = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Text),
          ),
        )
        .map((w) => w.data)
        .toList();
    expect(
      offered.indexOf('Nomin'),
      lessThan(offered.indexOf('Modern Nomads')),
    );
    expect(offered, isNot(contains('E-Mart')));
    await tester.tap(find.text('Nomin'));
    await tester.pumpAndSettle();
    expect(find.text('Nomin'), findsOneWidget);

    // Nor is an account: Groceries' own in the ledger isn't put in for them.
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Choose an account'), findsOneWidget);
    expect(store.waiting, isEmpty);
    await pickPaidFrom(tester, 'TDB Checking');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final entry = store.waiting.single;
    expect(entry.amountMinor, -1250000);
    expect(entry.payee, 'Nomin');
    expect(entry.categoryId, 'groceries');
    expect(entry.accountId, 'tdb');
    expect(entry.date, DateTime(2026, 10, 7));
    // It says what went in, and the form is ready for the next one.
    expect(find.text('Saved · Nomin −₮12,500.00'), findsOneWidget);
    expect(find.text('Groceries · ₮135,500.00 left'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_saved.png'),
    );
    expect(find.text('−₮0'), findsOneWidget);
    expect(find.text('Groceries'), findsNothing);
    expect(find.text('1 entry isn’t on your computer yet'), findsOneWidget);
    // The toast goes by itself.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('saved-toast')), findsNothing);
    expect(find.text('Undo'), findsNothing);
    await toBudget(tester);
    expect(find.text('₮135,500'), findsOneWidget);
  }, tags: 'picture');

  testWidgets('the time stands beside the date, is saved with the entry, and '
      'goes when another day is picked (#909)', (tester) async {
    final store = await pumpPhone(tester);
    final time = find.byKey(const ValueKey('time-row'));
    Finder at(String s) => find.descendant(of: time, matching: find.text(s));
    expect(at('14:05'), findsOneWidget);
    await typeOnPad(tester, '5000');
    await typePayee(tester, 'Nomin');
    await pickCategory(tester, 'Groceries');
    await pickPaidFrom(tester, 'TDB Checking');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.waiting.last.time, '14:05');

    // Another day: none, until one is picked.
    await tester.tap(find.byKey(const ValueKey('date-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(at('14:05'), findsNothing);
    await tester.tap(time);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(at('14:05'), findsOneWidget);
    await typeOnPad(tester, '7000');
    await typePayee(tester, 'Nomin');
    await pickCategory(tester, 'Groceries');
    await pickPaidFrom(tester, 'TDB Checking');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.waiting.last.time, '14:05');
    expect(store.waiting.last.date.day, 5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one receipt split over categories: the split page, Save '
      'waits, one entry with its lines', (tester) async {
    final store = await pumpPhone(tester);
    await typeOnPad(tester, '135500');
    await typePayee(tester, 'Nomin');
    await pickCategory(tester, 'Groceries');
    // The category list offers to split; Groceries starts the first line.
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split-option')));
    await tester.pumpAndSettle();
    expect(find.text('Split'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    await typeOnPad(tester, '98000');
    await tester.pumpAndSettle();
    // Not "left", which on the phone is what a budget has.
    expect(find.text('₮37,500 to place'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_split.png'),
    );

    // Done with some left: Save waits, and says how much (owner, 2026-10-17).
    await tester.tap(find.byKey(const ValueKey('split-done')));
    await tester.pumpAndSettle();
    expect(find.text('1 category'), findsOneWidget);
    await pickPaidFrom(tester, 'TDB Checking');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Place the last ₮37,500.00'), findsOneWidget);
    expect(store.waiting, isEmpty);

    // Back to the split page from Category; Groceries isn't offered twice.
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split-another')));
    await tester.pumpAndSettle();
    expect(inCategoryMenu('Groceries'), findsNothing);
    expect(find.byKey(const ValueKey('split-option')), findsNothing);
    await tester.tap(inCategoryMenu('Clothing'));
    await tester.pumpAndSettle();
    // The empty line is offered what's left: one tap, not typed (#543).
    expect(find.text('Put ₮37,500 on Clothing'), findsOneWidget);
    // Not on a line marked returned, which goes the other way.
    await tester.tap(find.byKey(const ValueKey('split-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-fill')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('split-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split-fill')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-left')), findsNothing);
    expect(find.byKey(const ValueKey('split-fill')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('split-done')));
    await tester.pumpAndSettle();
    expect(find.text('2 categories'), findsOneWidget);
    expect(find.text('Groceries ₮98,000 · Clothing ₮37,500'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final entry = store.waiting.single;
    expect(entry.categoryId, phoneSplitId);
    expect(entry.amountMinor, -13550000);
    expect(entry.lines, [
      (categoryId: 'groceries', amountMinor: -9800000),
      (categoryId: 'clothing', amountMinor: -3750000),
    ]);
    // The toast says what it did to each category.
    expect(find.text('Saved · Nomin −₮135,500.00'), findsOneWidget);
    expect(find.text('Groceries · ₮50,000.00 left'), findsOneWidget);
    expect(find.text('Clothing · ₮42,500.00 left'), findsOneWidget);
    await toBudget(tester);
    expect(find.text('₮50,000'), findsOneWidget);
    expect(find.text('₮42,500'), findsOneWidget);
  }, tags: 'picture');

  testWidgets('the Category dropdown opens on the same screen, Split first '
      'with its icon', (tester) async {
    await pumpPhone(tester);
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    // The entry screen stays: no page in front of it (owner, 2026-10-17).
    expect(find.byKey(const ValueKey('payee-row')), findsOneWidget);
    final split = find.byKey(const ValueKey('split-option'));
    expect(
      find.descendant(
        of: split,
        matching: find.byIcon(Icons.call_split_rounded),
      ),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(split).dy,
      lessThan(tester.getTopLeft(inCategoryMenu('Groceries')).dy),
    );
    await tester.tap(inCategoryMenu('Eating out'));
    await tester.pumpAndSettle();
    expect(find.text('Eating out'), findsOneWidget);
    expect(find.text('Overspent by ₮18,400.00'), findsOneWidget);
    // Its account in the ledger is the Visa; Paid from is still theirs.
    expect(find.text('Golomt Visa'), findsNothing);
  });

  testWidgets('Paid from lists each account with what it holds now (#184)', (
    tester,
  ) async {
    await pumpPhone(tester);
    await tester.tap(find.byKey(const ValueKey('account-row')));
    await tester.pumpAndSettle();
    final rows = find.byWidgetPredicate(
      (w) => w is ListTile && '${w.key}'.contains('paid-from-'),
    );
    expect(rows, findsWidgets);
    for (final row in tester.widgetList<ListTile>(rows)) {
      expect((row.subtitle! as Text).data, contains('₮'));
    }
    // A card says what's owed.
    expect(find.textContaining('Owed ₮'), findsWidgets);
  });

  testWidgets(
    'a name that isn’t a category makes one, waiting for your computer',
    (tester) async {
      final store = await pumpPhone(tester);
      await newCategory(tester, 'Cof');
      final made = store.made.single;
      expect(made.name, 'Cof');
      expect(made.currency, Currency.mnt);
      // Back on the entry with it chosen; it isn't called overspent.
      expect(find.text('Cof'), findsOneWidget);
      expect(find.text('Nothing assigned yet'), findsOneWidget);
      expect(
        find.text('1 new category isn’t on your computer yet'),
        findsOneWidget,
      );

      await typeOnPad(tester, '4500');
      expect(find.text('Nothing assigned yet'), findsOneWidget);
      await typePayee(tester, 'Tom N Toms');
      await pickPaidFrom(tester, 'Cash wallet');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(store.waiting.single.categoryId, made.id);
      expect(find.text('Cof · nothing assigned yet'), findsOneWidget);
      expect(
        find.text('1 entry and 1 new category aren’t on your computer yet'),
        findsOneWidget,
      );

      await toBudget(tester);
      expect(find.text('Cof'), findsOneWidget);
      expect(find.text('Nothing assigned yet'), findsOneWidget);
      expect(find.text('₮4,500 overspent'), findsOneWidget);

      // Deleting it says what goes with it, then takes both.
      await toLedger(tester);
      await tester.tap(find.byKey(const ValueKey('waiting-link')));
      await tester.pumpAndSettle();
      expect(find.text('new category'), findsOneWidget);
      await tester.tap(find.text('Delete').first);
      await tester.pumpAndSettle();
      expect(
        find.text('Delete Cof and the 1 entry in it (₮4,500.00)?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(store.made, isEmpty);
      expect(store.waiting, isEmpty);
    },
  );

  testWidgets('Budget makes a new category, and says when the name is taken', (
    tester,
  ) async {
    final store = await pumpPhone(tester);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'groceries',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Groceries is already a category'), findsOneWidget);
    await drawing(tester, 'phone_category_name_taken');
    expect(store.made, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Vet',
    );
    await openPaidFrom(tester);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(store.made.single.name, 'Vet');
    // It lands with the money to spend, above the bills.
    await tester.scrollUntilVisible(find.text('Vet'), 100);
    expect(find.text('Vet'), findsOneWidget);
  });

  testWidgets('New category on the phone takes an emoji from its list or '
      'from the keyboard (#486)', (tester) async {
    final store = await pumpPhone(tester);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    final name = find.byKey(const ValueKey('new-category-name'));
    // Typed at the start from the keyboard, it moves into the square.
    await tester.enterText(name, '🐶 Vet');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(name).controller!.text, 'Vet');
    final square = find.byKey(const ValueKey('new-category-emoji'));
    expect(
      find.descendant(of: square, matching: find.text('🐶')),
      findsOneWidget,
    );
    // The list, from the square: another one replaces it.
    await tester.tap(square);
    await tester.pumpAndSettle();
    await drawing(tester, 'phone_emoji');
    await tester.tap(find.byKey(const ValueKey('emoji-💊')));
    await tester.pumpAndSettle();
    await openPaidFrom(tester);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(store.made.single.name, '💊 Vet');
  });

  testWidgets('a bill twice a month on the phone: two days, and when it '
      'starts', (tester) async {
    final store = await pumpPhone(tester);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Mobicom',
    );
    await pickType(tester, CategoryType.bill);
    await tester.enterText(find.byKey(const ValueKey('plan-amount')), '45000');
    await tester.tap(find.byKey(const ValueKey('plan-repeat')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Twice a month'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('plan-date')), findsNothing);
    expect(find.text('First due day'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('plan-day2')), '1');
    await tester.enterText(find.byKey(const ValueKey('plan-day1')), '15');
    await tester.pumpAndSettle();
    // When it starts: this month until a day is picked (#356).
    expect(find.text('This month'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plan-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('This month'), findsNothing);
    await openPaidFrom(tester);
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    final made = store.made.single;
    expect(made.plan!.monthDays, [1, 15]);
    expect(made.plan!.everyMonths, isNull);
    // Picked 10.20: the first of its days from then is 11.01.
    expect(made.plan!.due, DateTime(phoneNow.year, phoneNow.month + 1, 1));
    expect(made.due, made.plan!.due);
  });

  testWidgets('New category on the phone asks everything the computer\'s '
      'window does, and the bill goes with the category', (tester) async {
    final store = await pumpPhone(tester);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    // One page, as on the computer: the name, then the three type cards.
    expect(find.text('Choose a budget category type:'), findsOneWidget);
    for (final type in [
      CategoryType.dayToDay,
      CategoryType.bill,
      CategoryType.goal,
    ]) {
      expect(find.byKey(ValueKey('plan-type-${type.name}')), findsOneWidget);
    }
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Mobicom',
    );
    await tester.tap(find.byKey(const ValueKey('plan-type-bill')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_new_category_types.png'),
    );
    await pickType(tester, CategoryType.bill);
    // A bill starts on every month (#429).
    expect(find.text('Every month'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('plan-amount')), '45000');
    await tester.tap(find.byKey(const ValueKey('plan-repeat')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Every month').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('plan-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    // The row as it will read on the computer's Budget page.
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('plan-preview')),
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    // What it comes to each month is on that line (owner, 2026-12-24).
    expect(find.text('₮45,000 due 10.15 · ₮45,000 this month'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_new_category.png'),
    );
    await openPaidFrom(tester);
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    final made = store.made.single;
    expect(made.name, 'Mobicom');
    expect(made.plan!.kind, PlanKind.byDate);
    expect(made.plan!.amount, 4500000);
    expect(made.plan!.everyMonths, 1);
    expect(made.plan!.due, DateTime(2026, 10, 15));
    // A: it shows with the bills, by its date.
    expect(made.due, DateTime(2026, 10, 15));
  }, tags: 'picture');

  testWidgets('on the phone a Goal asks for an amount to have ready, once; '
      'a Fund can wait for its amount (#429)', (tester) async {
    final store = await pumpPhone(tester);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Laptop',
    );
    await pickType(tester, CategoryType.goal);
    expect(find.text('Amount'), findsOneWidget);
    expect(find.text('Ready by'), findsOneWidget);
    expect(find.text('Once'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('plan-amount')),
      '3000000',
    );
    await tester.tap(find.byKey(const ValueKey('plan-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('28'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await openPaidFrom(tester);
    await tester.tap(find.byKey(const ValueKey('new-category-another')));
    await tester.pumpAndSettle();
    expect(store.made.single.type, CategoryType.goal);
    expect(store.made.single.plan!.repeats, isFalse);

    // As needed with no amount yet: made, with no plan.
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Car repairs',
    );
    await pickType(tester, CategoryType.dayToDay);
    // One question about what a month leaves, explained at a tap.
    await scrollTo(tester, const ValueKey('plan-carry-off'));
    expect(find.text('Rollover?'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.info_outline_rounded).last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Rollover keeps unspent money'), findsOneWidget);
    Tooltip.dismissAllToolTips();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    expect(store.made.last.name, 'Car repairs');
    expect(store.made.last.plan, isNull);
    expect(store.made.last.type, CategoryType.dayToDay);
  });

  testWidgets('Add another keeps the page open for the next one; Add with '
      'something missing says what', (tester) async {
    final store = await pumpPhone(tester);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Taxi',
    );
    await openPaidFrom(tester);
    await tester.tap(find.byKey(const ValueKey('new-category-another')));
    await tester.pumpAndSettle();
    expect(find.text('Added: Taxi'), findsOneWidget);
    expect(store.made.single.plan, isNull);

    // A bill with no amount: nothing is made, and the page stays.
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Gym',
    );
    await pickType(tester, CategoryType.bill);
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    expect(store.made, hasLength(1));
    expect(find.text('New category'), findsOneWidget);

    // Back up to the cards, which the longer page has scrolled away.
    await tester.drag(find.byType(ListView).last, const Offset(0, 1500));
    await tester.pumpAndSettle();
    await pickType(tester, CategoryType.dayToDay);
    await tester.enterText(find.byKey(const ValueKey('plan-amount')), '50000');
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    expect(store.made.map((c) => c.name), ['Taxi', 'Gym']);
    expect(store.made.last.plan!.kind, PlanKind.each);
    expect(store.made.last.plan!.amount, 5000000);
  });

  testWidgets('from an entry it has no Add another, and a name that is a '
      'category already goes in the entry', (tester) async {
    await pumpPhone(tester);
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('new-category')));
    await tester.tap(find.byKey(const ValueKey('new-category')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('new-category-another')), findsNothing);
    expect(find.byKey(const ValueKey('money-currency')), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'groceries',
    );
    await tester.pump();
    expect(
      find.text('Groceries is already a category. Add puts it in this row.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    expect(find.text('Groceries'), findsOneWidget);
    // Cancel goes back with nothing made.
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('new-category')));
    await tester.tap(find.byKey(const ValueKey('new-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-category-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('New category'), findsNothing);
  });

  testWidgets('a category on Budget starts an entry in it, and what was '
      'typed stays', (tester) async {
    await pumpPhone(tester);
    await typeOnPad(tester, '500');
    await toBudget(tester);
    await addIn(tester, 'Transport');
    expect(find.text('−₮500'), findsOneWidget);
    expect(find.text('Transport'), findsOneWidget);
    expect(
      find.text('₮61,500.00 left now · ₮61,000.00 after this'),
      findsOneWidget,
    );
    expect(find.text('Cash wallet'), findsNothing);
  });

  testWidgets('an account chosen by hand stays when a category is chosen', (
    tester,
  ) async {
    await pumpPhone(tester);
    await tester.tap(find.byKey(const ValueKey('account-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cash wallet'));
    await tester.pumpAndSettle();
    await pickCategory(tester, 'Groceries');
    expect(find.text('Cash wallet'), findsOneWidget);
    expect(find.text('TDB Checking'), findsNothing);
  });

  testWidgets(
    'Save with nothing typed says what is missing and saves nothing',
    (tester) async {
      final store = await pumpPhone(tester);
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Enter an amount'), findsOneWidget);

      await typeOnPad(tester, '5');
      expect(find.text('Enter an amount'), findsNothing);
      // Named in the order they are on the screen: payee, then category.
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Enter a payee'), findsOneWidget);

      // A payee the ledger has never seen is typed in full.
      await typePayee(tester, 'Shoppy');
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Choose a category'), findsOneWidget);
      expect(store.waiting, isEmpty);

      await pickCategory(tester, 'Clothing');
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Choose an account'), findsOneWidget);
      await pickPaidFrom(tester, 'Cash wallet');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(store.waiting.single.payee, 'Shoppy');
    },
  );

  testWidgets('with the phone’s storage full an entry isn’t saved, the screen '
      'says why, and what was typed stays (#298)', (tester) async {
    final store = await pumpPhone(tester);
    fillStorage(store);
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    const says =
        'This transaction wasn’t saved because the phone’s storage is full. '
        'Keep the app open, free up some space, then try again.';
    expect(find.text(says), findsOneWidget);
    expect(store.waiting, isEmpty);
    expect(find.text('−₮8,000'), findsOneWidget);
    expect(find.text('UB Cab'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Room again: the same Save.
    store.keepIn = null;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text(says), findsNothing);
    expect(store.waiting.single.amountMinor, -800000);

    // Full again: Undo can't take it out, says so, and can be tried again.
    fillStorage(store);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.waiting, hasLength(1));
    expect(
      find.text(
        'The entry is still saved: it couldn’t be undone because the '
        'phone’s storage is full. Keep the app open, free up some space, '
        'then try again.',
      ),
      findsOneWidget,
    );
    store.keepIn = null;
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.waiting, isEmpty);
    expect(find.byKey(const ValueKey('not-kept')), findsNothing);
    expect(find.text('−₮8,000'), findsOneWidget);
  });

  testWidgets('on a small phone the full storage is said without covering the '
      'pad or Save (#298)', (tester) async {
    final store = await pumpPhone(tester, size: const Size(320, 568));
    fillStorage(store);
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('not-kept')).hitTestable(),
      findsOneWidget,
    );
    expect(find.text('Save').hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('pad-1')).hitTestable(), findsOneWidget);
  });

  testWidgets('with the phone’s storage full a new category isn’t added, and '
      'its page stays as it was filled in (#298)', (tester) async {
    final store = await pumpPhone(tester);
    fillStorage(store);
    await newCategory(tester, 'Coffee');
    expect(
      find.text(
        'This category wasn’t saved because the phone’s storage is full. '
        'Keep the app open, free up some space, then try again.',
      ),
      findsOneWidget,
    );
    expect(store.made, isEmpty);
    // Its name is at the top, which the longer page has scrolled away.
    await tester.drag(find.byType(ListView).last, const Offset(0, 1500));
    await tester.pumpAndSettle();
    expect(find.text('Coffee'), findsWidgets);
    store.keepIn = null;
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(store.made.single.name, 'Coffee');
  });

  testWidgets('Clear empties the entry, and Undo brings a saved one back', (
    tester,
  ) async {
    final store = await pumpPhone(tester);
    await typeOnPad(tester, '8000');
    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(find.text('−₮0'), findsOneWidget);
    expect(find.text('Clear'), findsNothing);
    expect(store.waiting, isEmpty);

    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    expect(store.waiting, hasLength(1));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.waiting, isEmpty);
    expect(find.text('−₮8,000'), findsOneWidget);
    expect(find.text('UB Cab'), findsOneWidget);
    expect(find.text('Transport'), findsOneWidget);
  });

  testWidgets('a return on the same receipt: a line marked Returned counts '
      'the other way', (tester) async {
    final store = await pumpPhone(tester);
    Color? colorOf(Finder f) => tester.widget<Text>(f).style?.color;
    await typeOnPad(tester, '12500');
    // Money out is ordinary ink with its minus (owner's correction).
    expect(colorOf(find.text('−₮12,500')), Mid.ink);
    await typePayee(tester, 'Nomin');
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split-option')));
    await tester.pumpAndSettle();
    await tester.tap(inCategoryMenu('Groceries'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '50000');
    await tester.pumpAndSettle();
    expect(colorOf(find.byKey(const ValueKey('split-total'))), Mid.ink);
    expect(find.text('₮37,500 too much'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('split-another')));
    await tester.pumpAndSettle();
    await tester.tap(inCategoryMenu('Clothing'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '37500');
    await tester.pumpAndSettle();
    // Offered on the line being typed only.
    expect(find.text('Returned'), findsOneWidget);
    await tester.tap(find.text('Returned'));
    await tester.pumpAndSettle();
    expect(find.text('+₮37,500'), findsOneWidget);
    expect(find.byKey(const ValueKey('split-left')), findsNothing);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_split_return.png'),
    );
    await tester.tap(find.byKey(const ValueKey('split-done')));
    await tester.pumpAndSettle();
    expect(find.text('Groceries ₮50,000 · Clothing +₮37,500'), findsOneWidget);
    await pickPaidFrom(tester, 'TDB Checking');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final entry = store.waiting.single;
    expect(entry.amountMinor, -1250000);
    expect(entry.lines, [
      (categoryId: 'groceries', amountMinor: -5000000),
      (categoryId: 'clothing', amountMinor: 3750000),
    ]);
    // The shirt's money is back in Clothing.
    expect(find.text('Groceries · ₮98,000.00 left'), findsOneWidget);
    expect(find.text('Clothing · ₮117,500.00 left'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    expect(colorOf(find.text('−₮12,500.00')), Mid.ink);
  }, tags: 'picture');

  testWidgets('returns that come to more than was bought make the receipt '
      'money in', (tester) async {
    final store = await pumpPhone(tester);
    await typePayee(tester, 'Nomin');
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split-option')));
    await tester.pumpAndSettle();
    await tester.tap(inCategoryMenu('Groceries'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '37500');
    await tester.tap(find.byKey(const ValueKey('split-another')));
    await tester.pumpAndSettle();
    await tester.tap(inCategoryMenu('Clothing'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '50000');
    await tester.tap(find.text('Returned'));
    await tester.pumpAndSettle();
    expect(find.text('+₮12,500'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('split-done')));
    await tester.pumpAndSettle();
    expect(find.text('+₮12,500'), findsOneWidget);
    expect(find.text('Paid into'), findsOneWidget);
    // Each line still goes the way it was marked.
    expect(find.text('Groceries −₮37,500 · Clothing ₮50,000'), findsOneWidget);
    await pickPaidFrom(tester, 'TDB Checking');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final entry = store.waiting.single;
    expect(entry.amountMinor, 1250000);
    expect(entry.lines, [
      (categoryId: 'groceries', amountMinor: -3750000),
      (categoryId: 'clothing', amountMinor: 5000000),
    ]);
  });

  testWidgets('after a split only the overspent category’s line is red', (
    tester,
  ) async {
    await pumpPhone(tester);
    await typeOnPad(tester, '2000');
    await typePayee(tester, 'Nomin');
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split-option')));
    await tester.pumpAndSettle();
    await tester.tap(inCategoryMenu('Groceries'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '1000');
    await tester.tap(find.byKey(const ValueKey('split-another')));
    await tester.pumpAndSettle();
    await tester.tap(inCategoryMenu('Eating out'));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '1000');
    await tester.tap(find.byKey(const ValueKey('split-done')));
    await tester.pumpAndSettle();
    await pickPaidFrom(tester, 'TDB Checking');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    Color? colorOf(String text) =>
        tester.widget<Text>(find.text(text)).style?.color;
    expect(colorOf('Saved · Nomin −₮2,000.00'), isNot(Mid.coral));
    expect(colorOf('Groceries · ₮147,000.00 left'), Mid.ink2);
    expect(colorOf('Eating out · overspent by ₮19,400.00'), Mid.coral);
  });

  testWidgets('a second tap on the category just picked doesn’t land on '
      'what was under the list', (tester) async {
    await pumpPhone(tester);
    await pickCategory(tester, 'Groceries');
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    final at = tester.getCenter(inCategoryMenu('Groceries'));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    expect(find.byType(DatePickerDialog), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Groceries'), findsOneWidget);
    // Tapping the chosen row again while the list is open only closes it.
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    expect(find.text('Groceries'), findsOneWidget);

    // On the split page the list doesn't open again under the second tap.
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split-option')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split-line-0')));
    await tester.pumpAndSettle();
    final line = tester.getCenter(inCategoryMenu('Groceries'));
    await tester.tapAt(line);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tapAt(line);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    expect(find.text('Groceries'), findsOneWidget);
  });

  testWidgets('a waiting entry can be deleted, and Left goes back', (
    tester,
  ) async {
    final store = await pumpPhone(tester);
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    await toBudget(tester);
    expect(find.text('₮53,500'), findsOneWidget);
    await toLedger(tester);

    await tester.tap(find.text('1 entry isn’t on your computer yet'));
    await tester.pumpAndSettle();
    expect(find.text('UB Cab'), findsOneWidget);
    expect(find.text('−₮8,000.00'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(store.waiting, isEmpty);
  });

  // "Is this your expected paycheck, or extra money?" (owner, 2026-12-26).
  group('expected paycheck, or extra money?', () {
    Future<({PhoneStore store, int bank, int pay, LedgerData Function() data})>
    open(
      WidgetTester tester, {
      bool typedAhead = false,
      bool answered = false,
    }) async {
      late AppDatabase db;
      late LedgerData data;
      late int bank, pay;
      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, phoneNow);
        data = await db.loadLedger();
        bank = data.openAccounts.firstWhere((a) => a.name == 'TDB Checking').id;
        await db.softDeleteMany([
          for (final r in data.registerFor(bank).scheduled) r.txnId,
        ]);
        pay = (await db.savePaySchedule(
          accountId: bank,
          payee: 'Altan Gadas',
          amount: 200000000,
          rule: PayRule.monthly,
          day1: 12,
          today: phoneNow,
        )).after.id;
        if (typedAhead) {
          await db.postSimple(
            accountId: bank,
            date: DateTime(2026, 10, 11),
            today: phoneNow,
            payee: 'Altan Gadas early',
            counterAccountId: await db.incomeCategory(),
            amount: 200000000,
          );
        }
        if (answered) {
          final id = await db.postSimple(
            accountId: bank,
            date: phoneNow,
            today: phoneNow,
            payee: 'Altan Gadas bonus',
            counterAccountId: await db.incomeCategory(),
            amount: 50000000,
          );
          await db.sayPreferences({incomeExtraKey(id): '$pay'});
        }
        data = await db.loadLedger();
      });
      addTearDown(() => tester.runAsync(db.close));
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = source.act;
      store.registerRequest.value = bank;
      await tester.pumpAndSettle();
      if (!typedAhead && !answered) {
        await tester.tap(find.byKey(const ValueKey('add-transaction')));
        await tester.pumpAndSettle();
      }
      return (store: store, bank: bank, pay: pay, data: () => data);
    }

    Future<void> income(WidgetTester tester, String category) async {
      await tester.tap(find.byKey(const ValueKey('money-in')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      await pickCategory(tester, category);
      if (category == 'Income') await pickPaidFrom(tester, 'TDB Checking');
      await typeOnPad(tester, '500000');
      await typePayee(tester, 'Altan Gadas');
      expect(
        find.text('Is this your expected paycheck, or extra money?'),
        findsOneWidget,
      );
      expect(find.text('Save'), findsNothing);
    }

    testWidgets('the answers take the place of Save, and the paycheck is '
        'kept as that payday\'s', (tester) async {
      final p = await open(tester);
      await income(tester, 'Income');
      await tester.tap(find.text('Expected paycheck, 10.12'));
      await tester.pumpAndSettle();
      final e = p.store.waiting.single;
      expect(e.categoryId, phonePayId(p.pay));
      expect(e.payday, DateTime(2026, 10, 12));
      expect(e.extra, isNull);
      expect(find.text('This is your 10.12 paycheck'), findsOneWidget);
    });

    testWidgets('extra money keeps where it came from', (tester) async {
      final p = await open(tester);
      await income(tester, 'Income · Altan Gadas');
      await tester.tap(find.text('Extra money'));
      await tester.pumpAndSettle();
      final e = p.store.waiting.single;
      expect(e.categoryId, phoneIncomeId);
      expect(e.payday, isNull);
      expect(e.extra, '${p.pay}');
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('waiting-link')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Income · Altan Gadas'), findsWidgets);
    });

    testWidgets('money out isn\'t asked about', (tester) async {
      await open(tester);
      await spendEntry(tester, 'Transport', '8000', 'UB Cab');
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
    });

    testWidgets('a wrong answer: Income picked again and saved asks again, '
        'with Undo (#900)', (tester) async {
      await open(tester, answered: true);
      Future<void> settle() async {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
      }

      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      await tester.ensureVisible(find.text('Altan Gadas bonus'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Altan Gadas bonus'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('row-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('row-category')));
      await tester.pumpAndSettle();
      final income = find.descendant(
        of: find.byType(PopupMenuItem<int>),
        matching: find.text('Income'),
      );
      await tester.ensureVisible(income);
      await tester.pumpAndSettle();
      await tester.tap(income);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('row-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('row-save')));
      await settle();
      await tester.scrollUntilVisible(
        find.text('Altan Gadas bonus'),
        -100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Expected paycheck, 10.12'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await settle();
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
    });

    testWidgets('typed ahead earlier, it is asked once under its row', (
      tester,
    ) async {
      final p = await open(tester, typedAhead: true);
      await tester.tap(find.text('Scheduled'));
      await tester.pumpAndSettle();
      Future<void> settle() async {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
      }

      await tester.ensureVisible(find.text('Extra money'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Expected paycheck, 10.12'));
      await settle();
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      expect(
        p.data().registerFor(p.bank).scheduled.where((r) => r.amount > 0),
        hasLength(1),
      );
      await tester.tap(find.text('Undo'));
      await settle();
      expect(find.byKey(const ValueKey('income-ask')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('income-extra')));
      await settle();
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      expect(
        p.data().registerFor(p.bank).scheduled.where((r) => r.amount > 0),
        hasLength(2),
      );
    });
  });
}
