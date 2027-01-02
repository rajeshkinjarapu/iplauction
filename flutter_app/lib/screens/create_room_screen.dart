import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_config.dart';
import '../config/app_fonts.dart';
import '../data/ipl_preset.dart';
import '../services/socket_service.dart';
import '../utils/formatters.dart';
import 'lobby_screen.dart';

class CreateRoomScreen extends StatefulWidget {
  const CreateRoomScreen({super.key});

  @override
  State<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends State<CreateRoomScreen> {
  static const _bgCanvas = Color(0xFFEEF3FA);
  static const _navyDark = Color(0xFF0A1638);
  static const _navy = Color(0xFF0E2666);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _gold = Color(0xFFF5B700);
  static const _emerald = Color(0xFF059669);

  static const int _baseMinEntryFee = 20;

  final _socket = SocketService();
  final _entryFeeCtrl = TextEditingController(text: '$_baseMinEntryFee');
  final _customPurseCtrl = TextEditingController(text: '5000');
  final _customIncCtrl = TextEditingController(text: '50');
  final _customPlayersCtrl = TextEditingController();

  String _mode = 'MEGA';
  int _timerSeconds = 10;
  bool _isPublic = true;
  bool _liveVoiceEnabled = true;
  bool _retainPlayers = true;
  bool _creating = false;

  bool get _canBeFree => AppConfig.isAdmin;
  bool get _modeSupportsRetention => _mode != 'CUSTOM';
  int get _retainCount => _mode == 'SPRINT_5' ? 1 : 3;
  int get _minEntryFee =>
      _canBeFree ? 0 : (AppConfig.entryFee > _baseMinEntryFee ? AppConfig.entryFee : _baseMinEntryFee);
  int get _selectedEntryFee {
    final raw = _entryFeeCtrl.text.trim();
    if (raw.isEmpty) return _minEntryFee;
    final parsed = int.tryParse(raw);
    if (parsed == null) return _minEntryFee;
    return parsed < _minEntryFee ? _minEntryFee : parsed;
  }

  @override
  void initState() {
    super.initState();
    _entryFeeCtrl.text = _canBeFree ? '0' : '$_minEntryFee';
    _entryFeeCtrl.addListener(_refreshUi);
    _customPurseCtrl.addListener(_refreshUi);
    _customPlayersCtrl.addListener(_refreshUi);
  }

  void _refreshUi() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _entryFeeCtrl.removeListener(_refreshUi);
    _customPurseCtrl.removeListener(_refreshUi);
    _customPlayersCtrl.removeListener(_refreshUi);
    _entryFeeCtrl.dispose();
    _customPurseCtrl.dispose();
    _customIncCtrl.dispose();
    _customPlayersCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _parseCustomPlayers() {
    final lines = _customPlayersCtrl.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final out = <Map<String, dynamic>>[];
    for (final line in lines) {
      final parts = line.split(',').map((e) => e.trim()).toList();
      if (parts.isEmpty || parts[0].isEmpty) continue;
      out.add({
        'name': parts[0],
        'role': parts.length > 1 ? parts[1].toUpperCase() : 'BAT',
        'basePrice': parts.length > 2 ? (int.tryParse(parts[2]) ?? 100) : 100,
        'country': 'Local',
        'overseas': false,
        'set': 'Tournament',
        'rating': 78,
      });
    }
    return out;
  }

  void _switchMode(String next) {
    final preset = IplPreset.modeById(next);
    setState(() {
      _mode = preset.id;
      if (_mode == 'CUSTOM') {
        // Custom tournaments are always a fresh auction (no retained cores)
        _retainPlayers = false;
      }
      if (_canBeFree) {
        if (!AppConfig.isAdmin) _entryFeeCtrl.text = '0';
      } else {
        final cur = int.tryParse(_entryFeeCtrl.text.trim()) ?? 0;
        if (cur < _minEntryFee) _entryFeeCtrl.text = '$_minEntryFee';
      }
    });
  }

  Future<void> _submit() async {
    final parsedFee = int.tryParse(_entryFeeCtrl.text.trim()) ?? _minEntryFee;
    if (parsedFee < _minEntryFee || parsedFee > 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _canBeFree
                ? 'Entry fee must be between 0 (FREE) and 10,000 coins.'
                : 'Entry fee must be between $_minEntryFee and 10,000 coins.',
          ),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }
    if (!AppConfig.isAdmin && AppConfig.coins < parsedFee) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Need $parsedFee coins to host this room. Your balance: ${AppConfig.coins} coins.'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }

    setState(() => _creating = true);
    try {
      final preset = IplPreset.modeById(_mode);
      final isCustom = _mode == 'CUSTOM';
      final customPlayers = isCustom ? _parseCustomPlayers() : null;
      final room = await _socket.createRoom(
        name: preset.label,
        mode: _mode,
        isPublic: _isPublic,
        enableBots: false,
        timerSeconds: _timerSeconds,
        purse: isCustom ? (int.tryParse(_customPurseCtrl.text) ?? preset.purse) : preset.purse,
        minSquad: preset.minSquad,
        maxSquad: preset.maxSquad,
        maxOverseas: preset.maxOverseas,
        currencyMode: preset.currencyMode,
        customIncrement: isCustom ? (int.tryParse(_customIncCtrl.text) ?? 50) : 20,
        entryFee: parsedFee,
        liveVoiceEnabled: AppConfig.canUseLiveVoice ? _liveVoiceEnabled : false,
        retainPlayers: isCustom ? false : _retainPlayers,
        players: customPlayers,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => LobbyScreen(roomCode: room.code)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  InputDecoration _lightInput({
    required String label,
    String? hint,
    IconData? icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w700),
      floatingLabelStyle: const TextStyle(color: _navy, fontSize: 12, fontWeight: FontWeight.w800),
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
      prefixIcon: icon != null ? Icon(icon, size: 18, color: _navy) : null,
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _border, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _navy, width: 1.8),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _border),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preset = IplPreset.modeById(_mode);
    final isCustom = _mode == 'CUSTOM';
    final purseVal = isCustom ? (int.tryParse(_customPurseCtrl.text) ?? preset.purse) : preset.purse;
    final pursePreview = AuctionFormatters.formatMoney(purseVal, preset.currencyMode);
    final squadLabel = preset.minSquad == preset.maxSquad
        ? '${preset.maxSquad}'
        : '${preset.minSquad}–${preset.maxSquad}';
    final timerVal = _timerSeconds;
    final customCount = isCustom ? _parseCustomPlayers().length : 0;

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
                      child: const Icon(Icons.gavel_rounded, color: _gold, size: 22),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'HOST STUDIO',
                            style: TextStyle(
                              color: Color(0xFFFDE68A),
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text(
                            'Host Auction Room',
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
                    const SizedBox(width: 12),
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
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                children: [
                  // 0. Premium Royal Stadium Rules Summary Card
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
                            top: -36,
                            right: -28,
                            child: Container(
                              width: 120,
                              height: 120,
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
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                                      decoration: BoxDecoration(
                                        color: _gold.withOpacity(0.18),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(color: _gold.withOpacity(0.55)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.auto_awesome_rounded, size: 11, color: Color(0xFFFDE047)),
                                          const SizedBox(width: 4),
                                          Text(
                                            preset.label.toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 9.2,
                                              fontWeight: FontWeight.w900,
                                              color: Color(0xFFFDE68A),
                                              letterSpacing: 0.7,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.10),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(color: Colors.white.withOpacity(0.16)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _isPublic ? Icons.public_rounded : Icons.lock_rounded,
                                            size: 10.5,
                                            color: _isPublic ? const Color(0xFF6EE7B7) : const Color(0xFFFDE68A),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            _isPublic ? 'PUBLIC' : 'PRIVATE',
                                            style: const TextStyle(
                                              fontSize: 8.8,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ],
                                      ),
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
                                      Expanded(child: _MiniMetric(label: 'PURSE', value: pursePreview, valueColor: _gold)),
                                      Container(width: 1, height: 24, color: Colors.white24),
                                      Expanded(child: _MiniMetric(label: 'SQUAD', value: squadLabel)),
                                      Container(width: 1, height: 24, color: Colors.white24),
                                      Expanded(child: _MiniMetric(label: 'MAX OS', value: isCustom ? 'Any' : '${preset.maxOverseas}')),
                                      Container(width: 1, height: 24, color: Colors.white24),
                                      Expanded(
                                        child: _MiniMetric(
                                          label: 'ENTRY',
                                          value: _selectedEntryFee == 0 ? 'FREE' : '$_selectedEntryFee',
                                          valueColor: _selectedEntryFee == 0 ? const Color(0xFF6EE7B7) : _gold,
                                        ),
                                      ),
                                      Container(width: 1, height: 24, color: Colors.white24),
                                      Expanded(child: _MiniMetric(label: 'TIMER', value: '${timerVal}s', valueColor: const Color(0xFF6EE7B7))),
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
                  const SizedBox(height: 14),

                  // 1. Format Selector Card (Vibrant Colourful 2x2 Gradient Grid!)
                  _SectionCard(
                    icon: Icons.style_rounded,
                    iconBg: const Color(0xFFFEF3C7),
                    iconColor: const Color(0xFFB45309),
                    title: 'Auction Format',
                    subtitle: 'Pick your game mode',
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _FormatTile(
                                selected: _mode == 'MEGA',
                                icon: Icons.emoji_events_rounded,
                                title: 'IPL Mega',
                                accent: const Color(0xFFD97706),
                                softBg: const Color(0xFFFFFBEB),
                                gradientColors: const [Color(0xFFF59E0B), Color(0xFFD97706), Color(0xFFB45309)],
                                onTap: () => _switchMode('MEGA'),
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: _FormatTile(
                                selected: _mode == 'CLASSIC_11',
                                icon: Icons.star_rounded,
                                title: '11-Classic',
                                accent: const Color(0xFF7C3AED),
                                softBg: const Color(0xFFF5F3FF),
                                gradientColors: const [Color(0xFF8B5CF6), Color(0xFF7C3AED), Color(0xFF5B21B6)],
                                onTap: () => _switchMode('CLASSIC_11'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        Row(
                          children: [
                            Expanded(
                              child: _FormatTile(
                                selected: _mode == 'SPRINT_5',
                                icon: Icons.bolt_rounded,
                                title: '5-Sprint',
                                accent: const Color(0xFFE11D48),
                                softBg: const Color(0xFFFFF1F2),
                                gradientColors: const [Color(0xFFF43F5E), Color(0xFFE11D48), Color(0xFFBE123C)],
                                onTap: () => _switchMode('SPRINT_5'),
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: _FormatTile(
                                selected: _mode == 'CUSTOM',
                                icon: Icons.groups_rounded,
                                title: 'Local Team',
                                accent: _emerald,
                                softBg: const Color(0xFFECFDF5),
                                gradientColors: const [Color(0xFF10B981), Color(0xFF059669), Color(0xFF047857)],
                                onTap: () => _switchMode('CUSTOM'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. Bid Timer & Retention (Room name auto-set from format!)
                  _SectionCard(
                    icon: Icons.timer_rounded,
                    iconBg: const Color(0xFFEEF2FF),
                    iconColor: const Color(0xFF2563EB),
                    title: 'Bid Timer & Entry',
                    subtitle: 'Auto-tuned rules for your format',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bid Timer',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _muted),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _CompactTimerPill(
                                selected: _timerSeconds == 5,
                                icon: Icons.bolt_rounded,
                                label: '5 Seconds',
                                gradientColors: const [Color(0xFFF43F5E), Color(0xFFE11D48), Color(0xFFBE123C)],
                                onTap: () => setState(() => _timerSeconds = 5),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _CompactTimerPill(
                                selected: _timerSeconds == 10,
                                icon: Icons.timer_rounded,
                                label: '10 Seconds',
                                gradientColors: const [Color(0xFF3B82F6), Color(0xFF2563EB), Color(0xFF1D4ED8)],
                                onTap: () => setState(() => _timerSeconds = 10),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _canBeFree
                                  ? 'Entry Fee (0 = Players Join FREE)'
                                  : 'Entry Fee (Min $_minEntryFee Coins)',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _muted),
                            ),
                            Text(
                              AppConfig.isAdmin ? 'Admin Room' : 'Wallet: ${AppConfig.coins}',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _canBeFree ? _emerald : _navy),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: (_canBeFree ? [0, 20, 50, 100, 200, 500] : [20, 50, 100, 200, 500])
                              .where((v) => v >= _minEntryFee)
                              .map((v) {
                            final isFree = v == 0;
                            final active = _selectedEntryFee == v && _entryFeeCtrl.text.trim() == '$v';
                            return Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => setState(() => _entryFeeCtrl.text = '$v'),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                  decoration: BoxDecoration(
                                    gradient: active
                                        ? LinearGradient(
                                            colors: isFree
                                                ? const [Color(0xFF059669), Color(0xFF047857)]
                                                : const [_navyDark, _navy],
                                          )
                                        : null,
                                    color: active ? null : const Color(0xFFF4F7FC),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: active ? (isFree ? const Color(0xFF34D399) : _gold) : _border,
                                      width: active ? 1.4 : 1.1,
                                    ),
                                  ),
                                  child: Text(
                                    isFree ? 'FREE' : '$v',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: active ? (isFree ? Colors.white : const Color(0xFFFDE047)) : _ink,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 9),
                        TextField(
                          controller: _entryFeeCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(5),
                          ],
                          style: const TextStyle(color: _ink, fontSize: 14.5, fontWeight: FontWeight.w900),
                          decoration: _lightInput(
                            label: _canBeFree ? 'Room Entry Fee (0 = FREE)' : 'Custom Room Entry Fee (Coins)',
                            hint: _canBeFree ? '0 for Free Join, or enter coins' : 'Enter $_minEntryFee or more',
                            icon: Icons.monetization_on_rounded,
                          ),
                        ),
                        if (_modeSupportsRetention) ...[
                          const SizedBox(height: 16),
                          const Divider(height: 1, color: _border),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              const Icon(Icons.groups_rounded, size: 15, color: _muted),
                              const SizedBox(width: 6),
                              const Text(
                                'Squad Start',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _muted),
                              ),
                              const Spacer(),
                              Text(
                                _retainPlayers ? 'Retained' : 'Fresh',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: _retainPlayers ? const Color(0xFF059669) : const Color(0xFF7C3AED),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _FormatTile(
                                  selected: _retainPlayers,
                                  icon: Icons.workspace_premium_rounded,
                                  title: 'Retain $_retainCount Players',
                                  desc: 'Keep $_retainCount star cores',
                                  accent: const Color(0xFF059669),
                                  softBg: const Color(0xFFECFDF5),
                                  gradientColors: const [Color(0xFF10B981), Color(0xFF059669), Color(0xFF047857)],
                                  onTap: () => setState(() => _retainPlayers = true),
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: _FormatTile(
                                  selected: !_retainPlayers,
                                  icon: Icons.auto_awesome_rounded,
                                  title: 'Fresh Auction',
                                  desc: 'Everyone from scratch',
                                  accent: const Color(0xFF7C3AED),
                                  softBg: const Color(0xFFF5F3FF),
                                  gradientColors: const [Color(0xFF8B5CF6), Color(0xFF7C3AED), Color(0xFF5B21B6)],
                                  onTap: () => setState(() => _retainPlayers = false),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  // 3. Custom Tournament Setup (ONLY shown in Local / Custom mode)
                  if (isCustom) ...[
                    const SizedBox(height: 14),
                    _SectionCard(
                      icon: Icons.person_add_alt_1_rounded,
                      iconBg: const Color(0xFFFFF1F2),
                      iconColor: const Color(0xFFE11D48),
                      title: 'Custom Tournament Setup',
                      subtitle: 'Format: Name, Role (BAT/BOWL/AR/WK), Base Price',
                      trailingBadge: customCount > 0 ? '$customCount Added' : 'Optional',
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _customPurseCtrl,
                                  keyboardType: TextInputType.number,
                                  style: const TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w800),
                                  decoration: _lightInput(label: 'Points Purse', icon: Icons.stars_rounded),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _customIncCtrl,
                                  keyboardType: TextInputType.number,
                                  style: const TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w800),
                                  decoration: _lightInput(label: 'Bid Step', icon: Icons.trending_up_rounded),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _customPlayersCtrl,
                            maxLines: 4,
                            style: const TextStyle(color: _ink, fontSize: 13, fontWeight: FontWeight.w600),
                            decoration: _lightInput(
                              label: 'Custom Players (one per line)',
                              hint: 'Ravi, BAT, 200\nSuresh, BOWL, 150\nKiran, AR, 300',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  // Compact Public Room Toggle Strip (Zero extra big card!)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _border),
                      boxShadow: [
                        BoxShadow(color: _navyDark.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 3)),
                      ],
                    ),
                    child: Column(
                      children: [
                        _ToggleRow(
                          icon: Icons.public_rounded,
                          iconBg: const Color(0xFFE0F2FE),
                          iconColor: const Color(0xFF0284C7),
                          title: 'Public Live Room',
                          subtitle: 'Real members only • No AI bots',
                          value: _isPublic,
                          onChanged: (v) => setState(() => _isPublic = v),
                        ),
                        if (AppConfig.canUseLiveVoice) ...[
                          const Divider(height: 14, color: _border),
                          _ToggleRow(
                            icon: Icons.headset_mic_rounded,
                            iconBg: const Color(0xFFECFDF5),
                            iconColor: const Color(0xFF059669),
                            title: 'Live Voice Call',
                            subtitle: 'Real-time open mic via Agora RTC',
                            value: _liveVoiceEnabled,
                            onChanged: (v) => setState(() => _liveVoiceEnabled = v),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Sticky Clean Bottom Action Bar (wrapped in SafeArea!)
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${IplPreset.modeById(_mode).label}  •  Entry: ${_selectedEntryFee == 0 ? 'FREE' : '$_selectedEntryFee Coins'}  •  ${timerVal}s Timer',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF060E27), _navy, Color(0xFF1740A6)],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _gold.withOpacity(0.55), width: 1.2),
                            boxShadow: [
                              BoxShadow(
                                color: _navyDark.withOpacity(0.32),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ElevatedButton.icon(
                            onPressed: _creating ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.transparent,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            icon: _creating
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2.2, color: _gold),
                                  )
                                : const Icon(Icons.rocket_launch_rounded, color: _gold, size: 20),
                            label: Text(
                              _creating ? 'CREATING AUCTION ROOM...' : 'CREATE AUCTION ROOM',
                              style: const TextStyle(
                                fontSize: 14,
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

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MiniMetric({required this.label, required this.value, this.valueColor = Colors.white});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.display(size: 13.5, color: valueColor),
        ),
        const SizedBox(height: 1),
        Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFFCBD5E1), letterSpacing: 0.6)),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? trailingBadge;
  final Widget child;

  const _SectionCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailingBadge,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A1638).withOpacity(0.06),
            blurRadius: 18,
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
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                    Text(subtitle, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              if (trailingBadge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFFCD34D)),
                  ),
                  child: Text(
                    trailingBadge!,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF92400E)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _FormatTile extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String? desc;
  final Color accent;
  final Color softBg;
  final List<Color>? gradientColors;
  final VoidCallback onTap;

  const _FormatTile({
    required this.selected,
    required this.icon,
    required this.title,
    this.desc,
    required this.accent,
    required this.softBg,
    this.gradientColors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasGrad = gradientColors != null && gradientColors!.length >= 2;
    if (hasGrad) {
      final colors = gradientColors!;
      final cardColors = selected
          ? colors
          : colors.map((c) => Color.lerp(c, Colors.white, 0.22)!).toList();
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: cardColors,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? const Color(0xFFFDE047) : Colors.white.withOpacity(0.4),
                width: selected ? 2.6 : 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.first.withOpacity(selected ? 0.45 : 0.20),
                  blurRadius: selected ? 18 : 10,
                  offset: Offset(0, selected ? 7 : 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Positioned(
                    right: -20,
                    top: -20,
                    child: Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(selected ? 0.22 : 0.14),
                      ),
                    ),
                  ),
                  Positioned(
                    left: -24,
                    bottom: -24,
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withOpacity(0.08),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(selected ? 0.28 : 0.22),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withOpacity(0.32)),
                              ),
                              child: Icon(icon, size: 20, color: Colors.white),
                            ),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              child: selected
                                  ? Container(
                                      key: const ValueKey('on'),
                                      padding: const EdgeInsets.all(3.5),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.22),
                                            blurRadius: 6,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Icon(Icons.check_rounded, size: 12.5, color: colors.last),
                                    )
                                  : Container(
                                      key: const ValueKey('off'),
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white.withOpacity(0.55), width: 1.5),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.display(
                            size: 14.5,
                            color: Colors.white,
                            tabular: false,
                          ),
                        ),
                        if (desc != null && desc!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            desc!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withOpacity(0.90),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: selected
                ? [softBg, Colors.white]
                : [Colors.white, const Color(0xFFF8FAFC)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? accent : const Color(0xFFE2E8F0),
            width: selected ? 2 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: selected ? accent.withOpacity(0.22) : const Color(0xFF0F172A).withOpacity(0.04),
              blurRadius: selected ? 14 : 8,
              offset: Offset(0, selected ? 6 : 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: selected ? accent.withOpacity(0.16) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: selected ? accent.withOpacity(0.35) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Icon(icon, size: 20, color: selected ? accent : const Color(0xFF94A3B8)),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: selected
                      ? Container(
                          key: const ValueKey('on'),
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: accent.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2)),
                            ],
                          ),
                          child: const Icon(Icons.check_rounded, size: 12, color: Colors.white),
                        )
                      : const SizedBox(key: ValueKey('off'), width: 18, height: 18),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.display(
                size: 13.5,
                color: selected ? const Color(0xFF0F172A) : const Color(0xFF334155),
                tabular: false,
              ),
            ),
            if (desc != null && desc!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                desc!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => onChanged(!value),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                Text(subtitle, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF0E2666),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _CompactTimerPill extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String label;
  final List<Color> gradientColors;
  final VoidCallback onTap;

  const _CompactTimerPill({
    required this.selected,
    required this.icon,
    required this.label,
    required this.gradientColors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardColors = selected
        ? gradientColors
        : gradientColors.map((c) => Color.lerp(c, Colors.white, 0.25)!).toList();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: cardColors,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? const Color(0xFFFDE047) : Colors.white.withOpacity(0.45),
              width: selected ? 2.2 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: gradientColors.first.withOpacity(selected ? 0.36 : 0.16),
                blurRadius: selected ? 12 : 6,
                offset: Offset(0, selected ? 4 : 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              if (selected)
                Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check_rounded, size: 12, color: gradientColors.last),
                )
              else
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withOpacity(0.65), width: 1.5),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
