// Answers two devices gave apart (ADR 0005, #865): the same thing asked about
// on both, and answered on both before either saw the other's answer. Both
// work out the same outcome from the same two logs, whichever looks first,
// for the whole thing asked about (a purchase with its parts, a category's
// day), never row by row.
//
// Pure: rows are plain maps, as `combine` takes them.
import 'combine.dart' show Row, combineKeys;
import 'fold.dart' show FoldChange, crossedValue, sameRow;

/// What came of the things whose answers crossed.
class Crossed {
  const Crossed(this.units, this.rows, this.asked, this.left, this._untold);

  /// The things ([unitOf]) settled here: the other's changes to them are not
  /// folded in.
  final Set<String> units;

  /// Each of their rows as this device had it and as it is to be.
  final List<CrossedRow> rows;

  /// Those to write down as this device's answer, when it gives any of a
  /// thing up: every row of it, so the next answer is compared with all.
  Iterable<CrossedRow> get told {
    final changed = {
      for (final r in rows)
        if (!sameRow(r.here, r.after)) _unitOfRow(r),
    };
    return rows.where((r) {
      final unit = _unitOfRow(r);
      return changed.contains(unit) && !_untold.contains(unit);
    });
  }

  static String _unitOfRow(CrossedRow r) => unitOf(
    FoldChange(
      tbl: r.table,
      pk: r.key,
      op: 'resolve',
      before: r.here,
      after: r.after ?? r.here ?? r.there,
    ),
  );

  /// The things [told] tells of.
  Set<String> get toldOf => {for (final r in told) _unitOfRow(r)};

  /// Each row of the things neither answer settles, as this device has it and
  /// as the other does: to be asked about, never taken from either in quiet.
  final List<CrossedRow> asked;

  /// The things left as they are here: three devices' answers went round and
  /// round, each settled pair by pair and undone by the third. The two whole
  /// ledgers are compared instead, and a person asked (#865).
  final Set<String> left;

  /// The things taken without saying so once more, which would send the same
  /// three round again.
  final Set<String> _untold;
}

/// A row as this device has it, as the other has it ([there]), and as it is
/// to be.
typedef CrossedRow = ({
  String table,
  Row key,
  Row? here,
  Row? there,
  Row? after,
});

/// The thing a change is about, as a question asks about it: a transaction
/// with its entries, a category's day, any other row by itself.
String unitOf(FoldChange c) {
  final row = c.after ?? c.before ?? const {};
  return switch (c.tbl) {
    'transactions' => 'transaction|${c.pk['id']}',
    'entries' => 'transaction|${row['transaction_id']}',
    'budget_amounts' => 'assigned|${row['category_id']}|${row['date']}',
    _ => _rowOf(c),
  };
}

/// This many times in a row this device settled one thing by itself, and it
/// is [Crossed.left] the next time: two devices settle in one or two.
const mostTurns = 3;

/// One device's last answer about a thing: the changes it wrote answering,
/// what it knew then, and what it changed of it before and since.
class _Answer {
  _Answer(this.changes, this.since);
  final List<FoldChange> changes;

  /// Its ordinary changes after the answer, by row.
  final Map<String, List<FoldChange>> since;
  int get seq => changes.last.seq;
  int? get knew => changes.last.knew;
  late final byRow = _byRow(changes);

  /// Only the other's version taken as it is, by the person or by
  /// [Crossed.told]: it says again what another already said.
  bool get echo =>
      byRow.values.every((c) => sameRow(c.last.before, c.last.after));

  /// Whether it was made knowing everything a third device had told
  /// [other]'s writer, but for the two themselves.
  bool covers(_Answer other, Set<String> but) {
    final mine = changes.last.knewAll, its = other.changes.last.knewAll;
    return mine != null &&
        its != null &&
        its.entries.every(
          (e) => but.contains(e.key) || e.value <= (mine[e.key] ?? 0),
        );
  }

  /// A row as this device left it.
  Row? version(String row) => _replay(byRow[row]?.last.after, since[row]);

  /// Null when it never answered about it.
  static _Answer? of(List<FoldChange> all) {
    final last = all.lastIndexWhere((c) => c.op == 'resolve');
    if (last < 0) return null;
    var from = last;
    while (from > 0 &&
        all[from - 1].op == 'resolve' &&
        all[from - 1].knew == all[last].knew) {
      from--;
    }
    return _Answer(all.sublist(from, last + 1), _byRow(all.sublist(last + 1)));
  }

