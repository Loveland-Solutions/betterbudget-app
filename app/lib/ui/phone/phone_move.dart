part of 'phone_app.dart';

// Move money on the phone: a sheet over Budget (#774, the owner's pick A,
// 2026-12-15: "Go with the bars on each row and the move sheet"), the
// computer's list under a row (#764) at phone size. Into or Out of the
// category, an amount filled in with what the row needs, then a line per
// place the money can come from or go to, each saying what it will have.
// One tap on a line moves the money, with Undo in a snack bar. More than a
// side has is said with the numbers on its line and still goes through
// (warn, don't block). It took the place of a page with a Move button
// (#528).

/// Opens Move money for [category], into it when [inward] (by default
/// when it has nothing left); after a move says so with an Undo.
Future<void> _openMove(
  BuildContext context, {
  required PhoneStore store,
  required PhoneCategory category,
  bool? inward,
}) async {
  final moved = await showModalBottomSheet<({PhoneActed done, String said})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Mid.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) =>
        _MoveSheet(store: store, category: category, inward: inward),
  );
  if (moved == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        persist: false,
        duration: phoneSnackTime,
        key: const ValueKey('move-done'),
        backgroundColor: Mid.raised,
        content: Text(moved.said, style: onest(15, color: Mid.ink)),
        action: SnackBarAction(
          label: context.t.ledgerUndo,
          textColor: Mid.blue,
          onPressed: () => unawaited(store.replay(moved.done.undo)),
        ),
      ),
    );
}

/// What Move money can trade with: [category] null is Not assigned;
/// [heading] the line over it, "Needs money", when it starts that part.
typedef _Trade = ({PhoneCategory? category, int left, String? heading});

class _MoveSheet extends StatefulWidget {
  const _MoveSheet({required this.store, required this.category, this.inward});
  final PhoneStore store;
  final PhoneCategory category;
  final bool? inward;

