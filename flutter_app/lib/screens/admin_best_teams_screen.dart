import 'dart:math';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../config/app_fonts.dart';
import '../data/ipl_preset.dart';
import '../models/auction_models.dart';
import '../utils/formatters.dart';

class AdminBestTeamsScreen extends StatefulWidget {
  const AdminBestTeamsScreen({super.key});

  @override
  State<AdminBestTeamsScreen> createState() => _AdminBestTeamsScreenState();
}

class _ModeSpec {
  final String key;
  final String label;
  final int purse;
  final int size;
  final int maxOs;
  final int minWk;
  final int minBat;
  final int minAr;
  final int minBowl;
  final int topCap;

  const _ModeSpec({
    required this.key,
    required this.label,
    required this.purse,
    required this.size,
    required this.maxOs,
    required this.minWk,
    required this.minBat,
    required this.minAr,
    required this.minBowl,
    required this.topCap,
  });
}

class _ScoredPlayer {
  final AuctionPlayer player;
  final double statScore;
  const _ScoredPlayer(this.player, this.statScore);

  bool hasTrait(String kw) {
    final k = kw.toLowerCase();
    return player.traits.any((tr) => tr.toLowerCase().contains(k));
  }

  bool get isDeath => hasTrait('death');
  bool get isPowerplay => hasTrait('powerplay bowler') || hasTrait('swing');
  bool get isSpinner => hasTrait('spin');
  bool get isFinisher => hasTrait('finish') || hasTrait('power hitter');
  bool get isCaptain => hasTrait('captain');
  bool get isOpenerOrAnchor => hasTrait('opener') || hasTrait('anchor');
}

class _SquadEval {
  final List<_ScoredPlayer> players;
  final int wk;
  final int bat;
  final int ar;
  final int bowl;
  final int overseas;
  final double statsScore;
  final int balanceScore;
  final int chemistryScore;
  final int fairValueScore;
  final int fairOverall;
  final int smartOverall;
  final bool hasDeath;
  final bool hasPowerplay;
  final bool hasSpinner;
  final bool hasFinisher;
  final bool hasCaptain;
  final bool hasOpenerOrAnchor;
  final int baseSum;
  final double expectedSum;

  const _SquadEval({
    required this.players,
    required this.wk,
    required this.bat,
    required this.ar,
    required this.bowl,
    required this.overseas,
    required this.statsScore,
    required this.balanceScore,
    required this.chemistryScore,
    required this.fairValueScore,
    required this.fairOverall,
    required this.smartOverall,
    required this.hasDeath,
    required this.hasPowerplay,
    required this.hasSpinner,
    required this.hasFinisher,
    required this.hasCaptain,
    required this.hasOpenerOrAnchor,
    required this.baseSum,
    required this.expectedSum,
  });
}

class _AdminBestTeamsScreenState extends State<AdminBestTeamsScreen> {
  static const _bgCanvas = Color(0xFFEEF3FA);
  static const _navyDark = Color(0xFF0A1638);
  static const _navy = Color(0xFF0E2666);
  static const _ink = Color(0xFF0F172A);
  static const _inkSoft = Color(0xFF334155);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _gold = Color(0xFFF5B700);
  static const _goldDeep = Color(0xFFB45309);
  static const _emerald = Color(0xFF059669);
  static const _blue = Color(0xFF1D4ED8);

  static const List<_ModeSpec> _modes = [
    _ModeSpec(
      key: 'CLASSIC_11',
      label: '11-Classic',
      purse: 9000,
      size: 11,
      maxOs: 4,
      minWk: 1,
      minBat: 4,
      minAr: 2,
      minBowl: 4,
      topCap: 11,
    ),
    _ModeSpec(
      key: 'SPRINT_5',
      label: '5-Sprint',
      purse: 6000,
      size: 5,
      maxOs: 2,
      minWk: 1,
      minBat: 1,
      minAr: 1,
      minBowl: 1,
      topCap: 5,
    ),
    _ModeSpec(
      key: 'MEGA',
      label: 'IPL Mega',
      purse: 12000,
      size: 15,
      maxOs: 8,
      minWk: 1,
      minBat: 3,
      minAr: 2,
      minBowl: 3,
      topCap: 11,
    ),
  ];

