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
  static const _borderStrong = Color(0xFFCBD5E1);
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
        final matchHost = r.hostName.toLowerCase().contains(q);
        final matchWinner = (r.winnerName ?? '').toLowerCase().contains(q) ||
            (r.winnerTeamCode ?? '').toLowerCase().contains(q);
        if (!matchName && !matchHost && !matchWinner) return false;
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
    final activeRooms = filtered.where((r) => r.status != 'COMPLETED').toList();
    final completedRooms = filtered.where((r) => r.status == 'COMPLETED').toList();

    return RefreshIndicator(
      color: _navy,
      onRefresh: widget.onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(13, 12, 13, 28),
        children: [
          // ── Segmented Filter Bar ──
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

          // ── Search + Host Button ──
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 43,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _ink),
                    decoration: InputDecoration(
                      hintText: 'Search room, host or winner...',
                      hintStyle: const TextStyle(fontSize: 12.4, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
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
                height: 43,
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
                  label: const Text('Host', style: TextStyle(fontSize: 12.8, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (filtered.isEmpty)
            _buildEmptyState()
          else ...[
            if (activeRooms.isNotEmpty) ...[
              _buildActiveTable(activeRooms),
              if (completedRooms.isNotEmpty) const SizedBox(height: 14),
            ],
            if (completedRooms.isNotEmpty) _buildCompletedTable(completedRooms),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveTable(List<PublicRoomSummary> rooms) {
    return _TableShell(
      child: Column(
        children: [
          _tableHeader(const [
            ('ROOM', 3.4, Alignment.centerLeft),
            ('TEAMS', 1.3, Alignment.center),
            ('ENTRY', 1.3, Alignment.center),
            ('JOIN', 1.9, Alignment.center),
          ]),
          for (int i = 0; i < rooms.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: _border),
            _buildActiveRow(rooms[i], tinted: i.isOdd),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveRow(PublicRoomSummary r, {required bool tinted}) {
    final isLive = _isLiveStatus(r.status);
    final dotColor = isLive ? _emerald : _blue;
    final btnBg = isLive ? _emerald : _blue;
    final btnLabel = isLive ? 'Live' : 'Enter';

    return Material(
      color: tinted ? const Color(0xFFF6F9FF) : Colors.white,
      child: InkWell(
        onTap: () => widget.onOpenRoom(r),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
          child: Row(
            children: [
              Expanded(
                flex: 34,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            r.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: _ink),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Padding(
                      padding: const EdgeInsets.only(left: 13),
                      child: Text(
                        r.hostName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.6, fontWeight: FontWeight.w600, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 13,
                child: Text(
                  '${r.humanTeams}/${r.teamsCount}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.2, fontWeight: FontWeight.w800, color: _navy),
                ),
              ),
              Expanded(
                flex: 13,
                child: Text(
                  r.entryFee == 0 ? 'Free' : '${r.entryFee} C',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.4,
                    fontWeight: FontWeight.w900,
                    color: r.entryFee == 0 ? _emerald : _goldDeep,
                  ),
                ),
              ),
              Expanded(
                flex: 19,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                    decoration: BoxDecoration(
                      color: btnBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          btnLabel,
                          style: const TextStyle(fontSize: 10.8, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(width: 2.5),
                        const Icon(Icons.arrow_forward_rounded, size: 12, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompletedTable(List<PublicRoomSummary> rooms) {
    return _TableShell(
      child: Column(
        children: [
          _tableHeader(const [
            ('WINNER', 4.3, Alignment.centerLeft),
            ('MODE', 2.0, Alignment.center),
            ('PTS', 1.1, Alignment.center),
            ('PRIZE', 1.5, Alignment.center),
          ]),
          for (int i = 0; i < rooms.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: _border),
            _buildCompletedRow(rooms[i], tinted: i.isOdd),
          ],
        ],
      ),
    );
  }

  Widget _buildCompletedRow(PublicRoomSummary r, {required bool tinted}) {
    final hasWinner = r.winnerName != null && r.winnerName!.isNotEmpty;
    final hasAvatar = r.winnerUserId != null && r.winnerUserId!.isNotEmpty && r.winnerAvatarVersion > 0;
    final avatarUrl = hasAvatar ? AppConfig.userAvatarUrl(r.winnerUserId!, r.winnerAvatarVersion) : null;
    final teamBg = AuctionFormatters.hexToColor(r.winnerTeamColor, fallback: _navy);
    final teamFg = AuctionFormatters.hexToColor(r.winnerTeamTextColor, fallback: Colors.white);

    return Material(
      color: tinted ? const Color(0xFFF6F9FF) : Colors.white,
      child: InkWell(
        onTap: () => widget.onOpenRoom(r),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              // WINNER: Photo + Name + Team Logo
              Expanded(
                flex: 43,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      padding: const EdgeInsets.all(1.8),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFFFDE047), _gold, Color(0xFFD97706)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: ClipOval(
                        child: Container(
                          color: Colors.white,
                          child: hasWinner && avatarUrl != null
                              ? Image.network(
                                  avatarUrl,
                                  width: 36,
                                  height: 36,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => _winnerInitials(r.winnerName!, teamBg, teamFg),
                                )
                              : _winnerInitials(hasWinner ? r.winnerName! : '—', teamBg, teamFg),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasWinner ? r.winnerName! : 'No winner',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.2,
                              fontWeight: FontWeight.w900,
                              color: _ink,
                              height: 1.15,
                            ),
                          ),
                          if (r.winnerTeamCode != null && r.winnerTeamCode!.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TeamLogoBadge(
                                  code: r.winnerTeamCode!,
                                  hexColor: r.winnerTeamColor ?? '#0E2666',
                                  textHexColor: r.winnerTeamTextColor ?? '#FFFFFF',
                                  size: 16,
                                  roundedCard: true,
                                ),
                                const SizedBox(width: 4.5),
                                Text(
                                  r.winnerTeamCode!,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: _inkSoft,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // MODE + Team Count
              Expanded(
                flex: 20,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11.2, fontWeight: FontWeight.w800, color: _inkSoft),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${r.humanTeams}/${r.teamsCount}',
                      style: const TextStyle(fontSize: 9.8, fontWeight: FontWeight.w700, color: _muted),
                    ),
                  ],
                ),
              ),

              // PTS
              Expanded(
                flex: 11,
                child: Text(
                  r.winnerScore != null ? '${r.winnerScore}' : '—',
                  textAlign: TextAlign.center,
                  style: AppFonts.display(size: 15, color: _navy),
                ),
              ),

              // PRIZE
              Expanded(
                flex: 15,
                child: Center(
                  child: r.winnerPrize > 0
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _emerald.withOpacity(0.28)),
                          ),
                          child: Text(
                            '+${r.winnerPrize} C',
                            style: const TextStyle(fontSize: 9.6, fontWeight: FontWeight.w900, color: _emerald),
                          ),
                        )
                      : const Text(
                          '—',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _muted),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tableHeader(List<(String, double, Alignment)> cols) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: const BoxDecoration(
        color: _navyDark,
        border: Border(bottom: BorderSide(color: _gold, width: 2.2)),
      ),
      child: Row(
        children: cols
            .map(
              (c) => Expanded(
                flex: (c.$2 * 10).round(),
                child: Align(
                  alignment: c.$3,
                  child: Text(
                    c.$1,
                    style: const TextStyle(
                      fontSize: 9.6,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 0.65,
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _winnerInitials(String name, Color bg, Color fg) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [bg, Color.lerp(bg, Colors.black, 0.22)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        name == '—' ? '—' : _initials(name),
        style: AppFonts.display(size: 12.5, color: fg),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderStrong.withOpacity(0.7)),
      ),
      child: Column(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              widget.serverOnline == false ? Icons.wifi_off_rounded : Icons.sports_cricket_rounded,
              size: 24,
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
}

class _TableShell extends StatelessWidget {
  final Widget child;
  const _TableShell({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFCBD5E1).withOpacity(0.75), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF060E27).withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.8),
        child: child,
      ),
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