  @override
  State<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends State<_MoveSheet> {
  late final TextEditingController _amount;
  late bool _inward;
  bool _noAmount = false, _busy = false;

  PhoneStore get _store => widget.store;
  PhoneCategory get _here => widget.category;
  Currency get _currency => _here.currency;
  int get _left => leftNow(_here, _store.waiting);

  @override
  void initState() {
    super.initState();
    _inward = widget.inward ?? (_left <= 0 || _here.needMinor > 0);
    _amount = TextEditingController(text: _opensWith);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// Coming in, what the row needs: the figure the row already says.
  /// A row spent ahead by a paycheck needs nothing, but opens with what
  /// it is below zero, as the computer's does.
  String get _opensWith {
    final fill = _here.needMinor > 0
        ? _here.needMinor
        : (_left < 0 ? -_left : 0);
    return _inward && fill > 0 ? typedAmount(fill, _currency) : '';
  }

  void _turn(bool inward) {
    if (inward == _inward) return;
    setState(() {
      _inward = inward;
      _amount.text = _opensWith;
      _noAmount = false;
    });
  }

  int? get _notAssigned => _store.snapshot.sums
      .where((s) => s.pool.currency == _currency)
      .map((s) => s.pool.notAssigned)
      .firstOrNull;

  /// The lines: coming in, only what holds money, the most first; going
  /// out, Not assigned, then the categories that need money, then the
  /// rest.
  List<_Trade> _offered(Words t) {
    final others = [
      for (final c in _store.categories)
        if (c.id != _here.id &&
            !c.transfer &&
            !c.madeHere &&
            !c.isIncome &&
            c.currency == _currency &&
            int.tryParse(c.id) != null)
          c,
    ];
    final none = _notAssigned;
    if (_inward) {
      final having = [
        for (final c in others)
          if (leftNow(c, _store.waiting) > 0)
            (
              category: c,
              left: leftNow(c, _store.waiting),
              heading: null as String?,
            ),
      ]..sort((a, b) => b.left.compareTo(a.left));
      return [
        // Covering what's overspent costs Not assigned nothing, so it is
        // offered then even at nothing.
        if (none != null && (none > 0 || _left < 0))
          (category: null, left: none, heading: null),
        ...having,
      ];
    }
    final needing = [
      for (final c in others)
        if (c.needMinor > 0) c,
    ];
    return [
      if (none != null) (category: null, left: none, heading: null),
      for (final (i, c) in needing.indexed)
        (
          category: c,
          left: leftNow(c, _store.waiting),
          heading: i == 0 ? t.planMoveNeedsHeading : null,
        ),
      for (final c in others)
        if (c.needMinor <= 0)
          (category: c, left: leftNow(c, _store.waiting), heading: null),
    ];
  }

  String _money(int v) => formatMoney(v, currency: _currency);
  String _short(int v) => formatShort(v, currency: _currency);

  int? get _typed {
    final typed = _amount.text.trim();
    if (typed.isEmpty) return null;
    final a = parseAmount(typed, _currency);
    return a == null || a <= 0 ? null : a;
  }

  /// What a tap on [c]'s line moves: the amount typed; with none, going
  /// out to a category that needs money, what it needs, as far as this
  /// row's money goes. Null: there's no amount to move yet.
  int? _amountFor(_Trade c) {
    final typed = _typed;
    if (typed != null) return typed;
    final need = c.category?.needMinor ?? 0;
    if (_inward || need <= 0 || _left <= 0) return null;
    return need < _left ? need : _left;
  }

  /// What the other side will have once [c]'s line is tapped, and whether
  /// that is past what it has, as the computer's list says it.
  ({String text, bool past})? _then(Words t, _Trade c) {
    final amount = _amountFor(c);
    if (amount == null) return null;
    if (c.category == null) {
      // From Not assigned into a category that is overspent: what covers
      // the overspending takes nothing, since that already came off.
      final covers = _left < 0 ? -_left : 0;
      final has = _left > 0 ? _left : 0;
      final after = _inward
          ? c.left - (amount > covers ? amount - covers : 0)
          : c.left + (amount < has ? amount : has);
      if (_inward && covers > 0 && after >= 0) {
        return (
          text: amount <= covers
              ? t.planMoveStaysNotAssigned(_money(after), _short(amount))
              : t.planMoveThenNotAssignedPart(_money(after), _short(covers)),
          past: false,
        );
      }
      return after >= 0
          ? (text: t.planMoveThenNotAssigned(_money(after)), past: false)
          : (text: t.planMoveThenTooMuch(_money(-after)), past: true);
    }
    final after = _inward ? c.left - amount : c.left + amount;
    // Taken from a payment being saved for: it says what that does to the
    // payment, in the stronger ink.
    if (_inward && after >= 0) {
      if (c.category!.ready case final r? when r.ready - amount < r.whole) {
        final ready = r.ready > amount ? r.ready - amount : 0;
        return (
          text: t.planMoveThenReady(_short(ready), _short(r.whole)),
          past: true,
        );
      }
    }
    return after >= 0
        ? (text: t.planMoveThenLeft(_money(after)), past: false)
        : (text: t.planMoveThenOverspent(_money(-after)), past: _inward);
  }

  /// Going out, the plain words when more goes than this row has, or what
  /// a payment being saved for will have ready after.
  String? _warning(Words t) {
    final amount = _typed;
    if (_inward || amount == null) return null;
    if (amount <= _left) {
      if (_here.ready case final r? when r.ready - amount < r.whole) {
        return t.planMoveWarnReady(
          _here.name,
          _short(r.ready > amount ? r.ready - amount : 0),
          _short(r.whole),
        );
      }
      return null;
    }
    final short = _money(amount - _left);
    return _left >= 0
        ? t.planMoveWarn(_here.name, _money(_left), short)
        : t.planMoveWarnOver(_here.name, _money(-_left), short);
  }

  Future<void> _go(_Trade c) async {
    final t = context.t;
    final amount = _amountFor(c);
    if (amount == null) {
      setState(() => _noAmount = true);
      return;
    }
    final from = _inward ? c.category : _here;
    final to = _inward ? _here : c.category;
    setState(() => _busy = true);
    final PhoneActed done;
    try {
      done = await _store.actRow(
        PhoneMove(
          from == null ? null : int.parse(from.id),
          to == null ? null : int.parse(to.id),
          amount,
        ),
      );
    } catch (e) {
      debugPrint('Moving money on the phone failed: $e');
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: phoneSnackTime,
            key: const ValueKey('move-refused'),
            backgroundColor: Mid.raised,
            content: Text(
              t.ledgerCouldntSave,
              style: onest(15, color: Mid.ink),
            ),
          ),
        );
      return;
    }
    if (!mounted) return;
    final shown = _money(amount);
    final said = switch ((from, to)) {
      (final f?, final c?) => t.planMoved(shown, f.name, c.name),
      (null, final c?) => t.planMovedMore(shown, c.name),
      (final f?, null) => t.planMovedBack(shown, f.name),
      _ => '',
    };
    Navigator.of(context).pop((done: done, said: said));
  }

