import 'ledger.dart';
import 'pay.dart';

/// What the person said of an income row typed ahead of a payday (#867), a
/// setting on the row: the id of the pay it is (picked in Category, or said
/// from the popup), or [payIsExtra], money besides the pay.
const payForPrefix = 'income.payFor.';
String payForKey(int txnId) => '$payForPrefix$txnId';
const payIsExtra = '0';

/// An income row typed ahead and the payday it is near. [same]: it is that
/// payday's pay, expected once. Not [same]: it may be, and only the person
/// knows. [come]: that payday's pay is in already.
typedef TypedPay = ({
  RegisterRow row,
  PaySchedule pay,
  DateTime payday,
  bool picked,
  bool same,
  bool come,
});

/// Every income row typed ahead into [accountId] that is, or may be, the
/// pay of a payday the app expects by itself, by the row's id (#867).
///
/// A row is a payday's pay when it is dated within a week of it and the
/// person said so, or it is of the payday's amount and either names no payer
/// or names the pay's. A pay that varies is known by its payer alone, from
/// its least up. Each payday has one such row, so a bonus beside it is
/// still counted.
///
/// Read from the rows each time and written nowhere, so a row edited,
/// deleted or moved leaves its payday expected as before.
///
/// [arriving]: whatever its date, for a row being confirmed ([payArriving]).
Map<int, TypedPay> typedPays(
  LedgerData data,
  int accountId, {
  required DateTime today,
  bool arriving = false,
}) {
  final pays = [
    for (final p in data.paySchedules)
      if (p.accountId == accountId) p,
  ];
  if (pays.isEmpty) return const {};
  final start = dateOnly(today);
  final register = data.registerFor(accountId);
  final typed = [
    for (final r in register.scheduled)
      if (r.payScheduleId == null &&
          r.planCategoryId == null &&
          r.kind == RowKind.simple &&
          r.amount > 0 &&
          (arriving || r.date.isAfter(start)) &&
          pays.any((p) => p.categoryId == r.categoryId))
        r,
  ];
  if (typed.isEmpty) return const {};

  final found = <({TypedPay typed, List<int> rank})>[];
  for (final p in pays) {
    DateTime plannedOf(RegisterRow r) => p.plannedFor(r.date, paid: r.amount);
    final waiting = [
      for (final r in register.scheduled)
        if (r.payScheduleId == p.id) r,
    ];
    // Nothing scheduled: the pay isn't expected (it ended, or can't land).
    if (waiting.isEmpty) continue;
    // Money due today or before isn't counted until it is confirmed, so a
    // late payday hides nothing.
    final ahead = {
      for (final r in waiting)
        if (arriving || r.date.isAfter(start)) plannedOf(r),
    };
    final last = waiting.map(plannedOf).reduce((a, b) => b.isAfter(a) ? b : a);
    final came = {
      for (final r in register.posted)
        if (r.payScheduleId == p.id) plannedOf(r),
    };
    final payer = (p.payee ?? '').trim();
    for (final r in typed) {
      final said = data.prefs[payForKey(r.txnId)];
      if (said == payIsExtra) continue;
      final picked = said == '${p.id}';
      if (said != null &&
          !picked &&
          data.payScheduleById(int.tryParse(said)) != null) {
        continue;
      }
      final payday = p.plannedFor(r.date);
      final days = daysBefore(r.date, payday).abs();
      if (days > 7) continue;
      final come = came.contains(payday);
      if (!come && !ahead.contains(payday) && !payday.isAfter(last)) continue;
      final named = (r.txnPayee ?? '').trim();
      final fromPayer = payer.isNotEmpty && named == payer;
      final unnamed = payer.isEmpty || named.isEmpty;
      final due = p.amountOn(payday);
      final off = (r.amount - due).abs();
      final same =
          picked ||
          (off == 0 && (fromPayer || unnamed)) ||
          (p.varies && fromPayer && r.amount >= due);
      // Asked about: the same payer at another amount, or nobody named and
      // the amount within a tenth.
      if (!same && !fromPayer && !(unnamed && off * 10 <= due)) continue;
      found.add((
        typed: (
          row: r,
          pay: p,
          payday: payday,
          picked: picked,
          same: same,
          come: come,
        ),
        rank: [picked ? 0 : 1, same ? 0 : 1, fromPayer ? 0 : 1, off, days],
      ));
    }
  }
  // The surest first; each row and each payday once.
  found.sort((a, b) {
    for (final (i, n) in a.rank.indexed) {
      if (n != b.rank[i]) return n.compareTo(b.rank[i]);
    }
    return a.typed.row.txnId.compareTo(b.typed.row.txnId);
  });
  final out = <int, TypedPay>{};
  final taken = <(int, DateTime)>{};
  for (final f in found) {
    final t = f.typed;
    if (out.containsKey(t.row.txnId) || !taken.add((t.pay.id, t.payday))) {
      continue;
    }
    out[t.row.txnId] = t;
  }
  return out;
}

