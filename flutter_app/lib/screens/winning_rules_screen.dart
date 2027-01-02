import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../data/ipl_preset.dart';
import '../models/auction_models.dart';
import '../utils/formatters.dart';

/// Mode-specific Telugu Buying Guide ("ఎలా కొనాలి?") — shown right after a
/// player selects (claims) a team in the lobby. Displays ONLY the rules,
/// role counts, specialist tags, and smart buying tips for the selected room mode.
class WinningRulesScreen extends StatelessWidget {
  final String mode;
  final AuctionRules? rules;
  final int? remainingPurse;
  final int? retainedCount;

  const WinningRulesScreen({
    super.key,
    this.mode = 'MEGA',
    this.rules,
    this.remainingPurse,
    this.retainedCount,
  });

  static const _bgCanvas = Color(0xFFEEF3FA);
  static const _navyDark = Color(0xFF0A1638);
  static const _navy = Color(0xFF0E2666);
  static const _navySoft = Color(0xFF153482);
  static const _ink = Color(0xFF0F172A);
  static const _inkSoft = Color(0xFF334155);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _borderStrong = Color(0xFFCBD5E1);
  static const _gold = Color(0xFFF5B700);
  static const _emerald = Color(0xFF059669);
  static const _blue = Color(0xFF2563EB);
  static const _amber = Color(0xFFD97706);
  static const _purple = Color(0xFF7C3AED);
  static const _orange = Color(0xFFEA580C);

