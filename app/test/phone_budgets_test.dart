// A budget besides the first on the phone (#933): the phone shows the first
// budget's, and the answer about the other is done on its ledger after a
// copy is saved, with undo.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/phone_sync.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late int business, work;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    business = await db.createBudget('Business');
    await db.createAccount(name: 'Household bank', type: AccountType.asset);
    work = await db.createAccount(
      name: 'Business bank',
      type: AccountType.asset,
      budget: business,
    );
  });
  tearDown(() => db.close());

  final today = DateTime(2026, 11, 16);
  Future<PhoneSnapshot> again() async => snapshotOf(
    (await db.loadLedger())..viewing = (id: null),
    today: today,
    madeAt: today,
  );
  List<String> names(PhoneSnapshot s) => [for (final a in s.accounts) a.name];

  for (final keep in [true, false]) {
    test('${keep ? 'moved' : 'deleted'}: a copy first, then done, with undo '
        'and redo', () async {
      expect(names(await again()), ['Household bank']);
      var copiedWith = 0;
      final done = await actOnExtraBudget(
        db,
        (_) async => copiedWith = (await db.loadLedger()).budgets.length,
        PhoneDeleteBudget(business, keep: keep),
        today,
        again,
      );
      expect(copiedWith, 2);
      final after = keep
          ? ['Household bank', 'Business bank']
          : ['Household bank'];
      expect(names(done.snapshot), after);
      expect(done.snapshot.data!.budgets, hasLength(1));
      final back = await done.undo();
      expect(back.data!.budgets, hasLength(2));
      expect(back.data!.accounts[work]!.budgetId, business);
      expect(back.data!.accounts[work]!.deleted, isFalse);
      expect(names(await done.redo()), after);
    });
  }

  test('no copy, no change', () async {
    await expectLater(
      actOnExtraBudget(
        db,
        (_) async => throw StateError('no room'),
        PhoneDeleteBudget(business, keep: false),
        today,
        again,
      ),
      throwsStateError,
    );
    expect((await db.loadLedger()).budgets, hasLength(2));
  });
}