  int _modeIndex = 0;
  bool _showBackup = false;
  String _gemRole = 'ALL'; // ALL | WK | BAT | AR | BOWL

  late final List<_ScoredPlayer> _pool;
  final Map<String, _SquadEval> _dreamCache = {};
  final Map<String, _SquadEval> _backupCache = {};

  @override
  void initState() {
    super.initState();
    _pool = _buildScoredPool();
    for (final m in _modes) {
      final dream = _pickOptimalSquad(_pool, m, const <String>{});
      _dreamCache[m.key] = _evaluateSquad(dream, m);
      final exclude = dream.map((x) => x.player.name.toLowerCase()).toSet();
      final backup = _pickOptimalSquad(_pool, m, exclude);
      _backupCache[m.key] = _evaluateSquad(backup, m);
    }
  }

  List<_ScoredPlayer> _buildScoredPool() {
    final hidden = AppConfig.hiddenPlayers;
    final seen = <String>{};
    final out = <_ScoredPlayer>[];
    for (final p in [...IplPreset.buildPlayers(), ...AppConfig.customPlayers]) {
      final key = p.name.trim().toLowerCase();
      if (key.isEmpty || seen.contains(key) || hidden.contains(key)) continue;
      seen.add(key);
      out.add(_ScoredPlayer(p, _computeStatScore(p)));
    }
    out.sort((a, b) => b.statScore.compareTo(a.statScore));
    return out;
  }

  /// Exact mirror of `computePlayerStatScore` in server/src/auctionEngine.js.
  double _computeStatScore(AuctionPlayer p) {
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
    final clamped = raw.clamp(55.0, 99.0);
    return clamped * 0.4 + baseRating * 0.6;
  }

