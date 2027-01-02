import 'package:flutter/material.dart';
import '../config/app_fonts.dart';
import '../data/ipl_preset.dart';
import '../models/auction_models.dart';
import '../utils/formatters.dart';
import '../widgets/team_logo_badge.dart';
import 'auction_room_screen.dart';

class SoloSetupScreen extends StatefulWidget {
  const SoloSetupScreen({super.key});

  @override
  State<SoloSetupScreen> createState() => _SoloSetupScreenState();
}

class _SoloSetupScreenState extends State<SoloSetupScreen> {
  static const _bgCanvas = Color(0xFFEEF3FA);
  static const _navyDark = Color(0xFF0A1638);
  static const _navy = Color(0xFF0E2666);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _gold = Color(0xFFF5B700);
  static const _emerald = Color(0xFF059669);

  late final List<AuctionModePreset> _soloModes;
  late final List<AuctionTeam> _teams;
  String _selectedMode = 'MEGA';
  String _selectedTeamId = 'csk';

  @override
  void initState() {
    super.initState();
    _soloModes = IplPreset.modes.where((m) => m.id != 'CUSTOM').toList();
    _teams = IplPreset.buildTeams();
  }

  void _startSolo() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => AuctionRoomScreen.solo(
          userTeamId: _selectedTeamId,
          mode: _selectedMode,
        ),
      ),
    );
  }

  (IconData, Color, Color) _modeStyle(String id) {
    switch (id) {
      case 'CLASSIC_11':
        return (Icons.star_rounded, const Color(0xFF7C3AED), const Color(0xFFF5F3FF));
      case 'SPRINT_5':
        return (Icons.bolt_rounded, const Color(0xFFDC2626), const Color(0xFFFEF2F2));
      default:
        return (Icons.emoji_events_rounded, const Color(0xFFD97706), const Color(0xFFFFFBEB));
    }
  }

  @override
  Widget build(BuildContext context) {
    final preset = IplPreset.modeById(_selectedMode);
    final selectedTeam = _teams.firstWhere(
      (t) => t.id == _selectedTeamId,
      orElse: () => _teams.first,
    );
    final pursePreview = AuctionFormatters.formatMoney(preset.purse, preset.currencyMode);
    final squadLabel = preset.minSquad == preset.maxSquad
        ? '${preset.maxSquad}'
        : '${preset.minSquad}–${preset.maxSquad}';

    return Theme(
      data: Theme.of(context).copyWith(
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _navy,
          brightness: Brightness.light,
          primary: _navy,
          surface: Colors.white,
        ),
      ),
      child: Scaffold(
        backgroundColor: _bgCanvas,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(78),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_navyDark, _navy],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: const Border(bottom: BorderSide(color: _gold, width: 3)),
              boxShadow: [
                BoxShadow(
                  color: _navyDark.withOpacity(0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _gold.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _gold.withOpacity(0.7), width: 1.4),
                      ),
                      child: const Icon(Icons.smart_toy_rounded, color: _gold, size: 22),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'FREE PRACTICE',
                            style: TextStyle(
                              color: Color(0xFF6EE7B7),
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text(
                            'Solo vs 9 AI Bots',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                children: [
                  // 1. Royal Stadium Summary Hero Card
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF050D26), _navy, Color(0xFF1740A6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: _gold.withOpacity(0.55), width: 1.3),
                      boxShadow: [
                        BoxShadow(
                          color: _navyDark.withOpacity(0.24),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20.7),
                      child: Stack(
                        children: [
                          Positioned(
                            top: -38,
                            right: -28,
                            child: Container(
                              width: 125,
                              height: 125,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [_gold.withOpacity(0.20), Colors.transparent],
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            preset.label.toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w900,
                                              color: Color(0xFFFDE68A),
                                              letterSpacing: 1.1,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            selectedTeam.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppFonts.display(
                                              size: 18,
                                              color: Colors.white,
                                              tabular: false,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    TeamLogoBadge(
                                      code: selectedTeam.code,
                                      hexColor: selectedTeam.color,
                                      textHexColor: selectedTeam.textColor,
                                      size: 44,
                                      roundedCard: true,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 11),
                                Container(
                                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.white.withOpacity(0.14)),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(child: _SoloMetric(label: 'PURSE', value: pursePreview, color: _gold)),
                                      Container(width: 1, height: 22, color: Colors.white24),
                                      Expanded(child: _SoloMetric(label: 'SQUAD', value: squadLabel)),
                                      Container(width: 1, height: 22, color: Colors.white24),
                                      Expanded(child: _SoloMetric(label: 'MAX OS', value: '${preset.maxOverseas}')),
                                      Container(width: 1, height: 22, color: Colors.white24),
                                      Expanded(child: _SoloMetric(label: 'TEAM', value: selectedTeam.code, color: const Color(0xFF6EE7B7))),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              height: 3,
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Colors.transparent, _gold, Color(0xFFFDE047), _gold, Colors.transparent],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Clean 3-Column Equal Auction Format Row (Zero Overflow, Zero Empty Slot!)
                  const Padding(
                    padding: EdgeInsets.only(left: 2, bottom: 8),
                    child: Text(
                      'AUCTION FORMAT',
                      style: TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w900,
                        color: _muted,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(_soloModes.length, (idx) {
                      final m = _soloModes[idx];
                      final active = _selectedMode == m.id;
                      final (icon, accent, softBg) = _modeStyle(m.id);
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: idx == _soloModes.length - 1 ? 0 : 9),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => setState(() => _selectedMode = m.id),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: active
                                        ? [softBg, Colors.white]
                                        : [Colors.white, const Color(0xFFF8FAFC)],
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: active ? accent : _border,
                                    width: active ? 2 : 1.1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: active ? accent.withOpacity(0.22) : _navyDark.withOpacity(0.04),
                                      blurRadius: active ? 12 : 8,
                                      offset: Offset(0, active ? 5 : 3),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: active ? accent.withOpacity(0.16) : const Color(0xFFF1F5F9),
                                            borderRadius: BorderRadius.circular(11),
                                            border: Border.all(
                                              color: active ? accent.withOpacity(0.35) : _border,
                                            ),
                                          ),
                                          child: Icon(icon, size: 19, color: active ? accent : const Color(0xFF94A3B8)),
                                        ),
                                        if (active)
                                          Positioned(
                                            right: -5,
                                            top: -5,
                                            child: Container(
                                              padding: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                color: accent,
                                                shape: BoxShape.circle,
                                                border: Border.all(color: Colors.white, width: 1.4),
                                              ),
                                              child: const Icon(Icons.check_rounded, size: 9.5, color: Colors.white),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      m.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppFonts.display(
                                        size: 12,
                                        color: active ? _ink : const Color(0xFF475569),
                                        tabular: false,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 18),

                  // 3. Clean Franchise Picker Grid (Real Logos, Zero Awkward Clutter!)
                  const Padding(
                    padding: EdgeInsets.only(left: 2, bottom: 9),
                    child: Text(
                      'PICK YOUR FRANCHISE',
                      style: TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w900,
                        color: _muted,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _teams.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.12,
                    ),
                    itemBuilder: (_, idx) {
                      final t = _teams[idx];
                      final selected = _selectedTeamId == t.id;
                      final accent = AuctionFormatters.hexToColor(t.color);
                      final checkIconColor =
                          AuctionFormatters.hexToColor(t.textColor, fallback: Colors.white);
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: () => setState(() => _selectedTeamId = t.id),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: selected ? accent : _border,
                                width: selected ? 2.4 : 1.1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: selected ? accent.withOpacity(0.28) : _navyDark.withOpacity(0.05),
                                  blurRadius: selected ? 18 : 10,
                                  offset: Offset(0, selected ? 7 : 4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Stack(
                                children: [
                                  Positioned(
                                    top: 0,
                                    left: 0,
                                    right: 0,
                                    child: Container(
                                      height: 4.5,
                                      color: accent,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(12, 13, 12, 10),
                                    child: Column(
                                      children: [
                                        Expanded(
                                          child: Center(
                                            child: TeamLogoBadge(
                                              code: t.code,
                                              hexColor: t.color,
                                              textHexColor: t.textColor,
                                              width: double.infinity,
                                              height: double.infinity,
                                              padding: const EdgeInsets.all(4),
                                              roundedCard: true,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: selected ? accent.withOpacity(0.16) : const Color(0xFFF4F7FC),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            t.code,
                                            style: AppFonts.display(
                                              size: 12.5,
                                              color: _ink,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (selected)
                                    Positioned(
                                      top: 10,
                                      right: 10,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: accent,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 1.6),
                                          boxShadow: [
                                            BoxShadow(
                                              color: accent.withOpacity(0.4),
                                              blurRadius: 6,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Icon(Icons.check_rounded, size: 12, color: checkIconColor),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            // Sticky Bottom CTA wrapped in SafeArea
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: _border)),
                boxShadow: [
                  BoxShadow(
                    color: _navyDark.withOpacity(0.08),
                    blurRadius: 18,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                bottom: true,
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${selectedTeam.code}  •  ${preset.label}  •  $pursePreview',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _muted),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF059669), Color(0xFF047857)],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: _emerald.withOpacity(0.32),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ElevatedButton.icon(
                            onPressed: _startSolo,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            icon: const Icon(Icons.play_arrow_rounded, size: 24),
                            label: Text(
                              'START WITH ${selectedTeam.code}',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoloMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SoloMetric({
    required this.label,
    required this.value,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.display(size: 13.5, color: color),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: const TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFFCBD5E1),
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}
