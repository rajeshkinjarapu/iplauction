import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Telugu Bidding Rules page — shown right after a player selects (claims) a team
/// in the lobby. Shows only the 6 bidding rules and a Continue button at the bottom.
class WinningRulesScreen extends StatelessWidget {
  const WinningRulesScreen({super.key});

  static const _bgCanvas = Color(0xFFEEF3FA);
  static const _navyDark = Color(0xFF0A1638);
  static const _navy = Color(0xFF0E2666);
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
                        'బిడ్ చేసే నియమాలు',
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
                          const Icon(Icons.gavel_rounded, size: 13, color: _gold),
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
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
            child: _SectionBox(
              icon: Icons.gavel_rounded,
              accent: _amber,
              title: 'బిడ్ చేసే నియమాలు',
              subtitle: 'ప్రతి లాట్‌లో ఆటోమేటిక్‌గా అమలయ్యే 6 ప్రధాన నియమాలు.',
              child: _TableCard(
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(3.2),
                    1: FlexColumnWidth(4.8),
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
}

// ------------------------------------------------------------- sub-widgets

class _SectionBox extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final Widget child;
  const _SectionBox({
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
