import 'dart:math';
import '../models/auction_models.dart';

class BidAdvice {
  final String verdict; // STRONG_BUY | BUY | FAIR | SKIP | BLOCKED
  final String verdictLabel;
  final int maxSafeBid;
  final int expectedPrice;
  final int minReserveAfter;
  final int slotsNeededForMin;
  final int overseasLeft;
  final String? blockReason;
  final List<String> reasons;
  final List<String> missingChecklist;
  final double deltaOverall;
  final double deltaStats;
  final int deltaBalance;
  final int deltaChemistry;

  const BidAdvice({
    required this.verdict,
    required this.verdictLabel,
    required this.maxSafeBid,
    required this.expectedPrice,
    required this.minReserveAfter,
    required this.slotsNeededForMin,
    required this.overseasLeft,
    this.blockReason,
    required this.reasons,
    required this.missingChecklist,
    required this.deltaOverall,
    required this.deltaStats,
    required this.deltaBalance,
    required this.deltaChemistry,
  });
}

class _SquadScore {
  final int overall;
  final double statsScore;
  final int balance;
  final int valueScore;
  final int chemistry;

  const _SquadScore({
    required this.overall,
    required this.statsScore,
    required this.balance,
    required this.valueScore,
    required this.chemistry,
  });
}

class BidAdvisor {
  static bool _hasTrait(List<AuctionPlayer> players, String keyword) {
    final k = keyword.toLowerCase();
    return players.any((p) => p.traits.any((tr) => tr.toLowerCase().contains(k)));
  }

  static bool _playerHasTrait(AuctionPlayer p, String keyword) {
    final k = keyword.toLowerCase();
    return p.traits.any((tr) => tr.toLowerCase().contains(k));
  }

  static double _playerStatScore(AuctionPlayer p) {
    final baseRating = p.rating.toDouble();
    final s = p.stats;
    if (s == null || s.isEmpty) return baseRating;
    final m = max(1.0, (s['m'] as num?)?.toDouble() ?? 15.0);
    final expBonus = min(5.0, m / 35.0);
    double raw = baseRating;
    if (p.role == 'BOWL') {
      final wpm = ((s['w'] as num?)?.toDouble() ?? 0.0) / m;
      final econ = (s['econ'] as num?)?.toDouble() ?? 8.5;
      raw = 58.0 + min(20.0, wpm * 12.5) + min(18.0, max(0.0, (10.2 - econ) * 5.6)) + expBonus;
    } else if (p.role == 'AR') {
      final rpm = ((s['r'] as num?)?.toDouble() ?? 0.0) / m;
      final wpm = ((s['w'] as num?)?.toDouble() ?? 0.0) / m;
      final sr = (s['sr'] as num?)?.toDouble() ?? 135.0;
      raw = 58.0 + min(15.0, rpm * 0.55) + min(15.0, wpm * 13.0) + min(8.0, max(0.0, (sr - 115.0) * 0.18)) + expBonus;
    } else {
      final rpm = ((s['r'] as num?)?.toDouble() ?? 0.0) / m;
      final sr = (s['sr'] as num?)?.toDouble() ?? 130.0;
      raw = 56.0 + min(20.0, rpm * 0.58) + min(20.0, max(0.0, (sr - 110.0) * 0.34)) + expBonus;
    }
    final clamped = raw.clamp(55.0, 99.0).toDouble();
    return clamped * 0.4 + baseRating * 0.6;
  }

  static int _minBase(AuctionRules rules) {
    if (rules.currencyMode == 'LAKHS') return 50;
    return max(10, rules.customIncrement);
  }

  static int _minReserve(AuctionRules rules, int squadCountAfter) {
    final remainingMin = max(0, rules.minSquad - squadCountAfter);
    return remainingMin * _minBase(rules);
  }

