import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../config/app_fonts.dart';
import '../models/auction_models.dart';
import '../utils/formatters.dart';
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
  static const _ink = Color(0xFF0F172A);
  static const _inkSoft = Color(0xFF334155);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE5EAF2);
  static const _gold = Color(0xFFF5B700);
  static const _goldDeep = Color(0xFFB45309);
  static const _emerald = Color(0xFF059669);
  static const _blue = Color(0xFF2563EB);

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
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
        children: [
          // ── Sleek Segmented Filter Pill ──
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFE8EEF7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _SegmentTab(label: 'All', count: allCount, active: _filter == 'ALL', accent: _navy, onTap: () => setState(() => _filter = 'ALL')),
                _SegmentTab(label: 'Live', count: liveCount, active: _filter == 'LIVE', accent: _emerald, onTap: () => setState(() => _filter = 'LIVE')),
                _SegmentTab(label: 'Lobby', count: lobbyCount, active: _filter == 'LOBBY', accent: _blue, onTap: () => setState(() => _filter = 'LOBBY')),
                _SegmentTab(label: 'Done', count: doneCount, active: _filter == 'COMPLETED', accent: _goldDeep, onTap: () => setState(() => _filter = 'COMPLETED')),
              ],
            ),
          ),
          const SizedBox(height: 11),

          // ── Search + Compact Host Button ──
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _ink),
                    decoration: InputDecoration(
                      hintText: 'Search room, host or winner...',
                      hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
                      prefixIcon: const Icon(Icons.search_rounded, size: 19, color: _muted),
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
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: _border, width: 1.1),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: _navy, width: 1.5),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              SizedBox(
                height: 44,
                child: FilledButton.icon(
                  onPressed: widget.onHostRoom,
                  style: FilledButton.styleFrom(
                    backgroundColor: _navyDark,
                    foregroundColor: _gold,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text(
                    'Host',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Quiet Header Row ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${filtered.length} ${_filter == 'ALL' ? 'rooms' : '${_filter.toLowerCase()} rooms'}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _muted),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: widget.loading ? null : widget.onRefresh,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.loading)
                          const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.8, color: _navy))
                        else
                          const Icon(Icons.refresh_rounded, size: 14, color: _navy),
                        const SizedBox(width: 4),
                        Text(
                          widget.loading ? 'Syncing' : 'Refresh',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _navy),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          if (filtered.isEmpty)
            _buildEmptyState()
          else
            ...filtered.map(_buildRoomCard),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              widget.serverOnline == false ? Icons.wifi_off_rounded : Icons.sports_cricket_rounded,
              size: 25,
              color: widget.serverOnline == false ? const Color(0xFFDC2626) : _navy,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.serverOnline == false
                ? 'Server unreachable'
                : widget.rooms.isEmpty
                    ? 'No public rooms yet'
                    : 'No rooms match this filter',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink),
          ),
          const SizedBox(height: 4),
          Text(
            widget.serverOnline == false
                ? 'Pull down to retry or play Solo offline.'
                : widget.rooms.isEmpty
                    ? 'Tap Host above to start the first auction.'
                    : 'Try another filter or clear your search.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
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

    final Color statusColor = isCompleted
        ? _goldDeep
        : isLive
            ? _emerald
            : isLobby
                ? _blue
                : _muted;
    final Color statusBg = isCompleted
        ? const Color(0xFFFEF3C7)
        : isLive
            ? const Color(0xFFECFDF5)
            : isLobby
                ? const Color(0xFFEFF6FF)
                : const Color(0xFFF1F5F9);
    final String statusLabel = isCompleted
        ? 'DONE'
        : isLive
            ? (r.status == 'PAUSED' ? 'PAUSED' : 'LIVE')
            : isLobby
                ? 'OPEN'
                : r.status;

    final String actionText = isCompleted
        ? 'Results'
        : isLive
            ? 'Join Live'
            : isLobby
                ? 'Enter'
                : 'Open';
    final Color actionBg = isCompleted
        ? _navyDark
        : isLive
            ? _emerald
            : _blue;
    final Color actionFg = isCompleted ? _gold : Colors.white;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isLive
              ? _emerald.withOpacity(0.38)
              : (isCompleted ? const Color(0xFFECE8DC) : _border),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: _navyDark.withOpacity(0.055),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => widget.onOpenRoom(r),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── 1. Quiet Top Meta Row ──
                Row(
                  children: [
                    Text(
                      r.name,
                      style: AppFonts.display(size: 14.5, color: _ink, tabular: false),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      r.code,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: _muted,
                        letterSpacing: 0.6,
                      ),
                    ),
                    if (r.liveVoiceEnabled) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.headset_mic_rounded, size: 13.5, color: Color(0xFF0284C7)),
                    ],
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 5.5,
                            height: 5.5,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: statusColor),
                          ),
                          const SizedBox(width: 4.5),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 9.2,
                              fontWeight: FontWeight.w900,
                              color: statusColor,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 11),

                // ── 2. Center Body: Champion Spotlight (Completed) OR Live Progress ──
                if (isCompleted)
                  _buildWinnerRow(r)
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Hosted by ${r.hostName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.8, fontWeight: FontWeight.w700, color: _inkSoft),
                        ),
                      ),
                      if (isLive)
                        Text(
                          '${r.soldPlayers}/${r.totalPlayers} sold',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _emerald),
                        ),
                    ],
                  ),
                  if (isLive) ...[
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 5,
                        value: progress,
                        backgroundColor: const Color(0xFFE2E8F0),
                        valueColor: const AlwaysStoppedAnimation<Color>(_emerald),
                      ),
                    ),
                  ],
                ],

                const SizedBox(height: 11),
                const Divider(height: 1, thickness: 1, color: _border),
                const SizedBox(height: 9),

                // ── 3. Clean Single-Line Footer: Stats + Compact Pill Action ──
                Row(
                  children: [
                    _MiniStat(icon: Icons.groups_rounded, text: '${r.humanTeams}/${r.teamsCount}'),
                    const SizedBox(width: 11),
                    _MiniStat(icon: Icons.gavel_rounded, text: '${r.soldPlayers}/${r.totalPlayers}'),
                    const SizedBox(width: 11),
                    _MiniStat(
                      icon: Icons.monetization_on_rounded,
                      text: r.entryFee == 0 ? 'Free' : '${r.entryFee} C',
                      color: r.entryFee == 0 ? _emerald : _goldDeep,
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                      decoration: BoxDecoration(
                        color: actionBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            actionText,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: actionFg,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 13.5, color: actionFg),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWinnerRow(PublicRoomSummary r) {
    final hasWinner = r.winnerName != null && r.winnerName!.isNotEmpty;
    if (!hasWinner) {
      return const Row(
        children: [
          Icon(Icons.emoji_events_outlined, size: 22, color: _muted),
          SizedBox(width: 10),
          Text(
            'Auction completed',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: _muted),
          ),
        ],
      );
    }

    final hasAvatar = r.winnerUserId != null && r.winnerUserId!.isNotEmpty && r.winnerAvatarVersion > 0;
    final avatarUrl = hasAvatar ? AppConfig.userAvatarUrl(r.winnerUserId!, r.winnerAvatarVersion) : null;
    final teamBg = AuctionFormatters.hexToColor(r.winnerTeamColor, fallback: _navy);
    final teamFg = AuctionFormatters.hexToColor(r.winnerTeamTextColor, fallback: Colors.white);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Winner Portrait with crisp thin gold ring + tiny trophy dot
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 54,
              height: 54,
              padding: const EdgeInsets.all(2.2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFFFDE047), _gold, Color(0xFFD97706)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _gold.withOpacity(0.32),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipOval(
                child: Container(
                  color: Colors.white,
                  child: avatarUrl != null
                      ? Image.network(
                          avatarUrl,
                          width: 49,
                          height: 49,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _winnerInitials(r.winnerName!, teamBg, teamFg),
                        )
                      : _winnerInitials(r.winnerName!, teamBg, teamFg),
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
                  color: _gold,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.emoji_events_rounded, size: 10.5, color: _navyDark),
              ),
            ),
          ],
        ),
        const SizedBox(width: 12),

        // Winner Name, Team Logo & Host
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'WINNER',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  color: _goldDeep,
                  letterSpacing: 0.9,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                r.winnerName!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.display(size: 17.5, color: _ink, tabular: false, height: 1.15),
              ),
              const SizedBox(height: 3.5),
              Row(
                children: [
                  if (r.winnerTeamCode != null && r.winnerTeamCode!.isNotEmpty) ...[
                    TeamLogoBadge(
                      code: r.winnerTeamCode!,
                      hexColor: r.winnerTeamColor ?? '#0E2666',
                      textHexColor: r.winnerTeamTextColor ?? '#FFFFFF',
                      size: 18,
                      roundedCard: true,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      r.winnerTeamCode!,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _inkSoft),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 5),
                      child: Text('•', style: TextStyle(fontSize: 10, color: _muted)),
                    ),
                  ],
                  Expanded(
                    child: Text(
                      'Host: ${r.hostName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _muted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),

        // Clean Typographic Score + Prize
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (r.winnerScore != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${r.winnerScore}',
                    style: AppFonts.display(size: 21, color: _navy, height: 1.0),
                  ),
                  const SizedBox(width: 2.5),
                  const Text(
                    'PTS',
                    style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: _muted, letterSpacing: 0.4),
                  ),
                ],
              ),
            if (r.winnerPrize > 0) ...[
              const SizedBox(height: 3.5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _emerald.withOpacity(0.28)),
                ),
                child: Text(
                  '+${r.winnerPrize} C',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: _emerald),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _winnerInitials(String name, Color bg, Color fg) {
    return Container(
      width: 49,
      height: 49,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [bg, Color.lerp(bg, Colors.black, 0.22)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials(name),
        style: AppFonts.display(size: 17, color: fg),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  const _MiniStat({required this.icon, required this.text, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? const Color(0xFF475569);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: color ?? const Color(0xFF94A3B8)),
        const SizedBox(width: 3.5),
        Text(
          text,
          style: TextStyle(fontSize: 11.4, fontWeight: FontWeight.w800, color: c),
        ),
      ],
    );
  }
}

class _SegmentTab extends StatelessWidget {
  final String label;
  final int count;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  const _SegmentTab({
    required this.label,
    required this.count,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: const Color(0xFF060E27).withOpacity(0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w800,
                  color: active ? accent : const Color(0xFF64748B),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: active ? accent.withOpacity(0.75) : const Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
