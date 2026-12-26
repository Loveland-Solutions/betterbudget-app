import '../domain/budget.dart';
import '../domain/ledger.dart' show AccountType, LedgerData;
import '../domain/money.dart' show formatShort;
import 'language.dart';

/// What the sum's result is called when it is below zero, and the parts
/// under it when more than one thing made it short (#470), on the phone.
/// The computer's Budget page says only Short (owner, 2026-12-24).
///
/// One cause is named by its own box; more than one is Short, with each
/// part named. Spending alone, overspent or not categorized or both, is
/// Over budget (owner's pick, 2026-11-16).
({String label, String? parts}) overWords(
  Words t,
  ShortBy cause, {
  required bool byPay,
  required String beforeMonth,
  required String Function(int) short,
}) {
  final label = switch (cause) {
    ShortBy(exchanged: > 0) || ShortBy(adjusted: > 0) => t.planKeyOverMixed,
    _ when cause.causes > 1 => t.planKeyOverMixed,
    ShortBy(overdrawn: > 0) => t.planKeyOverOverdrawn,
    ShortBy(carried: 0, assigned: 0) => t.planKeyOverSpent,
    _ when cause.causes > 1 => t.planKeyOverMixed,
    ShortBy(carried: > 0) when byPay => t.planKeyOverCarriedPay,
    ShortBy(carried: > 0) => t.planKeyOverCarriedMonth(beforeMonth),
    _ => t.planKeyOver,
  };
  final parts = cause.causes < 2 && cause.exchanged == 0
      ? null
      : [
          if (cause.carried > 0)
            byPay
                ? t.planKeyOverCarriedPayPart(short(cause.carried))
                : t.planKeyOverCarriedMonthPart(
                    short(cause.carried),
                    beforeMonth,
                  ),
          if (cause.overdrawn > 0)
            t.planKeyOverOverdrawnPart(short(cause.overdrawn)),
          if (cause.exchanged > 0)
            t.planKeyOverExchangedPart(short(cause.exchanged)),
          if (cause.assigned > 0)
            t.planKeyOverAssignedPart(short(cause.assigned)),
          if (cause.spent > 0) t.planKeyOverSpentPart(short(cause.spent)),
          if (cause.loose > 0) t.planKeyOverLoosePart(short(cause.loose)),
        ].join(' · ');
  return (label: label, parts: parts);
}

/// The first row of the key card names where the money is: "Cash & bank"
/// only when the ledger holds both, otherwise whichever one it has (owner,
/// 2026-10-06: don't say cash unless one of the accounts is cash).
String cashBankLabel(Words t, LedgerData data) {
  var cash = false, bank = false;
  for (final a in data.openAccounts) {
    if (a.type != AccountType.asset) continue;
    if (a.isCash) {
      cash = true;
    } else {
      bank = true;
    }
  }
  // With neither, the row is ₮0 and "Cash & bank" is the fullest name for
  // what could go there.
  if (cash && !bank) return t.planKeyCash;
  if (bank && !cash) return t.planKeyBank;
  return t.planKeyCashBank;
}

/// The line under the sum (#668): what went out in the period, and how
/// much of it has no category yet, on the phone's Budget. [isCurrent] is
/// today's period; [month] names a month's.
String spentWords(
  Words t,
  BudgetSum sum, {
  required bool byPay,
  required bool isCurrent,
  required String month,
}) {
  final c = sum.pool.currency, loose = sum.pool.loose - sum.pool.oldDebt;
  final s = formatShort(sum.spent, currency: c);
  final l = formatShort(loose, currency: c);
  if (loose > 0) {
    if (!byPay) return t.planSpentMonthLoose(month, s, l);
    return isCurrent
        ? t.planSpentThisPayLoose(s, l)
        : t.planSpentPayLoose(s, l);
  }
  if (!byPay) return t.planSpentMonth(month, s);
  return isCurrent ? t.planSpentThisPay(s) : t.planSpentPay(s);
}