  List<_ScoredPlayer> _pickOptimalSquad(
    List<_ScoredPlayer> all,
    _ModeSpec mode,
    Set<String> excludedLower,
  ) {
    final available = all
        .where((sp) => !excludedLower.contains(sp.player.name.trim().toLowerCase()))
        .toList();

    final picked = <_ScoredPlayer>[];
    final pickedKeys = <String>{};

    int osCount() => picked.where((x) => x.player.overseas).length;
    int roleCount(String r) => picked.where((x) => x.player.role == r).length;

    int minNeeded(String r) {
      switch (r) {
        case 'WK':
          return mode.minWk;
        case 'BAT':
          return mode.minBat;
        case 'AR':
          return mode.minAr;
        case 'BOWL':
          return mode.minBowl;
        default:
          return 0;
      }
    }

    // Step 1: Pick highest-scoring Indian core players first only when needed to keep OS room,
    // actually greedily pick best per required role keeping enough slots for remaining roles + OS cap.
    final roleOrder = ['WK', 'AR', 'BOWL', 'BAT'];
    for (final role in roleOrder) {
      final need = minNeeded(role);
      while (roleCount(role) < need && picked.length < mode.size) {
        final canTakeOs = osCount() < mode.maxOs;
        // Prefer leaving OS headroom for other high-value roles (especially BOWL/AR in 5-Sprint/11-Classic).
        final candidate = available.firstWhere(
          (sp) =>
              sp.player.role == role &&
              !pickedKeys.contains(sp.player.name.toLowerCase()) &&
              (!sp.player.overseas || canTakeOs),
          orElse: () => available.firstWhere(
            (sp) => sp.player.role == role && !pickedKeys.contains(sp.player.name.toLowerCase()),
            orElse: () => available.first,
          ),
        );
        if (pickedKeys.contains(candidate.player.name.toLowerCase())) break;
        if (candidate.player.role != role) break;
        if (candidate.player.overseas && !canTakeOs) {
          final indFallback = available.where(
            (sp) =>
                sp.player.role == role &&
                !sp.player.overseas &&
                !pickedKeys.contains(sp.player.name.toLowerCase()),
          );
          if (indFallback.isEmpty) break;
          final f = indFallback.first;
          picked.add(f);
          pickedKeys.add(f.player.name.toLowerCase());
        } else {
          picked.add(candidate);
          pickedKeys.add(candidate.player.name.toLowerCase());
        }
      }
    }

    // Step 2: Fill remaining slots with highest-scoring available players within OS cap.
    for (final sp in available) {
      if (picked.length >= mode.size) break;
      final key = sp.player.name.toLowerCase();
      if (pickedKeys.contains(key)) continue;
      if (sp.player.overseas && osCount() >= mode.maxOs) continue;
      picked.add(sp);
      pickedKeys.add(key);
    }

    // Step 3: Repair any missing bonus traits via highest-value same-role (or surplus-slot) swaps.
    final traitChecks = <bool Function(_ScoredPlayer)>[
      (x) => x.isDeath,
      (x) => x.isPowerplay,
      (x) => x.isSpinner,
      (x) => x.isFinisher,
      (x) => x.isCaptain,
      (x) => x.isOpenerOrAnchor,
    ];

    bool preservesAllTraitsAfterSwap(List<_ScoredPlayer> list, int removeIdx, _ScoredPlayer add) {
      final test = List<_ScoredPlayer>.from(list);
      test[removeIdx] = add;
      for (final check in traitChecks) {
        if (list.any(check) && !test.any(check)) return false;
      }
      return true;
    }

    for (final check in traitChecks) {
      if (picked.any(check)) continue;
      final candidates = available
          .where((sp) => check(sp) && !pickedKeys.contains(sp.player.name.toLowerCase()))
          .toList();
      if (candidates.isEmpty) continue;

      double bestDelta = -9999;
      int bestOutIdx = -1;
      _ScoredPlayer? bestIn;

      for (final cand in candidates) {
        for (int i = 0; i < picked.length; i++) {
          final out = picked[i];
          final roleOk = cand.player.role == out.player.role || roleCount(out.player.role) > minNeeded(out.player.role);
          if (!roleOk) continue;
          final nextOs = osCount() - (out.player.overseas ? 1 : 0) + (cand.player.overseas ? 1 : 0);
          if (nextOs > mode.maxOs) continue;
          if (!preservesAllTraitsAfterSwap(picked, i, cand)) continue;
          final delta = cand.statScore - out.statScore;
          if (delta > bestDelta) {
            bestDelta = delta;
            bestOutIdx = i;
            bestIn = cand;
          }
        }
      }

      if (bestOutIdx != -1 && bestIn != null) {
        pickedKeys.remove(picked[bestOutIdx].player.name.toLowerCase());
        picked[bestOutIdx] = bestIn;
        pickedKeys.add(bestIn.player.name.toLowerCase());
      }
    }

    // Order cleanly: WK -> BAT -> AR -> BOWL, then highest score first.
    const roleRank = {'WK': 0, 'BAT': 1, 'AR': 2, 'BOWL': 3};
    picked.sort((a, b) {
      final rc = (roleRank[a.player.role] ?? 9).compareTo(roleRank[b.player.role] ?? 9);
      if (rc != 0) return rc;
      return b.statScore.compareTo(a.statScore);
    });
    return picked;
  }

