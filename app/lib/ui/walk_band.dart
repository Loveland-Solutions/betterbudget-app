part of 'ledger_screen.dart';

/// The first steps after setup, on the Budget page (owner, 2026-11-22,
/// #475, sketch B of three: "let's do B"; ADR 0004 "The first-time
/// walkthrough"). In the Savings band's spot, until the steps are done: the
/// steps named across its top, then one at a time, a sentence, the button
/// that opens the real window for it, and the way past it. A step is done
/// by what's in the ledger or by the person's own That's all or Not now, so
/// a quit comes back to it. The first asks what is kept for emergencies
/// (owner, 2026-12-26; asked at the end of setup until then) and puts it in
/// the Safety net itself.
class _WalkBand extends StatefulWidget {
  const _WalkBand({
    required this.walk,
    required this.onEmergency,
    required this.onAddBill,
    required this.onAddDay,
    required this.onAddDebtBill,
    required this.onPass,
  });

  /// Where the walk is: the step on screen and the ones around it.
  final Walk walk;

  /// This much more goes in the Safety net.
  final ValueChanged<int> onEmergency;

  final VoidCallback onAddBill;
  final VoidCallback onAddDay;
  final ValueChanged<AccountInfo> onAddDebtBill;

  /// That's all, or Not now: [label] is what undo calls it.
  final ValueChanged<String> onPass;

  @override
  State<_WalkBand> createState() => _WalkBandState();
}

class _WalkBandState extends State<_WalkBand> {
  late final _emergency = TextEditingController(
    text: switch (widget.walk) {
      Walk(:final net?, :final kept) when kept > 0 => _fieldAmount(
        kept,
        net.currency,
      ),
      _ => '',
    },
  );

  @override
  void dispose() {
    _emergency.dispose();
    super.dispose();
  }

  void _assign(int? amount) {
    if (amount != null && amount > 0) widget.onEmergency(amount);
  }

