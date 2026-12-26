// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/phone_inbox.dart' show PhoneNotKeptException;
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/combine.dart'
    show Ask, AskKind, AskLine, AskSide, Pick;
import 'package:betterbudget/domain/ledger.dart' show CategoryPlan, PlanKind;
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/sync.dart' show actErase;
import 'package:betterbudget/phone_preview.dart';
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:betterbudget/ui/phone/phone_asking.dart' show PhoneAnswer;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  testWidgets('an entry the phone’s ledger took in at once keeps its toast, '
      'and Undo takes it back out of the ledger (#526 piece 4)', (
    tester,
  ) async {
    final store = await pumpPhone(tester);
    final undone = <PhoneTake>[];
    const take = PhoneTake([1], []);
    store.undoTake = (t) async {
      undone.add(t);
      return store.snapshot;
    };
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    final id = store.waiting.single.id;
    // The ledger took it in: the store lets go of it as the snapshot says.
    store.tookInto([id], take);
    store.snapshot = PhoneSnapshot(
      madeAt: store.snapshot.madeAt,
      accounts: store.snapshot.accounts,
      categories: store.snapshot.categories,
      taken: {
        store.device: PhoneTaken(entries: {id}),
      },
    );
    await tester.pump();
    expect(store.waiting, isEmpty);
    // Reading the ledger again didn't take the toast away.
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(undone, [take]);
    // The form has the entry back, to go on with.
    expect(find.text('−₮8,000'), findsOneWidget);
    expect(find.text('UB Cab'), findsOneWidget);
  });

  test('a second take over an entry already taken leaves the first take its '
      'own entry, and a failing Undo says so by returning false', () async {
    final store = PhoneStore(
      PhoneSnapshot(
        madeAt: DateTime(2026, 11, 20),
        categories: [],
        accounts: [],
      ),
    );
    const first = PhoneTake([1], []);
    const second = PhoneTake([2], []);
    store.tookInto(['a'], first);
    store.tookInto(['a', 'b'], second);
    final undone = <PhoneTake>[];
    store.undoTake = (t) async {
      undone.add(t);
      return store.snapshot;
    };
    expect(await store.takeBack(['a']), isTrue);
    expect(undone, [first]);
    store.undoTake = (_) async => throw StateError('closed');
    expect(await store.takeBack(['b']), isFalse);
  });

  testWidgets('what another computer’s changes brought in is said as the '
      'computer says it, with no Undo', (tester) async {
    final store = await pumpPhone(tester);
    store.news.value = [
      (
        transactions: 4,
        others: 0,
        payee: null,
        from: 'Tom’s MacBook Air',
        act: null,
      ),
    ];
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('brought-in')), findsOneWidget);
    expect(find.textContaining('Tom’s MacBook Air'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('Had before the budget put right as the ledger opened is said '
      'once, with no Undo (#881)', (tester) async {
    final store = await pumpPhone(tester);
    store.corrected.value = [
      (
        currency: Currency.mnt,
        twice: true,
        leftWas: 120000000,
        leftNow: 80000000,
        budget: null,
      ),
    ];
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.text(
        'A mistake in BetterBudget counted ₮400,000 twice. You have ₮800,000 '
        'left to assign, not ₮1,200,000.',
      ),
      findsOneWidget,
    );
    expect(find.text('Undo'), findsNothing);
    expect(store.corrected.value, isEmpty);
  });

  testWidgets('another computer’s erase is said in its own words (#451)', (
    tester,
  ) async {
    final store = await pumpPhone(tester);
    store.news.value = [
      (
        transactions: 40,
        others: 12,
        payee: null,
        from: 'Tom’s MacBook Air',
        act: (act: actErase, undone: false, made: null),
      ),
    ];
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tom’s MacBook Air erased everything'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('what changed here and on a computer both is asked once: this '
      'phone’s kept unless changed, one Save', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const line = AskLine(
      account: 'Groceries',
      amountMinor: 0,
      currency: 'MNT',
      isCategory: true,
    );
    AskSide side(int amount) => AskSide(
      date: '2026-11-12',
      payee: 'Corner shop',
      lines: [
        AskLine(
          account: 'Checking',
          amountMinor: -amount,
          currency: 'MNT',
          isCategory: false,
        ),
        line,
      ],
    );
    const bus = AskLine(
      account: 'Transport',
      amountMinor: 300000,
      currency: 'MNT',
      isCategory: true,
    );
    final asks = [
      Ask(
        id: 'a',
        kind: AskKind.transaction,
        mine: side(1200000),
        theirs: side(1500000),
        neither: side(1000000),
      ),
      Ask(
        id: 'b',
        kind: AskKind.transaction,
        mine: AskSide(date: '2026-11-16', payee: 'Bus pass', lines: [bus]),
        theirs: AskSide(deleted: true, payee: 'Bus pass'),
        neither: AskSide(date: '2026-11-16', payee: 'Bus pass', lines: [bus]),
      ),
    ];
    final store = PhoneStore(previewSnapshot(DateTime(2026, 11, 20)));
    final answers = <PhoneAnswer>[];
    await tester.pumpWidget(
      PhoneApp(
        store: store,
        now: () => phoneNow,
        onAnswer: (a) async {
          answers.add(a);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('phone-asking-line')), findsNothing);
    store.asking.value = (
      asks: asks,
      from: 'Tom’s Mac',
      differ: false,
      apart: false,
      notOnComputer: 0,
      otherChanges: 0,
      mineDigest: null,
      digest: 'd1',
    );
    await tester.pumpAndSettle();
    // Put once, by itself.
    expect(
      find.text('2 things were changed here and on a computer'),
      findsOneWidget,
    );
    expect(find.text('Keeping this phone’s'), findsOneWidget);
    // One computer deleted the other's, so nothing is chosen: asked.
    expect(find.text('Choose one:'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('ask-save')))
          .onPressed,
      isNull,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_asking.png'),
    );
    // The second was deleted on the computer: chosen as that.
    await tester.tap(find.byKey(const ValueKey('ask-b-theirs')));
    await tester.pumpAndSettle();
    expect(find.text('Keeping it deleted (Tom’s Mac’s)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ask-save')));
    await tester.pumpAndSettle();
    expect(answers.single.picks, {'a': Pick.mine, 'b': Pick.theirs});
    // Not now leaves the line, which opens it again.
    store.asking.value = (
      asks: asks,
      from: 'Tom’s Mac',
      differ: false,
      apart: false,
      notOnComputer: 0,
      otherChanges: 0,
      mineDigest: null,
      digest: 'd2',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ask-not-now')));
    await tester.pumpAndSettle();
    expect(answers, hasLength(1));
    await tester.tap(find.byKey(const ValueKey('phone-asking-line')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ask-save')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ask-not-now')));
    await tester.pumpAndSettle();
    // Held differently with nobody having changed them on both (#865): on
    // the line, and on the page.
    store.asking.value = (
      asks: asks,
      from: 'Tom’s Mac',
      differ: true,
      apart: false,
      notOnComputer: 0,
      otherChanges: 0,
      mineDigest: null,
      digest: 'd2',
    );
    await tester.pumpAndSettle();
    const differ = 'Your devices don’t match on 2 purchases';
    expect(find.text(differ), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('phone-asking-line')));
    await tester.pumpAndSettle();
    expect(find.text(differ), findsOneWidget);
  }, tags: 'picture');

  testWidgets('a snack bar from the page underneath doesn’t lie over Save on '
      'the asking page', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AskSide side(String payee) => AskSide(
      date: '2026-11-12',
      payee: payee,
      lines: const [
        AskLine(
          account: 'Checking',
          amountMinor: -1200000,
          currency: 'MNT',
          isCategory: false,
        ),
        AskLine(
          account: 'Groceries',
          amountMinor: 0,
          currency: 'MNT',
          isCategory: true,
        ),
      ],
    );
    final store = PhoneStore(previewSnapshot(DateTime(2026, 11, 20)));
    await tester.pumpWidget(
      PhoneApp(store: store, now: () => phoneNow, onAnswer: (a) async => true),
    );
    await tester.pumpAndSettle();
    // An edit's snack bar is up when the question arrives.
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
        .showSnackBar(
          const SnackBar(
            duration: Duration(minutes: 1),
            content: Text('Corner shop 3 edited'),
          ),
        );
    await tester.pump();
    expect(find.text('Corner shop 3 edited'), findsOneWidget);
    store.asking.value = (
      asks: [
        Ask(
          id: 'a',
          kind: AskKind.transaction,
          mine: side('Corner shop 3'),
          theirs: side('Corner shop 4'),
          neither: side('Corner shop 2'),
        ),
      ],
      from: 'Tom’s Mac',
      differ: false,
      apart: false,
      notOnComputer: 0,
      otherChanges: 0,
      mineDigest: null,
      digest: 'd1',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ask-save')), findsOneWidget);
    expect(find.text('Corner shop 3 edited'), findsNothing);
  });

  testWidgets('two ledgers that can’t be put together say what would be '
      'lost, and Not now loses nothing', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = PhoneStore(previewSnapshot(DateTime(2026, 11, 20)));
    final answers = <PhoneAnswer>[];
    await tester.pumpWidget(
      PhoneApp(
        store: store,
        now: () => phoneNow,
        onAnswer: (a) async {
          answers.add(a);
          return true;
        },
      ),
    );
    store.asking.value = (
      asks: const <Ask>[],
      from: null,
      differ: false,
      apart: true,
      notOnComputer: 3,
      otherChanges: 0,
      mineDigest: null,
      digest: 'd',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('3 entries made on this phone'), findsOneWidget);
    await drawing(tester, 'phone_apart');
    await tester.tap(find.byKey(const ValueKey('apart-keep-folder')));
    await tester.pumpAndSettle();
    expect(answers.single.keepFolder, isTrue);
  });

  testWidgets('a waiting entry opens on the entry screen, and Save puts '
      'the fix in its place', (tester) async {
    final store = await pumpPhone(tester);
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    final first = store.waiting.single;
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('waiting-${first.id}')));
    await tester.pumpAndSettle();

    // Filled in as it was, and saying what Save will do.
    expect(find.text('−₮8,000'), findsOneWidget);
    expect(find.text('UB Cab'), findsOneWidget);
    expect(find.text('Transport'), findsOneWidget);
    expect(find.text('TDB Checking'), findsOneWidget);
    expect(find.text('Changing an entry that’s waiting'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    // The entry on the screen isn't also counted as waiting.
    expect(
      find.text('₮61,500.00 left now · ₮53,500.00 after this'),
      findsOneWidget,
    );
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-<')));
    }
    await typeOnPad(tester, '9500');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // The same entry, so the computer never gets both.
    expect(store.waiting.single.id, first.id);
    expect(store.waiting.single.amountMinor, -950000);
    expect(find.text('Saved · UB Cab −₮9,500.00'), findsOneWidget);
    expect(find.text('Changing an entry that’s waiting'), findsNothing);

    // Undo brings the first back, and the fix to go on with.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.waiting.single.amountMinor, -800000);
    expect(find.text('−₮9,500'), findsOneWidget);
    expect(find.text('Changing an entry that’s waiting'), findsOneWidget);
    // Cancel leaves the waiting entry as it was.
    await tester.tap(find.byKey(const ValueKey('clear')));
    await tester.pumpAndSettle();
    expect(store.waiting.single.amountMinor, -800000);
    expect(find.text('−₮0'), findsOneWidget);
    expect(find.text('Changing an entry that’s waiting'), findsNothing);
  });

  testWidgets('an entry in the phone’s ledger that no computer has applied is '
      'on the same list, and Save puts the fix in its place (#526 piece 4)', (
    tester,
  ) async {
    final store = await pumpPhone(tester);
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    final first = store.waiting.single;
    // The ledger took it in; no computer has applied it yet.
    final row = first.withId('${phoneRowPrefix}7');
    PhoneSnapshot with_(List<PhoneEntry> mine) => PhoneSnapshot(
      madeAt: store.snapshot.madeAt,
      accounts: store.snapshot.accounts,
      categories: store.snapshot.categories,
      taken: {
        store.device: PhoneTaken(entries: {first.id}),
      },
      mine: mine,
    );
    final undone = <PhoneTake>[];
    store.undoTake = (t) async {
      undone.add(t);
      return with_(const []);
    };
    store.snapshot = with_([row]);
    await tester.pump();
    expect(store.waiting, isEmpty);
    expect(store.nothingOnTheWay, isFalse);

    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('waiting-${row.id}')));
    await tester.pumpAndSettle();
    expect(find.text('−₮8,000'), findsOneWidget);
    expect(find.text('Changing an entry that’s waiting'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-<')));
    }
    await typeOnPad(tester, '9500');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // The old row went out of the ledger, the fix is a new entry.
    expect(undone.single.transactionIds, [7]);
    expect(store.waiting.single.amountMinor, -950000);
    expect(store.waiting.single.id, isNot(row.id));
    expect(find.text('Saved · UB Cab −₮9,500.00'), findsOneWidget);

    // Undo takes the fix out and brings the first back as an entry.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.waiting.single.amountMinor, -800000);
    expect(find.text('−₮9,500'), findsOneWidget);
  });

  testWidgets('correcting a reconciled entry says why it stays, with what was '
      'typed still there (#298)', (tester) async {
    final store = await pumpPhone(tester);
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    final first = store.waiting.single;
    final row = first.withId('${phoneRowPrefix}7');
    store
      ..takeLocked = ((t) async => t.transactionIds.single == 7)
      ..undoTake = ((_) async => fail('it is locked'))
      ..snapshot = PhoneSnapshot(
        madeAt: store.snapshot.madeAt,
        accounts: store.snapshot.accounts,
        categories: store.snapshot.categories,
        taken: {
          store.device: PhoneTaken(entries: {first.id}),
        },
        mine: [row],
      );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('waiting-${row.id}')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-<')));
    }
    await typeOnPad(tester, '9000');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Reconciled · the date and amount match a bank statement'),
      findsOneWidget,
    );
    expect(find.text('−₮9,000'), findsOneWidget);
    expect(store.waiting, isEmpty);
    expect(store.snapshot.mine.single.amountMinor, -800000);
  });

  testWidgets('with the phone’s storage full a deletion says it didn’t happen, '
      'and the entry stays (#298)', (tester) async {
    final store = await pumpPhone(tester);
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    fillStorage(store);
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'This wasn’t deleted because the phone’s storage is full. Keep the '
        'app open, free up some space, then try again.',
      ),
      findsOneWidget,
    );
    expect(store.waiting, hasLength(1));
  });

  test(
    'a fix the phone has no room for leaves the entry it was for in the '
    'ledger, and one the ledger won’t let go of isn’t kept twice (#298)',
    () async {
      PhoneEntry entry(String id, int minor) => PhoneEntry(
        id: id,
        categoryId: 'food',
        accountId: 'tdb',
        payee: 'UB Cab',
        amountMinor: minor,
        date: DateTime(2026, 10, 7),
        madeAt: phoneNow,
      );
      final snapshot = previewSnapshot(phoneNow);
      final store = PhoneStore(snapshot);
      final undone = <PhoneTake>[];
      var refuses = false;
      store.undoTake = (t) async {
        if (refuses) throw StateError('no');
        undone.add(t);
        return snapshot;
      };
      fillStorage(store);
      await expectLater(
        store.swap('${phoneRowPrefix}7', entry('new', -950000)),
        throwsA(
          isA<PhoneNotKeptException>().having(
            (e) => e.storageFull,
            'full',
            true,
          ),
        ),
      );
      // The old row was never touched.
      expect(undone, isEmpty);
      expect(store.waiting, isEmpty);

      var kept = <String>[];
      store.keepIn = (inbox) => kept = [for (final e in inbox.entries) e.id];
      refuses = true;
      expect(
        await store.swap('${phoneRowPrefix}7', entry('new', -950000)),
        isFalse,
      );
      expect(kept, isEmpty);
      expect(store.waiting, isEmpty);

      refuses = false;
      expect(
        await store.swap('${phoneRowPrefix}7', entry('new', -950000)),
        isTrue,
      );
      expect(undone.single.transactionIds, [7]);
      expect(kept, ['new']);
      expect(store.waiting.single.id, 'new');
    },
  );

  testWidgets('a waiting split opens with its lines, a return among them', (
    tester,
  ) async {
    final store = await pumpPhone(tester);
    store.add(
      PhoneEntry(
        id: 's1',
        categoryId: phoneSplitId,
        accountId: 'tdb',
        payee: 'Nomin',
        amountMinor: -1250000,
        date: DateTime(2026, 10, 6),
        madeAt: phoneNow,
        lines: const [
          (categoryId: 'groceries', amountMinor: -5000000),
          (categoryId: 'clothing', amountMinor: 3750000),
        ],
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    // The return says its sign.
    expect(
      find.textContaining('Groceries ₮50,000 · Clothing +₮37,500'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('waiting-s1')));
    await tester.pumpAndSettle();
    expect(find.text('−₮12,500'), findsOneWidget);
    expect(find.text('2 categories'), findsOneWidget);
    expect(find.text('Groceries ₮50,000 · Clothing +₮37,500'), findsOneWidget);
    expect(find.text('TDB Checking'), findsOneWidget);

    // Its split page has the lines, the return marked.
    await tester.tap(find.byKey(const ValueKey('category-row')));
    await tester.pumpAndSettle();
    expect(find.text('+₮37,500'), findsOneWidget);
    expect(find.byKey(const ValueKey('split-left')), findsNothing);
    // Groceries, the line the pad types into, 52,500 now: the receipt is
    // 15,000.
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-<')));
    }
    await typeOnPad(tester, '52500');
    await tester.pumpAndSettle();
    expect(find.text('₮2,500 too much'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('split-done')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-<')));
    }
    await typeOnPad(tester, '15000');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final fixed = store.waiting.single;
    expect(fixed.id, 's1');
    expect(fixed.amountMinor, -1500000);
    expect(fixed.date, DateTime(2026, 10, 6));
    expect(fixed.lines, [
      (categoryId: 'groceries', amountMinor: -5250000),
      (categoryId: 'clothing', amountMinor: 3750000),
    ]);
  });

  testWidgets('a fix the computer took in meanwhile is saved as a new '
      'entry, and says so', (tester) async {
    final store = await pumpPhone(tester);
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    final first = store.waiting.single;
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('waiting-${first.id}')));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '0');

    // The computer takes the first one in while it is being fixed.
    final s = store.snapshot;
    store.snapshot = PhoneSnapshot(
      madeAt: s.madeAt,
      categories: s.categories,
      accounts: s.accounts,
      periodEnd: s.periodEnd,
      payees: s.payees,
      taken: {
        store.device: PhoneTaken(entries: {first.id}),
      },
    );
    await tester.pumpAndSettle();
    expect(store.waiting, isEmpty);
    expect(
      find.text(
        'Your computer has taken this entry in. Save will add it as a new one.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // Nothing typed is lost.
    final again = store.waiting.single;
    expect(again.id, isNot(first.id));
    expect(again.amountMinor, -8000000);
    expect(again.payee, 'UB Cab');
    expect(
      find.text(
        'Your computer had already taken in the first one, so this is saved '
        'as a new entry. Fix or delete the first one on your computer.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('on a phone on its own, what waits says it isn\'t in the '
      'ledger yet, not on a computer (#534)', (tester) async {
    await pumpPhone(
      tester,
      snapshot: previewSnapshot(DateTime(2026, 10, 7, 8, 10), onItsOwn: true),
    );
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    expect(find.text('1 entry isn’t in your ledger yet'), findsOneWidget);
    expect(find.textContaining('computer'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    expect(find.text('Not in your ledger yet'), findsOneWidget);
  });

  testWidgets('opening a waiting entry while one is typed asks first', (
    tester,
  ) async {
    final store = await pumpPhone(tester);
    await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
    await typeOnPad(tester, '500');
    await tester.tap(find.byKey(const ValueKey('waiting-link')));
    await tester.pumpAndSettle();
    final row = find.byKey(ValueKey('waiting-${store.waiting.single.id}'));
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Open this entry? What you’ve typed on the entry screen will be '
        'cleared.',
      ),
      findsOneWidget,
    );
    await drawing(tester, 'phone_waiting_open_ask');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Not on your computer yet'), findsOneWidget);
    await drawing(tester, 'phone_waiting');
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('−₮8,000'), findsOneWidget);
  });

  group('from the ledger', () {
    final today = DateTime(2026, 9, 16, 9, 30);

    test('a payee remembered on the Payees page fills its category on the '
        'account it holds on (owner, 2026-10-26)', () async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      final checking = data.accounts.values.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      final groceries = data.categories.firstWhere(
        (c) => c.name == 'Groceries',
      );
      await db.addPayeeRule(
        name: 'Nomin',
        anywhere: false,
        categoryId: groceries.id,
        accountIds: {checking.id},
      );
      data = await db.loadLedger();
      await db.close();
      final snapshot = snapshotOf(data, today: today, madeAt: today);
      expect(
        snapshot.rememberedFor('Nomin Super', '${checking.id}')?.name,
        'Groceries',
      );
      // Another account, or a payee nobody remembered: nothing filled.
      final other = data.openAccounts.firstWhere((a) => a.id != checking.id);
      expect(snapshot.rememberedFor('Nomin', '${other.id}'), isNull);
      expect(snapshot.rememberedFor('Emart', '${checking.id}'), isNull);
      // "Starts with" never reads the memo (#284).
      expect(
        snapshot.rememberedFor('QPay', '${checking.id}', memo: 'Nomin'),
        isNull,
      );
    });

    test('a category’s group, note and month of its own reach the phone; '
        'a bill keeps no group (#100)', () async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, today);
      var data = await db.loadLedger();
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), housing = id('Housing');
      await db.changeCategoryPlan(
        groceries,
        CategoryPlan(
          categoryId: groceries,
          kind: PlanKind.each,
          amount: 90000000,
          start: today,
          once: {DateTime(2026, 9): 0},
        ),
        today,
      );
      await db.changeCategoryPlan(
        housing,
        CategoryPlan(
          categoryId: housing,
          kind: PlanKind.byDate,
          amount: 180000000,
          start: today,
          due: DateTime(2026, 10, 1),
          everyMonths: 1,
        ),
        today,
      );
      await db.setCategoryDetails(groceries, group: 'Home', note: 'Market');
      await db.setCategoryDetails(housing, group: 'Home', note: null);
      data = await db.loadLedger();
      await db.close();
      final snapshot = snapshotOf(data, today: today, madeAt: today);
      PhoneCategory of(int id) =>
          snapshot.categories.firstWhere((c) => c.id == '$id');
      expect((of(groceries).group, of(groceries).note), ('Home', 'Market'));
      expect(
        (of(groceries).onceMinor, of(groceries).usualMinor),
        (0, 90000000),
      );
      // Under Bills, as on the computer.
      expect(of(housing).group, isNull);
      expect(of(housing).onceMinor, isNull);
    });

    test(
      'each category holds what the Budget page says, and a card is owed',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, today);
        final data = await db.loadLedger();
        await db.close();
        final snapshot = snapshotOf(data, today: today, madeAt: today);
        final budget = Budget.of(
          data,
          start: DateTime(2026, 9),
          end: DateTime(2026, 9, 30),
          today: today,
        );
        expect(snapshot.categories, isNotEmpty);
        for (final c in snapshot.categories) {
          expect(
            c.leftMinor,
            budget.lines[int.parse(c.id)]!.left,
            reason: c.name,
          );
        }
        final groceries = snapshot.categories.singleWhere(
          (c) => c.name == 'Groceries',
        );
        expect(groceries.recentPayees, isNotEmpty);
        expect(
          snapshot.accounts.map((a) => a.id),
          contains(groceries.paidFromId),
        );
        final visa = snapshot.accounts.singleWhere(
          (a) => a.name == 'Golomt Visa',
        );
        expect(visa.owes, isTrue);
        expect(visa.balanceMinor, -data.balanceOf(int.parse(visa.id)));
        final checking = snapshot.accounts.singleWhere(
          (a) => a.name == 'TDB Checking',
        );
        expect(checking.balanceMinor, data.balanceOf(int.parse(checking.id)));
      },
    );
  });
}