  _SquadEval _evaluateSquad(List<_ScoredPlayer> players, _ModeSpec mode) {
    final count = players.length;
    final wk = players.where((x) => x.player.role == 'WK').length;
    final bat = players.where((x) => x.player.role == 'BAT').length;
    final ar = players.where((x) => x.player.role == 'AR').length;
    final bowl = players.where((x) => x.player.role == 'BOWL').length;
    final overseas = players.where((x) => x.player.overseas).length;
    final indian = count - overseas;

    final topSlice = [...players]..sort((a, b) => b.statScore.compareTo(a.statScore));
    final cap = min(mode.topCap, topSlice.length);
    final statsScore = cap > 0
        ? topSlice.take(cap).fold<double>(0.0, (s, x) => s + x.statScore) / cap
        : 0.0;

    final hasDeath = players.any((x) => x.isDeath);
    final hasPowerplay = players.any((x) => x.isPowerplay);
    final hasSpinner = players.any((x) => x.isSpinner);
    final hasFinisher = players.any((x) => x.isFinisher);
    final hasCaptain = players.any((x) => x.isCaptain);
    final hasOpenerOrAnchor = players.any((x) => x.isOpenerOrAnchor);

    int balance = 0;
    if (wk >= 1) balance += 20;
    if (bat >= mode.minBat) {
      balance += 22;
    } else {
      balance += bat * 6;
    }
    if (bowl >= mode.minBowl) {
      balance += 22;
    } else {
      balance += bowl * 6;
    }
    if (ar >= mode.minAr) {
      balance += 16;
    } else {
      balance += ar * 7;
    }
    if (hasDeath) balance += 5;
    if (hasPowerplay) balance += 5;
    if (hasSpinner) balance += 5;
    if (hasFinisher) balance += 5;
    balance = min(100, balance);

    int chemistry = 0;
    if (hasCaptain) chemistry += 30;
    if (hasOpenerOrAnchor) chemistry += 25;
    if (count > 0 && (indian >= 4 || indian / count >= 0.5)) chemistry += 25;
    chemistry += count >= mode.size ? 20 : ((count / max(1, mode.size)) * 20).round();
    chemistry = min(100, chemistry);

    const fairValue = 88;
    const smartValue = 90; // ~0.8x expected price
    final fairOverall = count == 0
        ? 0
        : min(99, (statsScore * 0.40 + balance * 0.35 + fairValue * 0.15 + chemistry * 0.10).round());
    final smartOverall = count == 0
        ? 0
        : min(99, (statsScore * 0.40 + balance * 0.35 + smartValue * 0.15 + chemistry * 0.10).round());

    final fairPerSlot = mode.purse / max(1, mode.size);
    final baseSum = players.fold<int>(0, (s, x) => s + x.player.basePrice);
    final expectedSum = players.fold<double>(
      0.0,
      (s, x) => s + max(50.0, fairPerSlot * (x.statScore / 82.0)),
    );

    return _SquadEval(
      players: players,
      wk: wk,
      bat: bat,
      ar: ar,
      bowl: bowl,
      overseas: overseas,
      statsScore: statsScore,
      balanceScore: balance,
      chemistryScore: chemistry,
      fairValueScore: fairValue,
      fairOverall: fairOverall,
      smartOverall: smartOverall,
      hasDeath: hasDeath,
      hasPowerplay: hasPowerplay,
      hasSpinner: hasSpinner,
      hasFinisher: hasFinisher,
      hasCaptain: hasCaptain,
      hasOpenerOrAnchor: hasOpenerOrAnchor,
      baseSum: baseSum,
      expectedSum: expectedSum,
    );
  }

  List<_ScoredPlayer> _hiddenGems() {
    return _pool
        .where((sp) => sp.player.basePrice <= 100 && (_gemRole == 'ALL' || sp.player.role == _gemRole))
        .take(15)
        .toList();
  }