  /// The version this device had when it answered, and the other's version
  /// it was shown, of one row. An answer that gave its own up says so first
  /// (own → chosen), then the other's (theirs → chosen).
  ({Row? own, Row? saw}) _versions(List<FoldChange> of) {
    final last = of.last;
    final given = of.length > 1 ? of[of.length - 2] : null;
    return (
      own:
          given != null &&
              sameRow(given.after, last.after) &&
              !sameRow(given.before, given.after)
          ? given.before
          : last.after,
      saw: last.before,
    );
  }

  /// Whether it was made over the version [other] had: not one from a third
  /// device, nor one [other] has changed since.
  bool knewOf(_Answer other) => {...byRow.keys, ...other.byRow.keys}.every((k) {
    final a = byRow[k], b = other.byRow[k];
    // A part only one of them has (a split's): none of it on the other.
    return sameRow(
      a == null ? null : _versions(a).saw,
      b == null ? null : other._versions(b).own,
    );
  });
}

String _rowOf(FoldChange c) => '${c.tbl}|${c.pk.values.join('|')}';

Map<String, List<FoldChange>> _byRow(List<FoldChange> of) {
  final out = <String, List<FoldChange>>{};
  for (final c in of) {
    (out[_rowOf(c)] ??= []).add(c);
  }
  return out;
}

/// [row] with what [since] did to it.
Row? _replay(Row? row, List<FoldChange>? since) {
  for (final c in since ?? const <FoldChange>[]) {
    final before = c.before, after = c.after;
    row = after == null || before == null || row == null
        ? after
        : {
            ...row,
            for (final MapEntry(key: k, value: v) in after.entries)
              if (before[k] != v) k: v,
          };
  }
  return row;
}

/// Finds them in this device's log ([mine], each change with what this device
/// had of the other's) and the other's ([theirs]), and settles each. An
/// answer given over the other's very version stands over one that wasn't,
/// and a person's over one that only repeats what it already knew; between
/// two alike, the lower device id's does ([me], [them]). Where only one of them
/// changed a column, that is kept, and what either changed since its answer
/// is made on the outcome. [here] is a row as this device has it.
///
/// Asked again ([Crossed.asked]): a thing where neither had been shown the
/// other's version when it answered, one both changed two ways since, one
/// deleted on one and changed on the other since, and one whose reconciled
/// row would change.
///
/// [turns]: how often this device settled each thing by itself since a person
/// last chose here. Counted by the caller, since a log is cut.
Crossed crossedAnswers(
  List<FoldChange> mine,
  List<FoldChange> theirs, {
  required String me,
  required String them,
  required Row? Function(String table, Row key) here,
  Map<String, int> turns = const {},
}) {
  Map<String, List<FoldChange>> byUnit(List<FoldChange> of) {
    final out = <String, List<FoldChange>>{};
    for (final c in of) {
      if (combineKeys.containsKey(c.tbl)) (out[unitOf(c)] ??= []).add(c);
    }
    return out;
  }

  final lower = me.compareTo(them) < 0;
  final units = <String>{}, left = <String>{}, untold = <String>{};
  final rows = <CrossedRow>[], asked = <CrossedRow>[];

  /// Both versions put side by side, where they differ.
  void ask(String unit, _Answer t) {
    final both = <CrossedRow>[
      for (final k in {...t.byRow.keys, ...t.since.keys})
        if ((t.byRow[k] ?? t.since[k])!.last case final any)
          (
            table: any.tbl,
            key: any.pk,
            here: here(any.tbl, any.pk),
            there: t.version(k),
            after: t.version(k),
          ),
    ];
    units.add(unit);
    if (both.any((r) => !sameRow(r.here, r.after))) asked.addAll(both);
  }

  final ours = byUnit(mine);
  // A change of this device's own since is news, whatever came before.
  int turnsOf(String unit) =>
      ours[unit]?.last.op == 'resolve' ? turns[unit] ?? 0 : 0;
  for (final MapEntry(key: unit, value: all) in byUnit(theirs).entries) {
    final t = _Answer.of(all), m = _Answer.of(ours[unit] ?? const []);
    if (t == null) continue;
    if (m == null || t.knew != null && t.knew! >= m.seq) {
      if (t.knew == null) continue;
      final out = _answered(t, all, ours[unit] ?? const [], here);
      if (out == null) {
        ask(unit, t);
      } else {
        units.add(unit);
        rows.addAll(out);
        if (turnsOf(unit) >= mostTurns) {
          untold.add(unit);
        }
      }
      continue;
    }
    final bool iWin;
    if (t.knew == null || m.knew == null) {
      // A file that doesn't say what its writer knew: only where each chose
      // over what the other chose.
      if (!_swapped(m, t)) continue;
      iWin = lower;
    } else {
      if (t.knew! >= m.seq || m.knew! >= t.seq) continue;
      if (turnsOf(unit) >= mostTurns) {
        units.add(unit);
        left.add(unit);
        continue;
      }
      final iKnew = m.knewOf(t), theyKnew = t.knewOf(m);
      final two = {me, them};
      if (m.echo != t.echo && (m.echo ? t.covers(m, two) : m.covers(t, two))) {
        iWin = t.echo;
      } else if (!iKnew && !theyKnew) {
        ask(unit, t);
        continue;
      } else {
        iWin = iKnew == theyKnew ? lower : iKnew;
      }
    }
    final news = _byRow(all);
    final wins = iWin ? m : t, loses = iWin ? t : m;
    final out = <CrossedRow>[];
    var fits = !_deletedAndChanged(m.since, t.since);
    for (final k in {
      ...wins.byRow.keys,
      ...loses.byRow.keys,
      ...wins.since.keys,
      ...loses.since.keys,
    }) {
      final w = wins.byRow[k], l = loses.byRow[k];
      final mineSince = m.since[k], theirSince = t.since[k];
      if (_clash(mineSince, theirSince)) {
        fits = false;
        break;
      }
      final any = (w ?? l ?? mineSince ?? theirSince)!.last;
      final now = here(any.tbl, any.pk);
      var after = w == null
          ? (any.tbl == 'budget_amounts' ? null : l?.last.after)
          : w.last.after;
      if (after != null && w != null && l?.last.after != null) {
        final chosen = _changed(w);
        after = {
          ...after,
          for (final MapEntry(key: c, value: v) in l!.last.after!.entries)
            if (!chosen.contains(c)) c: v,
        };
      }
      after = _replay(_replay(after, theirSince), mineSince);
      // Brought in from a third device since this one's last change of it.
      final said = (mineSince ?? m.byRow[k])?.last.after;
      final theirNew = _changed(news[k] ?? const []);
      if (after != null && now != null && said != null) {
        after = {
          ...after,
          for (final MapEntry(key: c, value: v) in now.entries)
            if (v != said[c] && !theirNew.contains(c)) c: v,
        };
      }
      out.add((
        table: any.tbl,
        key: any.pk,
        here: now,
        there: t.version(k),
        after: after,
      ));
    }
    if (!fits || !_addsUp(out) || _unlocks(out)) {
      ask(unit, t);
      continue;
    }
    units.add(unit);
    rows.addAll(out);
  }
  return Crossed(units, rows, asked, left, untold);
}

