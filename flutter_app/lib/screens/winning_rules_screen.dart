import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Telugu Winning Rules page — shown right after a player selects (claims) a team
/// in the lobby. Explains how to pick a team and every rule to win the auction.
/// All content is rendered in a Telugu font with clean table layouts.
class WinningRulesScreen extends StatelessWidget {
  const WinningRulesScreen({super.key});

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
                BoxShadow(color: _navyDark.withOpacity(0.18), blurRadius: 14, offset: const Offset(0, 4)),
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
                        'విజేత నియమాలు',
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
                        children: [
                          const Icon(Icons.emoji_events_rounded, size: 13, color: _gold),
                          const SizedBox(width: 5),
                          Text('గైడ్', style: te(size: 10, weight: FontWeight.w900, color: _gold, height: 1.1)),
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
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 34),
            children: [
              _buildHero(),
              const SizedBox(height: 14),

              // 01 — How to select your team
              _SectionBox(
                number: '01',
                icon: Icons.touch_app_rounded,
                accent: _blue,
                title: 'జట్టు ఎంపిక ఎలా చేయాలి?',
                subtitle: 'లాబీలో మీ జట్టును ఎంచుకుని, వేలం ప్రారంభానికి సిద్ధమవ్వండి.',
                child: _TableCard(
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(0.75),
                      1: FlexColumnWidth(2.5),
                      2: FlexColumnWidth(3.7),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    border: const TableBorder(
                      horizontalInside: BorderSide(color: _border, width: 1),
                      verticalInside: BorderSide(color: _border, width: 1),
                    ),
                    children: [
                      _headerRow(const ['దశ', 'ఏం చేయాలి', 'వివరం']),
                      _stepRow('1', _blue, 'జట్టు ఎంచుకోండి', 'లాబీలో మీకు నచ్చిన జట్టు లోగోపై ట్యాప్ చేయండి — అది మీ సొంత జట్టు అవుతుంది.', tint: false),
                      _stepRow('2', _emerald, 'ఒకే ఒక జట్టు', 'ఒక్క జట్టు మాత్రమే తీసుకోవచ్చు. ఇతరులు తీసుకున్నవి dim + ✓ తో కనిపిస్తాయి.', tint: true),
                      _stepRow('3', _purple, 'రిటైన్ స్టార్స్', 'Retain మోడ్‌లో 3 స్టార్ ప్లేయర్లు (5-Sprint లో 1) ఆటోగా మీ జట్టులో చేరి, ధర పర్స్ నుండి తగ్గుతుంది.', tint: false),
                      _stepRow('4', _amber, 'వేలం ప్రారంభం', 'హోస్ట్ "START AUCTION" నొక్కగానే లైవ్ వేలం మొదలవుతుంది.', tint: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 02 — Bidding rules
              _SectionBox(
                number: '02',
                icon: Icons.gavel_rounded,
                accent: _amber,
                title: 'బిడ్ చేసే నియమాలు',
                subtitle: 'ప్రతి లాట్‌లో ఆటోమేటిక్‌గా అమలయ్యే 6 ప్రధాన నియమాలు.',
                child: _TableCard(
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(2.3),
                      1: FlexColumnWidth(5.5),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    border: const TableBorder(
                      horizontalInside: BorderSide(color: _border, width: 1),
                      verticalInside: BorderSide(color: _border, width: 1),
                    ),
                    children: [
                      _headerRow(const ['నియమం', 'వివరం']),
                      _ruleRow(Icons.flag_rounded, _blue, 'ఓపెనింగ్ బిడ్', 'ప్లేయర్ బేస్ ప్రైస్ (₹50 L – ₹2 Cr) తో మొదలవుతుంది.', tint: false),
                      _ruleRow(Icons.trending_up_rounded, _amber, 'బిడ్ పెంపు', '₹5 Cr కంటే తక్కువకు +₹20 L; ₹5 Cr లేదా పైన +₹25 L.', tint: true),
                      _ruleRow(Icons.timer_rounded, _purple, 'టైమర్ రీసెట్', 'ప్రతి సరైన బిడ్‌కి కౌంట్‌డౌన్ క్లాక్ (5s / 10s) తిరిగి సెట్ అవుతుంది.', tint: false),
                      _ruleRow(Icons.savings_rounded, _emerald, 'కనీస రిజర్వ్', 'మిగిలిన ప్రతి స్లాట్‌కి ₹50 L లాక్ చేయబడుతుంది.', tint: true),
                      _ruleRow(Icons.public_rounded, _orange, 'ఓవర్సీస్ క్యాప్', '8 / 4 / 2 OS లిమిట్ దాటిన తర్వాత ఇండియన్ ప్లేయర్లే అందుబాటులో ఉంటారు.', tint: false),
                      _ruleRow(Icons.replay_rounded, _navy, 'అన్‌సోల్డ్ రౌండ్ 2+', 'అమ్ముడుపోని ప్లేయర్లు ఆటోమేటిక్‌గా Round 2+ లో తిరిగి వస్తారు.', tint: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 03 — Winning points formula
              _SectionBox(
                number: '03',
                icon: Icons.leaderboard_rounded,
                accent: _purple,
                title: 'విజేత పాయింట్ల ఫార్ములా',
                subtitle: 'మీ స్క్వాడ్ 4 పారదర్శక కారకాలపై లైవ్‌గా స్కోర్ అవుతుంది.',
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: const SizedBox(
                        height: 14,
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
                        _legend(_blue, 'స్టాట్స్ 40%'),
                        _legend(_emerald, 'బ్యాలెన్స్ 35%'),
                        _legend(_amber, 'విలువ 15%'),
                        _legend(_purple, 'కెమిస్ట్రీ 10%'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _TableCard(
                      child: Table(
                        columnWidths: const {
                          0: FlexColumnWidth(2.7),
                          1: FlexColumnWidth(1.5),
                          2: FlexColumnWidth(3.6),
                        },
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        border: const TableBorder(
                          horizontalInside: BorderSide(color: _border, width: 1),
                          verticalInside: BorderSide(color: _border, width: 1),
                        ),
                        children: [
                          _headerRow(const ['కారకం', 'వెయిటేజ్', 'ఏమి లెక్కిస్తారు']),
                          _factorRow('మ్యాచ్ పర్ఫార్మెన్స్', '40%', _blue, 'ప్రతి మ్యాచ్ స్టాట్స్ (రన్స్ / వికెట్లు, SR, ఎకానమీ) + ఇటీవలి రేటింగ్.', tint: false),
                          _factorRow('స్క్వాడ్ బ్యాలెన్స్', '35%', _emerald, 'WK, BAT, AR, BOWL, ఓపెనర్, ఫినిషర్, డెత్ & స్పిన్నర్ కవరేజ్.', tint: true),
                          _factorRow('విలువ (Value)', '15%', _amber, 'తక్కువ ధరకు ఎక్కువ ఇంపాక్ట్ ఇచ్చే ప్లేయర్లు.', tint: false),
                          _factorRow('కెమిస్ట్రీ', '10%', _purple, 'కెప్టెన్సీ లీడర్‌షిప్ & సరైన బ్యాటింగ్ / బౌలింగ్ మిక్స్.', tint: true),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 04 — Prize money
              _SectionBox(
                number: '04',
                icon: Icons.monetization_on_rounded,
                accent: const Color(0xFFB45309),
                title: 'ప్రైజ్ మనీ పంపకం',
                subtitle: 'ఎంట్రీ ఫీజు మొత్తం ప్రైజ్ పూల్‌గా మారి, 0% కమిషన్‌తో విజేతలకే.',
                child: Column(
                  children: [
                    _TableCard(
                      headerColor: const Color(0xFFFFF7ED),
                      child: Table(
                        columnWidths: const {
                          0: FlexColumnWidth(2.2),
                          1: FlexColumnWidth(1.8),
                          2: FlexColumnWidth(2.8),
                        },
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        border: const TableBorder(
                          horizontalInside: BorderSide(color: Color(0xFFFDE68A), width: 1),
                          verticalInside: BorderSide(color: Color(0xFFFDE68A), width: 1),
                        ),
                        children: [
                          _headerRow(const ['జట్ల సంఖ్య', '#1 ఛాంపియన్', 'మిగతా స్ప్లిట్'], bg: const Color(0xFF92400E)),
                          _payoutRow('2–4 జట్లు', '100%', 'విజేతకే మొత్తం', tint: false),
                          _payoutRow('5–6 జట్లు', '70%', '#2: 30%', tint: true),
                          _payoutRow('7–10 జట్లు', '50%', '#2: 30%  •  #3: 20%', tint: false),
                        ],
                      ),
                    ),
                    const SizedBox(height: 9),
                    const _InfoStrip(
                      icon: Icons.verified_user_rounded,
                      accent: _emerald,
                      text: 'కనీస స్క్వాడ్ సైజు పూర్తి చేసిన జట్లే ప్రైజ్‌కి అర్హత పొందుతాయి. రూమ్ రద్దైతే లేదా 0 జట్లు అర్హత సాధించకపోతే 100% ఆటో-రీఫండ్.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 05 — Tie-breaker & entry
              _SectionBox(
                number: '05',
                icon: Icons.balance_rounded,
                accent: _navy,
                title: 'టై-బ్రేకర్ & ఎంట్రీ',
                subtitle: 'స్కోర్లు సమానమైతే ఈ క్రమంలో విజేతను నిర్ణయిస్తారు.',
                child: Column(
                  children: [
                    _TableCard(
                      child: Table(
                        columnWidths: const {
                          0: FlexColumnWidth(1.0),
                          1: FlexColumnWidth(4.5),
                        },
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        border: const TableBorder(
                          horizontalInside: BorderSide(color: _border, width: 1),
                          verticalInside: BorderSide(color: _border, width: 1),
                        ),
                        children: [
                          _headerRow(const ['క్రమం', 'పోల్చే అంశం']),
                          _orderRow('1', 'అర్హత పొందిన స్క్వాడ్ (Qualified Squad)', tint: false),
                          _orderRow('2', 'మొత్తం స్కోరు (Total Score)', tint: true),
                          _orderRow('3', 'మిగిలిన పర్స్ (Purse Left)', tint: false),
                          _orderRow('4', 'సగటు ప్లేయర్ రేటింగ్ (Avg Rating)', tint: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 9),
                    _EntryRow(minEntry: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- hero

  Widget _buildHero() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_navyDark, _navySoft],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _gold.withOpacity(0.6), width: 1.3),
        boxShadow: [
          BoxShadow(color: _navyDark.withOpacity(0.18), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _gold.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _gold, width: 1.3),
                ),
                child: const Icon(Icons.emoji_events_rounded, color: _gold, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('విజేత నియమాలు', style: te(size: 19, weight: FontWeight.w900, color: Colors.white, height: 1.15)),
                    const SizedBox(height: 4),
                    Text(
                      'జట్టు ఎంచుకోవడం నుండి ప్రైజ్ గెలవడం వరకు — పూర్తి తెలుగు గైడ్.',
                      style: te(size: 12, color: const Color(0xFFE2E8F0), height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _HeroStat(value: '10', label: 'జట్లు', color: _gold)),
              const SizedBox(width: 7),
              Expanded(child: _HeroStat(value: '3', label: 'రిటైన్', color: const Color(0xFF38BDF8))),
              const SizedBox(width: 7),
              Expanded(child: _HeroStat(value: '0%', label: 'కమిషన్', color: const Color(0xFF34D399))),
              const SizedBox(width: 7),
              Expanded(child: _HeroStat(value: '20', label: 'మిన్ ఎంట్రీ', color: const Color(0xFFFBBF24))),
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
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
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

  static Widget _cell(
    String text, {
    TextAlign align = TextAlign.left,
    FontWeight weight = FontWeight.w600,
    double size = 12,
    Color color = _inkSoft,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
      child: Text(text, textAlign: align, style: te(size: size, weight: weight, color: color, height: 1.32)),
    );
  }

  static TableRow _stepRow(String step, Color accent, String title, String detail, {required bool tint}) {
    return TableRow(
      decoration: BoxDecoration(color: tint ? const Color(0xFFF6F9FF) : Colors.white),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withOpacity(0.14),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: accent.withOpacity(0.4)),
              ),
              child: Text(step, style: te(size: 12, weight: FontWeight.w900, color: accent, height: 1.1)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
          child: Text(title, style: te(size: 12.4, weight: FontWeight.w900, color: _ink, height: 1.25)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
          child: Text(detail, style: te(size: 11.4, weight: FontWeight.w600, color: _inkSoft, height: 1.34)),
        ),
      ],
    );
  }

  static TableRow _ruleRow(IconData icon, Color accent, String title, String detail, {required bool tint}) {
    return TableRow(
      decoration: BoxDecoration(color: tint ? const Color(0xFFF6F9FF) : Colors.white),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: accent.withOpacity(0.14), borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 15, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: te(size: 12.4, weight: FontWeight.w900, color: _ink, height: 1.25)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
          child: Text(detail, style: te(size: 11.4, weight: FontWeight.w600, color: _inkSoft, height: 1.34)),
        ),
      ],
    );
  }

  static TableRow _factorRow(String factor, String weight, Color accent, String detail, {required bool tint}) {
    return TableRow(
      decoration: BoxDecoration(color: tint ? const Color(0xFFF6F9FF) : Colors.white),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2.5)),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(factor, style: te(size: 12.2, weight: FontWeight.w900, color: _ink, height: 1.25)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.13),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent.withOpacity(0.32)),
              ),
              child: Text(weight, style: te(size: 12, weight: FontWeight.w900, color: accent, height: 1.1)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
          child: Text(detail, style: te(size: 11.4, weight: FontWeight.w600, color: _inkSoft, height: 1.34)),
        ),
      ],
    );
  }

  static TableRow _payoutRow(String roomSize, String first, String others, {required bool tint}) {
    return TableRow(
      decoration: BoxDecoration(color: tint ? const Color(0xFFFEF3C7).withOpacity(0.55) : const Color(0xFFFFFBEB)),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
          child: Text(roomSize, textAlign: TextAlign.center, style: te(size: 12.4, weight: FontWeight.w800, color: const Color(0xFF78350F), height: 1.2)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(color: const Color(0xFFD97706), borderRadius: BorderRadius.circular(8)),
              child: Text(first, style: te(size: 12.5, weight: FontWeight.w900, color: Colors.white, height: 1.1)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
          child: Text(others, textAlign: TextAlign.center, style: te(size: 11.6, weight: FontWeight.w800, color: _ink, height: 1.2)),
        ),
      ],
    );
  }

  static TableRow _orderRow(String order, String label, {required bool tint}) {
    return TableRow(
      decoration: BoxDecoration(color: tint ? const Color(0xFFF6F9FF) : Colors.white),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _navy.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _navy.withOpacity(0.3)),
              ),
              child: Text(order, style: te(size: 11.5, weight: FontWeight.w900, color: _navy, height: 1.1)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Text(label, style: te(size: 12.2, weight: FontWeight.w800, color: _ink, height: 1.28)),
        ),
      ],
    );
  }

  static Widget _legend(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2.5))),
        const SizedBox(width: 4),
        Text(text, style: te(size: 10, weight: FontWeight.w800, color: _inkSoft, height: 1.15)),
      ],
    );
  }
}

// ------------------------------------------------------------- sub-widgets

class _HeroStat extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _HeroStat({required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.09),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withOpacity(0.18)),
      ),
      child: Column(
        children: [
          Text(value, style: WinningRulesScreen.te(size: 16, weight: FontWeight.w900, color: color, height: 1.1)),
          const SizedBox(height: 3.5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: WinningRulesScreen.te(size: 9, weight: FontWeight.w800, color: const Color(0xFFE2E8F0), height: 1.15),
          ),
        ],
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
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: accent.withOpacity(0.32)),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: WinningRulesScreen.te(size: 16, weight: FontWeight.w900, color: WinningRulesScreen._ink, height: 1.2)),
                    const SizedBox(height: 3),
                    Text(subtitle, style: WinningRulesScreen.te(size: 11.6, weight: FontWeight.w600, color: WinningRulesScreen._muted, height: 1.3)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                decoration: BoxDecoration(color: accent.withOpacity(0.12), borderRadius: BorderRadius.circular(9)),
                child: Text(number, style: WinningRulesScreen.te(size: 11.2, weight: FontWeight.w900, color: accent, height: 1.1)),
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
  final Color? headerColor;
  const _TableCard({required this.child, this.headerColor});

  @override
  Widget build(BuildContext context) {
    final borderColor = headerColor != null ? const Color(0xFFFCD34D) : WinningRulesScreen._borderStrong;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1.1),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withOpacity(0.26)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: WinningRulesScreen.te(size: 11.4, weight: FontWeight.w600, color: WinningRulesScreen._inkSoft, height: 1.36)),
          ),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  final int minEntry;
  const _EntryRow({required this.minEntry});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDBA74), width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(color: WinningRulesScreen._orange, borderRadius: BorderRadius.circular(8)),
            child: Text('ఎంట్రీ', style: WinningRulesScreen.te(size: 10.5, weight: FontWeight.w900, color: Colors.white, height: 1.1)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              'హోస్ట్ రూమ్‌లలో కనీస ఎంట్రీ $minEntry కాయిన్స్. ఎంట్రీ మొత్తం 100% ప్రైజ్ పూల్‌గా మారుతుంది (0% కమిషన్).',
              style: WinningRulesScreen.te(size: 11.4, weight: FontWeight.w700, color: WinningRulesScreen._ink, height: 1.36),
            ),
          ),
        ],
      ),
    );
  }
}