  List<String> _shortTraits(_ScoredPlayer sp) {
    final tags = <String>[];
    if (sp.isDeath) tags.add('Death');
    if (sp.isPowerplay) tags.add('PP');
    if (sp.isSpinner) tags.add('Spin');
    if (sp.isFinisher) tags.add('Fin');
    if (sp.isCaptain) tags.add('Capt');
    if (sp.isOpenerOrAnchor) tags.add('Open');
    return tags;
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'WK':
        return const Color(0xFF7C3AED);
      case 'BAT':
        return const Color(0xFF1D4ED8);
      case 'AR':
        return const Color(0xFF059669);
      case 'BOWL':
        return const Color(0xFFDC2626);
      default:
        return _navy;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.canUseBidAdvisor) {
      return Theme(
        data: ThemeData.light(useMaterial3: true),
        child: Scaffold(
          backgroundColor: _bgCanvas,
          appBar: AppBar(
            backgroundColor: _navyDark,
            foregroundColor: Colors.white,
            title: const Text('Access Restricted'),
          ),
          body: const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'This guide is enabled only for authorized accounts.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ink),
              ),
            ),
          ),
        ),
      );
    }

    final mode = _modes[_modeIndex];
    final eval = (_showBackup ? _backupCache[mode.key] : _dreamCache[mode.key])!;
    final gems = _hiddenGems();
    final safePerSlot = mode.purse / mode.size;

    return Theme(
      data: ThemeData.light(useMaterial3: true),
      child: Scaffold(
        backgroundColor: _bgCanvas,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(68),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_navyDark, _navy]),
              border: const Border(bottom: BorderSide(color: _gold, width: 3)),
              boxShadow: [BoxShadow(color: _navyDark.withOpacity(0.18), blurRadius: 14, offset: const Offset(0, 4))],
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: _gold.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: _gold.withOpacity(0.75), width: 1.4),
                      ),
                      child: const Icon(Icons.emoji_events_rounded, color: _gold, size: 21),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Best Winning Teams',
                            style: TextStyle(color: Colors.white, fontSize: 17.5, fontWeight: FontWeight.w900),
                          ),
                          Text(
                            'Private Guide • Auto-calculated',
                            style: TextStyle(color: Color(0xFFFDE68A), fontSize: 10.5, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: _gold.withOpacity(0.5)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_rounded, size: 11, color: _gold),
                          const SizedBox(width: 3),
                          Text(
                            AppConfig.isAdmin ? 'ADMIN' : 'VIP',
                            style: const TextStyle(color: _gold, fontSize: 9.8, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            children: [
              // Mode Switcher
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  children: [
                    for (int i = 0; i < _modes.length; i++)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _modeIndex = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _modeIndex == i ? _navyDark : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _modes[i].label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w800,
                                color: _modeIndex == i ? _gold : _muted,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Summary Score Card
              _buildSummaryCard(mode, eval, safePerSlot),
              const SizedBox(height: 12),

              // Dream / Backup Toggle
              Row(
                children: [
                  Expanded(
                    child: _SquadSwitchChip(
                      label: 'Dream Team (${_dreamCache[mode.key]!.fairOverall}–${_dreamCache[mode.key]!.smartOverall})',
                      icon: Icons.star_rounded,
                      active: !_showBackup,
                      onTap: () => setState(() => _showBackup = false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SquadSwitchChip(
                      label: 'Backup Smart (${_backupCache[mode.key]!.fairOverall}–${_backupCache[mode.key]!.smartOverall})',
                      icon: Icons.shield_rounded,
                      active: _showBackup,
                      onTap: () => setState(() => _showBackup = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Best Team Bordered Grid Table
              _buildTeamTable(eval.players),
              const SizedBox(height: 12),

              // 6 Bonus Traits Checklist
              _buildTraitChecklist(eval),
              const SizedBox(height: 14),

              // Hidden Gems Section
              _buildHiddenGemsHeader(),
              const SizedBox(height: 8),
              _buildGemsTable(gems),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(_ModeSpec mode, _SquadEval eval, double safePerSlot) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_navyDark, _navy],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _gold.withOpacity(0.55), width: 1.3),
        boxShadow: [
          BoxShadow(color: _navyDark.withOpacity(0.22), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _gold.withOpacity(0.15),
                  border: Border.all(color: _gold, width: 2.2),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${eval.fairOverall}',
                      style: AppFonts.display(size: 24, color: _gold),
                    ),
                    const Text(
                      'A+ PTS',
                      style: TextStyle(fontSize: 8.2, fontWeight: FontWeight.w900, color: Color(0xFFFDE68A)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${mode.label} • ${_showBackup ? 'Backup Smart' : 'Dream'} ${eval.players.length}/${mode.size}',
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Smart buys (≤0.8x expected): ~${eval.smartOverall} PTS',
                      style: const TextStyle(fontSize: 11.2, fontWeight: FontWeight.w700, color: Color(0xFF6EE7B7)),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        _MiniRoleTag('WK ${eval.wk}'),
                        _MiniRoleTag('BAT ${eval.bat}'),
                        _MiniRoleTag('AR ${eval.ar}'),
                        _MiniRoleTag('BOWL ${eval.bowl}'),
                        _MiniRoleTag('OS ${eval.overseas}/${mode.maxOs}', accent: _gold),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _ScoreStatBox(label: 'STATS (40%)', value: eval.statsScore.toStringAsFixed(1)),
              const SizedBox(width: 6),
              _ScoreStatBox(label: 'BAL (35%)', value: '${eval.balanceScore}'),
              const SizedBox(width: 6),
              _ScoreStatBox(label: 'CHEM (10%)', value: '${eval.chemistryScore}'),
              const SizedBox(width: 6),
              _ScoreStatBox(
                label: 'AVG BUDGET',
                value: AuctionFormatters.formatMoney(safePerSlot.round(), 'LAKHS'),
                gold: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Purse: ${AuctionFormatters.formatMoney(mode.purse, 'LAKHS')}  •  Base Total: ${AuctionFormatters.formatMoney(eval.baseSum, 'LAKHS')}  •  Expected: ${AuctionFormatters.formatMoney(eval.expectedSum.round(), 'LAKHS')}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10.2, fontWeight: FontWeight.w700, color: Color(0xFFDBEAFE)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamTable(List<_ScoredPlayer> players) {
    return _GridTableShell(
      child: Column(
        children: [
          _tableHeader(const [
            ('PLAYER / TRAITS', 46, Alignment.centerLeft),
            ('ROLE', 14, Alignment.center),
            ('TAG', 10, Alignment.center),
            ('SCORE', 16, Alignment.center),
            ('BASE', 14, Alignment.center),
          ]),
          for (int i = 0; i < players.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: _border),
            _buildPlayerRow(players[i], tinted: i.isOdd),
          ],
        ],
      ),
    );
  }

  Widget _buildGemsTable(List<_ScoredPlayer> gems) {
    if (gems.isEmpty) {
      return _GridTableShell(
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: Text('No low-base players found in this role.', style: TextStyle(color: _muted, fontWeight: FontWeight.w700)),
          ),
        ),
      );
    }
    return _GridTableShell(
      child: Column(
        children: [
          _tableHeader(const [
            ('HIDDEN GEM (≤₹1 Cr)', 46, Alignment.centerLeft),
            ('ROLE', 14, Alignment.center),
            ('TAG', 10, Alignment.center),
            ('SCORE', 16, Alignment.center),
            ('BASE', 14, Alignment.center),
          ]),
          for (int i = 0; i < gems.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: _border),
            _buildPlayerRow(gems[i], tinted: i.isOdd),
          ],
        ],
      ),
    );
  }

  Widget _buildPlayerRow(_ScoredPlayer sp, {required bool tinted}) {
    final p = sp.player;
    final tags = _shortTraits(sp);
    final roleColor = _roleColor(p.role);

    return Container(
      color: tinted ? const Color(0xFFF6F9FF) : Colors.white,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 46,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.2, fontWeight: FontWeight.w900, color: _ink),
                    ),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 3.5,
                        runSpacing: 2.5,
                        children: [
                          for (final t in tags)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: const Color(0xFFFCD34D), width: 0.7),
                              ),
                              child: Text(
                                t,
                                style: const TextStyle(fontSize: 8.6, fontWeight: FontWeight.w800, color: _goldDeep),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1, color: _border),
            Expanded(
              flex: 14,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: roleColor.withOpacity(0.11),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    p.role,
                    style: TextStyle(fontSize: 9.8, fontWeight: FontWeight.w900, color: roleColor),
                  ),
                ),
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1, color: _border),
            Expanded(
              flex: 10,
              child: Center(
                child: Text(
                  p.overseas ? 'OS' : 'IN',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: p.overseas ? const Color(0xFFDC2626) : _emerald,
                  ),
                ),
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1, color: _border),
            Expanded(
              flex: 16,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      sp.statScore.toStringAsFixed(1),
                      style: AppFonts.display(size: 13.5, color: _navy),
                    ),
                    Text(
                      '★${p.rating}',
                      style: const TextStyle(fontSize: 9.2, fontWeight: FontWeight.w800, color: _goldDeep),
                    ),
                  ],
                ),
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1, color: _border),
            Expanded(
              flex: 14,
              child: Center(
                child: Text(
                  AuctionFormatters.formatMoney(p.basePrice, 'LAKHS'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 10.2, fontWeight: FontWeight.w800, color: _inkSoft),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTraitChecklist(_SquadEval eval) {
    final items = [
      ('Death', '+5 Bal', eval.hasDeath),
      ('PP / Swing', '+5 Bal', eval.hasPowerplay),
      ('Spinner', '+5 Bal', eval.hasSpinner),
      ('Finisher', '+5 Bal', eval.hasFinisher),
      ('Captain', '+30 Chem • −15 if none', eval.hasCaptain),
      ('Open/Anchor', '+25 Chem', eval.hasOpenerOrAnchor),
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '6 Bonus Traits Coverage',
            style: TextStyle(fontSize: 12.6, fontWeight: FontWeight.w900, color: _ink),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final it in items)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: it.$3 ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: it.$3 ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        it.$3 ? Icons.check_circle_rounded : Icons.cancel_rounded,
                        size: 13,
                        color: it.$3 ? _emerald : const Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${it.$1} (${it.$2})',
                        style: TextStyle(
                          fontSize: 10.2,
                          fontWeight: FontWeight.w800,
                          color: it.$3 ? const Color(0xFF065F46) : const Color(0xFF991B1B),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHiddenGemsHeader() {
    const roles = ['ALL', 'WK', 'BAT', 'AR', 'BOWL'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Icon(Icons.diamond_rounded, color: _blue, size: 17),
              SizedBox(width: 6),
              Text(
                'Top Hidden Gems (≤ ₹1 Cr Base)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _ink),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final r in roles)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.5),
                  child: GestureDetector(
                    onTap: () => setState(() => _gemRole = r),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: _gemRole == r ? _navy : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _gemRole == r ? _navy : _border),
                      ),
                      child: Text(
                        r,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.8,
                          fontWeight: FontWeight.w900,
                          color: _gemRole == r ? Colors.white : _muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _tableHeader(List<(String, int, Alignment)> cols) {
    return Container(
      decoration: const BoxDecoration(
        color: _navyDark,
        border: Border(bottom: BorderSide(color: _gold, width: 2.2)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < cols.length; i++) ...[
              if (i > 0) Container(width: 1, color: Colors.white.withOpacity(0.14)),
              Expanded(
                flex: cols[i].$2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                  child: Align(
                    alignment: cols[i].$3,
                    child: Text(
                      cols[i].$1,
                      style: const TextStyle(
                        fontSize: 9.0,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GridTableShell extends StatelessWidget {
  final Widget child;
  const _GridTableShell({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCBD5E1).withOpacity(0.8), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF060E27).withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: child,
      ),
    );
  }
}

class _SquadSwitchChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  const _SquadSwitchChip({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFFEF3C7) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
            width: active ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: active ? const Color(0xFFB45309) : const Color(0xFF64748B)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: active ? const Color(0xFF92400E) : const Color(0xFF475569),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniRoleTag extends StatelessWidget {
  final String text;
  final Color? accent;
  const _MiniRoleTag(this.text, {this.accent});

  @override
  Widget build(BuildContext context) {
    final c = accent ?? Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
      decoration: BoxDecoration(
        color: c.withOpacity(0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.withOpacity(0.35), width: 0.8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 9.2, fontWeight: FontWeight.w800, color: c),
      ),
    );
  }
}

class _ScoreStatBox extends StatelessWidget {
  final String label;
  final String value;
  final bool gold;
  const _ScoreStatBox({required this.label, required this.value, this.gold = false});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: gold ? const Color(0xFFF5B700).withOpacity(0.18) : Colors.white.withOpacity(0.09),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: gold ? const Color(0xFFF5B700).withOpacity(0.55) : Colors.white.withOpacity(0.15),
          ),
        ),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: gold ? const Color(0xFFFDE047) : Colors.white,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 7.6, fontWeight: FontWeight.w800, color: Color(0xFFBFDBFE)),
            ),
          ],
        ),
      ),
    );
  }
}