/// Per thing, up to which of the other's changes ([theirs]) the two agreed
/// already: the same answer, given here too before the other saw it. Nothing
/// new, whatever became of it here since.
Map<String, int> agreedUpTo(List<FoldChange> mine, List<FoldChange> theirs) {
  final answers = <String, List<FoldChange>>{};
  for (final c in mine) {
    if (c.op == 'resolve' && !sameRow(c.before, c.after)) {
      (answers[_rowOf(c)] ??= []).add(c);
    }
  }
  return {
    for (final c in theirs)
      if (c.op == 'resolve' &&
          c.knew != null &&
          (answers[_rowOf(c)] ?? const []).any(
            (m) =>
                c.knew! < m.seq &&
                sameRow(m.before, c.before) &&
                sameRow(m.after, c.after),
          ))
        unitOf(c): c.seq,
  };
}

/// The other's answer [t], the last of its new changes [theirs], over what
/// this device had told it: what it chose, with what each changed since. Null when this device has since changed the
/// same column another way, or the two don't add up.
List<CrossedRow>? _answered(
  _Answer t,
  List<FoldChange> theirs,
  List<FoldChange> mine,
  Row? Function(String table, Row key) here,
) {
  final unseen = _byRow([
    for (final c in mine)
      if (c.seq > t.knew!) c,
  ]);
  if (_deletedAndChanged(unseen, {
    for (final k in {...t.byRow.keys, ...t.since.keys})
      k: [...?t.byRow[k], ...?t.since[k]],
  })) {
    return null;
  }
  final news = _byRow(theirs);
  final out = <CrossedRow>[];
  for (final k in {...t.byRow.keys, ...t.since.keys, ...unseen.keys}) {
    final a = t.byRow[k], mineSince = unseen[k];
    if (_clash(mineSince, [...?a, ...?t.since[k]])) return null;
    final any = (a ?? t.since[k] ?? mineSince)!.last;
    final now = here(any.tbl, any.pk);
    var after = a == null ? now : a.last.after;
    if (a != null && after != null && now != null) {
      // What this device has that the other wasn't shown, and didn't choose
      // about.
      final saw = a.last.before ?? const <String, Object?>{};
      final chosen = _changed(news[k]!);
      after = {
        ...after,
        for (final MapEntry(key: c, value: v) in now.entries)
          if (v != saw[c] && !chosen.contains(c)) c: v,
      };
    }
    after = _replay(_replay(after, t.since[k]), mineSince);
    out.add((
      table: any.tbl,
      key: any.pk,
      here: now,
      there: t.version(k),
      after: after,
    ));
  }
  return _addsUp(out) && !_unlocks(out) ? out : null;
}