/// The pay that [row], typed ahead and now confirmed, is a paycheck of: the
/// one picked for it, or the one whose payday it is. Null for other money.
int? payArriving(LedgerData data, RegisterRow row, {required DateTime today}) {
  if (!row.scheduled || row.payScheduleId != null) return null;
  final typed = typedPays(
    data,
    row.accountId,
    today: today,
    arriving: true,
  )[row.txnId];
  if (typed != null && typed.same) return typed.pay.id;
  final picked = payPicked(data, row);
  return picked?.accountId == row.accountId ? picked?.id : null;
}

/// The pay picked in Category for [row], typed ahead: it is only scheduled,
/// and becomes that pay's paycheck when it is confirmed.
PaySchedule? payPicked(LedgerData data, RegisterRow row) {
  if (!row.scheduled || row.payScheduleId != null) return null;
  final pay = data.payScheduleById(
    int.tryParse(data.prefs[payForKey(row.txnId)] ?? ''),
  );
  return pay?.categoryId == row.categoryId ? pay : null;
}

/// One account's pay, each payday expected once: the rows typed by hand
/// that are a payday's pay are left out, and that payday comes on the day
/// typed, for the amount typed when the person picked the pay, else for the
/// smaller of the two.
class PayOnce {
  PayOnce(LedgerData data, int accountId, {required DateTime today})
    : _payById = data.payScheduleById,
      _typed = {
        for (final t in typedPays(data, accountId, today: today).values)
          if (t.same) t.row.txnId: t,
      } {
    for (final t in _typed.values) {
      if (!t.come) _at[(t.pay.id, t.payday)] = t;
    }
  }

  final PaySchedule? Function(int? id) _payById;
  final Map<int, TypedPay> _typed;
  final Map<(int, DateTime), TypedPay> _at = {};

  /// [rows] without the typed ones.
  List<RegisterRow> without(List<RegisterRow> rows) => _typed.isEmpty
      ? rows
      : [
          for (final r in rows)
            if (!_typed.containsKey(r.txnId)) r,
        ];

  /// [rows], each payday typed by hand on its day and for its amount. After
  /// the later paydays are worked out from them, not before.
  List<RegisterRow> dated(List<RegisterRow> rows) => _at.isEmpty
      ? rows
      : [
          for (final r in rows)
            switch (_payById(r.payScheduleId)) {
              final pay? => switch (on(
                pay.id,
                pay.plannedFor(r.date, paid: r.amount),
                r.amount,
              )) {
                final x? => r.copyWith(date: x.date, amount: x.amount),
                null => r,
              },
              null => r,
            },
        ];

  /// What was typed for [pay]'s [payday], expected at [amount]; null when
  /// nothing was.
  ({DateTime date, int amount})? on(int? pay, DateTime payday, int amount) {
    final t = _at[(pay, payday)];
    if (t == null) return null;
    final typed = t.row.amount;
    return (
      date: t.row.date,
      amount: t.picked || typed < amount ? typed : amount,
    );
  }
}
