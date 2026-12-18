// Changes from a program on this computer (#801): a file in the Programs
// folder goes in through the app's own buttons' code, as one change with
// Undo, only while Settings has it on.
import 'dart:convert';
import 'dart:io';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/program_inbox.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/sync.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('programs-'));
  tearDown(() => folder.deleteSync(recursive: true));

  /// Puts [changes] in the folder, as a program would (no key in tests).
  File send(List<Object> changes) {
    final file = File(
      '${folder.path}/${newProgramRequestName(DateTime.now())}',
    );
    writeProgramRequest(
      file,
      null,
      jsonEncode({
        'version': 1,
        'program': 'Claude',
        'id': 'r1',
        'note': 'Internet added.',
        'changes': changes,
      }),
    );
    return file;
  }

  /// The app's answer to [file], once it has looked.
  Future<ProgramResult?> answerTo(WidgetTester tester, File file) async {
    final answer = programResultFor(file);
    for (var i = 0; i < 40 && !answer.existsSync(); i++) {
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
    }
    return answer.existsSync()
        ? ProgramResult.fromJson(answer.readAsStringSync())
        : null;
  }

  Future<void> turnOn(WidgetTester tester, AppDatabase db) async {
    await tester.runAsync(() => db.setPreference(SyncKeys.programs, 'on'));
    await settle(tester);
  }

  testWidgets('a program\'s changes go in as one, with Undo and Redo', (
    tester,
  ) async {
    final db = await pumpLedger(tester, programsFolder: folder);
    final rent = await billPlan(
      tester,
      db,
      'Rent',
      80000000,
      DateTime(2026, 9, 25),
    );
    final groceries = (await tester.runAsync(() async {
      final id = await db.createCategory('Food at home');
      await db.setCategoryPlan(
        id,
        CategoryPlan(
          categoryId: id,
          kind: PlanKind.each,
          amount: 60000000,
          start: DateTime(2026, 9),
        ),
      );
      return id;
    }))!;
    await turnOn(tester, db);
    final file = send([
      {
        'do': 'newCategory',
        'ref': 'net',
        'name': 'Internet',
        'plan': {'kind': 'each', 'amount': 5000000, 'start': '2026-09-01'},
      },
      {
        'do': 'assign',
        'category': 'net',
        'date': '2026-09-16',
        'amount': 5000000,
      },
      {
        'do': 'justFor',
        'category': groceries,
        'date': '2026-10-05',
        'amount': 0,
      },
      {'do': 'skipBill', 'category': rent.category, 'date': '2026-09-25'},
    ]);
    final result = await answerTo(tester, file);
    expect(result?.toJson(), {'status': 'done', 'request': 'r1'});
    expect(file.existsSync(), isFalse);
    expect(find.text('Changes from Claude are in.'), findsOneWidget);
    // The program's sentence, then what the app did, a line each.
    expect(find.textContaining('Internet added.\n'), findsOneWidget);

    Future<
      ({AccountInfo? net, int assigned, Map<DateTime, int> once, bool skipped})
    >
    state() async => (await tester.runAsync(() async {
      final d = await db.loadLedger();
      final net = d.categories.where((c) => c.name == 'Internet').firstOrNull;
      final rentPlan = d.plans[rent.category]!;
      return (
        net: net,
        assigned: d.budgetAmounts
            .where((b) => b.categoryId == net?.id)
            .fold(0, (s, b) => s + b.amount),
        once: d.plans[groceries]!.once,
        skipped: Budget.skippedBills(
          d,
          rentPlan,
        ).contains(DateTime(2026, 9, 25)),
      );
    }))!;

    var s = await state();
    expect(s.net, isNotNull);
    expect(s.assigned, 5000000);
    expect(s.once, {DateTime(2026, 10): 0});
    expect(s.skipped, isTrue);

    // The popup's Undo takes back all four.
    await tapAndWrite(tester, find.text('Undo'));
    s = await state();
    expect((s.net, s.assigned, s.skipped), (null, 0, false));
    expect(s.once, isEmpty);

    await redo(tester);
    await settle(tester);
    s = await state();
    expect(s.net, isNotNull);
    expect(s.assigned, 5000000);
    expect(s.once, {DateTime(2026, 10): 0});
    expect(s.skipped, isTrue);
    await tidy(tester, db);
  });

  testWidgets('one change that can\'t be made keeps none, and says which', (
    tester,
  ) async {
    final db = await pumpLedger(tester, programsFolder: folder);
    await turnOn(tester, db);
    final file = send([
      {'do': 'newCategory', 'name': 'Internet'},
      {'do': 'assign', 'category': 999999, 'date': '2026-09-16', 'amount': 1},
    ]);
    final result = await answerTo(tester, file);
    expect(result?.done, isFalse);
    expect(result?.change, 2);
    expect(result?.reason, contains('no category with id 999999'));
    expect(
      find.text('Changes from Claude didn’t go in, so nothing changed.'),
      findsOneWidget,
    );
    final names = (await tester.runAsync(
      () async => (await db.loadLedger()).categories.map((c) => c.name),
    ))!;
    expect(names, isNot(contains('Internet')));
    await tidy(tester, db);
  });

  testWidgets('a plan\'s amount changed alone keeps its skipped month; a '
      'stale Assigned and Income are refused', (tester) async {
    final db = await pumpLedger(tester, programsFolder: folder);
    final food = (await tester.runAsync(() async {
      final id = await db.createCategory('Food at home');
      await db.setCategoryPlan(
        id,
        CategoryPlan(
          categoryId: id,
          kind: PlanKind.each,
          amount: 60000000,
          start: DateTime(2026, 9),
          once: {DateTime(2026, 10): 0},
        ),
      );
      return id;
    }))!;
    await turnOn(tester, db);
    var file = send([
      {
        'do': 'editCategory',
        'category': '$food',
        'plan': {'amount': 70000000},
      },
    ]);
    expect((await answerTo(tester, file))?.done, isTrue);
    final plan = (await tester.runAsync(
      () async => (await db.loadLedger()).plans[food]!,
    ))!;
    expect(plan.amount, 70000000);
    expect(plan.once, {DateTime(2026, 10): 0});
    await tester.pump(const Duration(seconds: 13));
    await settle(tester);

    file = send([
      {
        'do': 'assign',
        'category': food,
        'date': '2026-09-16',
        'amount': 1,
        'was': 999,
      },
    ]);
    var result = await answerTo(tester, file);
    expect(result?.reason, contains('changed since'));
    await tester.pump(const Duration(seconds: 13));
    await settle(tester);

    final income = (await tester.runAsync(
      () async => (await db.loadLedger()).income!.id,
    ))!;
    file = send([
      {'do': 'editCategory', 'category': income, 'note': 'x'},
    ]);
    result = await answerTo(tester, file);
    expect(result?.reason, contains('no category with id $income'));
    await tidy(tester, db);
  });

  testWidgets('a file the app was taking in when it closed is answered, and '
      'said', (tester) async {
    final left = File('${folder.path}/old.$programTakingExtension');
    writeProgramRequest(left, null, '{}');
    final db = await pumpLedger(tester, programsFolder: folder);
    await turnOn(tester, db);
    for (var i = 0; i < 10 && left.existsSync(); i++) {
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
    }
    expect(left.existsSync(), isFalse);
    final result = ProgramResult.fromJson(
      programResultFor(left).readAsStringSync(),
    );
    expect(result?.reason, contains('closed while taking this in'));
    expect(
      find.textContaining('closed while it was taking in'),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('nothing goes in while Settings has it off', (tester) async {
    final db = await pumpLedger(tester, programsFolder: folder);
    final file = send([
      {'do': 'newCategory', 'name': 'Internet'},
    ]);
    expect(await answerTo(tester, file), isNull);
    expect(file.existsSync(), isTrue);
    await tidy(tester, db);
  });
}