  static _SquadScore _scoreSquad(List<AuctionPlayer> players, AuctionRules rules, String mode) {
    final minReq = rules.minSquad > 0
        ? rules.minSquad
        : (mode == 'SPRINT_5' ? 5 : (mode == 'CLASSIC_11' ? 11 : 15));
    final totalPurse = rules.purse > 0 ? rules.purse : 12000;
    final count = players.length;
    if (count == 0) {
      return const _SquadScore(overall: 0, statsScore: 0, balance: 0, valueScore: 0, chemistry: 0);
    }

    final bat = players.where((p) => p.role == 'BAT').length;
    final bowl = players.where((p) => p.role == 'BOWL').length;
    final ar = players.where((p) => p.role == 'AR').length;
    final wk = players.where((p) => p.role == 'WK').length;
    final overseas = players.where((p) => p.overseas).length;
    final indianCount = count - overseas;

    final topCap = mode == 'SPRINT_5' ? 5 : 11;
    final scored = players.map((p) => (p, _playerStatScore(p))).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    final topSlice = scored.take(topCap).toList();
    final statsScore = topSlice.fold<double>(0.0, (s, x) => s + x.$2) / max(1, topSlice.length);

    int balance = 0;
    if (wk >= 1) balance += 20;
    final minBat = mode == 'SPRINT_5' ? 1 : 3;
    final minBowl = mode == 'SPRINT_5' ? 1 : 3;
    final minAr = mode == 'SPRINT_5' ? 1 : 2;
    balance += bat >= minBat ? 22 : bat * 6;
    balance += bowl >= minBowl ? 22 : bowl * 6;
    balance += ar >= minAr ? 16 : ar * 7;
    if (_hasTrait(players, 'death')) balance += 5;
    if (_hasTrait(players, 'powerplay bowler') || _hasTrait(players, 'swing')) balance += 5;
    if (_hasTrait(players, 'spin')) balance += 5;
    if (_hasTrait(players, 'finish') || _hasTrait(players, 'power hitter')) balance += 5;
    balance = min(100, balance);

    final fairPerSlot = totalPurse / max(1, minReq);
    final totalVal = scored.fold<double>(0.0, (sum, entry) {
      final p = entry.$1;
      final expected = max(50.0, fairPerSlot * (entry.$2 / 82.0));
      final paid = max(1, p.soldPrice ?? p.basePrice).toDouble();
      final ratio = paid / expected;
      final v = ratio <= 1.0 ? min(100.0, 88.0 + (1.0 - ratio) * 12.0) : max(45.0, 88.0 - (ratio - 1.0) * 34.0);
      return sum + v;
    });
    final valueScore = (totalVal / count).round();

    int chemistry = 0;
    if (_hasTrait(players, 'captain')) chemistry += 30;
    if (_hasTrait(players, 'opener') || _hasTrait(players, 'anchor')) chemistry += 25;
    if (indianCount >= 4 || indianCount / count >= 0.5) chemistry += 25;
    chemistry += count >= minReq ? 20 : ((count / max(1, minReq)) * 20).round();
    chemistry = min(100, chemistry);

    final overall = min(
      99,
      (statsScore * 0.4 + balance * 0.35 + valueScore * 0.15 + chemistry * 0.1).round(),
    );
    return _SquadScore(
      overall: overall,
      statsScore: statsScore,
      balance: balance,
      valueScore: valueScore,
      chemistry: chemistry,
    );
  }

