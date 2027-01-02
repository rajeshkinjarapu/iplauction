import 'dart:math';
import '../models/auction_models.dart';

class WinningRuleItem {
  final String id;
  final String category; // ROLES | SPECIALISTS | CHEMISTRY
  final String label;
  final String bonusLabel;
  final int current;
  final int target;
  final bool done;
  final List<AuctionPlayer> matchedPlayers;
  final String hint;

  const WinningRuleItem({
    required this.id,
    required this.category,
    required this.label,
    required this.bonusLabel,
    required this.current,
    required this.target,
    required this.done,
    required this.matchedPlayers,
    required this.hint,
  });
}

class PlayerPointsImpact {
  final AuctionPlayer player;
  final double playerScore; // 0-99 effective score (internal; not raw rating)
  final int valueScore; // 0-100 value-for-money score
  final int marginalDelta; // overallScore(with) - overallScore(without)
  final int soloContribution; // weighted share of overall score
  final List<String> unlockedTags;

  const PlayerPointsImpact({
    required this.player,
    required this.playerScore,
    required this.valueScore,
    required this.marginalDelta,
    required this.soloContribution,
    required this.unlockedTags,
  });
}

class WinningReport {
  final int overallScore;
  final String grade;
  final int statsScore;
  final int balanceScore;
  final int valueScore;
  final int chemistryScore;
  final int completedCount;
  final int totalCount;
  final List<WinningRuleItem> rules;
  final List<PlayerPointsImpact> playerImpacts;

  const WinningReport({
    required this.overallScore,
    required this.grade,
    required this.statsScore,
    required this.balanceScore,
    required this.valueScore,
    required this.chemistryScore,
    required this.completedCount,
    required this.totalCount,
    required this.rules,
    required this.playerImpacts,
  });

  List<WinningRuleItem> byCategory(String cat) =>
      rules.where((r) => r.category == cat).toList();
}

