part of 'service.dart';

extension _ModifierHistory on _Request {
  // The device-scoped idempotency receipt is inserted once, in the same
  // account transaction as consumption. Its serial id orders simultaneous
  // requests from different devices. Never log the raw request or credentials.
  void recordModifier(Receipt receipt) {
    final item = body['item'] as String;
    final balance = item.startsWith('current')
        ? body['expectedCentiseconds'] as int
        : null;
    final prepaid = balance == null ? 0 : scalePrepaid(item, balance);
    receipt.modifierDay = today;
    receipt.modifierUse = jsonEncode({
      'item': item,
      'usedAt': _iso(now),
      if (item == 'shieldGold' || item == 'shieldDiamond')
        'habitIds': [for (final t in tasks) t.uid]
      else if (item.startsWith('shield') || item.startsWith('boost'))
        'habitIds': body['habitIds'],
      if (item == 'convert' || item.startsWith('extend'))
        'ticketIds': body['ticketIds'],
      'balanceBefore': ?balance,
      if (prepaid > 0) 'adjustedBy': -prepaid,
    });
  }

  // Multiplying a wallet with a provisional excess also multiplies that
  // excess. Attribute only its marginal effect, including 1.5x rounding.
  int scalePrepaid(String item, int balance) {
    final prepaid = game['prepaidBonus'] as Json?;
    if (prepaid == null) return 0;
    final factor = int.parse(item.substring(7));
    int multiply(int n) => (n * factor + 50) ~/ 100;
    var base = balance;
    for (final id in prepaid.keys) {
      final excess = prepaid[id] as int;
      final covered = min(base, excess);
      prepaid[id] =
          excess - covered + multiply(base) - multiply(base - covered);
      base -= covered;
    }
    return balance - base;
  }

  Future<_ModifierReplay> modifierHistory(String habit, String day) async {
    final records = await Receipt.db.find(
      db,
      where: (r) =>
          r.owner.equals(owner) &
          (r.modifierDay > day) &
          (r.modifierDay <= today),
      orderBy: (r) => r.id,
      transaction: tx,
    );
    final replay = _ModifierReplay();
    for (final receipt in records) {
      final use = jsonDecode(receipt.modifierUse!) as Json;
      final item = use['item'] as String;
      if (item.startsWith('current') ||
          (use['habitIds'] as List?)?.contains(habit) == true) {
        (replay.byDay[receipt.modifierDay!] ??= []).add((receipt, use));
      }
    }
    return replay;
  }
}

class _ModifierReplay {
  final byDay = <String, List<(Receipt, Json)>>{};
  final changed = <Receipt>[];

  // Replay only effects on the corrected streak and the missing credit.
  // The day's next-bonus factor is already frozen in AmethystDay. Transfers,
  // redemptions, ticket extensions and inventory changes stay committed.
  (int, int, int) apply(
    String day,
    int percent,
    int shields,
    int credit,
    int historicalPoints,
    int historicalShields,
  ) {
    for (final (receipt, use) in byDay[day] ?? const <(Receipt, Json)>[]) {
      final item = use['item'] as String;
      if (item.startsWith('boost')) {
        final amount = int.parse(item.substring(5));
        percent += amount;
        historicalPoints -= amount;
      } else if (item.startsWith('shield')) {
        final amount = item == 'shieldDiamond' ? 2 : 1;
        shields += amount;
        historicalShields -= amount;
      } else if (item.startsWith('current') && credit != 0) {
        final factor = int.parse(item.substring(7));
        // Round the whole corrected balance once, even for two approvals
        // in reverse order or odd centiseconds at 150%.
        int multiply(int n) => (n * factor + 50) ~/ 100;
        final adjusted = use['adjustedBy'] as int? ?? 0;
        final before = (use['balanceBefore'] as int) + adjusted;
        // A decrease can only reverse the part still in this balance.
        final delta = max(-before, credit);
        use['adjustedBy'] = adjusted + delta;
        credit += multiply(before + delta) - multiply(before) - delta;
        receipt.modifierUse = jsonEncode(use);
        changed.add(receipt);
      }
    }
    // Older builds recorded only net changes between daily snapshots.
    // Preserve that residual even when the upgrade happened mid-day.
    return (
      percent + max(0, historicalPoints),
      shields + max(0, historicalShields),
      credit,
    );
  }
}
