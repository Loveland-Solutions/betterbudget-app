// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.
import 'dart:convert';
import 'dart:io';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/folder_io.dart';
import 'package:betterbudget/data/keys.dart';
import 'package:betterbudget/data/ledger_file.dart';
import 'package:betterbudget/data/phone_inbox.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/ledger.dart'
    show AccountType, CategoryPlan, LedgerData, PlanKind, RowKind;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart' show PayRule;
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/readiness.dart' show ReadyKeys, isGoal;
import 'package:betterbudget/domain/sync.dart' show MadeHow;
import 'package:betterbudget/ui/language.dart';
import 'package:betterbudget/ui/ledger_screen.dart' show phonePlanNotes;
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  group('entries reach the computer', () {
    final today = DateTime(2026, 9, 16, 9, 30);

    PhoneEntry entry(String id, String category, String account, int amount) =>
        PhoneEntry(
          id: id,
          categoryId: category,
          accountId: account,
          payee: 'Nomin',
          amountMinor: amount,
          date: DateTime(2026, 9, 15),
          madeAt: today,
        );

    test('a phone’s file opens with the ledger’s key and no other', () {
      final dir = phoneDir();
      final key = deriveDataKey(RecoveryKey.generate());
      final file = File('${dir.path}/${phoneInboxName('ab12')}');
      writePhoneInbox(
        file,
        key,
        PhoneInbox(
          device: 'ab12',
          entries: [entry('e1', '7', '3', -1250000)],
          categories: const [
            PhoneCategory(
              id: 'new-1',
              name: 'Coffee',
              leftMinor: 0,
              madeHere: true,
            ),
          ],
        ),
      );
      expect(isPhoneInboxName('Phone ab12.betterbudget-phone'), isTrue);
      expect(isPhoneInboxName(ledgerFileName), isFalse);
      // Nothing about the money is in the clear.
      expect(
        String.fromCharCodes(file.readAsBytesSync()),
        isNot(contains('Nomin')),
      );
      final back = readPhoneInbox(file, key);
      expect(back.device, 'ab12');
      expect(back.entries.single.amountMinor, -1250000);
      expect(back.entries.single.date, DateTime(2026, 9, 15));
      expect(back.categories.single.name, 'Coffee');
      expect(back.categories.single.madeHere, isTrue);
      expect(
        () => readPhoneInbox(file, deriveDataKey(RecoveryKey.generate())),
        throwsA(anything),
      );
    });

    test('a split travels with its lines; an older file has none', () {
      final dir = phoneDir();
      final file = File('${dir.path}/${phoneInboxName('ab12')}');
      final split = PhoneEntry(
        id: 's1',
        categoryId: phoneSplitId,
        accountId: '3',
        payee: 'Nomin',
        amountMinor: -13550000,
        date: DateTime(2026, 9, 15),
        madeAt: today,
        lines: const [
          (categoryId: '7', amountMinor: -9800000),
          (categoryId: 'new-1', amountMinor: -3750000),
        ],
      );
      writePhoneInbox(
        file,
        null,
        PhoneInbox(device: 'ab12', entries: [split, entry('e1', '7', '3', -1)]),
      );
      final back = readPhoneInbox(file, null);
      expect(back.entries.first.lines, split.lines);
      expect(back.entries.last.lines, isEmpty);
      // A category made here, then taken in: the line follows it.
      expect(split.withCategory('new-1', '9').lines.last.categoryId, '9');

      // A file written before splits.
      final db = sqlite3.open(file.path);
      db.execute('DROP TABLE entry_lines');
      db.close();
      expect(readPhoneInbox(file, null).entries.first.lines, isEmpty);
    });

    test(
      'a memo written on the phone is kept in its file and goes on the '
      'row taken in, a split\'s too; a file from before has none (#386)',
      () async {
        final dir = phoneDir();
        final file = File('${dir.path}/${phoneInboxName('ab12')}');
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await seedDemoIfEmpty(db, today);
        final data = await db.loadLedger();
        int id(String name) =>
            data.accounts.values.singleWhere((a) => a.name == name).id;
        final checking = '${id('TDB Checking')}';
        final fuel = PhoneEntry(
          id: 'm1',
          categoryId: '${id('Groceries')}',
          accountId: checking,
          payee: 'Nomin',
          amountMinor: -4800000,
          date: today,
          madeAt: today,
          memo: 'АИ-92',
        );
        final split = PhoneEntry(
          id: 'm2',
          categoryId: phoneSplitId,
          accountId: checking,
          payee: 'Nomin',
          amountMinor: -3000000,
          date: today,
          madeAt: today,
          memo: 'QPay',
          lines: [
            (categoryId: '${id('Groceries')}', amountMinor: -2000000),
            (categoryId: '${id('Dining out')}', amountMinor: -1000000),
          ],
        );
        final plain = entry('m3', '${id('Groceries')}', checking, -1000);
        // Cash from an ATM: a transfer to the wallet.
        final atm = PhoneEntry(
          id: 'm4',
          categoryId: '${id('Cash wallet')}',
          accountId: checking,
          payee: '',
          amountMinor: -10000000,
          date: today,
          madeAt: today,
          memo: 'ATM',
        );
        writePhoneInbox(
          file,
          null,
          PhoneInbox(device: 'ab12', entries: [fuel, split, plain, atm]),
        );
        final back = readPhoneInbox(file, null);
        expect(
          [for (final e in back.entries) e.memo],
          ['АИ-92', 'QPay', null, 'ATM'],
        );
        // A memo changed is a change to write.
        final other = PhoneEntry(
          id: 'm1',
          categoryId: fuel.categoryId,
          accountId: checking,
          payee: 'Nomin',
          amountMinor: -4800000,
          date: today,
          madeAt: today,
          memo: 'АИ-95',
        );
        expect(
          phoneInboxSaying(PhoneInbox(device: 'ab12', entries: [fuel])),
          isNot(phoneInboxSaying(PhoneInbox(device: 'ab12', entries: [other]))),
        );

        final take = (await db.takePhoneEntries([back], today: today))!;
        expect(take.transactionIds, hasLength(4));
        final memos = {
          for (final t in (await db.loadLedger()).txns)
            if (take.transactionIds.contains(t.id)) t.id: t.memo,
        };
        expect(memos.values.toSet(), {'QPay', 'АИ-92', null, 'ATM'});
        // Opened again from the phone's own ledger, it has its memo.
        final own = ownEntriesOf(
          await db.loadLedger(),
          take.transactionIds.toSet(),
          'ab12',
        );
        expect({for (final e in own) e.memo}, {'АИ-92', 'QPay', null, 'ATM'});

        // A file written before memos.
        final old = sqlite3.open(file.path);
        old.execute('DROP TABLE entry_memos');
        old.close();
        expect(readPhoneInbox(file, null).entries.first.memo, isNull);
      },
    );

    test('money in filed under a pay on the phone is that pay\'s paycheck: '
        'its payday no longer expected; undo and redo (#187)', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      final checking = data.accounts.values
          .singleWhere((a) => a.name == 'TDB Checking')
          .id;
      await db.savePaySchedule(
        accountId: checking,
        amount: 210000000,
        rule: PayRule.monthly,
        day1: 25,
        name: 'Loveland Solutions',
        today: today,
      );
      data = await db.loadLedger();
      final pay = data.paySchedules.single;
      // The phone offers it by name, into the account it goes into.
      final snapshot = snapshotOf(data, madeAt: today, today: today);
      expect(snapshot.pays.single.id, phonePayId(pay.id));
      expect(snapshot.pays.single.name, 'Loveland Solutions');
      expect(snapshot.pays.single.accountId, '$checking');
      Future<List<DateTime>> coming() async => [
        for (final r in (await db.loadLedger()).registerFor(checking).scheduled)
          if (r.payScheduleId == pay.id) r.date,
      ];
      expect(await coming(), [DateTime(2026, 9, 25)]);

      final take = (await db.takePhoneEntries([
        PhoneInbox(
          device: 'ab12',
          entries: [
            entry('p1', phonePayId(pay.id), '$checking', 205000000),
            // A pay stopped on the computer meanwhile: it comes in as
            // Income all the same.
            entry('p2', phonePayId(999999), '$checking', 5000000),
            // Money out can't be a paycheck: left with the phone.
            entry('p3', phonePayId(pay.id), '$checking', -5000000),
          ],
        ),
      ], today: today))!;
      expect(take.transactionIds, hasLength(2));
      expect(take.paychecks, hasLength(1));
      data = await db.loadLedger();
      row(int id) =>
          data.registerFor(checking).posted.singleWhere((r) => r.txnId == id);
      final paycheck = row(take.transactionIds.first);
      expect(paycheck.categoryLabel, 'Income');
      expect(paycheck.payScheduleId, pay.id);
      expect(paycheck.madeHow, MadeHow.phone);
      final other = row(take.transactionIds.last);
      expect(other.categoryLabel, 'Income');
      expect(other.payScheduleId, isNull);
      // 09.25's pay came early; the next is 10.23 (10.25 is a Sunday).
      expect(await coming(), [DateTime(2026, 10, 23)]);

      await db.undoPhoneTake(take);
      expect(await coming(), [DateTime(2026, 9, 25)]);
      await db.redoPhoneTake(take);
      data = await db.loadLedger();
      expect(row(take.transactionIds.first).payScheduleId, pay.id);
      expect(await coming(), [DateTime(2026, 10, 23)]);
    });

    test('the answer to "expected paycheck, or extra money?" is in the '
        'phone\'s file', () {
      final file = File('${phoneDir().path}/${phoneInboxName('ab12')}');
      PhoneEntry income(String id, {DateTime? payday, String? extra}) =>
          PhoneEntry(
            id: id,
            categoryId: payday == null ? phoneIncomeId : phonePayId(4),
            accountId: '3',
            payee: 'Altan Gadas',
            amountMinor: 1000000,
            date: DateTime(2026, 9, 15),
            madeAt: today,
            payday: payday,
            extra: extra,
          );
      writePhoneInbox(
        file,
        null,
        PhoneInbox(
          device: 'ab12',
          entries: [
            income('p1', payday: DateTime(2026, 9, 25)),
            income('p2', extra: '4'),
            income('p3'),
          ],
        ),
      );
      final [paycheck, bonus, unsaid] = readPhoneInbox(file, null).entries;
      expect((paycheck.payday, paycheck.extra), (DateTime(2026, 9, 25), null));
      expect((bonus.payday, bonus.extra), (null, '4'));
      expect((unsaid.payday, unsaid.extra), (null, null));
    });

    test('a split on the phone is one split row on the computer', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      int id(String name) =>
          data.accounts.values.singleWhere((a) => a.name == name).id;
      final checking = id('TDB Checking');
      final groceries = id('Groceries');
      PhoneEntry split(String key, List<PhoneSplitLine> lines) => PhoneEntry(
        id: key,
        categoryId: phoneSplitId,
        accountId: '$checking',
        payee: 'Nomin',
        amountMinor: lines.fold(0, (s, l) => s + l.amountMinor),
        date: DateTime(2026, 9, 15),
        madeAt: today,
        lines: lines,
      );
      final inbox = PhoneInbox(
        device: 'ab12',
        entries: [
          split('s1', [
            (categoryId: '$groceries', amountMinor: -9800000),
            (categoryId: 'new-1', amountMinor: -3750000),
          ]),
          // A category deleted on the computer meanwhile: that share comes
          // in as Not categorized (owner, 2026-10-17).
          split('s2', [
            (categoryId: '$groceries', amountMinor: -100),
            (categoryId: '999999', amountMinor: -100),
          ]),
          // Lines that don't add up to the amount: left with the phone.
          PhoneEntry(
            id: 's3',
            categoryId: phoneSplitId,
            accountId: '$checking',
            payee: 'Nomin',
            amountMinor: -500,
            date: DateTime(2026, 9, 15),
            madeAt: today,
            lines: [(categoryId: '$groceries', amountMinor: -400)],
          ),
          // Filed under the split word with no lines (all an older phone
          // file could say): never filed somewhere wrong.
          PhoneEntry(
            id: 's4',
            categoryId: phoneSplitId,
            accountId: '$checking',
            payee: 'Nomin',
            amountMinor: -500,
            date: DateTime(2026, 9, 15),
            madeAt: today,
          ),
        ],
        categories: const [
          PhoneCategory(
            id: 'new-1',
            name: 'Shoes',
            leftMinor: 0,
            madeHere: true,
          ),
        ],
      );
      final before = data.balanceOf(checking);
      final take = (await db.takePhoneEntries([inbox], today: today))!;
      expect(take.transactionIds, hasLength(2));
      data = await db.loadLedger();
      expect(data.balanceOf(checking), before - 13550000 - 200);
      final row = data
          .registerFor(checking)
          .posted
          .singleWhere((r) => r.txnId == take.transactionIds.first);
      final gone = data
          .registerFor(checking)
          .posted
          .singleWhere((r) => r.txnId == take.transactionIds.last);
      expect(
        gone.splitLines.map((l) => (l.name, l.amount)),
        unorderedEquals([('Groceries', -100), ('Not categorized', -100)]),
      );
      expect(row.kind, RowKind.split);
      expect(row.madeHow, MadeHow.phone);
      expect(row.splitLines.map((l) => (l.name, l.amount)), [
        ('Groceries', -9800000),
        ('Shoes', -3750000),
      ]);
      expect(
        snapshotOf(data, today: today, madeAt: today).taken['ab12']!.entries,
        {'s1', 's2'},
      );

      // Undo takes the split row and the category it made; redo brings
      // both back.
      await db.undoPhoneTake(take);
      data = await db.loadLedger();
      expect(data.balanceOf(checking), before);
      expect(data.categories.any((c) => c.name == 'Shoes'), isFalse);
      await db.redoPhoneTake(take);
      data = await db.loadLedger();
      expect(data.balanceOf(checking), before - 13550000 - 200);
    });

    test('a category made on the phone carries its plan and accounts; an '
        'older file or plan it can\'t read leaves the category bare', () {
      final dir = phoneDir();
      final file = File('${dir.path}/${phoneInboxName('ab12')}');
      final plan = CategoryPlan(
        categoryId: 0,
        kind: PlanKind.byDate,
        amount: 4500000,
        start: DateTime(2026, 9, 16),
        due: DateTime(2026, 10, 15),
        everyMonths: 1,
        endCount: 12,
        weekdays: const [1, 3],
        onDates: const [(4, 15), (10, 15)],
        monthDays: const [1, 15],
        paidFrom: 3,
      );
      writePhoneInbox(
        file,
        null,
        PhoneInbox(
          device: 'ab12',
          categories: [
            PhoneCategory(
              id: 'new-1',
              name: 'Mobicom',
              leftMinor: 0,
              madeHere: true,
              plan: plan,
              off: const {'4'},
            ),
          ],
        ),
      );
      final back = readPhoneInbox(file, null).categories.single;
      expect(back.off, {'4'});
      // A bill keeps its date on the phone across a restart.
      expect(back.due, DateTime(2026, 10, 15));
      final p = back.plan!;
      expect(p.kind, PlanKind.byDate);
      expect(p.amount, 4500000);
      expect(p.start, DateTime(2026, 9, 16));
      expect(p.due, DateTime(2026, 10, 15));
      expect(p.everyMonths, 1);
      expect(p.endCount, 12);
      expect(p.weekdays, [1, 3]);
      expect(p.onDates, [(4, 15), (10, 15)]);
      expect(p.monthDays, [1, 15]);
      expect(p.paidFrom, 3);
      expect(p.rollover, isTrue);
      expect(p.spentEach, isTrue);

      // Whether the money is spent within its period goes over and comes
      // back (#404), and a phone from before 0.82.0 says nothing, which
      // reads as spent each period — the answer nearly every category has.
      final built = CategoryPlan(
        categoryId: 0,
        kind: PlanKind.each,
        amount: 2000000,
        start: DateTime(2026, 9, 16),
        spentEach: false,
      );
      expect(planFromJson(jsonEncode(planToJson(built)))!.spentEach, isFalse);
      final older = planToJson(built)..remove('spentEach');
      expect(planFromJson(jsonEncode(older))!.spentEach, isTrue);

      // A plan with no days says nothing of them, so one saved before there
      // were any reads the same.
      expect(
        planToJson(
          CategoryPlan(
            categoryId: 0,
            kind: PlanKind.byDate,
            amount: 4500000,
            start: DateTime(2026, 9, 16),
            due: DateTime(2026, 10, 15),
          ),
        ).containsKey('monthDays'),
        isFalse,
      );
      // Days the form couldn't have saved aren't a plan.
      for (final days in [
        <int>[],
        [15, 1],
        [1, 1],
        [1, 15, 20],
        [0, 15],
        [15, 32],
      ]) {
        final j = planToJson(plan)..['monthDays'] = days;
        expect(planFromJson(jsonEncode(j)), isNull, reason: '$days');
      }

      // A plan this computer can't read: the category still comes.
      var db = sqlite3.open(file.path);
      db.execute("UPDATE category_plans SET plan = '{\"kind\": \"later\"}'");
      db.close();
      expect(readPhoneInbox(file, null).categories.single.plan, isNull);
      // A file from before plans.
      db = sqlite3.open(file.path);
      db.execute('DROP TABLE category_plans');
      db.execute('DROP TABLE category_off');
      db.close();
      final old = readPhoneInbox(file, null).categories.single;
      expect(old.name, 'Mobicom');
      expect(old.plan, isNull);
      expect(old.off, isEmpty);
    });

    test('a Goal and a Fund made on the phone come in as that type, and a '
        'file from before types reads as it did (#429)', () async {
      final dir = phoneDir();
      final file = File('${dir.path}/${phoneInboxName('ab12')}');
      final christmas = PhoneCategory(
        id: 'new-1',
        name: 'Christmas',
        leftMinor: 0,
        madeHere: true,
        type: CategoryType.goal,
        plan: CategoryPlan(
          categoryId: 0,
          kind: PlanKind.byDate,
          amount: 700000000,
          start: today,
          due: DateTime(2026, 11, 1),
          everyMonths: 12,
        ),
      );
      const repairs = PhoneCategory(
        id: 'new-2',
        name: 'Car repairs',
        leftMinor: 0,
        madeHere: true,
        type: CategoryType.fund,
      );
      writePhoneInbox(
        file,
        null,
        PhoneInbox(device: 'ab12', categories: [christmas, repairs]),
      );
      final back = readPhoneInbox(file, null).categories;
      expect(back.map((c) => c.type), [CategoryType.goal, CategoryType.fund]);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      final take = (await db.takePhoneEntries([
        PhoneInbox(device: 'ab12', categories: back),
      ], today: today))!;
      var data = await db.loadLedger();
      int id(String name) =>
          data.accounts.values.singleWhere((a) => a.name == name).id;
      expect(isGoal(data, id('Christmas')), isTrue);
      expect(data.plans[id('Car repairs')], isNull);
      expect(data.prefs[BudgetKeys.fund(id('Car repairs'))], 'yes');
      expect(data.prefs[ReadyKeys.goal(id('Christmas'))], 'yes');
      // Undone, the categories go; redone, they're that type again.
      await db.undoPhoneTake(take);
      await db.redoPhoneTake(take);
      data = await db.loadLedger();
      expect(isGoal(data, id('Christmas')), isTrue);

      // From a phone before 0.89.0: no type, and a waiting category's
      // print is what it was, so it isn't taken for changed.
      final old = sqlite3.open(file.path);
      old.execute('DROP TABLE category_types');
      old.close();
      expect(readPhoneInbox(file, null).categories.map((c) => c.type), [
        null,
        null,
      ]);
      const bare = PhoneCategory(
        id: 'new-2',
        name: 'Car repairs',
        leftMinor: 0,
        madeHere: true,
      );
      expect(
        (jsonDecode(phoneCategoryPrint(bare)) as Map).keys,
        isNot(contains('type')),
      );
    });

    test('a phone\'s bill for a category the computer has keeps the '
        'computer\'s Paid from, the bill with it (#180)', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      int id(String name) =>
          data.accounts.values.singleWhere((a) => a.name == name).id;
      final checking = id('TDB Checking'), cash = id('Cash wallet');
      final utilities = id('Utilities');
      expect(data.paidFrom[utilities], checking);
      expect(data.plans[utilities], isNull);
      await db.takePhoneEntries([
        PhoneInbox(
          device: 'ab12',
          categories: [
            PhoneCategory(
              id: 'new-1',
              name: 'Utilities',
              leftMinor: 0,
              madeHere: true,
              paidFromId: '$cash',
              plan: CategoryPlan(
                categoryId: 0,
                kind: PlanKind.byDate,
                amount: 9000000,
                start: today,
                due: DateTime(2026, 10, 20),
                everyMonths: 1,
                paidFrom: cash,
              ),
            ),
          ],
        ),
      ], today: today);
      data = await db.loadLedger();
      expect(data.plans[utilities]!.kind, PlanKind.byDate);
      expect(data.paidFrom[utilities], checking);
      expect(data.plans[utilities]!.paidFrom, checking);
    });

    test('the computer gives a phone\'s category its plan and Paid from, '
        'and undo takes the category and its bill', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      int id(String name) =>
          data.accounts.values.singleWhere((a) => a.name == name).id;
      final checking = id('TDB Checking');
      final savings = id('Khan Savings');
      PhoneCategory made(String key, String name, CategoryPlan plan) =>
          PhoneCategory(
            id: key,
            name: name,
            leftMinor: 0,
            madeHere: true,
            plan: plan,
            off: {'$savings', '999999'},
          );
      final inbox = PhoneInbox(
        device: 'ab12',
        categories: [
          made(
            'new-1',
            'Mobicom',
            CategoryPlan(
              categoryId: 0,
              kind: PlanKind.byDate,
              amount: 4500000,
              start: today,
              due: DateTime(2026, 10, 15),
              everyMonths: 1,
              paidFrom: checking,
            ),
          ),
          // On a pay deleted on the computer since: made, without it.
          made(
            'new-2',
            'Bonus fund',
            CategoryPlan(
              categoryId: 0,
              kind: PlanKind.each,
              amount: 100000,
              start: today,
              payScheduleId: 999999,
            ),
          ),
          // Once only, its day gone by before the computer took it in.
          made(
            'new-3',
            'Car tax',
            CategoryPlan(
              categoryId: 0,
              kind: PlanKind.byDate,
              amount: 12000000,
              start: DateTime(2026, 9, 1),
              due: DateTime(2026, 9, 10),
            ),
          ),
        ],
      );
      final take = (await db.takePhoneEntries([inbox], today: today))!;
      data = await db.loadLedger();
      // The computer's popup says each bill, and what came without one
      // (#244).
      expect(
        phonePlanNotes(lookupWords(const Locale('en')), take, data, today),
        [
          'Bonus fund came in without its amount of ₮1,000: the payday it '
              'was set on was deleted on this computer',
          'Mobicom · ₮45,000 due 10.15',
          'Car tax · ₮120,000 due 09.10, already passed',
        ],
      );
      // Read again unchanged: nothing more to say.
      expect(await db.takePhoneEntries([inbox], today: today), isNull);
      final mobicom = id('Mobicom');
      final plan = data.plans[mobicom]!;
      expect(plan.kind, PlanKind.byDate);
      expect(plan.amount, 4500000);
      expect(plan.everyMonths, 1);
      expect(plan.paidFrom, checking);
      // The one account it left checked is its Paid from.
      expect(data.paidFrom[mobicom], checking);
      // Its bill is scheduled in TDB Checking, as the computer's would be.
      bool billed(LedgerData d) => d.txns.any(
        (t) => t.scheduled && t.entries.any((e) => e.accountId == mobicom),
      );
      expect(billed(data), isTrue);
      expect(data.plans[id('Bonus fund')], isNull);

      await db.undoPhoneTake(take);
      data = await db.loadLedger();
      expect(data.categories.any((c) => c.name == 'Mobicom'), isFalse);
      expect(billed(data), isFalse);
      await db.redoPhoneTake(take);
      data = await db.loadLedger();
      expect(data.plans[id('Mobicom')]!.amount, 4500000);
      expect(billed(data), isTrue);
    });

    test('a name the computer has already: one with no plan takes the '
        'phone\'s bill (an archived one comes back), one with a plan keeps '
        'its own', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      final internet = await db.createCategory('Internet');
      await db.setArchived(internet, true);
      final rent = await db.createCategory('Gym');
      final own = CategoryPlan(
        categoryId: rent,
        kind: PlanKind.each,
        amount: 7000000,
        start: today,
      );
      await db.setCategoryPlan(rent, own);
      CategoryPlan bill(int amount) => CategoryPlan(
        categoryId: 0,
        kind: PlanKind.byDate,
        amount: amount,
        start: today,
        due: DateTime(2026, 10, 20),
        everyMonths: 1,
      );
      final inbox = PhoneInbox(
        device: 'ab12',
        categories: [
          PhoneCategory(
            id: 'new-1',
            name: 'internet',
            leftMinor: 0,
            madeHere: true,
            plan: bill(6000000),
          ),
          PhoneCategory(
            id: 'new-2',
            name: 'Gym',
            leftMinor: 0,
            madeHere: true,
            plan: bill(100),
          ),
        ],
      );
      final take = (await db.takePhoneEntries([inbox], today: today))!;
      var data = await db.loadLedger();
      expect(
        phonePlanNotes(lookupWords(const Locale('en')), take, data, today),
        [
          'Gym was here already, so the phone’s ₮1 payment for it wasn’t used',
          'Internet · ₮60,000 due 10.20',
        ],
      );
      expect(data.accounts[internet]!.archived, isFalse);
      expect(data.plans[internet]!.amount, 6000000);
      expect(data.plans[rent]!.amount, 7000000);

      await db.undoPhoneTake(take);
      data = await db.loadLedger();
      expect(data.accounts[internet]!.archived, isTrue);
      expect(data.plans[internet], isNull);
      expect(data.plans[rent]!.amount, 7000000);
      await db.redoPhoneTake(take);
      data = await db.loadLedger();
      expect(data.accounts[internet]!.archived, isFalse);
      expect(data.plans[internet]!.amount, 6000000);
    });

    test('a category the phone changes after the computer took it in is '
        'said once, and the ledger\'s plan stays (#243)', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      PhoneInbox inbox(int amount) => PhoneInbox(
        device: 'ab12',
        categories: [
          PhoneCategory(
            id: 'new-1',
            name: 'Mobicom',
            leftMinor: 0,
            madeHere: true,
            plan: CategoryPlan(
              categoryId: 0,
              kind: PlanKind.byDate,
              amount: amount,
              start: today,
              due: DateTime(2026, 10, 15),
              everyMonths: 1,
            ),
          ),
        ],
      );
      await db.takePhoneEntries([inbox(45000000)], today: today);
      // Fixed on the phone before it heard the computer had it.
      final late = (await db.takePhoneEntries([inbox(4500000)], today: today))!;
      final data = await db.loadLedger();
      final mobicom = data.categories.singleWhere((c) => c.name == 'Mobicom');
      expect(data.plans[mobicom.id]!.amount, 45000000);
      expect(late.transactionIds, isEmpty);
      expect(late.plans, isEmpty);
      expect(
        phonePlanNotes(lookupWords(const Locale('en')), late, data, today),
        [
          'Mobicom was changed on the phone after it came in, to ₮45,000 '
              'due 10.15; this computer’s stays as it was',
        ],
      );
      expect(await db.takePhoneEntries([inbox(4500000)], today: today), isNull);
    });

    test('a bill\'s next date, or that it has passed', () {
      CategoryPlan plan({
        DateTime? due,
        int? everyMonths,
        int? endCount,
        DateTime? endDate,
      }) => CategoryPlan(
        categoryId: 1,
        kind: PlanKind.byDate,
        amount: 100,
        start: DateTime(2026, 8, 1),
        due: due,
        everyMonths: everyMonths,
        endCount: endCount,
        endDate: endDate,
      );
      final day = DateTime(2026, 9, 16);
      expect(Budget.nextDue(plan(due: DateTime(2026, 9, 20)), day), (
        date: DateTime(2026, 9, 20),
        passed: false,
      ));
      expect(Budget.nextDue(plan(due: DateTime(2026, 9, 10)), day), (
        date: DateTime(2026, 9, 10),
        passed: true,
      ));
      expect(
        Budget.nextDue(plan(due: DateTime(2026, 8, 15), everyMonths: 1), day),
        (date: DateTime(2026, 10, 15), passed: false),
      );
      // Its two bills are both behind it.
      expect(
        Budget.nextDue(
          plan(due: DateTime(2026, 8, 1), everyMonths: 1, endCount: 2),
          day,
        ),
        (date: DateTime(2026, 9, 1), passed: true),
      );
      // An end typed before the first bill, still ahead: not passed.
      expect(
        Budget.nextDue(
          plan(
            due: DateTime(2026, 11, 20),
            everyMonths: 1,
            endDate: DateTime(2026, 11, 10),
          ),
          day,
        ),
        (date: DateTime(2026, 11, 10), passed: false),
      );
    });

    test(
      'a return on the same receipt comes in as a line the other way',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await seedDemoIfEmpty(db, today);
        var data = await db.loadLedger();
        int id(String name) =>
            data.accounts.values.singleWhere((a) => a.name == name).id;
        final checking = id('TDB Checking');
        final groceries = id('Groceries'), clothing = id('Clothing');
        PhoneEntry receipt(String key, List<PhoneSplitLine> lines) =>
            PhoneEntry(
              id: key,
              categoryId: phoneSplitId,
              accountId: '$checking',
              payee: 'Nomin',
              amountMinor: lines.fold(0, (s, l) => s + l.amountMinor),
              date: DateTime(2026, 9, 16),
              madeAt: today,
              lines: lines,
            );
        final inbox = PhoneInbox(
          device: 'ab12',
          entries: [
            // A ₮37,500 shirt returned, ₮50,000 of groceries bought.
            receipt('r1', [
              (categoryId: '$groceries', amountMinor: -5000000),
              (categoryId: '$clothing', amountMinor: 3750000),
            ]),
            // Returned more than was bought: money in.
            receipt('r2', [
              (categoryId: '$groceries', amountMinor: -1000000),
              (categoryId: '$clothing', amountMinor: 3000000),
            ]),
          ],
        );
        final before = data.balanceOf(checking);
        final take = (await db.takePhoneEntries([inbox], today: today))!;
        expect(take.transactionIds, hasLength(2));
        data = await db.loadLedger();
        expect(data.balanceOf(checking), before - 1250000 + 2000000);
        final rows = data.registerFor(checking).posted;
        final first = rows.singleWhere(
          (r) => r.txnId == take.transactionIds[0],
        );
        expect(first.kind, RowKind.split);
        expect(
          first.splitLines.map((l) => (l.name, l.amount)),
          unorderedEquals([('Groceries', -5000000), ('Clothing', 3750000)]),
        );
        final second = rows.singleWhere(
          (r) => r.txnId == take.transactionIds[1],
        );
        expect(
          second.splitLines.map((l) => (l.name, l.amount)),
          unorderedEquals([('Groceries', -1000000), ('Clothing', 3000000)]),
        );
      },
    );

    test('a transfer on the phone is a transfer on the computer', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      int id(String name) =>
          data.accounts.values.singleWhere((a) => a.name == name).id;
      final checking = id('TDB Checking'), cash = id('Cash wallet');
      final visa = id('Golomt Visa');
      final dollars = await db.createAccount(
        name: 'Dollars',
        type: AccountType.asset,
        currency: Currency.usd,
      );
      final was = (
        checking: data.balanceOf(checking),
        cash: data.balanceOf(cash),
        visa: data.balanceOf(visa),
      );
      final rows = data.txns.length;

      // The phone's own sums, before the computer has seen anything.
      final snapshot = snapshotOf(data, today: today, madeAt: today);
      PhoneAccount phone(int id) =>
          snapshot.accounts.singleWhere((a) => a.id == '$id');
      final atm = entry('t1', '$cash', '$checking', -10000000);
      final card = entry('t2', '$visa', '$checking', -20000000);
      expect(snapshot.transferTo(atm)!.name, 'Cash wallet');
      expect(
        snapshot.transferTo(entry('e', '${id('Groceries')}', '$checking', -1)),
        isNull,
      );
      expect(
        snapshot.transferTargets(phone(checking)).map((a) => a.name),
        isNot(contains('TDB Checking')),
      );
      expect(
        balanceNow(phone(checking), [atm, card]),
        phone(checking).balanceMinor - 30000000,
      );
      expect(
        balanceNow(phone(cash), [atm, card]),
        phone(cash).balanceMinor + 10000000,
      );
      // A card paid: what is owed goes down.
      expect(
        balanceNow(phone(visa), [atm, card]),
        phone(visa).balanceMinor - 20000000,
      );

      // Cash wallet was put away on the computer since the phone looked:
      // the transfer still comes in, and the account comes back.
      await db.setArchived(cash, true);
      final inbox = PhoneInbox(
        device: 'ab12',
        entries: [
          atm,
          card,
          // To itself, to another currency, or the wrong way round: left
          // with the phone.
          entry('t3', '$checking', '$checking', -500),
          entry('t4', '$dollars', '$checking', -500),
          entry('t5', '$cash', '$checking', 500),
        ],
      );
      final take = (await db.takePhoneEntries([inbox], today: today))!;
      expect(take.transactionIds, hasLength(2));
      data = await db.loadLedger();
      expect(data.txns.length, rows + 2);
      expect(data.balanceOf(checking), was.checking - 30000000);
      expect(data.balanceOf(cash), was.cash + 10000000);
      expect(data.balanceOf(visa), was.visa + 20000000);
      final row = data
          .registerFor(checking)
          .posted
          .singleWhere((r) => r.txnId == take.transactionIds.first);
      expect(data.accounts[cash]!.archived, isFalse);
      expect(row.kind, RowKind.transfer);
      expect(row.payee, 'Cash wallet');
      expect(row.amount, -10000000);
      expect(
        snapshotOf(data, today: today, madeAt: today).taken['ab12']!.entries,
        {'t1', 't2'},
      );

      await db.undoPhoneTake(take);
      data = await db.loadLedger();
      expect(data.balanceOf(checking), was.checking);
      expect(data.balanceOf(cash), was.cash);
      expect(data.balanceOf(visa), was.visa);
      expect(data.accounts[cash]!.archived, isTrue);
      await db.redoPhoneTake(take);
      data = await db.loadLedger();
      expect(data.balanceOf(cash), was.cash + 10000000);
      expect(data.accounts[cash]!.archived, isFalse);
    });

    test('the computer takes each entry in once, with one undo, and the '
        'phone lets go of them', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      int id(String name) =>
          data.accounts.values.singleWhere((a) => a.name == name).id;
      final groceries = id('Groceries'), checking = id('TDB Checking');
      final before = data.balanceOf(checking);
      final rows = data.txns.length;
      final inbox = PhoneInbox(
        device: 'ab12',
        entries: [
          entry('e1', '$groceries', '$checking', -1250000),
          entry('e2', 'new-1', '$checking', -450000),
          // Its account was deleted on the computer: left with the phone.
          entry('e3', '$groceries', '99999', -100),
        ],
        categories: const [
          PhoneCategory(
            id: 'new-1',
            name: 'Coffee',
            leftMinor: 0,
            madeHere: true,
          ),
          // Already a category, whatever its capitals: no second one.
          PhoneCategory(
            id: 'new-2',
            name: ' groceries',
            leftMinor: 0,
            madeHere: true,
          ),
        ],
      );
      final take = (await db.takePhoneEntries([inbox], today: today))!;
      expect(take.transactionIds, hasLength(2));
      expect(take.categoryIds, hasLength(1));
      data = await db.loadLedger();
      expect(data.txns.length, rows + 2);
      expect(data.balanceOf(checking), before - 1700000);
      expect(data.accounts[take.categoryIds.single]!.name, 'Coffee');

      // The same file again brings nothing: nothing comes in twice.
      expect(await db.takePhoneEntries([inbox], today: today), isNull);
      expect((await db.loadLedger()).txns.length, rows + 2);

      // The ledger says what is in, and the phone drops it.
      final snapshot = snapshotOf(data, today: today, madeAt: today);
      expect(snapshot.taken['ab12']!.entries, {'e1', 'e2'});
      expect(snapshot.taken['ab12']!.categories, {
        'new-1': '${take.categoryIds.single}',
        'new-2': '$groceries',
      });
      final store = PhoneStore(
        snapshot,
        device: 'ab12',
        waiting: [...inbox.entries, entry('e4', 'new-1', '$checking', -200)],
        made: inbox.categories,
      );
      expect(store.waiting.map((e) => e.id), ['e3', 'e4']);
      expect(store.made, isEmpty);
      // One typed since, in the category the ledger now has, follows it.
      expect(store.waiting.last.categoryId, '${take.categoryIds.single}');

      // One undo takes the lot out, and they don't come back by themselves.
      await db.undoPhoneTake(take);
      data = await db.loadLedger();
      expect(data.txns.length, rows);
      expect(data.balanceOf(checking), before);
      expect(await db.takePhoneEntries([inbox], today: today), isNull);
      await db.redoPhoneTake(take);
      expect((await db.loadLedger()).balanceOf(checking), before - 1700000);

      // The phone's file no longer holds them; they are still known, so
      // an older copy of the file turning up brings nothing in.
      await db.takePhoneEntries([
        const PhoneInbox(device: 'ab12'),
      ], today: today);
      expect(await db.takePhoneEntries([inbox], today: today), isNull);
      expect((await db.loadLedger()).txns.length, rows + 2);
    });

    test(
      'two copies of one phone’s file, and two phones, each entry once',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await seedDemoIfEmpty(db, today);
        final data = await db.loadLedger();
        int id(String name) =>
            data.accounts.values.singleWhere((a) => a.name == name).id;
        final g = '${id('Groceries')}', c = '${id('TDB Checking')}';
        final rows = data.txns.length;
        // Drive holds a newer and an older file from the same phone.
        final files = [
          PhoneInbox(
            device: 'ab12',
            entries: [entry('a', g, c, -100), entry('b', g, c, -200)],
          ),
          PhoneInbox(device: 'ab12', entries: [entry('a', g, c, -100)]),
          PhoneInbox(device: 'cd34', entries: [entry('a', g, c, -300)]),
          // Money moved to the account it came from is nothing: left out.
          PhoneInbox(device: 'ef56', entries: [entry('x', c, c, -400)]),
        ];
        final take = (await db.takePhoneEntries(files, today: today))!;
        expect(take.transactionIds, hasLength(3));
        for (var look = 0; look < 3; look++) {
          expect(await db.takePhoneEntries(files, today: today), isNull);
        }
        expect((await db.loadLedger()).txns.length, rows + 3);
      },
    );

    test('a category the take made and undo removed is made again for a '
        'later entry', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      final data = await db.loadLedger();
      final c =
          '${data.accounts.values.singleWhere((a) => a.name == 'TDB Checking').id}';
      const coffee = PhoneCategory(
        id: 'new-1',
        name: 'Coffee',
        leftMinor: 0,
        madeHere: true,
      );
      final first = (await db.takePhoneEntries([
        PhoneInbox(
          device: 'ab12',
          entries: [entry('a', 'new-1', c, -100)],
          categories: const [coffee],
        ),
      ], today: today))!;
      await db.undoPhoneTake(first);
      final second = (await db.takePhoneEntries([
        PhoneInbox(
          device: 'ab12',
          entries: [entry('a', 'new-1', c, -100), entry('b', 'new-1', c, -200)],
          categories: const [coffee],
        ),
      ], today: today))!;
      // Only the later entry comes in, in a Coffee that is live again.
      expect(second.transactionIds, hasLength(1));
      expect(second.categoryIds, hasLength(1));
    });

    test('an entry dated after the computer’s today is still spending, not '
        'a scheduled row', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      final data = await db.loadLedger();
      int id(String name) =>
          data.accounts.values.singleWhere((a) => a.name == name).id;
      final take = (await db.takePhoneEntries([
        PhoneInbox(
          device: 'ab12',
          entries: [
            PhoneEntry(
              id: 'late',
              categoryId: '${id('Groceries')}',
              accountId: '${id('TDB Checking')}',
              payee: 'Nomin',
              amountMinor: -500000,
              // The phone's clock is a day ahead.
              date: DateTime(2026, 9, 17),
              madeAt: DateTime(2026, 9, 17, 0, 5),
            ),
          ],
        ),
      ], today: today))!;
      final row = (await db.loadLedger()).txns.singleWhere(
        (t) => t.id == take.transactionIds.single,
      );
      expect(row.scheduled, isFalse);
    });

    test('an entry filed in an archived category brings it back', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      final data = await db.loadLedger();
      int id(String name) =>
          data.accounts.values.singleWhere((a) => a.name == name).id;
      final groceries = id('Groceries');
      await db.setArchived(groceries, true);
      // The phone can't see it, so it makes "Groceries" again.
      final take = (await db.takePhoneEntries([
        PhoneInbox(
          device: 'ab12',
          entries: [entry('a', 'new-1', '${id('TDB Checking')}', -100)],
          categories: const [
            PhoneCategory(
              id: 'new-1',
              name: 'groceries',
              leftMinor: 0,
              madeHere: true,
            ),
          ],
        ),
      ], today: today))!;
      expect(take.categoryIds, isEmpty);
      expect((await db.loadLedger()).accounts[groceries]!.archived, isFalse);
      await db.undoPhoneTake(take);
      expect((await db.loadLedger()).accounts[groceries]!.archived, isTrue);
    });

    test(
      'money in arrives as a refund to its category, or as income',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await seedDemoIfEmpty(db, today);
        var data = await db.loadLedger();
        int id(String name) =>
            data.accounts.values.singleWhere((a) => a.name == name).id;
        Budget budget() => Budget.of(
          data,
          start: DateTime(2026, 9),
          end: DateTime(2026, 9, 30),
          today: today,
        );
        final groceries = id('Groceries'), checking = id('TDB Checking');
        // A budget, so Groceries has something left to put money back in.
        await db.setBudgetAmount(
          groceries,
          DateTime(2026, 9),
          DateTime(2026, 9, 30),
          50000000,
        );
        data = await db.loadLedger();
        final balance = data.balanceOf(checking);
        final left = budget().lines[groceries]!.left;
        expect(left, isNot(0));
        final spent = budget().lines[groceries]!.spent;
        final take = (await db.takePhoneEntries([
          PhoneInbox(
            device: 'ab12',
            entries: [
              entry('refund', '$groceries', '$checking', 1250000),
              entry('pay', phoneIncomeId, '$checking', 5000000),
              // Money out is never income on a phone: left with it.
              entry('odd', phoneIncomeId, '$checking', -100),
            ],
          ),
        ], today: today))!;
        expect(take.transactionIds, hasLength(2));
        data = await db.loadLedger();
        expect(data.balanceOf(checking), balance + 6250000);
        // The refund is back in Groceries, as spending that didn't happen.
        expect(budget().lines[groceries]!.left, left + 1250000);
        expect(budget().lines[groceries]!.spent, spent - 1250000);
        // The other is under the ledger's own Income.
        final pay = data.txns.singleWhere(
          (t) => t.entries.any(
            (e) => e.accountId == data.income!.id && e.amount == -5000000,
          ),
        );
        expect(take.transactionIds, contains(pay.id));
        final snapshot = snapshotOf(data, today: today, madeAt: today);
        expect(snapshot.taken['ab12']!.entries, {'refund', 'pay'});

        await db.undoPhoneTake(take);
        data = await db.loadLedger();
        expect(data.balanceOf(checking), balance);
        expect(budget().lines[groceries]!.left, left);
      },
    );

    test(
      'income from a phone makes Income in a ledger that has none',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final wallet = await db.addAccount(
          name: 'Wallet',
          type: AccountType.asset,
        );
        expect((await db.loadLedger()).income, isNull);
        // An entry for an account that has gone doesn't make it.
        expect(
          await db.takePhoneEntries([
            PhoneInbox(
              device: 'ab12',
              entries: [entry('lost', phoneIncomeId, '99999', 5000000)],
            ),
          ], today: today),
          isNull,
        );
        expect((await db.loadLedger()).income, isNull);

        await db.takePhoneEntries([
          PhoneInbox(
            device: 'ab12',
            entries: [entry('pay', phoneIncomeId, '$wallet', 5000000)],
          ),
        ], today: today);
        final data = await db.loadLedger();
        expect(data.income, isNotNull);
        expect(data.balanceOf(wallet), 5000000);
        expect(data.balanceOf(data.income!.id), -5000000);
      },
    );

    test('a category an older phone made called Income is the ledger’s own '
        'Income, not a second one', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      final checking = data.accounts.values
          .singleWhere((a) => a.name == 'TDB Checking')
          .id;
      final categories = data.accounts.values.where((a) => a.isCategory).length;
      final take = (await db.takePhoneEntries([
        PhoneInbox(
          device: 'ab12',
          entries: [entry('pay', 'new-1', '$checking', 5000000)],
          categories: const [
            PhoneCategory(
              id: 'new-1',
              name: 'income',
              leftMinor: 0,
              madeHere: true,
            ),
          ],
        ),
      ], today: today))!;
      data = await db.loadLedger();
      // No category was made, so the take's undo has none to remove.
      expect(take.categoryIds, isEmpty);
      expect(
        data.accounts.values.where((a) => a.isCategory).length,
        categories,
      );
      final row = data.txns.singleWhere(
        (t) => t.id == take.transactionIds.single,
      );
      expect(row.entries.map((e) => e.accountId), contains(data.income!.id));
      await db.undoPhoneTake(take);
      expect((await db.loadLedger()).income, isNotNull);
    });

    test('the computer finds each phone’s file in the folder', () async {
      final dir = phoneDir();
      for (final device in ['ab12', 'cd34']) {
        writePhoneInbox(
          File('${dir.path}/${phoneInboxName(device)}'),
          null,
          PhoneInbox(
            device: device,
            entries: [entry('e-$device', '1', '2', -5)],
          ),
        );
      }
      // Not a phone's file, and one that is still arriving.
      File('${dir.path}/$ledgerFileName').writeAsBytesSync([1, 2, 3]);
      File('${dir.path}/${phoneInboxName('half')}').writeAsBytesSync([1, 2]);
      final found = await readPhoneInboxes(
        dir,
        null,
        scratch: Directory('${dir.path}/scratch'),
      );
      expect(found.map((i) => i.device).toSet(), {'ab12', 'cd34'});

      // Looked at again: copied only once a file has changed (#864).
      final seen = FolderFiles<PhoneInbox>();
      Future<List<PhoneInbox>> look() => readPhoneInboxes(
        dir,
        null,
        scratch: Directory('${dir.path}/scratch'),
        seen: seen,
      );
      await look();
      expect(seen.copies, 3);
      expect((await look()).map((i) => i.device).toSet(), {'ab12', 'cd34'});
      expect(seen.copies, 3);
      final again = File('${dir.path}/${phoneInboxName('ab12')}');
      writePhoneInbox(
        again,
        null,
        PhoneInbox(
          device: 'ab12',
          entries: [entry('e-1', '1', '2', -5), entry('e-2', '1', '2', -7)],
        ),
      );
      final now = await look();
      expect(now.singleWhere((i) => i.device == 'ab12').entries, hasLength(2));
      expect(seen.copies, 4);
    });
  });
}
