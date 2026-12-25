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
/// A row the person said is the pay is that of the nearest payday still to
/// come, however far. Any other is a payday's pay within a week of it, for
/// about its amount (within a tenth), where it names the pay's payer or
/// nobody, or for just its amount where the pay names nobody; a pay that
/// varies is known by its payer, from its least up.
/// Each payday has one such row, so a bonus beside it is still counted.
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

  String said(String? name) => (name ?? '').trim().toLowerCase();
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
    final scheduled = waiting.map(plannedOf).toSet();
    final last = scheduled.reduce((a, b) => b.isAfter(a) ? b : a);
    // Pay that came late can be nearer the next payday, which is still
    // scheduled, so hasn't come.
    final came = {
      for (final r in register.posted)
        if (r.payScheduleId == p.id) plannedOf(r),
    }.difference(scheduled);
    int apart(RegisterRow r, DateTime d) => daysBefore(r.date, d).abs();
    // The nearest payday still expected: scheduled, or after those.
    DateTime? nearest(RegisterRow r) {
      final days = {...ahead};
      for (var d = p.nextAfter(last); d != payNever; d = p.nextAfter(d)) {
        days.add(d);
        if (!d.isBefore(r.date)) break;
      }
      return days.isEmpty
          ? null
          : days.reduce((a, b) => apart(r, b) < apart(r, a) ? b : a);
    }

    final payer = said(p.payee);
    for (final r in typed) {
      final told = data.prefs[payForKey(r.txnId)];
      if (told == payIsExtra) continue;
      final picked = told == '${p.id}';
      // Said to be another pay's.
      if (!picked && data.payScheduleById(int.tryParse(told ?? '')) != null) {
        continue;
      }
      final payday = picked ? nearest(r) : plannedOf(r);
      if (payday == null) continue;
      final days = apart(r, payday);
      if (!picked && days > 7) continue;
      final come = !picked && came.contains(payday);
      if (!picked &&
          !come &&
          !ahead.contains(payday) &&
          !payday.isAfter(last)) {
        continue;
      }
      final named = said(r.txnPayee);
      final fromPayer = payer.isNotEmpty && named == payer;
      final due = p.amountOn(payday);
      final off = (r.amount - due).abs();
      // In already: only the very same amount is that pay typed again.
      final near = come ? off == 0 : off * 10 <= due;
      final same =
          picked ||
          (off == 0 && payer.isEmpty) ||
          (near && (fromPayer || named.isEmpty)) ||
          (!come && p.varies && fromPayer && r.amount >= due);
      // Asked about: the pay's payer at another amount (a bonus?), or its
      // amount from a name the pay doesn't go by ("Salary", or the company
      // spelled another way), or about it where the pay names nobody.
      if (!same &&
          (come || !(fromPayer || off == 0 || (near && payer.isEmpty)))) {
        continue;
      }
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

/// The pay that [row], typed ahead and now confirmed, is a paycheck of, and
/// its payday: the one it was counted as. Null for other money, and for a
/// payday whose pay is in already.
({int pay, DateTime payday})? payArriving(
  LedgerData data,
  RegisterRow row, {
  required DateTime today,
}) {
  if (!row.scheduled || row.payScheduleId != null) return null;
  final typed = typedPays(
    data,
    row.accountId,
    today: today,
    arriving: true,
  )[row.txnId];
  return typed == null || !typed.same || typed.come
      ? null
      : (pay: typed.pay.id, payday: typed.payday);
}

/// The row typed by hand that is counted as [payday] of the pay [payId]:
/// when that pay comes another way (its own payday confirmed, or the bank's
/// row), the typed one has nothing left to wait for (#877). Null when there
/// is none, or when only the person knows whether it is.
RegisterRow? typedForPayday(
  LedgerData data,
  int accountId, {
  required int payId,
  required DateTime payday,
  required DateTime today,
}) => typedPays(data, accountId, today: today, arriving: true).values
    .where((t) => t.same && !t.come && t.pay.id == payId && t.payday == payday)
    .firstOrNull
    ?.row;

/// [typedForPayday] of a payday the app scheduled itself, [row], about to
/// be confirmed.
RegisterRow? typedBeside(
  LedgerData data,
  RegisterRow row, {
  required DateTime today,
}) {
  final pay = data.payScheduleById(row.payScheduleId);
  if (!row.scheduled || pay == null) return null;
  return typedForPayday(
    data,
    row.accountId,
    payId: pay.id,
    payday: pay.plannedFor(row.date, paid: row.amount),
    today: today,
  );
}

/// The payday [row], typed ahead, was counted as, when its pay is in
/// already: confirming it adds that income a second time (#877).
DateTime? payInAlready(
  LedgerData data,
  RegisterRow row, {
  required DateTime today,
}) {
  if (!row.scheduled || row.payScheduleId != null) return null;
  final typed = typedPays(
    data,
    row.accountId,
    today: today,
    arriving: true,
  )[row.txnId];
  return typed != null && typed.same && typed.come ? typed.payday : null;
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

  /// How far to work paydays out for a forecast [until] a day: one after it
  /// may come before it, as typed.
  DateTime reach(DateTime until) =>
      _at.keys.map((k) => k.$2).fold(until, (m, d) => d.isAfter(m) ? d : m);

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