  static BidAdvice evaluate(AuctionRoomSnapshot room, AuctionTeam team, AuctionPlayer player) {
    final rules = room.rules;
    final mode = room.mode;
    final squad = team.players;
    final minReq = rules.minSquad > 0
        ? rules.minSquad
        : (mode == 'SPRINT_5' ? 5 : (mode == 'CLASSIC_11' ? 11 : 15));
    final totalPurse = rules.purse > 0 ? rules.purse : 12000;
    final minBase = _minBase(rules);
    final nextBid = room.currentHighestTeamId == null ? player.basePrice : room.nextBidAmount;
    final slotsNeededForMin = max(0, minReq - squad.length);
    final minReserveAfter = _minReserve(rules, squad.length + 1);
    final osUsed = team.overseasCount;
    final overseasLeft = max(0, rules.maxOverseas - osUsed);

    final minBat = mode == 'SPRINT_5' ? 1 : 3;
    final minBowl = mode == 'SPRINT_5' ? 1 : 3;
    final minAr = mode == 'SPRINT_5' ? 1 : 2;
    final bat = squad.where((p) => p.role == 'BAT').length;
    final bowl = squad.where((p) => p.role == 'BOWL').length;
    final ar = squad.where((p) => p.role == 'AR').length;
    final wk = squad.where((p) => p.role == 'WK').length;
    final indianCount = squad.length - osUsed;

    final missing = <String>[];
    if (wk < 1) missing.add('WK');
    if (bat < minBat) missing.add('BAT ${bat}/$minBat');
    if (bowl < minBowl) missing.add('BOWL ${bowl}/$minBowl');
    if (ar < minAr) missing.add('AR ${ar}/$minAr');
    if (!_hasTrait(squad, 'death')) missing.add('Death');
    if (!_hasTrait(squad, 'powerplay bowler') && !_hasTrait(squad, 'swing')) missing.add('PP/Swing');
    if (!_hasTrait(squad, 'spin')) missing.add('Spin');
    if (!_hasTrait(squad, 'finish') && !_hasTrait(squad, 'power hitter')) missing.add('Finisher');
    if (!_hasTrait(squad, 'captain')) missing.add('Captain');
    if (!_hasTrait(squad, 'opener') && !_hasTrait(squad, 'anchor')) missing.add('Opener');
    if (squad.isNotEmpty && indianCount < 4 && indianCount / squad.length < 0.5) missing.add('Indian ≥50%');

    // Hard rule blocks
    String? blockReason;
    if (squad.length >= rules.maxSquad) {
      blockReason = 'Squad full (${squad.length}/${rules.maxSquad})';
    } else if (player.overseas && overseasLeft <= 0) {
      blockReason = 'Overseas quota full (${rules.maxOverseas})';
    } else if (nextBid > team.purse) {
      blockReason = 'Insufficient purse';
    } else if (team.purse - nextBid < minReserveAfter) {
      blockReason = 'Breaks min squad reserve';
    }

    final fairPerSlot = totalPurse / max(1, minReq);
    final pScore = _playerStatScore(player);
    final basePrice = player.basePrice > 0 ? player.basePrice : minBase;
    final expectedPrice = max(basePrice, (fairPerSlot * (pScore / 82.0)).round());
    final hardCap = max(0, team.purse - minReserveAfter);

    final before = _scoreSquad(squad, rules, mode);
    final simulated = player.copy()..soldPrice = nextBid;
    final after = _scoreSquad([...squad, simulated], rules, mode);
    final deltaOverall = (after.overall - before.overall).toDouble();
    final deltaStats = after.statsScore - before.statsScore;
    final deltaBalance = after.balance - before.balance;
    final deltaChemistry = after.chemistry - before.chemistry;

    final reasons = <String>[];
    if (player.role == 'WK' && wk < 1) reasons.add('WK needed (+20)');
    if (player.role == 'BAT' && bat < minBat) reasons.add('BAT slot needed');
    if (player.role == 'BOWL' && bowl < minBowl) reasons.add('BOWL slot needed');
    if (player.role == 'AR' && ar < minAr) reasons.add('AR slot needed');
    if (!_hasTrait(squad, 'death') && _playerHasTrait(player, 'death')) reasons.add('Death bowler (+5)');
    if (!_hasTrait(squad, 'powerplay bowler') &&
        !_hasTrait(squad, 'swing') &&
        (_playerHasTrait(player, 'powerplay bowler') || _playerHasTrait(player, 'swing'))) {
      reasons.add('Powerplay/Swing (+5)');
    }
    if (!_hasTrait(squad, 'spin') && _playerHasTrait(player, 'spin')) reasons.add('Spinner (+5)');
    if (!_hasTrait(squad, 'finish') &&
        !_hasTrait(squad, 'power hitter') &&
        (_playerHasTrait(player, 'finish') || _playerHasTrait(player, 'power hitter'))) {
      reasons.add('Finisher (+5)');
    }
    if (!_hasTrait(squad, 'captain') && _playerHasTrait(player, 'captain')) reasons.add('Captain (+30)');
    if (!_hasTrait(squad, 'opener') &&
        !_hasTrait(squad, 'anchor') &&
        (_playerHasTrait(player, 'opener') || _playerHasTrait(player, 'anchor'))) {
      reasons.add('Opener/Anchor (+25)');
    }
    if (deltaStats >= 0.8) {
      reasons.add('Upgrades Top XI');
    }

    int maxSafeBid;
    if (blockReason != null) {
      maxSafeBid = 0;
    } else if (slotsNeededForMin > 0) {
      final runningOut = room.upcomingCount <= slotsNeededForMin * 2.2 || slotsNeededForMin <= 2;
      if (runningOut) {
        maxSafeBid = min(hardCap, max(basePrice, (expectedPrice * 1.45).round()));
        if (!reasons.contains('Fill min squad')) reasons.add('Fill min squad');
      } else {
        final perSlotBudget = team.purse / max(1, slotsNeededForMin);
        double factor = 1.0;
        if (deltaBalance >= 15) factor += 0.20;
        else if (deltaBalance >= 5) factor += 0.10;
        if (deltaChemistry >= 20) factor += 0.14;
        if (deltaStats >= 1.2) factor += 0.12;
        else if (deltaStats >= 0.4) factor += 0.06;
        final capFromValue = (expectedPrice * min(1.32, factor)).round();
        final capFromPacing = slotsNeededForMin >= 4 && pScore < 88
            ? max(basePrice, (perSlotBudget * 2.0).round())
            : hardCap;
        maxSafeBid = min(hardCap, min(capFromPacing, max(basePrice, capFromValue)));
      }
    } else {
      if (deltaOverall <= 0 && deltaStats <= 0.4 && deltaBalance <= 0 && deltaChemistry <= 0) {
        maxSafeBid = 0;
      } else {
        double factor = 0.92;
        if (deltaOverall >= 2 || deltaStats >= 1.6) factor = 1.25;
        else if (deltaOverall >= 1 || deltaStats >= 0.8) factor = 1.10;
        if (deltaBalance >= 15) factor += 0.15;
        if (deltaChemistry >= 20) factor += 0.10;
        maxSafeBid = min(hardCap, (expectedPrice * factor).round());
      }
    }

    if (player.overseas && overseasLeft <= 2 && pScore < 82 && deltaBalance < 10 && slotsNeededForMin > 0) {
      maxSafeBid = min(maxSafeBid, basePrice);
      reasons.add('Save OS quota');
    }

    String verdict;
    String verdictLabel;
    if (blockReason != null) {
      verdict = 'BLOCKED';
      verdictLabel = 'BLOCKED';
    } else if (maxSafeBid == 0 || nextBid > maxSafeBid * 1.12) {
      verdict = 'SKIP';
      verdictLabel = 'SKIP';
    } else if (nextBid <= maxSafeBid * 0.82 && (deltaBalance >= 5 || deltaChemistry >= 15 || deltaStats >= 0.8 || slotsNeededForMin > 0)) {
      verdict = 'STRONG_BUY';
      verdictLabel = 'STRONG BUY';
    } else if (nextBid <= maxSafeBid) {
      verdict = 'BUY';
      verdictLabel = 'BUY';
    } else {
      verdict = 'FAIR';
      verdictLabel = 'CAREFUL';
    }

    return BidAdvice(
      verdict: verdict,
      verdictLabel: verdictLabel,
      maxSafeBid: maxSafeBid,
      expectedPrice: expectedPrice,
      minReserveAfter: minReserveAfter,
      slotsNeededForMin: slotsNeededForMin,
      overseasLeft: overseasLeft,
      blockReason: blockReason,
      reasons: reasons,
      missingChecklist: missing,
      deltaOverall: deltaOverall,
      deltaStats: deltaStats,
      deltaBalance: deltaBalance,
      deltaChemistry: deltaChemistry,
    );
  }
}