  Widget _way(String label, bool inward, Key key) {
    final on = _inward == inward;
    return Expanded(
      child: Semantics(
        selected: on,
        button: true,
        child: Material(
          color: on ? Mid.blue : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(10),
            onTap: () => _turn(inward),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(
                      15,
                      weight: on ? 600 : 400,
                      color: on ? Mid.onAccent : Mid.ink2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _line(Words t, _Trade c) {
    final then = _then(t, c);
    final need = c.category?.needMinor ?? 0;
    // Going out with no amount typed, a category that needs money says
    // what it needs, and what a tap moves when this row has less.
    final needs = !_inward && _typed == null && need > 0
        ? (_left > 0 && need > _left
              ? t.phoneMoveNeedsGets(_money(need), _money(_left))
              : t.planMoveNeeds(_money(need)))
        : null;
    final under = then?.text ?? needs;
    final has = c.category == null && c.left < 0
        // Not assigned below zero is assigned too much, never overspent.
        ? Text(
            t.planKeyOverAssignedPart(_money(-c.left)),
            style: onest(15, color: Mid.coral, tabular: true),
          )
        : c.left < 0
        ? Text(
            t.planMoveOverspent(_money(-c.left)),
            style: onest(15, color: Mid.coral, tabular: true),
          )
        : Text(
            _money(c.left),
            style: onest(
              16,
              weight: 600,
              color: c.left == 0 ? Mid.ink3 : Mid.ink,
              tabular: true,
            ),
          );
    return InkWell(
      key: ValueKey('move-choice-${c.category?.id ?? 'none'}'),
      onTap: _busy ? null : () => unawaited(_go(c)),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Mid.rule)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.category?.name ?? t.planKeyNotAssigned,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(16, weight: 500),
                  ),
                  // Money put by for later, beside money for this month.
                  if ((c.category?.buildingUp ?? false) && c.left >= 0)
                    Text(t.planBuildingUp, style: onest(13, color: Mid.green)),
                  if (under != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        under,
                        key: ValueKey('move-then-${c.category?.id ?? 'none'}'),
                        style: onest(
                          13,
                          color: then?.past ?? false ? Mid.coral : Mid.ink2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            has,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final offered = _offered(t);
    final warning = _warning(t);
    final height = MediaQuery.sizeOf(context).height;
    return Padding(
      // Above the keyboard while the amount is typed.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Mid.ink3.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Text(t.planMoveMoney, style: onest(19, weight: 700)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Mid.ground,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  children: [
                    _way(
                      t.planMoveInto(_here.name),
                      true,
                      const ValueKey('move-into'),
                    ),
                    _way(
                      t.planMoveOutOf(_here.name),
                      false,
                      const ValueKey('move-out'),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: TextField(
                key: const ValueKey('move-amount'),
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() => _noAmount = false),
                style: onest(20, weight: 600, tabular: true),
                decoration: InputDecoration(
                  labelText: t.planMoveAmount,
                  errorText: _noAmount ? t.planMoveEnterAmount : null,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            if (warning != null)
              Padding(
                key: const ValueKey('move-warning'),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(warning, style: onest(15, color: Mid.coral)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              // What a tap does, with the amount, before it's tapped.
              child: Text(
                switch (_typed) {
                  final a? =>
                    _inward
                        ? t.phoneMoveTapFrom(_short(a))
                        : t.phoneMoveTapTo(_short(a)),
                  null => _inward ? t.planMoveFrom : t.planMoveTo,
                },
                key: const ValueKey('move-heading'),
                style: onest(14, color: Mid.ink2),
              ),
            ),
            Flexible(
              child: offered.isEmpty
                  ? Padding(
                      key: const ValueKey('move-nothing'),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        t.planMoveNothingFrom,
                        style: onest(15, color: Mid.ink2),
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final c in offered) ...[
                          if (c.heading case final h?)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                              child: Text(
                                h,
                                style: onest(13, weight: 600, color: Mid.ink2),
                              ),
                            ),
                          _line(t, c),
                        ],
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: TextButton(
                key: const ValueKey('move-cancel'),
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: Mid.blue,
                  textStyle: onest(17),
                ),
                child: Text(t.ledgerCancel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