class WinningTracker {
  static double _num(dynamic v, double fallback) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? fallback;
  }

  static bool _matchesTrait(AuctionPlayer p, String keyword) {
    final k = keyword.toLowerCase();
    return p.traits.any((tr) => tr.toLowerCase().contains(k));
  }

  static List<AuctionPlayer> _playersWithTrait(
    List<AuctionPlayer> players,
    List<String> keywords,
  ) {
    return players
        .where((p) => keywords.any((k) => _matchesTrait(p, k)))
        .toList();
  }

  /// Exact mirror of server/src/auctionEngine.js computePlayerStatScore
  static double computePlayerStatScore(AuctionPlayer p) {
    final baseRating = p.rating > 0 ? p.rating.toDouble() : 75.0;
    final s = p.stats;
    if (s == null || s.isEmpty) return baseRating;

    final m = max(1.0, _num(s['m'], 15));
    final expBonus = min(5.0, m / 35.0);
    double raw = baseRating;

    if (p.role == 'BOWL') {
      final wpm = _num(s['w'], 0) / m;
      final econ = _num(s['econ'], 8.5);
      raw = 58 + min(20.0, wpm * 12.5) + min(18.0, max(0.0, (10.2 - econ) * 5.6)) + expBonus;
    } else if (p.role == 'AR') {
      final rpm = _num(s['r'], 0) / m;
      final wpm = _num(s['w'], 0) / m;
      final sr = _num(s['sr'], 135);
      raw = 58 +
          min(15.0, rpm * 0.55) +
          min(15.0, wpm * 13.0) +
          min(8.0, max(0.0, (sr - 115) * 0.18)) +
          expBonus;
    } else {
      final rpm = _num(s['r'], 0) / m;
      final sr = _num(s['sr'], 130);
      raw = 56 + min(20.0, rpm * 0.58) + min(20.0, max(0.0, (sr - 110) * 0.34)) + expBonus;
    }

    final clamped = raw.clamp(55.0, 99.0);
    return clamped * 0.4 + baseRating * 0.6;
  }

  static int _valueScoreForPlayer(
    AuctionPlayer p,
    double statScore,
    int totalPurse,
    int minReq,
  ) {
    final fairPerSlot = totalPurse / max(1, minReq);
    final expected = max(50.0, fairPerSlot * (statScore / 82.0));
    final paid = max(1, p.soldPrice ?? p.retentionPrice ?? p.basePrice).toDouble();
    final ratio = paid / expected;
    final v = ratio <= 1
        ? min(100.0, 88 + (1 - ratio) * 12)
        : max(45.0, 88 - (ratio - 1) * 34);
    return v.round();
  }

  static ({
    int overall,
    int stats,
    int balance,
    int value,
    int chemistry,
  }) _scoreSlice(
    List<AuctionPlayer> players,
    String mode,
    AuctionRules rules,
  ) {
    final count = players.length;
    if (count == 0) {
      return (overall: 0, stats: 0, balance: 0, value: 0, chemistry: 0);
    }
    final isSprint = mode == 'SPRINT_5';
    final minReq = rules.minSquad > 0
        ? rules.minSquad
        : (isSprint ? 5 : mode == 'CLASSIC_11' ? 11 : 15);
    final totalPurse = rules.purse > 0 ? rules.purse : 12000;
    final topCap = isSprint ? 5 : 11;

    final bat = players.where((p) => p.role == 'BAT').length;
    final bowl = players.where((p) => p.role == 'BOWL').length;
    final ar = players.where((p) => p.role == 'AR').length;
    final wk = players.where((p) => p.role == 'WK').length;
    final indianCount = players.where((p) => !p.overseas).length;

    final scored = players.map((p) => (p: p, score: computePlayerStatScore(p))).toList();
    final topSlice = [...scored]..sort((a, b) => b.score.compareTo(a.score));
    final takeTop = topSlice.take(topCap).toList();
    final statsScore = takeTop.isNotEmpty
        ? (takeTop.fold<double>(0, (s, x) => s + x.score) / takeTop.length)
        : 0.0;

    final hasDeath = _playersWithTrait(players, const ['death']).isNotEmpty;
    final hasPowerplay = _playersWithTrait(players, const ['powerplay bowler', 'swing']).isNotEmpty;
    final hasSpinner = _playersWithTrait(players, const ['spin']).isNotEmpty;
    final hasFinisher = _playersWithTrait(players, const ['finish', 'power hitter']).isNotEmpty;
    final hasCaptain = _playersWithTrait(players, const ['captain']).isNotEmpty;
    final hasOpenerOrAnchor = _playersWithTrait(players, const ['opener', 'anchor']).isNotEmpty;

    // 1. Balance & Phase Specialists (0-100, weight 35%)
    int balance = 0;
    if (wk >= 1) balance += 20;
    if (bat >= (isSprint ? 1 : 3)) {
      balance += 22;
    } else {
      balance += bat * 6;
    }
    if (bowl >= (isSprint ? 1 : 3)) {
      balance += 22;
    } else {
      balance += bowl * 6;
    }
    if (ar >= (isSprint ? 1 : 2)) {
      balance += 16;
    } else {
      balance += ar * 7;
    }
    if (hasDeath) balance += 5;
    if (hasPowerplay) balance += 5;
    if (hasSpinner) balance += 5;
    if (hasFinisher) balance += 5;
    balance = min(100, balance);

    // 2. Value-for-Money (0-100, weight 15%)
    final valSum = scored.fold<int>(
      0,
      (sum, x) => sum + _valueScoreForPlayer(x.p, x.score, totalPurse, minReq),
    );
    final valueScore = (valSum / count).round();

    // 3. Chemistry & Leadership (0-100, weight 10%)
    int chem = 0;
    if (hasCaptain) chem += 30;
    if (hasOpenerOrAnchor) chem += 25;
    if (indianCount >= 4 || indianCount / count >= 0.5) chem += 25;
    chem += count >= minReq ? 20 : ((count / max(1, minReq)) * 20).round();
    chem = min(100, chem);

    final base = (statsScore * 0.4 + balance * 0.35 + valueScore * 0.15 + chem * 0.1).round();
    return (
      overall: min(99, base),
      stats: statsScore.round(),
      balance: balance,
      value: valueScore,
      chemistry: chem,
    );
  }

  static String _gradeFor(int score) {
    if (score >= 90) return 'A+';
    if (score >= 82) return 'A';
    if (score >= 75) return 'B+';
    if (score >= 68) return 'B';
    return 'C';
  }

  static WinningReport evaluate(AuctionRoomSnapshot room, AuctionTeam? team) {
    final players = team?.players ?? const <AuctionPlayer>[];
    final mode = room.mode;
    final rulesCfg = room.rules;
    final isSprint = mode == 'SPRINT_5';
    final minReq = rulesCfg.minSquad > 0
        ? rulesCfg.minSquad
        : (isSprint ? 5 : mode == 'CLASSIC_11' ? 11 : 15);
    final totalPurse = rulesCfg.purse > 0 ? rulesCfg.purse : 12000;

    final current = _scoreSlice(players, mode, rulesCfg);

    final wkPlayers = players.where((p) => p.role == 'WK').toList();
    final batPlayers = players.where((p) => p.role == 'BAT').toList();
    final bowlPlayers = players.where((p) => p.role == 'BOWL').toList();
    final arPlayers = players.where((p) => p.role == 'AR').toList();
    final indPlayers = players.where((p) => !p.overseas).toList();

    final deathPlayers = _playersWithTrait(players, const ['death']);
    final ppPlayers = _playersWithTrait(players, const ['powerplay bowler', 'swing']);
    final spinPlayers = _playersWithTrait(players, const ['spin']);
    final finPlayers = _playersWithTrait(players, const ['finish', 'power hitter']);
    final capPlayers = _playersWithTrait(players, const ['captain']);
    final openPlayers = _playersWithTrait(players, const ['opener', 'anchor']);

    final batTarget = isSprint ? 1 : 3;
    final bowlTarget = isSprint ? 1 : 3;
    final arTarget = isSprint ? 1 : 2;
    final indianOk = players.isNotEmpty && (indPlayers.length >= 4 || indPlayers.length / players.length >= 0.5);

    final ruleItems = <WinningRuleItem>[
      // ROLES (Balance 35%)
      WinningRuleItem(
        id: 'role_wk',
        category: 'ROLES',
        label: 'Wicket-Keeper (WK)',
        bonusLabel: '+20 Bal',
        current: wkPlayers.length,
        target: 1,
        done: wkPlayers.isNotEmpty,
        matchedPlayers: wkPlayers,
        hint: wkPlayers.isNotEmpty ? 'Secured' : 'Need 1 WK',
      ),
      WinningRuleItem(
        id: 'role_bat',
        category: 'ROLES',
        label: 'Batsmen (BAT)',
        bonusLabel: '+22 Bal',
        current: batPlayers.length,
        target: batTarget,
        done: batPlayers.length >= batTarget,
        matchedPlayers: batPlayers,
        hint: batPlayers.length >= batTarget ? 'Complete' : 'Need ${batTarget - batPlayers.length} more',
      ),
      WinningRuleItem(
        id: 'role_bowl',
        category: 'ROLES',
        label: 'Bowlers (BOWL)',
        bonusLabel: '+22 Bal',
        current: bowlPlayers.length,
        target: bowlTarget,
        done: bowlPlayers.length >= bowlTarget,
        matchedPlayers: bowlPlayers,
        hint: bowlPlayers.length >= bowlTarget ? 'Complete' : 'Need ${bowlTarget - bowlPlayers.length} more',
      ),
      WinningRuleItem(
        id: 'role_ar',
        category: 'ROLES',
        label: 'All-Rounders (AR)',
        bonusLabel: '+16 Bal',
        current: arPlayers.length,
        target: arTarget,
        done: arPlayers.length >= arTarget,
        matchedPlayers: arPlayers,
        hint: arPlayers.length >= arTarget ? 'Complete' : 'Need ${arTarget - arPlayers.length} more',
      ),

      // SPECIALISTS (Balance 35%)
      WinningRuleItem(
        id: 'spec_death',
        category: 'SPECIALISTS',
        label: 'Death Over Bowler',
        bonusLabel: '+5 Bal',
        current: deathPlayers.length,
        target: 1,
        done: deathPlayers.isNotEmpty,
        matchedPlayers: deathPlayers,
        hint: deathPlayers.isNotEmpty ? 'Covered' : 'Buy a Death Bowler',
      ),
      WinningRuleItem(
        id: 'spec_pp',
        category: 'SPECIALISTS',
        label: 'Powerplay / Swing Bowler',
        bonusLabel: '+5 Bal',
        current: ppPlayers.length,
        target: 1,
        done: ppPlayers.isNotEmpty,
        matchedPlayers: ppPlayers,
        hint: ppPlayers.isNotEmpty ? 'Covered' : 'Buy a Swing / PP Bowler',
      ),
      WinningRuleItem(
        id: 'spec_spin',
        category: 'SPECIALISTS',
        label: 'Spinner',
        bonusLabel: '+5 Bal',
        current: spinPlayers.length,
        target: 1,
        done: spinPlayers.isNotEmpty,
        matchedPlayers: spinPlayers,
        hint: spinPlayers.isNotEmpty ? 'Covered' : 'Buy a Spinner',
      ),
      WinningRuleItem(
        id: 'spec_fin',
        category: 'SPECIALISTS',
        label: 'Finisher / Power Hitter',
        bonusLabel: '+5 Bal',
        current: finPlayers.length,
        target: 1,
        done: finPlayers.isNotEmpty,
        matchedPlayers: finPlayers,
        hint: finPlayers.isNotEmpty ? 'Covered' : 'Buy a Finisher',
      ),

      // CHEMISTRY & LEADERSHIP (10%)
      WinningRuleItem(
        id: 'chem_cap',
        category: 'CHEMISTRY',
        label: 'Captain Leader',
        bonusLabel: '+30 Chem',
        current: capPlayers.length,
        target: 1,
        done: capPlayers.isNotEmpty,
        matchedPlayers: capPlayers,
        hint: capPlayers.isNotEmpty ? 'Leader ready' : 'Buy a Captain',
      ),
      WinningRuleItem(
        id: 'chem_open',
        category: 'CHEMISTRY',
        label: 'Opener / Anchor',
        bonusLabel: '+25 Chem',
        current: openPlayers.length,
        target: 1,
        done: openPlayers.isNotEmpty,
        matchedPlayers: openPlayers,
        hint: openPlayers.isNotEmpty ? 'Top order set' : 'Buy an Opener/Anchor',
      ),
      WinningRuleItem(
        id: 'chem_ind',
        category: 'CHEMISTRY',
        label: 'Indian Core (≥4 or ≥50%)',
        bonusLabel: '+25 Chem',
        current: indPlayers.length,
        target: min(4, max(1, (minReq / 2).ceil())),
        done: indianOk,
        matchedPlayers: indPlayers.take(4).toList(),
        hint: indianOk ? 'Strong core' : 'Add Indian players',
      ),
      WinningRuleItem(
        id: 'chem_min',
        category: 'CHEMISTRY',
        label: 'Minimum Squad ($minReq)',
        bonusLabel: '+20 Chem',
        current: players.length,
        target: minReq,
        done: players.length >= minReq,
        matchedPlayers: const [],
        hint: players.length >= minReq ? 'Qualified!' : 'Need ${minReq - players.length} more',
      ),
    ];

    final completed = ruleItems.where((x) => x.done).length;

    // Per-Player Marginal Impact & Unlocked Tags
    final impacts = <PlayerPointsImpact>[];
    for (final p in players) {
      final stat = computePlayerStatScore(p);
      final val = _valueScoreForPlayer(p, stat, totalPurse, minReq);
      final without = players.where((x) => x.id != p.id).toList();
      final sliceWithout = _scoreSlice(without, mode, rulesCfg);
      final delta = max(0, current.overall - sliceWithout.overall);
      final soloShare = (stat * 0.4 / max(1, min(players.length, isSprint ? 5 : 11))).round();

      final tags = <String>[p.role];
      if (_matchesTrait(p, 'death')) tags.add('Death');
      if (_matchesTrait(p, 'powerplay bowler') || _matchesTrait(p, 'swing')) tags.add('PP');
      if (_matchesTrait(p, 'spin')) tags.add('Spin');
      if (_matchesTrait(p, 'finish') || _matchesTrait(p, 'power hitter')) tags.add('Finisher');
      if (_matchesTrait(p, 'captain')) tags.add('Captain');
      if (_matchesTrait(p, 'opener') || _matchesTrait(p, 'anchor')) tags.add('Opener');
      if (!p.overseas) tags.add('IND');

      impacts.add(PlayerPointsImpact(
        player: p,
        playerScore: stat,
        valueScore: val,
        marginalDelta: delta,
        soloContribution: soloShare,
        unlockedTags: tags.take(4).toList(),
      ));
    }
    impacts.sort((a, b) {
      final d = b.marginalDelta.compareTo(a.marginalDelta);
      if (d != 0) return d;
      return b.playerScore.compareTo(a.playerScore);
    });

    return WinningReport(
      overallScore: current.overall,
      grade: players.isEmpty ? '-' : _gradeFor(current.overall),
      statsScore: current.stats,
      balanceScore: current.balance,
      valueScore: current.value,
      chemistryScore: current.chemistry,
      completedCount: completed,
      totalCount: ruleItems.length,
      rules: ruleItems,
      playerImpacts: impacts,
    );
  }
}