/// Whether one side deleted the transaction and the other changed anything
/// of it.
bool _deletedAndChanged(
  Map<String, List<FoldChange>> a,
  Map<String, List<FoldChange>> b,
) {
  bool deleted(Map<String, List<FoldChange>> of) => of.values.any(
    (l) =>
        l.last.tbl == 'transactions' &&
        l.first.before?['deleted_at'] == null &&
        l.last.after?['deleted_at'] != null,
  );
  bool changed(Map<String, List<FoldChange>> of) =>
      of.values.any((l) => l.any((c) => !sameRow(c.before, c.after)));
  return deleted(a) != deleted(b) && changed(a) && changed(b);
}

/// Whether a row reconciled on either device would change under its lock.
bool _unlocks(List<CrossedRow> rows) {
  for (final side in <Row? Function(CrossedRow)>[
    (r) => r.here,
    (r) => r.there,
  ]) {
    bool differs(CrossedRow r, List<String> columns) =>
        columns.any((k) => r.after?[k] != side(r)![k]);
    final locked = [
      for (final r in rows)
        if (r.table == 'entries' && side(r)?['reconciliation_id'] != null) r,
    ];
    if (locked.isEmpty) continue;
    if (locked.any(
          (r) => differs(r, const [
            'amount_minor',
            'account_id',
            'reconciliation_id',
          ]),
        ) ||
        rows.any(
          (r) =>
              r.table == 'transactions' &&
              side(r) != null &&
              differs(r, const ['date', 'deleted_at']),
        )) {
      return true;
    }
  }
  return false;
}

/// Whether two devices changed a row two ways since they answered.
bool _clash(List<FoldChange>? a, List<FoldChange>? b) {
  if (a == null || b == null || a.isEmpty || b.isEmpty) return false;
  final x = a.last.after, y = b.last.after;
  if (x == null || y == null) return x != null || y != null;
  final both = _changed(a).intersection(_changed(b));
  return both.any(
    (k) => k != 'created_at' && k != 'updated_at' && x[k] != y[k],
  );
}

/// Whether a transaction's entries come to nothing in each currency.
bool _addsUp(List<CrossedRow> rows) {
  final sums = <Object?, int>{};
  for (final r in rows) {
    if (r.table != 'entries' || r.after == null) continue;
    final c = r.after!['currency'];
    sums[c] =
        (sums[c] ?? 0) + ((r.after!['amount_minor'] as num?)?.toInt() ?? 0);
  }
  return sums.values.every((s) => s == 0);
}

/// A version neither device has, for the ground of a row to be asked about.
Row neither(Row? a, Row? b) {
  final of = a ?? b!,
      other = (a == null ? null : b) ?? const <String, Object?>{};
  Object between(Object? v, Object? w) => v is int || w is int
      ? [if (v is int) v, if (w is int) w].reduce((x, y) => x < y ? x : y) - 1
      : crossedValue;
  final columns = {
    for (final k in of.keys)
      if (a == null || b == null
          ? k == 'memo' || k == 'amount_minor' || k == 'amount'
          : of[k] != other[k] && k != 'created_at' && k != 'updated_at')
        k,
  };
  return {...of, for (final k in columns) k: between(of[k], other[k])};
}

/// The columns an answer chose between.
Set<String> _changed(List<FoldChange> of) => {
  for (final c in of)
    for (final k in {...?c.before?.keys, ...?c.after?.keys})
      if (c.before == null || c.after == null || c.before![k] != c.after![k]) k,
};

bool _swapped(_Answer a, _Answer b) => a.changes.any(
  (x) =>
      !sameRow(x.before, x.after) &&
      (b.byRow[_rowOf(x)] ?? const []).any(
        (y) => sameRow(x.before, y.after) && sameRow(x.after, y.before),
      ),
);
