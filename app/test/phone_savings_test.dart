import 'package:betterbudget/data/account_edit.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/phone_sync.dart';
import 'package:betterbudget/domain/budget.dart'
    show Budget, BudgetKeys, CategoryType, Importance, importanceOf;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/readiness.dart';
import 'package:betterbudget/domain/setup.dart' show WalkKeys, WalkStep;
import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

// The Savings answers the phone's Savings tab writes (#533), through
// `actOnSavings`, the code the phone's ledger runs: preferences together, a
// step skipped, what a debt counts as, and a goal's date moved, each undone
// and done again exactly; and a goal made by Savings' Add a goal left out
// of a month of expenses when the phone's ledger takes it in.
void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  final today = DateTime(2026, 10, 7);
  Future<PhoneSnapshot> again() async =>
      snapshotOf(await db.loadLedger(), today: today, madeAt: today);
  Future<PhoneActed> act(PhoneSavingsAnswer a) =>
      actOnSavings(db, a, today, again);

  test('answers are written together; Undo puts back each as it was and '
      'Redo writes them again', () async {
    await db.setPreference(ReadyKeys.method, 'rate');
    await db.setPreference(ReadyKeys.target, '12');
    final done = await act(
      const PhoneSavingsAnswer({
        ReadyKeys.method: null,
        ReadyKeys.target: null,
      }),
    );
    expect(await db.preference(ReadyKeys.method), isNull);
    expect(await db.preference(ReadyKeys.target), isNull);
    await done.undo();
    expect(await db.preference(ReadyKeys.method), 'rate');
    expect(await db.preference(ReadyKeys.target), '12');
    await done.redo();
    expect(await db.preference(ReadyKeys.method), isNull);
    expect(await db.preference(ReadyKeys.target), isNull);
  });

  test('a step skipped is worked out from what is stored, so two count; '
      'Undo of the second keeps the first', () async {
    await act(const PhoneSavingsAnswer({}, aside: (ReadyStep.oneMonth, true)));
    final second = await act(
      const PhoneSavingsAnswer({}, aside: (ReadyStep.moreMonths, true)),
    );
    expect(
      (await db.preference(ReadyKeys.setAside))!.split(','),
      unorderedEquals(['oneMonth', 'moreMonths']),
    );
    await second.undo();
    expect(await db.preference(ReadyKeys.setAside), 'oneMonth');
    await second.redo();
    expect(
      (await db.preference(ReadyKeys.setAside))!.split(','),
      unorderedEquals(['oneMonth', 'moreMonths']),
    );
  });

  test('what a debt counts as: Undo puts back the very role it had, a '
      'student loan included', () async {
    final loan = await db.createAccount(
      name: 'School loan',
      type: AccountType.liability,
    );
    await db.setAccountRole(loan, AccountRole.studentLoan);
    final done = await act(
      PhoneSavingsAnswer(const {}, role: (loan, AccountRole.mortgage)),
    );
    Future<AccountRole?> role() async =>
        (await db.loadLedger()).accounts[loan]!.role;
    expect(await role(), AccountRole.mortgage);
    await done.undo();
    expect(await role(), AccountRole.studentLoan);
    await done.redo();
    expect(await role(), AccountRole.mortgage);
  });

  test('Move the date: the plan and the late answer together, Undo puts '
      'both back and Redo moves it again', () async {
    final wedding = await db.createCategory('Wedding');
    final plan = CategoryPlan(
      categoryId: wedding,
      kind: PlanKind.byDate,
      amount: 300000000,
      start: DateTime(2026, 6, 1),
      due: DateTime(2026, 9, 30),
    );
    await db.setCategoryPlan(wedding, plan);
    await db.setPreference(ReadyKeys.goal(wedding), 'yes');
    await db.setPreference(ReadyKeys.goalLate(wedding), 'all');
    final moved = CategoryPlan(
      categoryId: wedding,
      kind: PlanKind.byDate,
      amount: 300000000,
      start: DateTime(2026, 6, 1),
      due: DateTime(2026, 12, 31),
    );
    final done = await act(
      PhoneSavingsAnswer(
        {ReadyKeys.goalLate(wedding): null},
        plan: (wedding, moved),
      ),
    );
    Future<DateTime?> due() async =>
        (await db.loadLedger()).plans[wedding]!.due;
    expect(await due(), DateTime(2026, 12, 31));
    expect(await db.preference(ReadyKeys.goalLate(wedding)), isNull);
    await done.undo();
    expect(await due(), DateTime(2026, 9, 30));
    expect(await db.preference(ReadyKeys.goalLate(wedding)), 'all');
    await done.redo();
    expect(await due(), DateTime(2026, 12, 31));
    expect(await db.preference(ReadyKeys.goalLate(wedding)), isNull);
  });

  test('a plan the ledger refuses leaves the answers as they were', () async {
    await db.setPreference(ReadyKeys.goalLate(999999), 'all');
    await expectLater(
      act(
        PhoneSavingsAnswer(
          {ReadyKeys.goalLate(999999): null},
          plan: (
            999999,
            CategoryPlan(
              categoryId: 999999,
              kind: PlanKind.byDate,
              amount: 100,
              start: DateTime(2026, 6, 1),
              due: DateTime(2026, 12, 31),
            ),
          ),
        ),
      ),
      throwsA(anything),
    );
    expect(await db.preference(ReadyKeys.goalLate(999999)), 'all');
  });

  test('an answer that changes nothing writes nothing', () async {
    await db.setPreference(ReadyKeys.months, '5');
    final done = await act(const PhoneSavingsAnswer({ReadyKeys.months: '5'}));
    await done.undo();
    expect(await db.preference(ReadyKeys.months), '5');
  });

  group('a goal made on the phone, taken in', () {
    PhoneCategory goal(String name, {required bool outOfMonth}) =>
        PhoneCategory(
          id: 'new-$name',
          name: name,
          leftMinor: 0,
          madeHere: true,
          type: CategoryType.goal,
          outOfMonth: outOfMonth,
          importance: outOfMonth ? Importance.canWait : Importance.mustHave,
          plan: CategoryPlan(
            categoryId: 0,
            kind: PlanKind.byDate,
            amount: 700000000,
            start: today,
            due: DateTime(2027, 6, 30),
          ),
        );

    test('from Savings’ Add a goal is left out of a month of expenses; one '
        'from Budget stays in, as on the computer', () async {
      await seedDemoIfEmpty(db, today);
      await db.takePhoneEntries([
        PhoneInbox(
          device: 'ab12',
          categories: [
            goal('Wedding', outOfMonth: true),
            goal('Car', outOfMonth: false),
          ],
        ),
      ], today: today);
      final data = await db.loadLedger();
      int id(String name) =>
          data.accounts.values.singleWhere((a) => a.name == name).id;
      expect(data.prefs[ReadyKeys.goal(id('Wedding'))], 'yes');
      expect(data.prefs[ReadyKeys.goal(id('Car'))], 'yes');
      expect(inMonthOfExpenses(data, id('Wedding')), isFalse);
      expect(inMonthOfExpenses(data, id('Car')), isTrue);
      // How important it was said to be comes in with it (#901).
      expect(importanceOf(data, id('Wedding')), Importance.canWait);
      expect(importanceOf(data, id('Car')), Importance.mustHave);
    });

    test('an archived category of that name comes back as important as the '
        'phone said, with an exact Undo and Redo (#901)', () async {
      final gym = await db.createCategory('Gym');
      final key = BudgetKeys.importance(gym);
      await db.setPreference(key, 'important');
      await db.setArchived(gym, true);
      final take = (await db.takePhoneEntries([
        PhoneInbox(device: 'ab12', categories: [goal('Gym', outOfMonth: true)]),
      ], today: today))!;
      expect(take.unarchivedIds, [gym]);
      expect(await db.preference(key), 'canWait');
      await db.undoPhoneTake(take);
      expect(await db.preference(key), 'important');
      await db.redoPhoneTake(take);
      expect(await db.preference(key), 'canWait');
    });
  });

  test('the walkthrough’s bill that pays a card (#475): the card’s payments '
      'come out of it once taken in; Undo of the take puts back what the '
      'card had, Redo ties it again', () async {
    final card = await db.createAccount(
      name: 'Golomt card',
      type: AccountType.liability,
    );
    final key = '${BudgetKeys.loanPrefix}$card';
    await db.setPreference(key, '424242');
    final take = await db.takePhoneEntries([
      PhoneInbox(
        device: 'ab12',
        categories: [
          PhoneCategory(
            id: 'new-card-bill',
            name: 'Card payment',
            leftMinor: 0,
            madeHere: true,
            type: CategoryType.bill,
            paysLoan: card,
          ),
          // One with no card to pay ties nothing.
          const PhoneCategory(
            id: 'new-rent',
            name: 'Rent',
            leftMinor: 0,
            madeHere: true,
            type: CategoryType.bill,
          ),
        ],
      ),
    ], today: today);
    final data = await db.loadLedger();
    final bill = data.accounts.values
        .singleWhere((a) => a.name == 'Card payment')
        .id;
    expect(Budget.loanCategory(data, card), bill);
    expect(Budget.loanOfCategory(data, bill), card);
    await db.undoPhoneTake(take!);
    expect(await db.preference(key), '424242');
    await db.redoPhoneTake(take);
    expect(await db.preference(key), '$bill');
    // Tied elsewhere since: an undo of the take leaves that be.
    await db.setPreference(key, '777');
    await db.undoPhoneTake(take);
    expect(await db.preference(key), '777');
  });

  test('the walkthrough’s payment that pays a card goes into the card the '
      'first time too: confirming it pays the debt', () async {
    final bank = await db.createAccount(name: 'Bank', type: AccountType.asset);
    final card = await db.createAccount(
      name: 'Golomt card',
      type: AccountType.liability,
    );
    final take = await db.takePhoneEntries([
      PhoneInbox(
        device: 'ab12',
        categories: [
          PhoneCategory(
            id: 'new-card-bill',
            name: 'Card payment',
            leftMinor: 0,
            madeHere: true,
            type: CategoryType.bill,
            paysLoan: card,
            paidFromId: '$bank',
            plan: CategoryPlan(
              categoryId: 0,
              kind: PlanKind.byDate,
              amount: 30000000,
              start: DateTime(2026, 10),
              due: DateTime(2026, 10, 25),
              everyMonths: 1,
              paidFrom: bank,
            ),
          ),
        ],
      ),
    ], today: today);
    Future<Set<int>> goesTo() async {
      final rows = await db
          .customSelect(
            'SELECT e.account_id AS id FROM entries e '
            'JOIN transactions t ON t.id = e.transaction_id '
            'WHERE t.scheduled AND t.deleted_at IS NULL '
            'AND e.amount_minor > 0',
          )
          .get();
      return {for (final r in rows) r.read<int>('id')};
    }

    expect(await goesTo(), {card});
    await db.undoPhoneTake(take!);
    expect(await goesTo(), isEmpty);
    await db.redoPhoneTake(take);
    expect(await goesTo(), {card});
  });

  test('a card’s payments already waiting go into the card, once; one '
      'confirmed stays as it is; changing the category and back is exact '
      '(#904)', () async {
    final bank = await db.createAccount(name: 'Bank', type: AccountType.asset);
    final card = await db.createAccount(
      name: 'Golomt card',
      type: AccountType.liability,
    );
    final pays = await db.createCategory('Card payment');
    final plan = CategoryPlan(
      categoryId: pays,
      kind: PlanKind.byDate,
      amount: 30000000,
      start: DateTime(2026, 10),
      due: DateTime(2026, 10, 10),
      everyMonths: 1,
      paidFrom: bank,
    );
    await db.changeCategoryPlan(pays, plan, today);
    final first = (await db.ensurePlanBills(DateTime(2026, 10, 11))).single;
    // As a version before this left it: tied after it was scheduled.
    await db.setPreference('${BudgetKeys.loanPrefix}$card', '$pays');
    Future<Map<int, Set<int>>> into() async => {
      for (final t in (await db.loadLedger()).txns)
        t.id: {
          for (final e in t.entries)
            if (e.amount > 0) e.accountId,
        },
    };
    final all = await into();
    final confirmed = all.keys.firstWhere((id) => id != first);
    await (db.update(db.transactions)..where((t) => t.id.equals(confirmed)))
        .write(const TransactionsCompanion(scheduled: Value(false)));
    await db.ensurePlanBills(DateTime(2026, 10, 11));
    expect((await into())[confirmed], {pays});
    expect((await into())[first], {card});
    expect(await db.ensurePlanBills(DateTime(2026, 10, 11)), isEmpty);

    // The card's Edit: no category pays it, and Undo.
    final edit = await editAccount(db, card, (
      name: 'Golomt card',
      owed: true,
      rate: null,
      loan: null,
    ));
    expect((await into())[first], {pays});
    await edit.undo();
    expect((await into())[first], {card});
    await edit.redo();
    expect((await into())[first], {pays});
    expect((await into())[confirmed], {pays});
  });

  test('a waiting payment the person split stays as they made it, and is not '
      'scheduled twice; of two cards on one category, untying one gives the '
      'payment to the other, and Undo gives it back (#904)', () async {
    final bank = await db.createAccount(name: 'Bank', type: AccountType.asset);
    final cards = [
      for (final n in ['Golomt card', 'Khan card'])
        await db.createAccount(name: n, type: AccountType.liability),
    ]..sort();
    final [card, other] = cards;
    final pays = await db.createCategory('Card payment');
    final fees = await db.createCategory('Bank fees');
    final interest = await db.createCategory('Interest');
    await db.changeCategoryPlan(
      pays,
      CategoryPlan(
        categoryId: pays,
        kind: PlanKind.byDate,
        amount: 30000000,
        start: DateTime(2026, 10),
        due: DateTime(2026, 10, 25),
        everyMonths: 1,
        paidFrom: bank,
      ),
      today,
    );
    Future<List<Set<int>>> into() async => [
      for (final t in (await db.loadLedger()).txns)
        {
          for (final e in t.entries)
            if (e.amount > 0) e.accountId,
        },
    ];
    Future<void> tie(int c, int? to) async {
      final name = (await db.loadLedger()).accounts[c]!.name;
      await editAccount(db, c, (name: name, owed: true, rate: null, loan: to));
    }

    await tie(card, pays);
    await tie(other, pays);
    expect(await into(), [
      {card},
    ]);
    final untie = await editAccount(db, card, (
      name: (await db.loadLedger()).accounts[card]!.name,
      owed: true,
      rate: null,
      loan: null,
    ));
    expect(await into(), [
      {other},
    ]);
    await untie.undo();
    expect(await into(), [
      {card},
    ]);
    await tie(card, null);
    await tie(other, null);
    expect(await into(), [
      {pays},
    ]);

    // Split in three, then tied by a version before this.
    final id = (await db.loadLedger()).txns.single.id;
    await (db.update(db.entries)
          ..where((e) => e.transactionId.equals(id) & e.accountId.equals(pays)))
        .write(const EntriesCompanion(amountMinor: Value(28000000)));
    for (final c in [fees, interest]) {
      await db
          .into(db.entries)
          .insert(
            EntriesCompanion.insert(
              transactionId: id,
              accountId: c,
              amountMinor: 1000000,
              cleared: Cleared.uncleared,
            ),
          );
    }
    await db.setPreference('${BudgetKeys.loanPrefix}$card', '$pays');
    expect(await db.ensurePlanBills(today), isEmpty);
    expect(await into(), [
      {pays, fees, interest},
    ]);
  });

  test('a card gone before the take ties nothing', () async {
    await db.takePhoneEntries([
      const PhoneInbox(
        device: 'ab12',
        categories: [
          PhoneCategory(
            id: 'new-card-bill',
            name: 'Card payment',
            leftMinor: 0,
            madeHere: true,
            type: CategoryType.bill,
            paysLoan: 987654,
          ),
        ],
      ),
    ], today: today);
    expect(await db.preference('${BudgetKeys.loanPrefix}987654'), isNull);
  });

  test('the walk’s Assign step: more assigned than there is is said as '
      'short, not as waiting for pay (#475)', () async {
    final food = await db.createCategory('Food');
    await db.setCategoryPlan(
      food,
      CategoryPlan(
        categoryId: food,
        kind: PlanKind.each,
        amount: 10000000,
        start: DateTime(2026, 10),
      ),
    );
    await db.setBudgetAmount(
      food,
      DateTime(2026, 10),
      DateTime(2026, 10, 31),
      5000000,
    );
    await db.setPreference(WalkKeys.started, '2026-10-07');
    for (final s in [WalkStep.bills, WalkStep.dayToDay]) {
      await db.setPreference(WalkKeys.passed(s), 'yes');
    }
    final walk = (await again()).walk!;
    expect(walk.step, WalkStep.assign);
    expect(walk.short, isTrue);
  });
}
