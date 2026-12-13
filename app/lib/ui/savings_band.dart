part of 'ledger_screen.dart';

/// The Savings step the person is on, in the card beside the Budget page's
/// sum (#753; first a band under it, owner, 2026-11-17, #487: "I want the budget screen to encourage
/// them to feed money into these categories and track their progress …
/// something on the budget page that shows what step the user is on";
/// sketch A of three). The step's picture, the four marks, its name (a
/// click opens Savings), its progress, and, while money is spare after
/// every plan has its share, Savings' own Assign button.
class _StepBand extends StatelessWidget {
  const _StepBand({
    required this.r,
    required this.step,
    required this.currency,
    required this.offers,
    required this.onAssign,
    required this.onOpen,
  });

  final Readiness r;

  /// [Readiness.current]: the first step not done and not skipped.
  final ReadyStep step;

  /// Savings' own ([savingsCurrency]).
  final Currency currency;

  /// The period on screen is the one today is in, and the budget has
  /// begun: the step counts what the Safety net holds today, so only there
  /// does a click move it.
  final bool offers;

  /// Assign was clicked: the new total for today's period of the Safety
  /// net, or on step 2 of the category that pays the debt, what undo calls
  /// it, and what to say when that fills the step.
  final void Function(
    AccountInfo category,
    int total,
    String undo,
    String? full,
  )
  onAssign;

  /// The step's name was clicked: Savings.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    String m(int v) => formatShort(v, currency: currency);
    final fundStep = step == ReadyStep.oneMonth || step == ReadyStep.moreMonths;
    final target = r.targetOf(step);
    final (:words, :value) = stepProgress(t, r, step, currency);
    final category = r.fundCategories.length == 1
        ? r.fundCategories.single
        : null;
    final offer = offers && fundStep && category != null ? r.offerFor(step) : 0;
    // Step 2: this month's extra, to the category that pays the debt it
    // goes to first.
    final extra = offers && step == ReadyStep.consumerDebt
        ? r.extraOffer
        : null;
    Widget assign(
      Key key,
      int amount,
      AccountInfo to,
      VoidCallback onTap, {
      required double most,
    }) => Padding(
      padding: const EdgeInsets.only(left: 14),
      // A long category name ends in an ellipsis; the bar beside it
      // keeps its room.
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: most),
        child: BarButton(
          key: key,
          label: t.planFundAssign(m(amount), to.name),
          color: Mid.blue,
          onTap: onTap,
        ),
      ),
    );
    // No frame of its own: it sits in the card beside the Budget page's
    // sum (#753). Two lines: the marks, the step's name and how far it is;
    // then its bar, as wide as the card allows, and its one button.
    return Row(
      key: const ValueKey('step-band'),
      children: [
        ExcludeSemantics(child: SavingsPicture(stepPicture(step), size: 44)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StepMarkers(r: r, step: step),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Hoverable(
                          key: const ValueKey('step-band-title'),
                          onTap: onOpen,
                          builder: (hover) => Text(
                            stepTitle(t, step),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: onest(
                              15,
                              weight: 600,
                              color: hover ? Mid.blue : Mid.ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (words != null)
                    Text(
                      words,
                      key: const ValueKey('step-band-progress'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: onest(13, color: Mid.ink2, tabular: true),
                    ),
                ],
              ),
              if (value != null ||
                  (offer > 0 && category != null) ||
                  extra != null) ...[
                const SizedBox(height: 8),
                // The button takes no more than the row can give with a
                // little bar left beside it.
                LayoutBuilder(
                  builder: (context, box) {
                    final most = (box.maxWidth - 14 - 40).clamp(80.0, 360.0);
                    return Row(
                      children: [
                        Expanded(
                          child: value == null
                              ? const SizedBox()
                              : StepBar(
                                  value: value,
                                  done: false,
                                  muted: false,
                                  width: null,
                                ),
                        ),
                        if (offer > 0 && category != null)
                          assign(
                            const ValueKey('step-band-assign'),
                            offer,
                            category,
                            () => onAssign(
                              category,
                              r.fundAssigned + offer,
                              t.planAssignUndo(m(offer), category.name),
                              offer < target - r.fundLeft
                                  ? null
                                  : step == ReadyStep.oneMonth
                                  ? t.planBandFull(category.name, m(target))
                                  : t.planBandFullMonths(
                                      category.name,
                                      m(target),
                                      r.monthsTarget,
                                    ),
                            ),
                            most: most,
                          ),
                        if (extra != null)
                          assign(
                            const ValueKey('step-band-extra'),
                            extra.offer,
                            extra.category,
                            () => onAssign(
                              extra.category,
                              extra.total,
                              t.planAssignUndo(
                                m(extra.offer),
                                extra.category.name,
                              ),
                              null,
                            ),
                            most: most,
                          ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
