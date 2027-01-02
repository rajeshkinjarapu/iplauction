import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../config/app_fonts.dart';
import '../models/auction_models.dart';
import '../widgets/team_logo_badge.dart';

class RoomsScreen extends StatefulWidget {
  final List<PublicRoomSummary> rooms;
  final bool loading;
  final bool? serverOnline;
  final Future<void> Function() onRefresh;
  final void Function(PublicRoomSummary room) onOpenRoom;
  final VoidCallback onHostRoom;

  const RoomsScreen({
    super.key,
    required this.rooms,
    required this.loading,
    required this.serverOnline,
    required this.onRefresh,
    required this.onOpenRoom,
    required this.onHostRoom,
  });

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  static const _navyDark = Color(0xFF060E27);
  static const _navy = Color(0xFF0E2666);
  static const _indigo = Color(0xFF173C99);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _borderStrong = Color(0xFFCBD5E1);
  static const _gold = Color(0xFFF5B700);
  static const _goldLight = Color(0xFFFDE047);
  static const _emerald = Color(0xFF059669);
  static const _emeraldBright = Color(0xFF10B981);
  static const _blue = Color(0xFF2563EB);
  static const _amber = Color(0xFFD97706);

  final TextEditingController _searchCtrl = TextEditingController();
  String _filter = 'ALL'; // ALL | LIVE | LOBBY | COMPLETED
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _isLiveStatus(String s) =>
      s == 'LIVE' || s == 'PAUSED' || s == 'SOLD_FLASH' || s == 'UNSOLD_FLASH';

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'W';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  List<PublicRoomSummary> get _filteredRooms {
    final q = _query.trim().toLowerCase();
    return widget.rooms.where((r) {
      if (_filter == 'LIVE' && !_isLiveStatus(r.status)) return false;
      if (_filter == 'LOBBY' && r.status != 'LOBBY') return false;
      if (_filter == 'COMPLETED' && r.status != 'COMPLETED') return false;
      if (q.isNotEmpty) {
        final matchName = r.name.toLowerCase().contains(q);
        final matchCode = r.code.toLowerCase().contains(q);
        final matchHost = r.hostName.toLowerCase().contains(q);
        final matchWinner = (r.winnerName ?? '').toLowerCase().contains(q) ||
            (r.winnerTeamCode ?? '').toLowerCase().contains(q);
        if (!matchName && !matchCode && !matchHost && !matchWinner) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final allCount = widget.rooms.length;
    final liveCount = widget.rooms.where((r) => _isLiveStatus(r.status)).length;
    final lobbyCount = widget.rooms.where((r) => r.status == 'LOBBY').length;
    final doneCount = widget.rooms.where((r) => r.status == 'COMPLETED').length;
    final filtered = _filteredRooms;

    return RefreshIndicator(
      color: _navy,
      onRefresh: widget.onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 30),
        children: [
          // ── Premium Summary Filter Bar ──
          Row(
            children: [
              _FilterStatCard(
                label: 'ALL',
                count: allCount,
                accent: _navy,
                activeGrad: const [_navyDark, _indigo],
                active: _filter == 'ALL',
                onTap: () => setState(() => _filter = 'ALL'),
              ),
              const SizedBox(width: 8),
              _FilterStatCard(
                label: 'LIVE',
                count: liveCount,
                accent: _emerald,
                activeGrad: const [Color(0xFF10B981), Color(0xFF047857)],
                active: _filter == 'LIVE',
                showLiveDot: liveCount > 0,
                onTap: () => setState(() => _filter = 'LIVE'),
              ),
              const SizedBox(width: 8),
              _FilterStatCard(
                label: 'LOBBY',
                count: lobbyCount,
                accent: _blue,
                activeGrad: const [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                active: _filter == 'LOBBY',
                onTap: () => setState(() => _filter = 'LOBBY'),
              ),
              const SizedBox(width: 8),
              _FilterStatCard(
                label: 'DONE',
                count: doneCount,
                accent: _amber,
                activeGrad: const [Color(0xFFF59E0B), Color(0xFFB45309)],
                active: _filter == 'COMPLETED',
                onTap: () => setState(() => _filter = 'COMPLETED'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ── Search + Gold HOST CTA ──
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: _navyDark.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _ink),
                    decoration: InputDecoration(
                      hintText: 'Search room, code, host or winner...',
                      hintStyle: const TextStyle(
                        fontSize: 12.2,
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w600,
                      ),
                      prefixIcon: const Icon(Icons.search_rounded, size: 19, color: _navy),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded, size: 16, color: _muted),
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: const BorderSide(color: _border, width: 1.2),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: const BorderSide(color: _navy, width: 1.6),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Container(
                height: 46,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_goldLight, _gold],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                      color: _gold.withOpacity(0.38),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: widget.onHostRoom,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 15),
                      child: Row(
                        children: [
                          Icon(Icons.add_circle_rounded, size: 18, color: _navyDark),
                          SizedBox(width: 6),
                          Text(
                            'HOST',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: _navyDark,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),

          // ── Section Header ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _filter == 'ALL'
                      ? 'AUCTION ROOMS (${filtered.length})'
                      : '$_filter ROOMS (${filtered.length})',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: _muted,
                    letterSpacing: 0.9,
                  ),
                ),
                if (widget.loading)
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2, color: _navy),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Syncing...',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _muted),
                      ),
                    ],
                  )
                else
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: widget.onRefresh,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: _borderStrong),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.refresh_rounded, size: 13.5, color: _navy),
                          SizedBox(width: 4),
                          Text(
                            'Refresh',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _navy),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 38),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _border),
                boxShadow: [
                  BoxShadow(
                    color: _navyDark.withOpacity(0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [_navyDark, _indigo]),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      widget.serverOnline == false
                          ? Icons.wifi_off_rounded
                          : Icons.meeting_room_outlined,
                      size: 28,
                      color: widget.serverOnline == false ? const Color(0xFFFCA5A5) : _gold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.serverOnline == false
                        ? 'Unable to connect to server'
                        : widget.rooms.isEmpty
                            ? 'No public rooms yet'
                            : 'No rooms match this filter',
                    style: AppFonts.display(size: 16, color: _ink, tabular: false),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    widget.serverOnline == false
                        ? 'Pull down to retry or play Solo vs Bots offline.'
                        : widget.rooms.isEmpty
                            ? 'Tap "HOST" above to create the first live auction room!'
                            : 'Try switching filter tabs or clearing your search.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: _muted, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            )
          else
            ...filtered.map(_buildRoomCard),
        ],
      ),
    );
  }

  Widget _buildRoomCard(PublicRoomSummary r) {
    final isLive = _isLiveStatus(r.status);
    final isLobby = r.status == 'LOBBY';
    final isCompleted = r.status == 'COMPLETED';
    final progress = r.totalPlayers > 0
        ? (r.soldPlayers / r.totalPlayers).clamp(0.0, 1.0)
        : 0.0;

    Color accent;
    List<Color> iconGrad;
    IconData roomIcon;
    Color statusBg;
    Color statusFg;
    String statusText;
    List<Color> btnGrad;
    Color btnFg;
    String btnLabel;
    Color btnShadow;

    if (isCompleted) {
      accent = _amber;
      iconGrad = const [_goldLight, Color(0xFFD97706)];
      roomIcon = Icons.emoji_events_rounded;
      statusBg = const Color(0xFFFEF3C7);
      statusFg = const Color(0xFF92400E);
      statusText = 'COMPLETED';
      btnGrad = const [_navyDark, _indigo];
      btnFg = _goldLight;
      btnLabel = 'VIEW RESULTS';
      btnShadow = _navyDark.withOpacity(0.24);
    } else if (isLive) {
      accent = _emeraldBright;
      iconGrad = const [Color(0xFF34D399), Color(0xFF059669)];
      roomIcon = r.status == 'PAUSED' ? Icons.pause_circle_rounded : Icons.sensors_rounded;
      statusBg = const Color(0xFFDCFCE7);
      statusFg = const Color(0xFF047857);
      statusText = r.status == 'PAUSED' ? 'PAUSED' : 'LIVE NOW';
      btnGrad = const [Color(0xFF10B981), Color(0xFF047857)];
      btnFg = Colors.white;
      btnLabel = 'JOIN LIVE AUCTION';
      btnShadow = _emerald.withOpacity(0.32);
    } else if (isLobby) {
      accent = _blue;
      iconGrad = const [Color(0xFF60A5FA), Color(0xFF1D4ED8)];
      roomIcon = Icons.meeting_room_rounded;
      statusBg = const Color(0xFFDBEAFE);
      statusFg = const Color(0xFF1D4ED8);
      statusText = 'OPEN LOBBY';
      btnGrad = const [Color(0xFF2563EB), Color(0xFF1E3A8A)];
      btnFg = Colors.white;
      btnLabel = 'ENTER LOBBY';
      btnShadow = _blue.withOpacity(0.30);
    } else {
      accent = _muted;
      iconGrad = const [Color(0xFF94A3B8), Color(0xFF475569)];
      roomIcon = Icons.sports_cricket_rounded;
      statusBg = const Color(0xFFF1F5F9);
      statusFg = _ink;
      statusText = r.status;
      btnGrad = const [_navy, _navyDark];
      btnFg = _goldLight;
      btnLabel = 'OPEN ROOM';
      btnShadow = _navyDark.withOpacity(0.22);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isCompleted ? _gold.withOpacity(0.55) : accent.withOpacity(0.38),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: _navyDark.withOpacity(0.09),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          if (isCompleted)
            BoxShadow(
              color: _gold.withOpacity(0.08),
              blurRadius: 14,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22.7),
        child: Column(
          children: [
            // Sleek Gradient Accent Strip
            Container(
              height: 4.5,
              decoration: BoxDecoration(gradient: LinearGradient(colors: iconGrad)),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
              child: Column(
                children: [
                  // 1. Header Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: iconGrad,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withOpacity(0.30),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(
                          roomIcon,
                          size: 22,
                          color: isCompleted ? _navyDark : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    r.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppFonts.display(size: 16.5, color: _ink, tabular: false),
                                  ),
                                ),
                                if (r.liveVoiceEnabled) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE0F2FE),
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(color: const Color(0xFFBAE6FD)),
                                    ),
                                    child: const Icon(
                                      Icons.headset_mic_rounded,
                                      size: 12,
                                      color: Color(0xFF0369A1),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    r.code,
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      color: _navy,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'By ${r.hostName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.2,
                                      fontWeight: FontWeight.w700,
                                      color: _muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 5),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: accent.withOpacity(0.45)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: statusFg),
                            ),
                            const SizedBox(width: 4.5),
                            Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 9.0,
                                fontWeight: FontWeight.w900,
                                color: statusFg,
                                letterSpacing: 0.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 2. Champion Winner Spotlight Card (with Winner Photo + Team Logo!)
                  if (isCompleted) ...[
                    _buildWinnerSpotlight(r),
                    const SizedBox(height: 11),
                  ],

                  // 3. Clean 3-Column Metrics Bar
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _border, width: 1.1),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 9.5, horizontal: 6),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'TEAMS',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w900,
                                        color: _muted,
                                        letterSpacing: 0.55,
                                      ),
                                    ),
                                    const SizedBox(height: 2.5),
                                    Text(
                                      '${r.humanTeams} / ${r.teamsCount}',
                                      style: AppFonts.display(size: 14.5, color: _navy),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const VerticalDivider(width: 1, thickness: 1, color: _border),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 9.5, horizontal: 8),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'PLAYERS SOLD',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w900,
                                        color: _muted,
                                        letterSpacing: 0.55,
                                      ),
                                    ),
                                    const SizedBox(height: 2.5),
                                    Text(
                                      '${r.soldPlayers} / ${r.totalPlayers}',
                                      style: AppFonts.display(size: 14.5, color: _ink),
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: SizedBox(
                                        height: 4,
                                        width: 66,
                                        child: LinearProgressIndicator(
                                          value: progress,
                                          backgroundColor: const Color(0xFFE2E8F0),
                                          valueColor: AlwaysStoppedAnimation<Color>(
                                            isCompleted ? _gold : _emeraldBright,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const VerticalDivider(width: 1, thickness: 1, color: _border),
                            Expanded(
                              child: Container(
                                color: r.entryFee == 0
                                    ? const Color(0xFFF0FDF4)
                                    : const Color(0xFFFFFBEB),
                                padding: const EdgeInsets.symmetric(vertical: 9.5, horizontal: 6),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'ENTRY FEE',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w900,
                                        color: r.entryFee == 0 ? _emerald : _amber,
                                        letterSpacing: 0.55,
                                      ),
                                    ),
                                    const SizedBox(height: 2.5),
                                    Text(
                                      r.entryFee == 0 ? 'FREE' : '${r.entryFee} C',
                                      style: AppFonts.display(
                                        size: 14.5,
                                        color: r.entryFee == 0
                                            ? const Color(0xFF047857)
                                            : const Color(0xFF92400E),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 4. Full-Width Action Button
                  const SizedBox(height: 12),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => widget.onOpenRoom(r),
                      child: Ink(
                        height: 44,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: btnGrad,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: isCompleted
                              ? Border.all(color: _gold.withOpacity(0.7), width: 1.2)
                              : null,
                          boxShadow: [
                            BoxShadow(
                              color: btnShadow,
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              btnLabel,
                              style: TextStyle(
                                fontSize: 12.4,
                                fontWeight: FontWeight.w900,
                                color: btnFg,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Icon(Icons.arrow_forward_rounded, size: 17, color: btnFg),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWinnerSpotlight(PublicRoomSummary r) {
    final hasWinner = r.winnerName != null && r.winnerName!.isNotEmpty;
    final hasAvatar = r.winnerUserId != null && r.winnerUserId!.isNotEmpty && r.winnerAvatarVersion > 0;
    final avatarUrl = hasAvatar ? AppConfig.userAvatarUrl(r.winnerUserId!, r.winnerAvatarVersion) : null;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_navyDark, Color(0xFF102A6E), _navyDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _gold.withOpacity(0.75), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: _navyDark.withOpacity(0.24),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.7),
        child: Stack(
          children: [
            // Soft golden radial glow behind winner avatar
            Positioned(
              left: -25,
              top: -28,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [_gold.withOpacity(0.25), Colors.transparent],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: hasWinner
                  ? Row(
                      children: [
                        // Winner Avatar Photo inside Gold Ring + Crown Badge
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              padding: const EdgeInsets.all(2.4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [_goldLight, _gold, Color(0xFFB45309)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _gold.withOpacity(0.42),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: Container(
                                  color: _navyDark,
                                  alignment: Alignment.center,
                                  child: avatarUrl != null
                                      ? Image.network(
                                          avatarUrl,
                                          width: 48,
                                          height: 48,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => _winnerFallback(r.winnerName!),
                                        )
                                      : _winnerFallback(r.winnerName!),
                                ),
                              ),
                            ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(colors: [_goldLight, _amber]),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: _navyDark, width: 1.8),
                                ),
                                child: const Icon(Icons.emoji_events_rounded, size: 11, color: _navyDark),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 12),

                        // Winner Name + Team Logo Badge
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.workspace_premium_rounded, size: 12, color: _goldLight),
                                  SizedBox(width: 3),
                                  Text(
                                    'CHAMPION',
                                    style: TextStyle(
                                      fontSize: 8.6,
                                      fontWeight: FontWeight.w900,
                                      color: _goldLight,
                                      letterSpacing: 0.9,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2.5),
                              Text(
                                r.winnerName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppFonts.display(size: 16, color: Colors.white, tabular: false),
                              ),
                              if (r.winnerTeamCode != null && r.winnerTeamCode!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TeamLogoBadge(
                                      code: r.winnerTeamCode!,
                                      hexColor: r.winnerTeamColor ?? '#1E3A8A',
                                      textHexColor: r.winnerTeamTextColor ?? '#FFFFFF',
                                      size: 20,
                                      roundedCard: true,
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.8),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(color: Colors.white.withOpacity(0.22)),
                                      ),
                                      child: Text(
                                        r.winnerTeamCode!,
                                        style: const TextStyle(
                                          fontSize: 9.2,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Points & Prize Badges (stacked cleanly)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (r.winnerScore != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 4.5),
                                decoration: BoxDecoration(
                                  color: _gold.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(color: _gold.withOpacity(0.7)),
                                ),
                                child: Text(
                                  '${r.winnerScore} PTS',
                                  style: const TextStyle(
                                    fontSize: 10.6,
                                    fontWeight: FontWeight.w900,
                                    color: _goldLight,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ),
                            if (r.winnerPrize > 0) ...[
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 4),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF047857)]),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  '+${r.winnerPrize} C',
                                  style: const TextStyle(
                                    fontSize: 10.4,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    )
                  : const Row(
                      children: [
                        Icon(Icons.emoji_events_outlined, color: _goldLight, size: 22),
                        SizedBox(width: 10),
                        Text(
                          'Completed • No winner recorded',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFE2E8F0)),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _winnerFallback(String name) {
    return Container(
      width: 48,
      height: 48,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_goldLight, _amber],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials(name),
        style: AppFonts.display(size: 16, color: _navyDark),
      ),
    );
  }
}

class _FilterStatCard extends StatelessWidget {
  final String label;
  final int count;
  final Color accent;
  final List<Color> activeGrad;
  final bool active;
  final bool showLiveDot;
  final VoidCallback onTap;

  const _FilterStatCard({
    required this.label,
    required this.count,
    required this.accent,
    required this.activeGrad,
    required this.active,
    this.showLiveDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            gradient: active ? LinearGradient(colors: activeGrad, begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
            color: active ? null : Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: active ? Colors.transparent : const Color(0xFFE2E8F0),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: active ? accent.withOpacity(0.28) : const Color(0xFF060E27).withOpacity(0.04),
                blurRadius: active ? 12 : 6,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showLiveDot) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active ? Colors.white : accent,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    '$count',
                    style: AppFonts.display(
                      size: 16,
                      color: active ? Colors.white : accent,
                      height: 1.05,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2.5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 8.6,
                  fontWeight: FontWeight.w900,
                  color: active ? Colors.white.withOpacity(0.90) : const Color(0xFF64748B),
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
