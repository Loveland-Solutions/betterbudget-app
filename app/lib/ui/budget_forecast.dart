import 'package:flutter/material.dart';

import '../domain/forecast_bars.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/readiness.dart' show isSafetyNet;
import 'language.dart';
import 'theme.dart';

/// Until the person tells us, a bonus can move the forecast's estimate of
/// where the Safety net is kept. Choosing a bank never moves any money.
class NetAccountQuestion extends StatelessWidget {
  const NetAccountQuestion({
    super.key,
    required this.data,
    required this.net,
    required this.amount,
    required this.choose,
  });
  final LedgerData data;
  final AccountInfo net;
  final int amount;
  final ValueChanged<AccountInfo> choose;

  @override
  Widget build(BuildContext context) {
    if (amount <= 0 || !isSafetyNet(net)) return const SizedBox.shrink();
    final banks = data.openAccounts
        .where(
          (a) =>
              a.budgetId == net.budgetId &&
              a.currency == net.currency &&
              hasForecastBars(a),
        )
        .toList();
    final current = data.accounts[data.paidFrom[net.id]];
    if (banks.length < 2 ||
        (current != null &&
            !current.deleted &&
            !current.archived &&
            current.currency == net.currency &&
            current.budgetId == net.budgetId)) {
      return const SizedBox.shrink();
    }
    final t = context.t;
    String money(int v) => formatShort(v, currency: net.currency);
    return Padding(
      key: const ValueKey('net-account'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            t.netAccountQuestion(money(amount)),
            style: onest(15, weight: 600),
          ),
          PopupMenuButton<AccountInfo>(
            key: const ValueKey('choose-net-account'),
            onSelected: choose,
            itemBuilder: (_) => [
              for (final a in banks)
                PopupMenuItem(
                  value: a,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.name),
                      if (data.balanceOf(a.id) case final balance
                          when balance < amount)
                        Text(
                          t.netAccountLow(a.name, money(balance)),
                          style: onest(13, color: Mid.coral),
                        )
                      else
                        Text(
                          money(data.balanceOf(a.id)),
                          style: onest(13, color: Mid.ink2),
                        ),
                    ],
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.planPaidFromChoose,
                    style: onest(15, weight: 600, color: Mid.blue),
                  ),
                  Icon(Icons.arrow_drop_down, color: Mid.blue),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
