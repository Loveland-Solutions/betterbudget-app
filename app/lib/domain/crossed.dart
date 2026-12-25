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
  const Crossed(this.units, this.rows, this.asked);

  /// The things ([unitOf]) settled here: the other's changes to them are not
  /// folded in.
  final Set<String> units;

  /// Each of their rows as this device had it and as it is to be.
  final List<CrossedRow> rows;

  /// Those to write down as this device's answer, when it gives any of a
  /// thing up: each row that isn't as it was here, or as it is there.
  Iterable<CrossedRow> get told {
    final changed = {
      for (final r in rows)
        if (!sameRow(r.here, r.after)) _unitOfRow(r),
    };
    return rows.where(
      (r) =>
          changed.contains(_unitOfRow(r)) &&
          (!sameRow(r.here, r.after) || !sameRow(r.there, r.after)),
    );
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

  /// Each row of the things neither answer settles, as this device has it and
  /// as the other does: to be asked about, never taken from either in quiet.
  final List<CrossedRow> asked;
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
    return a != null &&
        b != null &&
        sameRow(_versions(a).saw, other._versions(b).own);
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
/// answer given over the other's very version stands over one that wasn't;
/// between two that were, the [lower] device id's does. Where only one of them
/// changed a column, that is kept, and what either changed since its answer
/// is made on the outcome. [here] is a row as this device has it.
///
/// Asked again ([Crossed.asked]): a thing where neither had been shown the
/// other's version when it answered, and one both changed two ways since.
Crossed crossedAnswers(
  List<FoldChange> mine,
  List<FoldChange> theirs, {
  required bool lower,
  required Row? Function(String table, Row key) here,
}) {
  Map<String, List<FoldChange>> byUnit(List<FoldChange> of) {
    final out = <String, List<FoldChange>>{};
    for (final c in of) {
      if (combineKeys.containsKey(c.tbl)) (out[unitOf(c)] ??= []).add(c);
    }
    return out;
  }

  final units = <String>{};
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
      final iKnew = m.knewOf(t), theyKnew = t.knewOf(m);
      if (!iKnew && !theyKnew) {
        ask(unit, t);
        continue;
      }
      iWin = iKnew == theyKnew ? lower : iKnew;
    }
    final news = _byRow(all);
    final wins = iWin ? m : t, loses = iWin ? t : m;
    final out = <CrossedRow>[];
    var fits = true;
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
    if (!fits || !_addsUp(out)) {
      ask(unit, t);
      continue;
    }
    units.add(unit);
    rows.addAll(out);
  }
  return Crossed(units, rows, asked);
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
  return _addsUp(out) ? out : null;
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
    sums[c] = (sums[c] ?? 0) + (r.after!['amount_minor'] as int? ?? 0);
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
