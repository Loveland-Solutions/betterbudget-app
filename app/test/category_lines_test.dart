import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/ui/category_lines.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('two accounts of one name are told apart by their currency\'s code '
      '(#656)', () {
    const cash = AccountInfo(id: 1, name: 'Cash', type: AccountType.asset);
    const dollars = AccountInfo(
      id: 2,
      name: 'Cash',
      type: AccountType.asset,
      currency: Currency.usd,
    );
    const savings = AccountInfo(
      id: 3,
      name: 'Savings',
      type: AccountType.asset,
    );
    const all = [cash, dollars, savings];
    expect(transferLabel(cash, all), '→ Cash · MNT');
    expect(transferLabel(dollars, all), '→ Cash · USD');
    expect(transferLabel(savings, all), '→ Savings');
    // An archived twin isn't offered, so it needs no telling apart.
    const gone = AccountInfo(
      id: 2,
      name: 'Cash',
      type: AccountType.asset,
      currency: Currency.usd,
      archived: true,
    );
    expect(transferLabel(cash, [cash, gone]), '→ Cash');
    // The list a row opens: only the one in its currency (owner,
    // 2026-12-26), so it needs no code.
    expect(
      categoryLines(
        categories: const [],
        transfers: all,
        pays: const [],
        currency: Currency.mnt,
        moneyIn: false,
        fromAccountId: 3,
      ).map((l) => l.label),
      ['→ Cash'],
    );
    // An older move between currencies keeps the account it has.
    expect(
      categoryLines(
        categories: const [],
        transfers: all,
        pays: const [],
        currency: Currency.mnt,
        moneyIn: false,
        keepTransferId: 2,
        fromAccountId: 3,
      ).map((l) => l.label),
      ['→ Cash · MNT', '→ Cash · USD'],
    );
  });
}