  String _name(Words t, WalkStep s) => switch (s) {
    WalkStep.emergency => t.walkStepEmergency,
    WalkStep.bills => t.walkStepBills,
    WalkStep.debts => t.walkStepDebts,
    WalkStep.dayToDay => t.planTypeDay,
    WalkStep.assign => t.walkStepAssign,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final Walk(:step, :steps, :bills, :days, :debt, :cardsNext, :waiting) =
        widget.walk;
    final walk = widget.walk;
    final net = walk.net;
    final saved = net?.currency ?? Currency.mnt;
    final typed = _emergency.text.trim();
    // What is typed: null when it can't be read, or is less than nothing.
    final amount = switch (typed.isEmpty ? 0 : parseAmount(typed, saved)) {
      final v? when v >= 0 => v,
      _ => null,
    };
    // Said, never refused: more than there is to assign.
    final over = step == WalkStep.emergency && (amount ?? 0) > walk.left;
    final nextPay = walk.nextPay;
    final at = steps.indexOf(step);
    final (
      String sentence,
      String? why,
      String pass,
      Widget? add,
    ) = switch (step) {
      WalkStep.emergency => (
        t.walkEmergency,
        amount == null
            ? t.setupCantRead(typed)
            : over
            ? walk.left > 0
                  ? t.budgetAssignOnly(formatGlance(walk.left, currency: saved))
                  : t.budgetAssignNone
            : t.walkEmergencyWhy(net?.name ?? ''),
        t.walkNotNow,
        // Offered once there's an amount for it to say.
        amount == null || amount == 0
            ? null
            : _PrimaryButton(
                key: const ValueKey('walk-emergency-assign'),
                label: t.planFundAssign(
                  formatShort(amount, currency: saved),
                  net?.name ?? '',
                ),
                tooltip: '',
                onTap: () => _assign(amount),
              ),
      ),
      WalkStep.bills => (
        bills == 0 ? t.walkBills : t.walkBillsSome(bills),
        cardsNext ? t.walkBillsWhyCards : t.walkBillsWhy,
        bills == 0 ? t.walkNotNow : t.walkAllBills,
        _PrimaryButton(
          key: const ValueKey('walk-add-bill'),
          label: t.walkAddBill,
          icon: Icons.add_rounded,
          tooltip: '',
          onTap: widget.onAddBill,
        ),
      ),
      WalkStep.debts => (
        t.walkDebt(
          debt?.account.name ?? '',
          formatShort(
            debt?.owes ?? 0,
            currency: debt?.account.currency ?? Currency.mnt,
          ),
        ),
        null,
        t.walkNotNow,
        debt == null
            ? null
            : _PrimaryButton(
                key: const ValueKey('walk-add-debt-bill'),
                label: t.walkAddDebtBill(debt.account.name),
                icon: Icons.add_rounded,
                tooltip: '',
                onTap: () => widget.onAddDebtBill(debt.account),
              ),
      ),
      WalkStep.dayToDay => (
        t.walkDay,
        t.walkDayWhy,
        days == 0 ? t.walkNotNow : t.walkAllDay,
        _PrimaryButton(
          key: const ValueKey('walk-add-day'),
          label: t.walkAddDay,
          icon: Icons.add_rounded,
          tooltip: '',
          onTap: widget.onAddDay,
        ),
      ),
      // Assign what's planned is already above, under the sum: the
      // band points to it rather than putting a second one here.
      WalkStep.assign => (
        walk.short
            ? t.walkAssignShort
            : !waiting
            ? t.walkAssign
            : nextPay != null
            ? t.walkAssignWait(sayDate(t, nextPay))
            : t.walkAssignNoPay,
        null,
        t.walkNotNow,
        null,
      ),
    };
    Widget marker(int i, WalkStep s) {
      final done = i < at, now = i == at;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: now ? Mid.blue : Colors.transparent,
              border: now
                  ? null
                  : Border.all(color: done ? Mid.green : Mid.ink3, width: 1.2),
            ),
            child: done
                ? Icon(Icons.check_rounded, size: 13, color: Mid.green)
                : Text(
                    '${i + 1}',
                    style: onest(
                      11.5,
                      weight: 600,
                      color: now ? Mid.onAccent : Mid.ink3,
                    ),
                  ),
          ),
          const SizedBox(width: 6),
          Text(
            _name(t, s),
            style: onest(
              12.5,
              weight: now ? 600 : 400,
              color: now ? Mid.ink : Mid.ink2,
            ),
          ),
        ],
      );
    }

    // No frame of its own: it sits in the card beside the sum, whose edge
    // is blue while it holds this (#753).
    return KeyedSubtree(
      key: const ValueKey('walk-band'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (i, s) in steps.indexed) ...[
                if (i > 0) Container(width: 22, height: 1, color: Mid.rule),
                KeyedSubtree(
                  key: ValueKey('walk-step-${s.name}'),
                  child: marker(i, s),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              final said = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sentence,
                    key: const ValueKey('walk-sentence'),
                    style: onest(15, weight: 600, height: 1.35),
                  ),
                  if (why != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      why,
                      key: const ValueKey('walk-why'),
                      style: onest(
                        13,
                        color: step == WalkStep.emergency && amount == null
                            ? Mid.coral
                            : over
                            ? Mid.note
                            : Mid.ink2,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              );
              final controls = [
                if (step == WalkStep.emergency) ...[
                  SizedBox(
                    width: 150,
                    height: 34,
                    child: TextField(
                      key: const ValueKey('walk-emergency'),
                      controller: _emergency,
                      inputFormatters: [GroupedAmount(saved)],
                      textAlign: TextAlign.right,
                      style: onest(13.5, tabular: true),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _assign(amount),
                      decoration: _fieldDecoration(
                        hint: formatRounded(0, currency: saved),
                        wrong: amount == null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                BarButton(
                  key: const ValueKey('walk-pass'),
                  label: pass,
                  onTap: () => widget.onPass(pass),
                ),
                if (add != null) ...[
                  const SizedBox(width: 8),
                  IntrinsicWidth(child: add),
                ],
              ];
              // The field and its button beside the question need the room;
              // on a small window they go under it.
              if (step == WalkStep.emergency && box.maxWidth < 760) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    said,
                    const SizedBox(height: 10),
                    Wrap(
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: controls,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: said),
                  const SizedBox(width: 16),
                  ...controls,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