  /// Single source of truth for the Telugu typography used across this page.
  static TextStyle te({
    double size = 13,
    FontWeight weight = FontWeight.w600,
    Color color = _ink,
    double height = 1.38,
    double? letterSpacing,
  }) {
    return GoogleFonts.anekTelugu(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  @override
  Widget build(BuildContext context) {
    final normalizedMode = mode.toUpperCase();
    final isSprint = normalizedMode == 'SPRINT_5';
    final isClassic = normalizedMode == 'CLASSIC_11';
    final isCustom = normalizedMode == 'CUSTOM';
    final preset = IplPreset.modeById(normalizedMode == 'IPL' ? 'MEGA' : normalizedMode);

    final effectivePurse = rules?.purse ?? preset.purse;
    final effectiveMin = rules?.minSquad ?? preset.minSquad;
    final effectiveMax = rules?.maxSquad ?? preset.maxSquad;
    final effectiveOs = rules?.maxOverseas ?? preset.maxOverseas;
    final currencyMode = rules?.currencyMode ?? preset.currencyMode;

    final squadText = effectiveMin == effectiveMax ? '$effectiveMin' : '$effectiveMin–$effectiveMax';
    final topCap = isSprint ? 5 : 11;
    final roleMinBat = isSprint ? 1 : isClassic ? 4 : 3;
    final roleMinBowl = isSprint ? 1 : isClassic ? 4 : 3;
    final roleMinAr = isSprint ? 1 : 2;
    final keyTotal = 1 + roleMinBat + roleMinBowl + roleMinAr;

    final defaultRetained = isSprint ? 1 : (isCustom ? 0 : 3);
    final effectiveRetained = retainedCount ?? defaultRetained;
    final purseDisplay = AuctionFormatters.formatMoney(
      remainingPurse ?? effectivePurse,
      currencyMode,
    );
    final purseLabel = (remainingPurse != null && remainingPurse! < effectivePurse)
        ? 'మిగిలిన పర్స్'
        : 'మొత్తం పర్స్';

    final extraSlotsText = isSprint
        ? '5వ స్లాట్ మీ ఇష్టం — టాప్ స్టార్ లేదా మిగిలిన స్పెషలిస్ట్ ప్లేయర్‌ను తీసుకోండి.'
        : isClassic
            ? 'ఖచ్చితంగా 1 WK + 4 BAT + 2 AR + 4 BOWL = 11 మంది ఉండాలి! ఏ రోల్‌లో ఒక్కరు తగ్గినా −10 PTS పెనాల్టీ (Captain లేకపోతే −15 PTS).'
            : effectiveMax > effectiveMin
                ? 'మొత్తం $keyTotal కీ ప్లేయర్లు. మిగిలిన ${effectiveMin - keyTotal}–${effectiveMax - keyTotal} స్లాట్లలో మంచి స్టార్లు & బ్యాకప్ ప్లేయర్లను కొనండి.'
                : 'మొత్తం $keyTotal కీ ప్లేయర్లు. కనీస స్క్వాడ్ ($effectiveMin) పూర్తి చేస్తేనే విన్నర్ ర్యాంకింగ్‌కి అర్హత ఉంటుంది.';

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
              gradient: const LinearGradient(colors: [_navyDark, _navy]),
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
                    Expanded(
                      child: Text(
                        'ఎలా కొనాలి?',
                        style: te(size: 19, weight: FontWeight.w900, color: Colors.white, height: 1.1),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _gold.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: _gold.withOpacity(0.6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.emoji_events_rounded, size: 13, color: _gold),
                          const SizedBox(width: 5),
                          Text(
                            preset.label,
                            style: te(size: 10.5, weight: FontWeight.w900, color: _gold, height: 1.1),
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
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
            children: [
              // Selected Room Summary Banner (only this room mode!)
              _buildModeSummary(
                modeLabel: preset.label,
                squadText: squadText,
                osText: '$effectiveOs',
                purseText: purseDisplay,
                purseLabel: purseLabel,
                retainedText: '$effectiveRetained',
              ),
              const SizedBox(height: 14),

              // 01 — Role Count Table (for this room mode)
              _SectionBox(
                number: '01',
                icon: Icons.groups_rounded,
                accent: _blue,
                title: 'ఎంతమందిని కొనాలి? (రోల్స్)',
                subtitle: '${preset.label} లో ఫుల్ బ్యాలెన్స్ పాయింట్ల కోసం కనీస రోల్స్.',
                child: Column(
                  children: [
                    _TableCard(
                      child: Table(
                        columnWidths: const {
                          0: FlexColumnWidth(4.0),
                          1: FlexColumnWidth(1.5),
                          2: FlexColumnWidth(1.8),
                        },
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        border: const TableBorder(
                          horizontalInside: BorderSide(color: _border, width: 1),
                          verticalInside: BorderSide(color: _border, width: 1),
                        ),
                        children: [
                          _headerRow(const ['రోల్', 'కనీసం', 'బోనస్']),
                          _roleRow(Icons.sports_handball_rounded, _emerald, 'వికెట్ కీపర్ (WK)', '1', '+20', tint: false),
                          _roleRow(Icons.sports_cricket_rounded, _blue, 'బ్యాట్స్‌మెన్ (BAT)', '$roleMinBat', '+22', tint: true),
                          _roleRow(Icons.sports_baseball_rounded, _orange, 'బౌలర్లు (BOWL)', '$roleMinBowl', '+22', tint: false),
                          _roleRow(Icons.bolt_rounded, _purple, 'ఆల్-రౌండర్ (AR)', '$roleMinAr', '+16', tint: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 9),
                    _InfoStrip(
                      icon: Icons.info_outline_rounded,
                      accent: _blue,
                      text: extraSlotsText,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 02 — Must-Have Specialist Tags Table (Balance +20)
              _SectionBox(
                number: '02',
                icon: Icons.workspace_premium_rounded,
                accent: _amber,
                title: 'తప్పకుండా కావాల్సిన స్పెషలిస్ట్‌లు',
                subtitle: 'ప్రతి ట్యాగ్ నుండి కనీసం 1 ప్లేయర్ ఉంటే ఫుల్ బోనస్ వస్తుంది.',
                child: _TableCard(
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(4.2),
                      1: FlexColumnWidth(1.5),
                      2: FlexColumnWidth(1.6),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    border: const TableBorder(
                      horizontalInside: BorderSide(color: _border, width: 1),
                      verticalInside: BorderSide(color: _border, width: 1),
                    ),
                    children: [
                      _headerRow(const ['ట్యాగ్ / స్కిల్', 'కనీసం', 'బోనస్']),
                      _tagRow(Icons.local_fire_department_rounded, _orange, 'డెత్ బౌలర్', 'DEATH', '1', '+5', tint: false),
                      _tagRow(Icons.air_rounded, _blue, 'పవర్‌ప్లే / స్వింగ్', 'SWING', '1', '+5', tint: true),
                      _tagRow(Icons.cyclone_rounded, _purple, 'స్పిన్నర్', 'SPIN', '1', '+5', tint: false),
                      _tagRow(Icons.flash_on_rounded, _amber, 'ఫినిషర్ / పవర్ హిట్టర్', 'FINISH', '1', '+5', tint: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 03 — Chemistry & Leadership Table (10% weight)
              _SectionBox(
                number: '03',
                icon: Icons.auto_awesome_rounded,
                accent: _purple,
                title: 'కెమిస్ట్రీ & లీడర్‌షిప్ బోనస్',
                subtitle: 'స్క్వాడ్ మొత్తం స్కోరులో 10% (మొత్తం 100 పాయింట్లు).',
                child: _TableCard(
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(4.0),
                      1: FlexColumnWidth(1.7),
                      2: FlexColumnWidth(1.6),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    border: const TableBorder(
                      horizontalInside: BorderSide(color: _border, width: 1),
                      verticalInside: BorderSide(color: _border, width: 1),
                    ),
                    children: [
                      _headerRow(const ['అంశం', 'కనీసం', 'బోనస్']),
                      _tagRow(Icons.star_rounded, _amber, 'కెప్టెన్', 'CAPTAIN', '1', '+30', tint: false),
                      _tagRow(Icons.flag_rounded, _blue, 'ఓపెనర్ / యాంకర్', 'OPENER', '1', '+25', tint: true),
                      _tagRow(Icons.location_on_rounded, _emerald, 'ఇండియన్ ప్లేయర్లు', 'INDIA', '4+ / 50%', '+25', tint: false),
                      _tagRow(Icons.verified_rounded, _navy, 'కనీస స్క్వాడ్ పూర్తి', 'SQUAD', '$effectiveMin మంది', '+20', tint: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 04 — Smart Buying Tips & Scoring Formula Table
              _SectionBox(
                number: '04',
                icon: Icons.lightbulb_rounded,
                accent: _emerald,
                title: 'స్మార్ట్ కొనే టిప్స్',
                subtitle: 'విజేత స్కోరు ఇలా లెక్కిస్తారు — దీనికి తగ్గట్టు బిడ్ చేయండి.',
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: const SizedBox(
                        height: 12,
                        child: Row(
                          children: [
                            Expanded(flex: 40, child: ColoredBox(color: _blue)),
                            Expanded(flex: 35, child: ColoredBox(color: _emerald)),
                            Expanded(flex: 15, child: ColoredBox(color: _gold)),
                            Expanded(flex: 10, child: ColoredBox(color: _purple)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _legend(_blue, 'టాప్ $topCap 40%'),
                        _legend(_emerald, 'బ్యాలెన్స్ 35%'),
                        _legend(_amber, 'విలువ 15%'),
                        _legend(_purple, 'కెమిస్ట్రీ 10%'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _TableCard(
                      child: Table(
                        columnWidths: const {
                          0: FlexColumnWidth(2.6),
                          1: FlexColumnWidth(1.3),
                          2: FlexColumnWidth(4.1),
                        },
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        border: const TableBorder(
                          horizontalInside: BorderSide(color: _border, width: 1),
                          verticalInside: BorderSide(color: _border, width: 1),
                        ),
                        children: [
                          _headerRow(const ['విభాగం', 'వెయిట్', 'సలహా']),
                          _tipRow('టాప్ $topCap ప్లేయర్లు', '40%', _blue, 'మొత్తం స్క్వాడ్‌లో టాప్ $topCap ప్లేయర్ల రేటింగ్ & స్టాట్సే లెక్కిస్తారు.', tint: false),
                          _tipRow('స్క్వాడ్ బ్యాలెన్స్', '35%', _emerald, 'పై రోల్స్ + 4 స్పెషలిస్ట్ ట్యాగ్స్ పూర్తి చేస్తే ఫుల్ మార్కులు.', tint: true),
                          _tipRow('విలువ (Value)', '15%', _amber, 'ఓవర్‌ప్రైస్ చేయకుండా సరైన ధరకు మంచి ప్లేయర్లను కొనండి.', tint: false),
                          _tipRow('కెమిస్ట్రీ', '10%', _purple, 'కెప్టెన్, ఓపెనర్/యాంకర్ & ఇండియన్ కోర్ బలంగా ఉండాలి.', tint: true),
                          _tipRow('మిగిలిన పర్స్', '0%', _orange, 'డబ్బు దాచుకుంటే బోనస్ రాదు — స్కోర్లు సమానమైతేనే టై-బ్రేకర్!', tint: false),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: const Border(top: BorderSide(color: _border, width: 1)),
            boxShadow: [
              BoxShadow(
                color: _navyDark.withOpacity(0.08),
                blurRadius: 12,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _navy,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Continue',
                        style: te(size: 16, weight: FontWeight.w800, color: Colors.white, height: 1.1),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 20, color: _gold),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- summary

  Widget _buildModeSummary({
    required String modeLabel,
    required String squadText,
    required String osText,
    required String purseText,
    required String purseLabel,
    required String retainedText,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_navyDark, _navySoft],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _gold.withOpacity(0.65), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: _navyDark.withOpacity(0.18),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _gold.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _gold, width: 1.2),
                ),
                child: const Icon(Icons.sports_cricket_rounded, color: _gold, size: 22),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$modeLabel — కొనే గైడ్',
                      style: te(size: 16.5, weight: FontWeight.w900, color: Colors.white, height: 1.15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ఈ రూమ్ మోడ్ ప్రకారం ఏ ప్లేయర్లను ఎంతమందిని కొనాలి.',
                      style: te(size: 11.4, color: const Color(0xFFE2E8F0), height: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _StatChip(value: squadText, label: 'స్క్వాడ్', color: _gold)),
              const SizedBox(width: 7),
              Expanded(child: _StatChip(value: osText, label: 'గరిష్ట OS', color: const Color(0xFF38BDF8))),
              const SizedBox(width: 7),
              Expanded(child: _StatChip(value: purseText, label: purseLabel, color: const Color(0xFF34D399))),
              const SizedBox(width: 7),
              Expanded(child: _StatChip(value: retainedText, label: 'రిటైన్', color: const Color(0xFFFBBF24))),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------- table helpers

  static TableRow _headerRow(List<String> labels, {Color bg = _navyDark}) {
    return TableRow(
      decoration: BoxDecoration(
        color: bg,
        border: const Border(bottom: BorderSide(color: _gold, width: 2.2)),
      ),
      children: labels
          .map(
            (text) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: te(size: 11, weight: FontWeight.w900, color: Colors.white, height: 1.2),
              ),
            ),
          )
          .toList(),
    );
  }

  static TableRow _roleRow(
    IconData icon,
    Color accent,
    String title,
    String minCount,
    String bonus, {
    required bool tint,
  }) {
    return TableRow(
      decoration: BoxDecoration(color: tint ? const Color(0xFFF6F9FF) : Colors.white),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 11),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: accent.withOpacity(0.14), borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 15, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: te(size: 12.6, weight: FontWeight.w900, color: _ink, height: 1.25)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 11),
          child: Text(
            minCount,
            textAlign: TextAlign.center,
            style: te(size: 14, weight: FontWeight.w900, color: _navy, height: 1.15),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
          child: Center(
            child: _BonusBadge(text: bonus, accent: accent),
          ),
        ),
      ],
    );
  }

  static TableRow _tagRow(
    IconData icon,
    Color accent,
    String title,
    String tag,
    String minCount,
    String bonus, {
    required bool tint,
  }) {
    return TableRow(
      decoration: BoxDecoration(color: tint ? const Color(0xFFF6F9FF) : Colors.white),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5.5),
                decoration: BoxDecoration(color: accent.withOpacity(0.14), borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 14, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: te(size: 12.2, weight: FontWeight.w900, color: _ink, height: 1.22)),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFFC7D2FE), width: 0.8),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          color: _navy,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Text(
            minCount,
            textAlign: TextAlign.center,
            style: te(size: 11.4, weight: FontWeight.w900, color: _navy, height: 1.2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
          child: Center(
            child: _BonusBadge(text: bonus, accent: accent),
          ),
        ),
      ],
    );
  }

  static TableRow _tipRow(
    String label,
    String weight,
    Color accent,
    String advice, {
    required bool tint,
  }) {
    return TableRow(
      decoration: BoxDecoration(color: tint ? const Color(0xFFF6F9FF) : Colors.white),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label, style: te(size: 11.8, weight: FontWeight.w900, color: _ink, height: 1.24)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
          child: Center(
            child: _BonusBadge(text: weight, accent: accent),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          child: Text(advice, style: te(size: 11.2, weight: FontWeight.w600, color: _inkSoft, height: 1.32)),
        ),
      ],
    );
  }

  static Widget _legend(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7.5, height: 7.5, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 3.5),
        Text(text, style: te(size: 9.8, weight: FontWeight.w800, color: _inkSoft, height: 1.15)),
      ],
    );
  }
}

// ------------------------------------------------------------- sub-widgets

class _StatChip extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _StatChip({required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.18)),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: WinningRulesScreen.te(size: 14.5, weight: FontWeight.w900, color: color, height: 1.1),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: WinningRulesScreen.te(size: 8.8, weight: FontWeight.w800, color: const Color(0xFFE2E8F0), height: 1.15),
          ),
        ],
      ),
    );
  }
}

class _BonusBadge extends StatelessWidget {
  final String text;
  final Color accent;
  const _BonusBadge({required this.text, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.13),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withOpacity(0.32)),
      ),
      child: Text(
        text,
        style: WinningRulesScreen.te(size: 11.4, weight: FontWeight.w900, color: accent, height: 1.1),
      ),
    );
  }
}

class _SectionBox extends StatelessWidget {
  final String number;
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final Widget child;
  const _SectionBox({
    required this.number,
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: WinningRulesScreen._borderStrong.withOpacity(0.75)),
        boxShadow: [
          BoxShadow(color: WinningRulesScreen._navyDark.withOpacity(0.05), blurRadius: 14, offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withOpacity(0.32)),
                ),
                child: Icon(icon, color: accent, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: WinningRulesScreen.te(size: 15.2, weight: FontWeight.w900, color: WinningRulesScreen._ink, height: 1.2)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: WinningRulesScreen.te(size: 11.2, weight: FontWeight.w600, color: WinningRulesScreen._muted, height: 1.28)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: accent.withOpacity(0.12), borderRadius: BorderRadius.circular(9)),
                child: Text(number, style: WinningRulesScreen.te(size: 11, weight: FontWeight.w900, color: accent, height: 1.1)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _TableCard extends StatelessWidget {
  final Widget child;
  const _TableCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: WinningRulesScreen._borderStrong, width: 1.1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12.8),
        child: child,
      ),
    );
  }
}

class _InfoStrip extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String text;
  const _InfoStrip({required this.icon, required this.accent, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9.5),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withOpacity(0.26)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: WinningRulesScreen.te(size: 11.2, weight: FontWeight.w600, color: WinningRulesScreen._inkSoft, height: 1.34)),
          ),
        ],
      ),
    );
  }
}
