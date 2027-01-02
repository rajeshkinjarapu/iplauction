import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../config/app_config.dart';
import '../config/app_fonts.dart';
import '../data/ipl_preset.dart';
import '../models/auction_models.dart';
import '../services/agora_voice_service.dart';
import '../services/bid_advisor.dart';
import '../services/local_auction_engine.dart';
import '../services/socket_service.dart';
import '../services/sound_service.dart';
import '../services/voice_chat_service.dart';
import '../services/voice_service.dart';
import '../services/winning_tracker.dart';
import '../utils/formatters.dart';
import '../widgets/team_logo_badge.dart';
import 'results_screen.dart';
import 'winner_screen.dart';

class AuctionRoomScreen extends StatefulWidget {
  final bool isSolo;
  final String? userTeamId;
  final String mode;
  final String? roomCode;
  final AuctionRoomSnapshot? initialSnapshot;

  const AuctionRoomScreen._({
    required this.isSolo,
    this.userTeamId,
    this.mode = 'MEGA',
    this.roomCode,
    this.initialSnapshot,
  });

  factory AuctionRoomScreen.solo({required String userTeamId, String mode = 'MEGA'}) =>
      AuctionRoomScreen._(isSolo: true, userTeamId: userTeamId, mode: mode);

  factory AuctionRoomScreen.online({
    required String roomCode,
    AuctionRoomSnapshot? initialSnapshot,
  }) =>
      AuctionRoomScreen._(
        isSolo: false,
        roomCode: roomCode,
        initialSnapshot: initialSnapshot,
      );

  @override
  State<AuctionRoomScreen> createState() => _AuctionRoomScreenState();
}

class _AuctionRoomScreenState extends State<AuctionRoomScreen> with SingleTickerProviderStateMixin {
  static const _bgCanvas = Color(0xFFEEF3FA);
  static const _navyDark = Color(0xFF0A1638);
  static const _navy = Color(0xFF0E2666);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _gold = Color(0xFFF5B700);
  static const _emerald = Color(0xFF059669);

  LocalAuctionEngine? _local;
  SocketService? _socket;
  AuctionRoomSnapshot? _room;
  Timer? _uiTick;
  final TextEditingController _chatCtrl = TextEditingController();
  final TextEditingController _poolSearchCtrl = TextEditingController();
  final AuctionVoiceService _voice = AuctionVoiceService();
  final AuctionSoundService _sound = AuctionSoundService();
  final VoiceChatService _voiceChat = VoiceChatService();
  final AgoraVoiceService _agoraVoice = AgoraVoiceService();
  bool _sendingVoice = false;
  late TabController _tabCtrl;
  int _navIndex = 2; // Center tab = Bids!
  int _squadSubTab = 0; // 0 = Squad Grid, 1 = Winning Rules Checklist
  String? _expandedTeamId;
  bool _openedWinner = false;
  bool _deletingRoom = false;
  int _lastStampAt = 0;
  String? _lastSpokenPlayerId;
  String? _lastSpokenBidId;
  String? _lastCountdownKey;
  String _poolFilter = 'UPCOMING';
  String _poolQuery = '';
  String? _floatingReaction;
  Timer? _reactionTimer;
  VoidCallback? _voiceSheetRefresh;
  // Client-side Proxy Auto-Bid (available to every player, uses normal _bid())
  bool _autoBidEnabled = false;
  bool _autoBidAllPlayers = false;
  int? _autoBidMaxCap; // null = up to affordable purse/reserve limit
  String? _autoBidPlayerId;
  Timer? _autoBidTimer;
  bool _autoBidInFlight = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 5, vsync: this, initialIndex: 2);
    _voice.init();
    _voiceChat.init();
    _voiceChat.onStateChanged = () {
      if (mounted) setState(() {});
    };
    _agoraVoice.onStateChanged = () {
      if (mounted) setState(() {});
      _voiceSheetRefresh?.call();
    };
    _voiceChat.onAutoStopLimit = () => _finishAndSendVoiceNote();
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging && _navIndex != _tabCtrl.index && mounted) {
        setState(() => _navIndex = _tabCtrl.index);
      }
    });
    _room = widget.initialSnapshot;

    if (widget.isSolo) {
      _local = LocalAuctionEngine(
        userTeamId: widget.userTeamId ?? 'csk',
        mode: widget.mode,
        onUpdate: _handleSnapshot,
      );
      _room = _local!.snapshot();
      Future.delayed(const Duration(milliseconds: 500), () {
        _local?.start();
      });
    } else {
      _socket = SocketService();
      _socket!.onRoomState = _handleSnapshot;
      _socket!.onRoomDeleted = (delCode) {
        if (!mounted || _deletingRoom) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Room $delCode was deleted')),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      };
      _socket!.onError = (msg) {
        if (!mounted) return;
        _showMsg(msg);
      };
      _socket!.onReaction = (data) {
        if (!mounted) return;
        final txt = '${data['emoji'] ?? '🔥'} ${data['teamCode'] ?? data['sender'] ?? ''}';
        _reactionTimer?.cancel();
        setState(() => _floatingReaction = txt.trim());
        _reactionTimer = Timer(const Duration(milliseconds: 2200), () {
          if (mounted) setState(() => _floatingReaction = null);
        });
      };
      _socket!.onVoiceNote = (data) {
        if (!mounted) return;
        final senderId = data['senderId']?.toString() ?? '';
        final msgMap = data['message'] is Map ? Map<String, dynamic>.from(data['message'] as Map) : null;
        final clipId = msgMap?['voiceClipId']?.toString() ?? '';
        if (clipId.isNotEmpty && senderId != AppConfig.clientId) {
          _voiceChat.autoPlayIncoming(clipId);
        }
      };
      _socket!.connectAndJoin(widget.roomCode!);
    }

    // Allowlisted accounts auto-join the live voice call the moment the room opens.
    if (!widget.isSolo && widget.roomCode != null && AppConfig.canUseLiveVoice && AppConfig.autoJoinVoice) {
      _scheduleAutoVoiceJoin();
    }

    _uiTick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || _room?.status != 'LIVE') return;
      final r = _room;
      final secs = _secondsLeft;
      if (r != null && r.currentPlayer != null && (secs == 3 || secs == 2 || secs == 1)) {
        final ck = '${r.currentPlayer!.id}-${r.bidHistory.length}-$secs';
        if (_lastCountdownKey != ck) {
          _lastCountdownKey = ck;
          _voice.speak(secs == 3 ? 'Going once!' : secs == 2 ? 'Going twice!' : 'Last call!');
        }
      }
      setState(() {});
    });
  }

  void _handleSnapshot(AuctionRoomSnapshot snap) {
    if (!mounted) return;
    if ((snap.status == 'SOLD_FLASH' || snap.status == 'UNSOLD_FLASH') && snap.lastResult != null) {
      final res = snap.lastResult!;
      final stampKey = res.playerName.hashCode ^ res.price;
      if (_lastStampAt != stampKey) {
        _lastStampAt = stampKey;
        _voice.cancelPendingBid();
        if (snap.status == 'SOLD_FLASH') {
          HapticFeedback.heavyImpact();
          final teamLabel = (res.teamCode != null && res.teamCode!.isNotEmpty) ? res.teamCode! : (res.teamName ?? 'sold');
          _voice.speak(
            'Sold to $teamLabel, ${AuctionVoiceService.spokenMoney(res.price, snap.rules.currencyMode)}!',
            important: true,
          );
          _sound.playTeamSoldSong(res.teamCode);
        } else {
          HapticFeedback.mediumImpact();
          _voice.speak('Unsold.', important: true);
          _sound.playUnsoldSound();
        }
      }
    } else if (snap.status == 'PAUSED' && _room?.status != 'PAUSED') {
      _voice.cancelPendingBid();
      _sound.stop();
      _voice.speak('Paused.', important: true);
    } else if (snap.status == 'LIVE' && _room?.status == 'PAUSED') {
      _voice.cancelPendingBid();
      _voice.speak('Resumed.', important: true);
    } else if (snap.status == 'LIVE' && snap.currentPlayer != null) {
      final p = snap.currentPlayer!;
      if (_lastSpokenPlayerId != p.id) {
        _lastSpokenPlayerId = p.id;
        _lastSpokenBidId = null;
        _lastCountdownKey = null;
        _voice.cancelPendingBid();
        _sound.stop();
        _voice.speak(
          '${p.name}, base ${AuctionVoiceService.spokenMoney(p.basePrice, snap.rules.currencyMode)}.',
          important: true,
        );
      } else if (snap.bidHistory.isNotEmpty && _lastSpokenBidId != snap.bidHistory.first.id) {
        _lastSpokenBidId = snap.bidHistory.first.id;
        final b = snap.bidHistory.first;
        // Snappy short call for instant bid announcements!
        _voice.speakBidDebounced(
          '${b.teamCode}, ${AuctionVoiceService.spokenBidShort(b.amount, snap.rules.currencyMode)}.',
        );
        // Pre-fetch the SOLD call in background so hammer hit speaks in ~15ms!
        _voice.prefetch(
          'Sold to ${b.teamCode}, ${AuctionVoiceService.spokenMoney(b.amount, snap.rules.currencyMode)}!',
        );
      }
    }
    setState(() => _room = snap);
    _scheduleAutoBidCheck(snap);

    if (snap.status == 'COMPLETED' && !_openedWinner) {
      _openedWinner = true;
      _sound.stop();
      _agoraVoice.leave();
      if (snap.evaluations.isNotEmpty && snap.evaluations.first.qualified) {
        _voice.speak(
          'Auction complete! Congratulations to ${snap.evaluations.first.name}, our auction champion!',
          important: true,
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openWinnerPage(snap);
      });
    }
  }

  void _openWinnerPage(AuctionRoomSnapshot r) {
    final canDeleteOnline = !widget.isSolo && (AppConfig.isAdmin || r.hostClientId == AppConfig.userId);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WinnerScreen(
          snapshot: r,
          userTeamId: _myTeam?.id,
          onDeleteRoom: canDeleteOnline
              ? () async {
                  _deletingRoom = true;
                  try {
                    await _socket?.deleteRoom(r.code);
                  } catch (e) {
                    _deletingRoom = false;
                    rethrow;
                  }
                }
              : null,
          onExecuteTrade: ({required fromTeamId, required toTeamId, required offerIds, required requestIds}) async {
            if (widget.isSolo) {
              final err = _local?.executeTrade(
                fromTeamId: fromTeamId,
                toTeamId: toTeamId,
                offerIds: offerIds,
                requestIds: requestIds,
              );
              if (err != null) throw Exception(err);
              return _local!.snapshot();
            }
            return _socket!.proposeTrade(
              code: r.code,
              fromTeamId: fromTeamId,
              toTeamId: toTeamId,
              offerPlayerIds: offerIds,
              requestPlayerIds: requestIds,
            );
          },
        ),
      ),
    );
  }

  Future<void> _openVoiceSheet() async {
    await _voice.refreshVoices();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Theme(
        data: ThemeData.light(useMaterial3: true),
        child: StatefulBuilder(
          builder: (ctx, setSheet) => SafeArea(
            bottom: true,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Auctioneer Voice', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _ink)),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: () => _voice.speak('Virat Kohli, base 2 crores. Sold to CSK, 14 crores 25 lakhs!', interrupt: true),
                            icon: const Icon(Icons.play_circle_fill_rounded, size: 18, color: _navy),
                            label: const Text('Test', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _navy)),
                          ),
                          Switch(
                            value: !_voice.isMuted,
                            activeColor: Colors.white,
                            activeTrackColor: _navy,
                            onChanged: (_) async {
                              await _voice.toggleMute();
                              _sound.isMuted = _voice.isMuted;
                              if (_sound.isMuted) await _sound.stop();
                              setSheet(() {});
                              if (mounted) setState(() {});
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Text('SPEED', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: _muted, letterSpacing: 0.6)),
                      const Spacer(),
                      Text('${_voice.speechRate.toStringAsFixed(2)}x', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _navy)),
                    ],
                  ),
                  Slider(
                    value: _voice.speechRate.clamp(0.4, 1.8).toDouble(),
                    min: 0.4,
                    max: 1.8,
                    activeColor: _navy,
                    onChanged: (v) async {
                      await _voice.setSpeed(v);
                      setSheet(() {});
                    },
                  ),
                  Row(
                    children: [
                      const Text('PITCH', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: _muted, letterSpacing: 0.6)),
                      const Spacer(),
                      Text(_voice.pitch.toStringAsFixed(2), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _navy)),
                    ],
                  ),
                  Slider(
                    value: _voice.pitch.clamp(0.6, 1.4).toDouble(),
                    min: 0.6,
                    max: 1.4,
                    activeColor: _navy,
                    onChanged: (v) async {
                      await _voice.setPitchValue(v);
                      setSheet(() {});
                    },
                  ),
                  const Divider(height: 14, color: _border),
                  if (_voice.availableVoices.isEmpty)
                    const Text(
                      'Using default female English voice on this device. Open in Microsoft Edge for Neerja (Indian Female).',
                      style: TextStyle(fontSize: 12, color: _muted, fontWeight: FontWeight.w600),
                    )
                  else
                    ..._voice.availableVoices.map(
                      (v) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          _voice.selectedVoiceName == v.name ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                          color: _navy,
                        ),
                        title: Text(v.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _ink)),
                        subtitle: Text(v.locale, style: const TextStyle(fontSize: 10.5, color: _muted)),
                        onTap: () async {
                          await _voice.selectVoice(v);
                          setSheet(() {});
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleVoiceRecord() async {
    if (_sendingVoice) return;
    if (_voiceChat.isRecording) {
      await _finishAndSendVoiceNote();
      return;
    }
    final ok = await _voiceChat.startRecording();
    if (!ok && mounted) {
      _showMsg(_voiceChat.lastError ?? 'Microphone permission required to send voice notes.');
    }
  }

  Future<void> _cancelVoiceRecord() async {
    await _voiceChat.cancelRecording();
  }

  Future<void> _finishAndSendVoiceNote() async {
    final r = _room;
    if (r == null || _sendingVoice) return;
    setState(() => _sendingVoice = true);
    try {
      final note = await _voiceChat.stopAndEncode();
      if (note == null) {
        if (mounted) _showMsg(_voiceChat.lastError ?? 'Voice clip too short or could not record.');
        return;
      }
      if (widget.isSolo) {
        final localId = _voiceChat.storeLocalClip(note.bytes, localUrl: note.localUrl);
        final secs = (note.durationMs / 1000).round().clamp(1, 15);
        _local?.sendChat(
          'Voice note (${secs}s)',
          voiceClipId: localId,
          voiceDurationMs: note.durationMs,
        );
        return;
      }
      _socket?.sendVoiceNote(
        code: r.code,
        audioBase64: note.audioBase64,
        mimeType: note.mimeType,
        durationMs: note.durationMs,
        onDone: (err) {
          if (err != null && mounted) _showMsg(err);
        },
      );
    } finally {
      if (mounted) setState(() => _sendingVoice = false);
    }
  }

  @override
  void dispose() {
    _uiTick?.cancel();
    _reactionTimer?.cancel();
    _autoBidTimer?.cancel();
    if (_local != null) {
      _local!.onUpdate = null;
      _local!.dispose();
    }
    if (_socket != null) {
      _socket!.onRoomState = null;
      _socket!.onConnectionChange = null;
      _socket!.onRoomDeleted = null;
      _socket!.onError = null;
      _socket!.onReaction = null;
      _socket!.onVoiceNote = null;
      _socket!.disconnect();
    }
    _voiceChat.onStateChanged = null;
    _voiceChat.onAutoStopLimit = null;
    _voiceChat.dispose();
    _agoraVoice.dispose();
    _voice.dispose();
    _sound.dispose();
    _chatCtrl.dispose();
    _poolSearchCtrl.dispose();
    _tabCtrl.dispose();
    super.dispose();
  }

  AuctionTeam? get _myTeam {
    final r = _room;
    if (r == null) return null;
    if (widget.isSolo) {
      return r.teams.cast<AuctionTeam?>().firstWhere((t) => t?.id == widget.userTeamId, orElse: () => null);
    }
    return r.teams.cast<AuctionTeam?>().firstWhere((t) => t?.ownerClientId == AppConfig.clientId, orElse: () => null);
  }

  int get _secondsLeft {
    final r = _room;
    if (r == null || r.status != 'LIVE' || r.endsAt == null) return 0;
    final offset = widget.isSolo ? 0 : (_socket?.serverOffsetMs ?? 0);
    final nowSynced = DateTime.now().millisecondsSinceEpoch + offset;
    final left = ((r.endsAt! - nowSynced) / 1000).ceil();
    return left < 0 ? 0 : left;
  }

  void _bid() {
    final r = _room;
    final team = _myTeam;
    if (r == null || team == null) return;
    HapticFeedback.selectionClick();
    if (widget.isSolo) {
      final err = _local?.placeBid(team.id);
      if (err != null) _showMsg(err);
    } else {
      _socket?.placeBid(r.code, team.id, onDone: (err) {
        if (err != null && mounted) _showMsg(err);
      });
    }
  }

  void _showMsg(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  void _stopAutoBid({String? reason}) {
    _autoBidTimer?.cancel();
    _autoBidTimer = null;
    _autoBidInFlight = false;
    if (_autoBidEnabled && mounted) {
      setState(() {
        _autoBidEnabled = false;
        _autoBidPlayerId = null;
        _autoBidMaxCap = null;
      });
      if (reason != null && reason.isNotEmpty) {
        _showMsg(reason);
      }
    }
  }

  int _autoBidAffordableLimit(AuctionRoomSnapshot r, AuctionTeam team) {
    if (r.rules.currencyMode != 'LAKHS') return team.purse;
    final slotsLeftAfter = max(0, r.rules.minSquad - team.players.length - 1);
    final reserve = slotsLeftAfter * 50; // Keep ₹50L minimum per remaining required slot
    return max(0, team.purse - reserve);
  }

  void _scheduleAutoBidCheck(AuctionRoomSnapshot snap) {
    if (!_autoBidEnabled) return;
    if (snap.status == 'COMPLETED') {
      _stopAutoBid();
      return;
    }
    final curPlayer = snap.currentPlayer;
    if (curPlayer == null) {
      _autoBidTimer?.cancel();
      return;
    }
    // Stop automatically after current player when scope is "This Player"
    if (!_autoBidAllPlayers && _autoBidPlayerId != null && _autoBidPlayerId != curPlayer.id) {
      _stopAutoBid(reason: 'Auto Bid stopped (next player arrived)');
      return;
    }
    if (snap.status != 'LIVE') {
      _autoBidTimer?.cancel();
      return;
    }
    final team = _myTeam;
    if (team == null) {
      _stopAutoBid();
      return;
    }
    // Already leading — wait for another bidder!
    if (snap.currentHighestTeamId == team.id) {
      _autoBidTimer?.cancel();
      return;
    }
    // Hard squad / overseas eligibility checks
    if (team.players.length >= snap.rules.maxSquad) {
      _stopAutoBid(reason: 'Auto Bid stopped: Squad full');
      return;
    }
    if (curPlayer.overseas && team.overseasCount >= snap.rules.maxOverseas) {
      if (!_autoBidAllPlayers) {
        _stopAutoBid(reason: 'Auto Bid stopped: Overseas limit reached');
      }
      return;
    }
    final nextBid = snap.nextBidAmount;
    final affordable = _autoBidAffordableLimit(snap, team);
    if (nextBid > team.purse || nextBid > affordable) {
      if (!_autoBidAllPlayers) {
        _stopAutoBid(reason: 'Auto Bid stopped: Purse reserve limit reached');
      }
      return;
    }
    if (_autoBidMaxCap != null && nextBid > _autoBidMaxCap!) {
      if (!_autoBidAllPlayers) {
        _stopAutoBid(
          reason: 'Auto Bid stopped at cap ${AuctionFormatters.formatMoney(_autoBidMaxCap!, snap.rules.currencyMode)}',
        );
      }
      return;
    }
    if (_autoBidInFlight) return;
    _autoBidTimer?.cancel();
    _autoBidTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted || !_autoBidEnabled) return;
      final latest = _room;
      final myT = _myTeam;
      if (latest == null || myT == null || latest.status != 'LIVE') return;
      if (latest.currentPlayer == null || latest.currentHighestTeamId == myT.id) return;
      final p = latest.currentPlayer!;
      if (!_autoBidAllPlayers && _autoBidPlayerId != null && _autoBidPlayerId != p.id) return;
      if (myT.players.length >= latest.rules.maxSquad) return;
      if (p.overseas && myT.overseasCount >= latest.rules.maxOverseas) return;
      final nb = latest.nextBidAmount;
      if (nb > myT.purse || nb > _autoBidAffordableLimit(latest, myT)) return;
      if (_autoBidMaxCap != null && nb > _autoBidMaxCap!) return;

      _autoBidInFlight = true;
      if (widget.isSolo) {
        final err = _local?.placeBid(myT.id);
        _autoBidInFlight = false;
        if (err != null && mounted) _showMsg(err);
      } else {
        _socket?.placeBid(latest.code, myT.id, onDone: (err) {
          _autoBidInFlight = false;
          if (err != null && mounted) _showMsg(err);
        });
      }
    });
  }

  void _openAutoBidSheet(AuctionRoomSnapshot r, AuctionTeam myTeam) {
    final curPlayer = r.currentPlayer;
    if (curPlayer == null || r.status == 'COMPLETED') return;
    const fmt = AuctionFormatters.formatMoney;
    final cur = r.rules.currencyMode;
    final affordable = _autoBidAffordableLimit(r, myTeam);
    final baseStart = r.nextBidAmount;
    final step = cur == 'LAKHS' ? 100 : max(1, r.rules.customIncrement);
    final quickCaps = cur == 'LAKHS'
        ? <int>[baseStart + 200, baseStart + 500, baseStart + 1000]
            .where((v) => v <= max(affordable, baseStart))
            .toList()
        : <int>[baseStart + step * 2, baseStart + step * 5]
            .where((v) => v <= max(affordable, baseStart))
            .toList();

    bool allPlayers = _autoBidAllPlayers;
    int? selectedCap; // null = Full Safe Purse

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Theme(
          data: ThemeData.light(useMaterial3: true),
          child: SafeArea(
            bottom: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [_navyDark, _navy]),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(Icons.bolt_rounded, size: 19, color: _gold),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Auto Bid Setup',
                              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: _ink),
                            ),
                            Text(
                              '${curPlayer.name}  •  Safe Purse ${fmt(affordable, cur)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Scope Toggle: This Player vs Stay ON (All)
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setSheet(() => allPlayers = false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: !allPlayers ? _navy : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: !allPlayers ? _gold : const Color(0xFFCBD5E1),
                                width: !allPlayers ? 1.5 : 1,
                              ),
                            ),
                            child: Text(
                              'This Player Only',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: !allPlayers ? Colors.white : _ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setSheet(() => allPlayers = true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: allPlayers ? const Color(0xFF059669) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: allPlayers ? const Color(0xFFFDE047) : const Color(0xFFCBD5E1),
                                width: allPlayers ? 1.5 : 1,
                              ),
                            ),
                            child: Text(
                              'Stay ON (All)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: allPlayers ? Colors.white : _ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'MAX BID LIMIT',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: _muted, letterSpacing: 0.7),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final cap in quickCaps)
                        ChoiceChip(
                          label: Text(
                            fmt(cap, cur),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: selectedCap == cap ? Colors.white : _ink,
                            ),
                          ),
                          selected: selectedCap == cap,
                          selectedColor: _navy,
                          backgroundColor: const Color(0xFFF1F5F9),
                          onSelected: (_) => setSheet(() => selectedCap = cap),
                        ),
                      ChoiceChip(
                        label: Text(
                          'Full Safe (${fmt(affordable, cur)})',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: selectedCap == null ? Colors.white : _ink,
                          ),
                        ),
                        selected: selectedCap == null,
                        selectedColor: const Color(0xFF059669),
                        backgroundColor: const Color(0xFFF1F5F9),
                        onSelected: (_) => setSheet(() => selectedCap = null),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: affordable < baseStart
                        ? null
                        : () {
                            Navigator.pop(ctx);
                            setState(() {
                              _autoBidEnabled = true;
                              _autoBidAllPlayers = allPlayers;
                              _autoBidMaxCap = selectedCap;
                              _autoBidPlayerId = allPlayers ? null : curPlayer.id;
                            });
                            final curSnap = _room;
                            if (curSnap != null) _scheduleAutoBidCheck(curSnap);
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.bolt_rounded, size: 19),
                    label: Text(
                      allPlayers ? 'START AUTO BID (ALL PLAYERS)' : 'START AUTO BID',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Voice join failures stay on screen (and can be copied) so the exact reason
  /// is readable instead of disappearing with a 2-second snackbar.
  Future<void> _showVoiceError(String text) async {
    final needsSettings = text.toLowerCase().contains('microphone');
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.mic_off_rounded, color: Color(0xFFDC2626), size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text('Live Voice failed', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _ink)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: SelectableText(
                text,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF7F1D1D)),
              ),
            ),
            if (needsSettings) ...[
              const SizedBox(height: 10),
              const Text(
                'Allow Microphone permission for this app, then tap JOIN VOICE again.',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _muted),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) _showMsg('Copied.');
            },
            child: const Text('COPY', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
          if (needsSettings)
            TextButton(
              onPressed: () async {
                await openAppSettings();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('SETTINGS', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(backgroundColor: _navy, foregroundColor: Colors.white),
            child: const Text('OK', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  void _host(String action) {
    final r = _room;
    if (r == null) return;
    if (widget.isSolo) {
      switch (action) {
        case 'room:pause':
          _local?.pause();
          break;
        case 'room:resume':
          _local?.resume();
          break;
        case 'room:force_sold':
          _local?.sellNowWithBotCompetition();
          break;
        case 'room:mark_unsold':
          _local?.finalize(forcedUnsold: true);
          break;
        case 'room:undo_bid':
          _local?.undoBid();
          break;
        case 'room:next':
          _local?.nextPlayer();
          break;
        case 'room:restart_unsold':
          _local?.restartUnsoldRound();
          break;
      }
    } else {
      _socket?.hostAction(r.code, action);
    }
  }

  Future<void> _confirmDeleteRoom() async {
    final code = _room?.code ?? widget.roomCode;
    if (code == null || widget.isSolo) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Theme(
        data: ThemeData.light(useMaterial3: true),
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Delete Room?', style: TextStyle(fontWeight: FontWeight.w900, color: _ink)),
          content: Text('Permanently delete room $code? Everyone will return to Home.', style: const TextStyle(color: _muted)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _socket?.deleteRoom(code);
    } catch (e) {
      if (mounted) _showMsg('Failed to delete: $e');
    }
  }

  void _openResults() {
    final r = _room;
    if (r == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResultsScreen(
          snapshot: r,
          userTeamId: _myTeam?.id,
          onExecuteTrade: ({required fromTeamId, required toTeamId, required offerIds, required requestIds}) async {
            if (widget.isSolo) {
              final err = _local?.executeTrade(
                fromTeamId: fromTeamId,
                toTeamId: toTeamId,
                offerIds: offerIds,
                requestIds: requestIds,
              );
              if (err != null) throw Exception(err);
              return _local!.snapshot();
            }
            return _socket!.proposeTrade(
              code: r.code,
              fromTeamId: fromTeamId,
              toTeamId: toTeamId,
              offerPlayerIds: offerIds,
              requestPlayerIds: requestIds,
            );
          },
        ),
      ),
    );
  }

  void _passLot() {
    final r = _room;
    if (r == null) return;
    HapticFeedback.lightImpact();
    if (widget.isSolo) {
      _local?.passLot();
    } else {
      _socket?.passLot(r.code, onDone: (err) {
        if (err != null && mounted) _showMsg(err);
      });
    }
  }

  bool _isTeamOwnerOnline(AuctionRoomSnapshot r, AuctionTeam t) {
    if (widget.isSolo || t.isBot) return true;
    if (t.ownerClientId == null || t.ownerClientId!.isEmpty) return false;
    if (r.onlineUserIds.isEmpty) return true;
    return r.onlineUserIds.contains(t.ownerClientId);
  }

  void _openPresenceSheet(AuctionRoomSnapshot r) {
    final claimed = r.teams.where((t) => t.ownerClientId != null && t.ownerClientId!.isNotEmpty).toList();
    final onlineCount = claimed.where((t) => _isTeamOwnerOnline(r, t)).length;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Theme(
        data: ThemeData.light(useMaterial3: true),
        child: SafeArea(
          bottom: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(color: _border, borderRadius: BorderRadius.circular(999)),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Live Players Status',
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: _ink),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: onlineCount == claimed.length ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: onlineCount == claimed.length ? _emerald.withOpacity(0.45) : const Color(0xFFFCD34D),
                        ),
                      ),
                      child: Text(
                        '$onlineCount/${claimed.length} Online',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: onlineCount == claimed.length ? _emerald : const Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: claimed.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 7),
                    itemBuilder: (_, idx) {
                      final t = claimed[idx];
                      final online = _isTeamOwnerOnline(r, t);
                      final isMe = t.ownerClientId == AppConfig.userId;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                        decoration: BoxDecoration(
                          color: online ? const Color(0xFFF8FAFC) : const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: online ? _border : const Color(0xFFFECACA)),
                        ),
                        child: Row(
                          children: [
                            TeamLogoBadge(
                              code: t.code,
                              hexColor: t.color,
                              textHexColor: t.textColor,
                              size: 32,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${t.ownerName ?? 'Owner'}${isMe ? ' (You)' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _ink),
                                  ),
                                  Text(
                                    '${t.code} • ${t.players.length}/${r.rules.maxSquad} players',
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _muted),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: online ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: online ? _emerald : const Color(0xFFDC2626),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    online ? 'ONLINE' : 'LEFT',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      color: online ? _emerald : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTtsVoicePill() {
    final muted = _voice.isMuted;
    return GestureDetector(
      onLongPress: _openVoiceSheet,
      onTap: () async {
        await _voice.toggleMute();
        _sound.isMuted = _voice.isMuted;
        if (_sound.isMuted) await _sound.stop();
        if (mounted) setState(() {});
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
        decoration: BoxDecoration(
          color: muted ? const Color(0xFFF1F5F9) : const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: muted ? _border : _emerald.withOpacity(0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              size: 13.5,
              color: muted ? _muted : _emerald,
            ),
            const SizedBox(width: 3),
            Text(
              muted ? 'OFF' : 'ON',
              style: TextStyle(
                fontSize: 8.8,
                fontWeight: FontWeight.w900,
                color: muted ? _muted : const Color(0xFF047857),
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatLiveVoiceCard(AuctionRoomSnapshot r) {
    final joined = _agoraVoice.joined;
    final joining = _agoraVoice.joining;
    final muted = _agoraVoice.muted;
    final speaking = _agoraVoice.isSomeoneSpeaking;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: joined
            ? LinearGradient(
                colors: speaking
                    ? const [Color(0xFFECFDF5), Color(0xFFD1FAE5)]
                    : const [Color(0xFFEEF2FF), Color(0xFFE0E7FF)],
              )
            : const LinearGradient(colors: [_navyDark, _navy]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: joined
              ? (speaking ? _emerald : _navy.withOpacity(0.28))
              : _gold.withOpacity(0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (joined ? _emerald : _navyDark).withOpacity(0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: joined
                  ? (muted ? const Color(0xFFFEF2F2) : _emerald)
                  : Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              joined && muted ? Icons.mic_off_rounded : Icons.headset_mic_rounded,
              size: 19,
              color: joined
                  ? (muted ? const Color(0xFFDC2626) : Colors.white)
                  : const Color(0xFF6EE7B7),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  joined ? 'Live Voice Connected' : 'Live Voice Call',
                  style: TextStyle(
                    fontSize: 12.6,
                    fontWeight: FontWeight.w900,
                    color: joined ? _ink : Colors.white,
                  ),
                ),
                Text(
                  joined
                      ? (speaking
                          ? 'Speaking now • ${_agoraVoice.participantCount} in call'
                          : '${_agoraVoice.participantCount} in call • Tap to manage')
                      : 'Talk live with players in this room',
                  style: TextStyle(
                    fontSize: 10.3,
                    fontWeight: FontWeight.w700,
                    color: joined ? (speaking ? _emerald : _muted) : const Color(0xFFCBD5E1),
                  ),
                ),
                if (!joined && (_agoraVoice.lastError ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      _agoraVoice.lastError!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.6,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFCA5A5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!joined)
            SizedBox(
              height: 34,
              child: FilledButton(
                onPressed: joining ? null : () => _onHeaderVoiceTap(r),
                style: FilledButton.styleFrom(
                  backgroundColor: _emerald,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: joining
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('JOIN', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
              ),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => _agoraVoice.toggleMute(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: muted ? const Color(0xFFDC2626) : Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: muted ? const Color(0xFFDC2626) : _border),
                    ),
                    child: Icon(
                      muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                      size: 16,
                      color: muted ? Colors.white : _navy,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => _onHeaderVoiceTap(r),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: _navy,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Text(
                      'CALL',
                      style: TextStyle(fontSize: 9.8, fontWeight: FontWeight.w900, color: _gold),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Small settle delay so the room UI paints before the mic-permission prompt appears.
  Future<void> _scheduleAutoVoiceJoin() async {
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final code = widget.roomCode;
    if (code == null || code.isEmpty) return;
    if (_agoraVoice.joined || _agoraVoice.joining) return;
    if (!AppConfig.canUseLiveVoice || !AppConfig.autoJoinVoice) return;
    final err = await _agoraVoice.joinRoom(code);
    if (err != null && mounted) _showMsg(err);
  }

  Future<void> _onHeaderVoiceTap(AuctionRoomSnapshot r) async {
    if (!_agoraVoice.joined) {
      if (_agoraVoice.joining) return;
      final err = await _agoraVoice.joinRoom(r.code);
      if (err != null && mounted) await _showVoiceError(err);
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Theme(
        data: ThemeData.light(useMaterial3: true),
        child: StatefulBuilder(
          builder: (ctx, setSheet) {
            _voiceSheetRefresh = () {
              if (ctx.mounted) setSheet(() {});
            };
            final muted = _agoraVoice.muted;
            final speakerOn = _agoraVoice.speakerOn;
            final speaking = _agoraVoice.isSomeoneSpeaking;
            return SafeArea(
              bottom: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(color: _border, borderRadius: BorderRadius.circular(999)),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: speaking ? const Color(0xFFDCFCE7) : const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.headset_mic_rounded,
                            color: speaking ? _emerald : _navy,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Live Voice Call',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _ink),
                              ),
                              Text(
                                speaking
                                    ? 'Speaking now • ${_agoraVoice.participantCount} in call'
                                    : 'Connected • ${_agoraVoice.participantCount} in call',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: speaking ? _emerald : _muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: _emerald.withOpacity(0.45)),
                          ),
                          child: const Text(
                            'LIVE',
                            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: _emerald),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await _agoraVoice.toggleMute();
                                if (ctx.mounted) setSheet(() {});
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: muted ? const Color(0xFFDC2626) : _navy,
                                backgroundColor: muted ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
                                side: BorderSide(color: muted ? const Color(0xFFFCA5A5) : _border),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                              ),
                              icon: Icon(muted ? Icons.mic_off_rounded : Icons.mic_rounded, size: 19),
                              label: Text(
                                muted ? 'Unmute' : 'Mute',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await _agoraVoice.toggleSpeaker();
                                if (ctx.mounted) setSheet(() {});
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: speakerOn ? _navy : _muted,
                                backgroundColor: const Color(0xFFF8FAFC),
                                side: const BorderSide(color: _border),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                              ),
                              icon: Icon(
                                speakerOn ? Icons.volume_up_rounded : Icons.phone_in_talk_rounded,
                                size: 19,
                              ),
                              label: Text(
                                speakerOn ? 'Speaker' : 'Earpiece',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: () async {
                          await _agoraVoice.leave();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        icon: const Icon(Icons.call_end_rounded, size: 19),
                        label: const Text('LEAVE VOICE', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.only(left: 12, right: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: _border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.bolt_rounded, size: 18, color: _navy),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Auto-join voice on room entry',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _ink),
                            ),
                          ),
                          Switch(
                            value: AppConfig.autoJoinVoice,
                            activeColor: _emerald,
                            onChanged: (v) async {
                              await AppConfig.setAutoJoinVoice(v);
                              if (ctx.mounted) setSheet(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ).whenComplete(() {
      _voiceSheetRefresh = null;
    });
  }

  Widget _buildHeaderVoiceBtn(AuctionRoomSnapshot r) {
    final joined = _agoraVoice.joined;
    final joining = _agoraVoice.joining;
    final muted = _agoraVoice.muted;
    final speaking = _agoraVoice.isSomeoneSpeaking;

    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => _onHeaderVoiceTap(r),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: joined
                  ? (muted
                      ? const Color(0xFFDC2626).withOpacity(0.28)
                      : speaking
                          ? const Color(0xFF10B981)
                          : const Color(0xFF059669))
                  : Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: joined
                    ? (muted ? const Color(0xFFFCA5A5) : const Color(0xFF6EE7B7))
                    : Colors.white.withOpacity(0.28),
                width: speaking ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (joining)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: _gold),
                  )
                else
                  Icon(
                    joined
                        ? (muted ? Icons.mic_off_rounded : Icons.headset_mic_rounded)
                        : Icons.headset_mic_rounded,
                    color: joined ? Colors.white : const Color(0xFF6EE7B7),
                    size: 16,
                  ),
                if (joined) ...[
                  const SizedBox(width: 4),
                  Text(
                    '${_agoraVoice.participantCount}',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _sendReaction(String emoji) {
    final r = _room;
    if (r == null) return;
    if (widget.isSolo) {
      _reactionTimer?.cancel();
      setState(() => _floatingReaction = '$emoji ${_myTeam?.code ?? ''}');
      _reactionTimer = Timer(const Duration(milliseconds: 2000), () {
        if (mounted) setState(() => _floatingReaction = null);
      });
    } else {
      _socket?.sendReaction(r.code, emoji);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _room;
    if (r == null) {
      return const Scaffold(
        backgroundColor: _bgCanvas,
        body: Center(child: CircularProgressIndicator(color: _navy)),
      );
    }

    final myTeam = _myTeam;
    final secs = _secondsLeft;
    final isHost = widget.isSolo || AppConfig.isAdmin || (r.hostClientId == AppConfig.userId);
    final hiTeam = r.teams.cast<AuctionTeam?>().firstWhere((t) => t?.id == r.currentHighestTeamId, orElse: () => null);
    final iAmHighest = myTeam != null && myTeam.id == r.currentHighestTeamId;
    final timerColor = secs <= 5
        ? const Color(0xFFDC2626)
        : secs <= 8
            ? const Color(0xFFD97706)
            : _emerald;

    final pageTitle = switch (_navIndex) {
      0 => 'Players Pool (${r.totalCount})',
      1 => 'All Teams (${r.teams.length})',
      3 => 'My Squad',
      4 => 'Live Room Chat',
      _ => r.name,
    };

    return PopScope(
      canPop: _navIndex == 2,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _navIndex != 2) {
          setState(() => _navIndex = 2);
          _tabCtrl.animateTo(2);
        }
      },
      child: Theme(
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
        appBar: _navIndex == 3
            ? null
            : PreferredSize(
          preferredSize: const Size.fromHeight(78),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF06102A), _navyDark, Color(0xFF16368C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: const Border(bottom: BorderSide(color: _gold, width: 3)),
              boxShadow: [
                BoxShadow(
                  color: _navyDark.withOpacity(0.30),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24),
                      onPressed: () {
                        if (_navIndex != 2) {
                          setState(() => _navIndex = 2);
                          _tabCtrl.animateTo(2);
                        } else {
                          Navigator.pop(context);
                        }
                      },
                    ),
                    Expanded(
                      child: Text(
                        pageTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.display(size: 18, color: Colors.white, tabular: false),
                      ),
                    ),
                    if (_navIndex != 3) ...[
                      if (!widget.isSolo && r.liveVoiceEnabled && r.status != 'COMPLETED') ...[
                        _HeaderVoiceButton(
                          joined: _agoraVoice.joined,
                          joining: _agoraVoice.joining,
                          muted: _agoraVoice.muted,
                          speaking: _agoraVoice.isSomeoneSpeaking,
                          count: _agoraVoice.participantCount,
                          onTap: () => _onHeaderVoiceTap(r),
                        ),
                        const SizedBox(width: 6),
                      ],
                      // Compact TTS Sound Toggle moved cleanly into header (saves vertical stage space!)
                      InkWell(
                        borderRadius: BorderRadius.circular(11),
                        onTap: () async {
                          await _voice.toggleMute();
                          _sound.isMuted = _voice.isMuted;
                          if (_sound.isMuted) await _sound.stop();
                          if (mounted) setState(() {});
                        },
                        onLongPress: _openVoiceSheet,
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: _voice.isMuted
                                ? const Color(0xFFDC2626).withOpacity(0.28)
                                : Colors.white.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: _voice.isMuted
                                  ? const Color(0xFFFCA5A5)
                                  : Colors.white.withOpacity(0.24),
                            ),
                          ),
                          child: Icon(
                            _voice.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                            color: _voice.isMuted ? const Color(0xFFFCA5A5) : const Color(0xFF6EE7B7),
                            size: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: _openResults,
                        icon: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: _gold.withOpacity(0.45)),
                          ),
                          child: const Icon(Icons.emoji_events_rounded, color: _gold, size: 18),
                        ),
                        tooltip: 'Summary & Ratings',
                      ),
                    ],
                    const SizedBox(width: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: _navIndex == 3,
          bottom: false,
          child: Column(
            children: [
              // UNIFIED PREMIUM HERO SUMMARY CARD (Shown ONLY on My Squad — no AppBar needed!)
              if (_navIndex == 3)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF06102A), _navyDark, Color(0xFF16368C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _gold.withOpacity(0.55), width: 1.3),
                    boxShadow: [
                      BoxShadow(
                        color: _navyDark.withOpacity(0.24),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18.7),
                    child: Stack(
                      children: [
                        // Gold crown hairline
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            height: 2.5,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Colors.transparent, Color(0xFFFDE047), _gold, Color(0xFFFDE047), Colors.transparent],
                              ),
                            ),
                          ),
                        ),
                        // Ambient franchise-colored glow orb
                        if (myTeam != null)
                          Positioned(
                            top: -36,
                            left: -24,
                            child: Container(
                              width: 110,
                              height: 110,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    AuctionFormatters.hexToColor(myTeam.color).withOpacity(0.32),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
                          child: myTeam != null
                              ? Builder(
                                  builder: (_) {
                                    int roleCount(String role) => myTeam.players.where((p) => p.role == role).length;
                                    final stats = <(String, String, Color)>[
                                      ('SQUAD', '${myTeam.players.length}/${r.rules.maxSquad}', const Color(0xFF6EE7B7)),
                                      ('OS', '${myTeam.overseasCount}/${r.rules.maxOverseas}', const Color(0xFFFDA4AF)),
                                      ('BAT', '${roleCount('BAT')}', const Color(0xFF93C5FD)),
                                      ('BOWL', '${roleCount('BOWL')}', const Color(0xFF6EE7B7)),
                                      ('AR', '${roleCount('AR')}', const Color(0xFFFDE68A)),
                                      ('WK', '${roleCount('WK')}', const Color(0xFFD8B4FE)),
                                    ];
                                    return Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // Top Row: Logo + MY SQUAD / Team + Sold Pill | Gold Purse Box
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(13),
                                                border: Border.all(color: _gold.withOpacity(0.55)),
                                              ),
                                              child: TeamLogoBadge(
                                                code: myTeam.code,
                                                hexColor: myTeam.color,
                                                textHexColor: myTeam.textColor,
                                                size: 38,
                                                roundedCard: true,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Text(
                                                    'MY SQUAD',
                                                    style: TextStyle(
                                                      fontSize: 8.5,
                                                      fontWeight: FontWeight.w900,
                                                      color: Color(0xFFFDE68A),
                                                      letterSpacing: 1.0,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 1),
                                                  Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          myTeam.code,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: AppFonts.display(size: 18, color: Colors.white, tabular: false),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 7),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: Colors.white.withOpacity(0.10),
                                                          borderRadius: BorderRadius.circular(999),
                                                          border: Border.all(color: Colors.white.withOpacity(0.18)),
                                                        ),
                                                        child: Text(
                                                          'SOLD ${r.soldCount}/${r.totalCount}',
                                                          style: const TextStyle(
                                                            fontSize: 8.2,
                                                            fontWeight: FontWeight.w800,
                                                            color: Color(0xFFE2E8F0),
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
                                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                              decoration: BoxDecoration(
                                                gradient: const LinearGradient(
                                                  colors: [Color(0xFFFDE68A), Color(0xFFF5B700)],
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                ),
                                                borderRadius: BorderRadius.circular(12),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: _gold.withOpacity(0.28),
                                                    blurRadius: 8,
                                                    offset: const Offset(0, 2),
                                                  ),
                                                ],
                                              ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment: CrossAxisAlignment.end,
                                                children: [
                                                  const Text(
                                                    'PURSE LEFT',
                                                    style: TextStyle(
                                                      fontSize: 7.2,
                                                      fontWeight: FontWeight.w900,
                                                      color: Color(0xFF78350F),
                                                      letterSpacing: 0.7,
                                                    ),
                                                  ),
                                                  Text(
                                                    AuctionFormatters.formatMoney(myTeam.purse, r.rules.currencyMode),
                                                    style: AppFonts.display(size: 14, color: _navyDark),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withOpacity(0.07),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: Colors.white.withOpacity(0.10)),
                                          ),
                                          child: Row(
                                            children: [
                                              for (var i = 0; i < stats.length; i++) ...[
                                                if (i == 2)
                                                  Container(
                                                    width: 1,
                                                    height: 24,
                                                    margin: const EdgeInsets.symmetric(horizontal: 2),
                                                    color: _gold.withOpacity(0.35),
                                                  )
                                                else if (i > 0)
                                                  Container(
                                                    width: 1,
                                                    height: 20,
                                                    color: Colors.white.withOpacity(0.10),
                                                  ),
                                                Expanded(
                                                  child: Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: Text(
                                                          stats[i].$2,
                                                          style: AppFonts.display(size: i < 2 ? 13 : 14, color: stats[i].$3),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 1),
                                                      FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: Text(
                                                          stats[i].$1,
                                                          style: const TextStyle(
                                                            fontSize: 7.4,
                                                            fontWeight: FontWeight.w800,
                                                            color: Color(0xFFCBD5E1),
                                                            letterSpacing: 0.45,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                )
                              : Row(
                                  children: [
                                    Expanded(child: _StripKpi(label: 'SOLD', value: '${r.soldCount}/${r.totalCount}')),
                                    const SizedBox(width: 6),
                                    Expanded(child: _StripKpi(label: 'ROUND', value: '${r.round}')),
                                    const SizedBox(width: 6),
                                    Expanded(child: _StripKpi(label: 'STATUS', value: r.status)),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),

            // FULL-PAGE LIVE STAGE + BID BAR + HOST BAR (Shown ONLY on Center BIDS tab!)
            if (_navIndex != 2 && r.status == 'LIVE' && r.currentPlayer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    setState(() => _navIndex = 2);
                    _tabCtrl.animateTo(2);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [_navyDark, _navy]),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _gold.withOpacity(0.55)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(color: Color(0xFF34D399), shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'LIVE: ${r.currentPlayer!.name}  •  ${AuctionFormatters.formatMoney(r.currentBid, r.rules.currencyMode)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: timerColor.withOpacity(0.22),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: timerColor),
                          ),
                          child: Text(
                            '${secs}s  TAP TO BID',
                            style: AppFonts.display(size: 10, color: _gold, letterSpacing: 0.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // FULL-PAGE ZERO-SCROLL LIVE STADIUM BIDS TAB (Adapts perfectly to small & large screens!)
            if (_navIndex == 2)
              Expanded(
                child: LayoutBuilder(
                  builder: (context, bidsBox) {
                    final availH = bidsBox.maxHeight;
                    final compact = availH < 560;
                    final ultraCompact = availH < 470;
                    final bidBtnSize = availH >= 610
                        ? 116.0
                        : (availH * 0.19).clamp(74.0, 114.0);
                    final cardMarginV = ultraCompact ? 4.0 : (compact ? 5.0 : 6.0);
                    final cardPadV = ultraCompact ? 7.0 : (compact ? 8.0 : 10.0);
                    final bidBarBottomPad = ultraCompact ? 4.0 : (compact ? 6.0 : 9.0);
                    final insightBottomPad = ultraCompact ? 4.0 : (compact ? 6.0 : 7.0);

                    return Column(
                      children: [
                        // 1. Unified Dark Royal Stadium Spotlight Card
                        Expanded(
                          child: Container(
                            margin: EdgeInsets.fromLTRB(12, cardMarginV, 12, cardMarginV + 1),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF050D26), _navy, Color(0xFF1740A6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: _gold.withOpacity(0.65), width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: _navyDark.withOpacity(0.28),
                              blurRadius: 22,
                              offset: const Offset(0, 10),
                            ),
                            BoxShadow(
                              color: _gold.withOpacity(0.10),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22.5),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Ambient stadium spotlight glow orbs
                              Positioned(
                                top: -50,
                                left: -40,
                                child: Container(
                                  width: 180,
                                  height: 180,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [_gold.withOpacity(0.22), Colors.transparent],
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: -40,
                                right: -30,
                                child: Container(
                                  width: 160,
                                  height: 160,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [const Color(0xFF38BDF8).withOpacity(0.16), Colors.transparent],
                                    ),
                                  ),
                                ),
                              ),
                              // Gold crown hairline
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  height: 3.5,
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [Colors.transparent, Color(0xFFFDE047), _gold, Color(0xFFFDE047), Colors.transparent],
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.fromLTRB(12, cardPadV, 12, cardPadV),
                                child: r.status == 'COMPLETED'
                                    ? _buildCompletedStage(r)
                                    : r.currentPlayer == null
                                        ? const Center(
                                            child: Text(
                                              'Preparing next player...',
                                              style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFCBD5E1)),
                                            ),
                                          )
                                        : _buildLivePlayerStage(r, secs, timerColor, hiTeam, compact: compact),
                              ),

                  // SOLD / UNSOLD Stamp Overlay
                  if ((r.status == 'SOLD_FLASH' || r.status == 'UNSOLD_FLASH') && r.lastResult != null)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: _navyDark.withOpacity(0.92),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Transform.rotate(
                              angle: -0.08,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: r.status == 'SOLD_FLASH' ? const Color(0xFF34D399) : const Color(0xFFF87171),
                                    width: 4,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  r.status == 'SOLD_FLASH' ? 'SOLD!' : 'UNSOLD',
                                  style: TextStyle(
                                    fontSize: 38,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 3,
                                    color: r.status == 'SOLD_FLASH' ? const Color(0xFF34D399) : const Color(0xFFF87171),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(r.lastResult!.playerName, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white)),
                            if (r.status == 'SOLD_FLASH') ...[
                              Text(
                                '${r.lastResult!.teamName ?? ''} • ${AuctionFormatters.formatMoney(r.lastResult!.price, r.rules.currencyMode)}',
                                style: const TextStyle(fontSize: 14, color: Color(0xFFFDE68A), fontWeight: FontWeight.w800),
                              ),
                              if ((IplPreset.teamSlogans[r.lastResult!.teamCode] ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    IplPreset.teamSlogans[r.lastResult!.teamCode]!,
                                    style: const TextStyle(fontSize: 12, color: Color(0xFF6EE7B7), fontWeight: FontWeight.w900),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),

                  if (_floatingReaction != null)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _navyDark,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: _gold),
                        ),
                        child: Text(
                          _floatingReaction!,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                      ),
                    ),
                            ],
                          ),
                        ),
                      ),
                    ),

            // 2. ONE UNIFIED SLIM INSIGHT BAR (~42px — Admin & 9502924437 ONLY, tap -> Bottom Sheet!)
            if ((AppConfig.isAdmin || AppConfig.canUseBidAdvisor) &&
                myTeam != null &&
                r.status != 'SOLD_FLASH' &&
                r.status != 'UNSOLD_FLASH' &&
                r.status != 'COMPLETED' &&
                r.currentPlayer != null)
              Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, insightBottomPad),
                child: _ProBidInsightBar(
                  player: r.currentPlayer!,
                  currentBid: r.currentHighestTeamId != null ? r.currentBid : r.currentPlayer!.basePrice,
                  advice: BidAdvisor.evaluate(r, myTeam, r.currentPlayer!),
                  rules: r.rules,
                  isAdmin: AppConfig.isAdmin,
                ),
              ),

            // 3. FIXED TACTILE BID & PASS ACTION BAR (Always 100% visible — scales on small screens!)
            if (myTeam != null && r.status != 'COMPLETED')
              Padding(
                padding: EdgeInsets.fromLTRB(12, 1, 12, bidBarBottomPad),
                child: Builder(
                  builder: (_) {
                    final canBid = r.status == 'LIVE' && !iAmHighest;
                    final displayAmt = iAmHighest
                        ? AuctionFormatters.formatMoney(r.currentBid, r.rules.currencyMode)
                        : AuctionFormatters.formatMoney(r.nextBidAmount, r.rules.currencyMode);
                    final incVal = (hiTeam != null && !iAmHighest) ? (r.nextBidAmount - r.currentBid) : 0;
                    final badgeLabel = iAmHighest
                        ? '★ TOP'
                        : (r.status == 'LIVE'
                            ? (incVal > 0
                                ? '+${AuctionFormatters.formatMoney(incVal, r.rules.currencyMode).replaceAll(' ', '')}'
                                : 'OPEN')
                            : '');
                    final passLabel = widget.isSolo
                        ? 'UNSOLD'
                        : 'UNSOLD${r.passedBy.isNotEmpty ? ' ${r.passedBy.length}/${r.passRequired}' : ''}';

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _TactilePassButton(
                                label: passLabel,
                                enabled: canBid,
                                onTap: canBid ? _passLot : null,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: bidBtnSize,
                          height: bidBtnSize,
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: _TactileBidButton(
                              enabled: canBid,
                              isLeading: iAmHighest,
                              topLabel: iAmHighest ? 'YOU LEAD THIS BID' : (r.status == 'PAUSED' ? 'AUCTION PAUSED' : 'TAP TO BID'),
                              amountText: displayAmt,
                              badgeText: badgeLabel,
                              onTap: canBid ? _bid : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _TactileAutoBidButton(
                                active: _autoBidEnabled,
                                allPlayers: _autoBidAllPlayers,
                                capLabel: _autoBidMaxCap != null
                                    ? AuctionFormatters.formatMoney(_autoBidMaxCap!, r.rules.currencyMode).replaceAll(' ', '')
                                    : (_autoBidAllPlayers ? 'ALL' : 'MAX'),
                                enabled: r.status == 'LIVE' || _autoBidEnabled,
                                onTap: () {
                                  if (_autoBidEnabled) {
                                    _stopAutoBid(reason: 'Auto Bid turned OFF');
                                  } else {
                                    _openAutoBidSheet(r, myTeam);
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

            // ONLINE HOST CONTROL DOCK (Pause | SOLD | More ▾) — solo rooms run fully automatically
            if (isHost && !widget.isSolo && r.status != 'COMPLETED')
              Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _border, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: _navyDark.withOpacity(0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Builder(
                  builder: (_) {
                    final isFlash = r.status == 'SOLD_FLASH' || r.status == 'UNSOLD_FLASH';
                    final isPaused = r.status == 'PAUSED';
                    final hasBid = hiTeam != null;

                    return Row(
                      children: [
                        // 1. Pause / Resume
                        Expanded(
                          child: _ControlBarBtn(
                            label: isPaused ? 'Resume' : 'Pause',
                            icon: isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                            color: _navy,
                            tintBg: const Color(0xFFEEF2FF),
                            filled: isPaused,
                            onTap: isFlash ? null : () => _host(isPaused ? 'room:resume' : 'room:pause'),
                          ),
                        ),
                        const SizedBox(width: 6),

                        // 2. Context-Smart Primary Host Action (Skip Wait in Flash | SOLD when bid exists)
                        Expanded(
                          child: _ControlBarBtn(
                            label: isFlash ? 'Skip Wait' : 'SOLD',
                            icon: isFlash ? Icons.skip_next_rounded : Icons.gavel_rounded,
                            color: _emerald,
                            tintBg: const Color(0xFFECFDF5),
                            filled: isFlash,
                            onTap: isFlash
                                ? () => _host('room:next')
                                : (hasBid ? () => _host('room:force_sold') : null),
                          ),
                        ),
                        const SizedBox(width: 6),

                        // 3. More ▾ Menu (Host)
                        Expanded(
                          child: PopupMenuButton<String>(
                              color: Colors.white,
                              elevation: 10,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              onSelected: (v) {
                                if (v == 'room:delete') {
                                  _confirmDeleteRoom();
                                } else {
                                  _host(v);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'room:undo_bid',
                                  enabled: r.bidHistory.isNotEmpty && r.status == 'LIVE',
                                  child: const Row(
                                    children: [
                                      Icon(Icons.undo_rounded, size: 18, color: _navy),
                                      SizedBox(width: 10),
                                      Text('Undo Last Bid', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _ink)),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'room:mark_unsold',
                                  enabled: !isFlash && r.currentPlayer != null,
                                  child: const Row(
                                    children: [
                                      Icon(Icons.close_rounded, size: 18, color: Color(0xFFDC2626)),
                                      SizedBox(width: 10),
                                      Text('Mark Unsold', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFDC2626))),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'room:next',
                                  child: Row(
                                    children: [
                                      Icon(Icons.skip_next_rounded, size: 18, color: _ink),
                                      SizedBox(width: 10),
                                      Text('Next Player', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _ink)),
                                    ],
                                  ),
                                ),
                                const PopupMenuDivider(),
                                const PopupMenuItem(
                                  value: 'room:delete',
                                  child: Row(
                                    children: [
                                      Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                                      SizedBox(width: 10),
                                      Text('Delete Room', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFDC2626))),
                                    ],
                                  ),
                                ),
                              ],
                              child: Container(
                                height: 46,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xFFCBD5E1), width: 1.1),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: _navy.withOpacity(0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.tune_rounded, size: 14.5, color: _navy),
                                    ),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'More',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _ink),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
                    ],
                  );
                  },
                ),
                ), // End Bids-only Zero-Scroll Live Stage + Fixed Bid Bar + Host Bar

            if (_navIndex != 2) ...[
              const SizedBox(height: 6),
              Expanded(
                child: Container(
                  color: _bgCanvas,
                  child: TabBarView(
                    controller: _tabCtrl,
                    children: [
                      _buildPoolTab(r),
                      _buildTeamsTab(r),
                      const SizedBox.shrink(),
                      _buildMySquadTab(r, myTeam),
                      _buildChatTab(r),
                    ],
                  ),
                ),
              ),
            ],

            // PREMIUM 5-TAB BOTTOM NAVIGATION BAR (Pool | Teams | Bids | Squad | Chat) — uniformly styled
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: _gold.withOpacity(0.6), width: 1.8)),
                boxShadow: [
                  BoxShadow(
                    color: _navyDark.withOpacity(0.12),
                    blurRadius: 22,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: SafeArea(
                bottom: true,
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 7, 6, 7),
                  child: Row(
                    children: [
                      _BottomNavItem(
                        icon: Icons.groups_2_rounded,
                        label: 'Pool',
                        active: _navIndex == 0,
                        onTap: () {
                          setState(() => _navIndex = 0);
                          _tabCtrl.animateTo(0);
                        },
                      ),
                      _BottomNavItem(
                        icon: Icons.shield_rounded,
                        label: 'Teams',
                        active: _navIndex == 1,
                        onTap: () {
                          setState(() => _navIndex = 1);
                          _tabCtrl.animateTo(1);
                        },
                      ),
                      _BottomNavItem(
                        icon: Icons.gavel_rounded,
                        label: 'Bids',
                        badge: r.bidHistory.isNotEmpty ? r.bidHistory.length : null,
                        active: _navIndex == 2,
                        onTap: () {
                          setState(() => _navIndex = 2);
                          _tabCtrl.animateTo(2);
                        },
                      ),
                      _BottomNavItem(
                        icon: Icons.workspace_premium_rounded,
                        label: 'Squad',
                        badge: (myTeam != null && myTeam.players.isNotEmpty) ? myTeam.players.length : null,
                        active: _navIndex == 3,
                        onTap: () {
                          setState(() => _navIndex = 3);
                          _tabCtrl.animateTo(3);
                        },
                      ),
                      _BottomNavItem(
                        icon: Icons.chat_bubble_rounded,
                        label: 'Chat',
                        active: _navIndex == 4,
                        onTap: () {
                          setState(() => _navIndex = 4);
                          _tabCtrl.animateTo(4);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ), // End Bottom Nav
          ],
        ),
        ), // End body SafeArea
      ),
    ),
    ); // End PopScope
  }

  Widget _buildCompletedStage(AuctionRoomSnapshot r) {
    final winner = r.evaluations.isNotEmpty ? r.evaluations.first : null;
    final canDeleteOnline = !widget.isSolo && (AppConfig.isAdmin || r.hostClientId == AppConfig.userId);
    return Column(
      children: [
        const Icon(Icons.emoji_events_rounded, size: 46, color: _gold),
        const SizedBox(height: 6),
        const Text('AUCTION COMPLETED!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _ink)),
        if (winner != null)
          Text(
            'Winner: ${winner.name} (${winner.grade} • ${winner.overallScore}/100)',
            style: const TextStyle(fontSize: 13, color: Color(0xFFB45309), fontWeight: FontWeight.w800),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () => _openWinnerPage(r),
              style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: _navyDark),
              icon: const Icon(Icons.emoji_events_rounded),
              label: const Text('VIEW CHAMPION', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
            FilledButton.icon(
              onPressed: _openResults,
              style: FilledButton.styleFrom(backgroundColor: _navy, foregroundColor: _gold),
              icon: const Icon(Icons.leaderboard_rounded),
              label: const Text('RATINGS & XI', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
            if (canDeleteOnline)
              OutlinedButton.icon(
                onPressed: _confirmDeleteRoom,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  backgroundColor: const Color(0xFFFEF2F2),
                  side: const BorderSide(color: Color(0xFFFECACA)),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('DELETE ROOM', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildLivePlayerStage(
    AuctionRoomSnapshot r,
    int secs,
    Color timerColor,
    AuctionTeam? hiTeam, {
    bool compact = false,
  }) {
    final p = r.currentPlayer!;
    final roleCol = AuctionFormatters.roleColor(p.role);
    final recentBids = r.bidHistory.take(2).toList();
    final leaderColor = hiTeam != null ? AuctionFormatters.hexToColor(hiTeam.color) : _gold;
    final gap = compact ? 6.0 : 8.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Spotlight Split: LEFT = Player Portrait | RIGHT = Origin + Timer + Full Name + Role + Traits + Base
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxH = constraints.maxHeight;
              final avatarH = maxH.isFinite ? maxH.clamp(88.0, 210.0) : 184.0;
              final avatarW = (avatarH * (130 / 180)).clamp(66.0, 150.0);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Large Portrait Card with Gold Ring Glow (scales cleanly on shorter screens)
                  SizedBox(
                    width: avatarW,
                    height: avatarH,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: _PlayerPortraitAvatar(
                        name: p.name,
                        rating: p.rating,
                        photoUrl: (p.photoUrl != null && p.photoUrl!.trim().isNotEmpty)
                            ? p.photoUrl!.trim()
                            : AppConfig.playerPhotoUrl(p.name),
                        accentColor: roleCol,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: (constraints.maxWidth - avatarW - 14).clamp(120.0, 420.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Origin + Glowing Circular Countdown Timer
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.10),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: Colors.white.withOpacity(0.16)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          p.overseas ? Icons.flight_takeoff_rounded : Icons.location_on_rounded,
                                          size: 11.5,
                                          color: p.overseas ? const Color(0xFFFDA4AF) : const Color(0xFF6EE7B7),
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            p.country.toUpperCase(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 9.5,
                                              color: Colors.white,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 44,
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: timerColor.withOpacity(0.18),
                                    border: Border.all(color: timerColor, width: 3.2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: timerColor.withOpacity(0.45),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    r.status == 'PAUSED' ? 'II' : '$secs',
                                    style: AppFonts.display(size: 17.5, color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // Bold White Full Player Name (NEVER truncated!)
                            Text(
                              p.name,
                              softWrap: true,
                              style: AppFonts.display(
                                size: 21.5,
                                color: Colors.white,
                                letterSpacing: 0.2,
                                tabular: false,
                              ),
                            ),
                            const SizedBox(height: 6),

                            // Role + Traits Pills
                            Wrap(
                              spacing: 5,
                              runSpacing: 5,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: roleCol.withOpacity(0.22),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: roleCol.withOpacity(0.65)),
                                  ),
                                  child: Text(
                                    AuctionFormatters.roleLabel(p.role),
                                    style: const TextStyle(
                                      fontSize: 8.8,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                                ...p.traits.take(2).map(
                                      (tr) => Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.10),
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(color: Colors.white.withOpacity(0.20)),
                                        ),
                                        child: Text(
                                          tr.toUpperCase(),
                                          style: const TextStyle(
                                            fontSize: 8.5,
                                            color: Color(0xFFE2E8F0),
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.25,
                                          ),
                                        ),
                                      ),
                                    ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // Clean Glass Base Price Pill
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: _gold.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _gold.withOpacity(0.45)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'BASE  ',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFFFDE68A),
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                  Text(
                                    AuctionFormatters.formatMoney(p.basePrice, r.rules.currencyMode),
                                    style: AppFonts.display(size: 13.5, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),

        // Career T20 Stats Glass Box (Matches, Runs, SR, Wickets, Econ)
        if (p.stats != null && p.stats!.isNotEmpty) ...[
          SizedBox(height: gap),
          _buildPlayerStatsBox(p),
        ],

        // Subtle Latest Bids Ticker (Only shown when bids exist!)
        if (recentBids.isNotEmpty) ...[
          SizedBox(height: compact ? 5.0 : 7.0),
          Row(
            children: recentBids.map((b) {
              final isTop = b.id == recentBids.first.id;
              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(right: isTop && recentBids.length > 1 ? 6 : 0),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: isTop ? const Color(0xFF10B981).withOpacity(0.16) : Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isTop ? const Color(0xFF34D399).withOpacity(0.45) : Colors.white.withOpacity(0.10),
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        b.teamCode,
                        style: TextStyle(
                          fontSize: 9.8,
                          fontWeight: FontWeight.w900,
                          color: isTop ? const Color(0xFF6EE7B7) : const Color(0xFFCBD5E1),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          AuctionFormatters.formatMoney(b.amount, r.rules.currencyMode),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: isTop ? Colors.white : const Color(0xFFCBD5E1),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],

        SizedBox(height: gap),

        // LUXURY BROADCAST CURRENT BID SCOREBUG (Double-bezel gold + team glow!)
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF060E24), Color(0xFF132961), Color(0xFF091433)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _gold.withOpacity(0.85), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _gold.withOpacity(0.18),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16.5),
            child: Stack(
              children: [
                // Top metallic gold shimmer hairline
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 2,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.transparent, Color(0xFFFDE047), _gold, Color(0xFFFDE047), Colors.transparent],
                      ),
                    ),
                  ),
                ),
                // Team-colored ambient glow behind leader on the right
                Positioned(
                  right: -24,
                  top: -28,
                  bottom: -28,
                  child: Container(
                    width: 130,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          leaderColor.withOpacity(hiTeam != null ? 0.34 : 0.14),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: compact ? 8 : 11,
                    horizontal: 14,
                  ),
                  child: Row(
                    children: [
                      // Left: Live Dot + Eyebrow + Glowing Gold Bid Amount
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6.5,
                                  height: 6.5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: r.status == 'LIVE' ? const Color(0xFF34D399) : _gold,
                                    boxShadow: [
                                      BoxShadow(
                                        color: (r.status == 'LIVE' ? const Color(0xFF34D399) : _gold).withOpacity(0.75),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 5.5),
                                const Text(
                                  'CURRENT BID',
                                  style: TextStyle(
                                    fontSize: 8.6,
                                    color: Color(0xFFFDE68A),
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 1),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                AuctionFormatters.formatMoney(r.currentBid, r.rules.currencyMode),
                                style: AppFonts.display(
                                  size: compact ? 25 : 30,
                                  color: const Color(0xFFFDE047),
                                  letterSpacing: 0.3,
                                ).copyWith(
                                  shadows: [
                                    Shadow(
                                      color: _gold.withOpacity(0.45),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Vertical gold hairline divider
                      Container(
                        width: 1,
                        height: compact ? 36 : 44,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              _gold.withOpacity(0.55),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                      // Right: Leading Franchise Badge & Code
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'LEADING',
                            style: TextStyle(
                              fontSize: 8.5,
                              color: Color(0xFFCBD5E1),
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (hiTeam != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: _gold.withOpacity(0.7), width: 1.2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: leaderColor.withOpacity(0.4),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: TeamLogoBadge(
                                    code: hiTeam.code,
                                    hexColor: hiTeam.color,
                                    textHexColor: hiTeam.textColor,
                                    size: compact ? 24 : 28,
                                    roundedCard: true,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  hiTeam.code,
                                  style: AppFonts.display(
                                    size: compact ? 18 : 21,
                                    color: const Color(0xFF6EE7B7),
                                    letterSpacing: 0.6,
                                  ).copyWith(
                                    shadows: [
                                      Shadow(
                                        color: const Color(0xFF10B981).withOpacity(0.45),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: Colors.white.withOpacity(0.22)),
                              ),
                              child: const Text(
                                'OPENING',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.9,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlayerStatsBox(AuctionPlayer p) {
    final s = p.stats ?? const <String, dynamic>{};
    final items = <(String, String, Color)>[];
    String fmtNum(dynamic v) {
      if (v is num) {
        final str = v.toString();
        return str.endsWith('.0') ? str.substring(0, str.length - 2) : str;
      }
      return v.toString();
    }

    if (s['m'] != null) items.add(('MATCHES', fmtNum(s['m']), Colors.white));
    if (p.role == 'BOWL') {
      if (s['w'] != null) items.add(('WICKETS', fmtNum(s['w']), const Color(0xFF6EE7B7)));
      if (s['econ'] != null) items.add(('ECON', fmtNum(s['econ']), const Color(0xFFFDBA74)));
      if (s['r'] != null) items.add(('RUNS', fmtNum(s['r']), const Color(0xFFFDE68A)));
      if (s['sr'] != null) items.add(('SR', fmtNum(s['sr']), const Color(0xFF7DD3FC)));
    } else if (p.role == 'AR') {
      if (s['r'] != null) items.add(('RUNS', fmtNum(s['r']), const Color(0xFFFDE68A)));
      if (s['sr'] != null) items.add(('SR', fmtNum(s['sr']), const Color(0xFF7DD3FC)));
      if (s['w'] != null) items.add(('WKTS', fmtNum(s['w']), const Color(0xFF6EE7B7)));
      if (s['econ'] != null) items.add(('ECON', fmtNum(s['econ']), const Color(0xFFFDBA74)));
    } else {
      if (s['r'] != null) items.add(('RUNS', fmtNum(s['r']), const Color(0xFFFDE68A)));
      if (s['sr'] != null) items.add(('STRIKE RATE', fmtNum(s['sr']), const Color(0xFF7DD3FC)));
      if (s['w'] != null) items.add(('WKTS', fmtNum(s['w']), const Color(0xFF6EE7B7)));
      if (s['econ'] != null) items.add(('ECON', fmtNum(s['econ']), const Color(0xFFFDBA74)));
    }

    if (items.isEmpty) return const SizedBox.shrink();
    final isDense = items.length >= 5;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.14), width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: _gold,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'T20 CAREER STATS',
                style: TextStyle(
                  fontSize: 8.4,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFCBD5E1),
                  letterSpacing: 0.9,
                ),
              ),
              const Spacer(),
              if (p.set.trim().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: _gold.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _gold.withOpacity(0.35)),
                  ),
                  child: Text(
                    p.set.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 7.5,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFFDE68A),
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  Container(
                    width: 1,
                    height: 26,
                    color: Colors.white.withOpacity(0.12),
                  ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: isDense ? 2 : 5),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            items[i].$2,
                            maxLines: 1,
                            style: AppFonts.display(
                              size: isDense ? 14.5 : 17,
                              color: items[i].$3,
                            ),
                          ),
                        ),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            items[i].$1,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: isDense ? 7.2 : 8.0,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF94A3B8),
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPoolTab(AuctionRoomSnapshot r) {
    final source = _poolFilter == 'SOLD'
        ? r.soldPlayers
        : _poolFilter == 'UNSOLD'
            ? r.unsoldPlayers
            : ([...r.upcomingPlayers]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));
    final q = _poolQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? source
        : source.where((p) => p.name.toLowerCase().contains(q) || p.set.toLowerCase().contains(q) || p.role.toLowerCase().contains(q)).toList();

    return Column(
      children: [
        // Full-Width 3-Segment Capsule Filter
        Container(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              for (final f in [
                ('UPCOMING', 'Upcoming', r.upcomingCount),
                ('SOLD', 'Sold', r.soldCount),
                ('UNSOLD', 'Unsold', r.unsoldCount),
              ])
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _poolFilter = f.$1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _poolFilter == f.$1 ? _navy : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            f.$2,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: _poolFilter == f.$1 ? Colors.white : _muted,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: _poolFilter == f.$1 ? _gold : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${f.$3}',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: _poolFilter == f.$1 ? _navyDark : _muted,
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
        // Elevated Search Field with Clear Button
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: TextField(
            controller: _poolSearchCtrl,
            onChanged: (v) => setState(() => _poolQuery = v),
            style: const TextStyle(color: _ink, fontSize: 13, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              hintText: 'Search player, role or set...',
              hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5, fontWeight: FontWeight.w600),
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded, size: 19, color: _navy),
              suffixIcon: _poolQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 17, color: _muted),
                      onPressed: () {
                        _poolSearchCtrl.clear();
                        setState(() => _poolQuery = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _navy, width: 1.5)),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const _EmptyTabState(icon: Icons.groups_2_rounded, title: 'No players found', subtitle: 'Try switching filter or clearing search.')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                  itemCount: filtered.length,
                  itemBuilder: (_, idx) {
                    final p = filtered[idx];
                    final roleCol = AuctionFormatters.roleColor(p.role);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _border),
                        boxShadow: [
                          BoxShadow(color: _navyDark.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 3)),
                        ],
                      ),
                      child: Row(
                        children: [
                          // Colored Role Squircle
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: roleCol.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: roleCol.withOpacity(0.32)),
                            ),
                            child: Text(p.role, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: roleCol)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        p.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _ink),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${p.set} • ${p.country}${p.traits.isNotEmpty ? ' • ${p.traits.take(2).join(' • ')}' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10, color: _muted, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (_poolFilter == 'SOLD' && p.soldToTeamCode != null)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: _navy, borderRadius: BorderRadius.circular(6)),
                                  child: Text(p.soldToTeamCode!, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: _gold)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  AuctionFormatters.formatMoney(p.soldPrice ?? 0, r.rules.currencyMode),
                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: _emerald),
                                ),
                              ],
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                AuctionFormatters.formatMoney(p.basePrice, r.rules.currencyMode),
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _navy),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildBidsTab(AuctionRoomSnapshot r) {
    if (r.bidHistory.isEmpty) {
      return const _EmptyTabState(
        icon: Icons.gavel_rounded,
        title: 'No bids placed yet',
        subtitle: 'Live franchise bids will appear here instantly.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      itemCount: r.bidHistory.length,
      itemBuilder: (_, idx) {
        final b = r.bidHistory[idx];
        final isTop = idx == 0;
        final accent = AuctionFormatters.hexToColor(b.teamColor, fallback: _navy);
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            gradient: isTop
                ? const LinearGradient(
                    colors: [Color(0xFFECFDF5), Colors.white],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isTop ? null : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isTop ? _emerald.withOpacity(0.55) : _border, width: isTop ? 1.6 : 1),
            boxShadow: [
              BoxShadow(
                color: (isTop ? _emerald : _navyDark).withOpacity(isTop ? 0.12 : 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              // Rank Pill
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isTop ? _emerald : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '#${idx + 1}',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: isTop ? Colors.white : _muted),
                ),
              ),
              const SizedBox(width: 9),
              TeamLogoBadge(code: b.teamCode, hexColor: b.teamColor, size: 38, roundedCard: true),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            b.teamCode,
                            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                        ),
                        if (b.isBot) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFF60A5FA)),
                            ),
                            child: const Text(
                              'BOT',
                              style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: Color(0xFF1D4ED8)),
                            ),
                          ),
                        ],
                        if (isTop) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(6)),
                            child: const Text('LEADING', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: _navyDark)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      b.bidderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _ink),
                    ),
                  ],
                ),
              ),
              Text(
                AuctionFormatters.formatMoney(b.amount, r.rules.currencyMode),
                style: TextStyle(
                  fontSize: isTop ? 15.5 : 13.5,
                  fontWeight: FontWeight.w900,
                  color: isTop ? _emerald : _navy,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOwnerAvatarCircle(AuctionRoomSnapshot r, AuctionTeam t, Color accent) {
    final hasHumanOwner = !t.isBot && t.ownerClientId != null && t.ownerClientId!.isNotEmpty;
    final online = widget.isSolo ? true : (hasHumanOwner && _isTeamOwnerOnline(r, t));
    final ringColor = t.isBot
        ? const Color(0xFF3B82F6)
        : !hasHumanOwner
            ? const Color(0xFFCBD5E1)
            : (online ? _emerald : const Color(0xFFDC2626));

    final rawName = (t.ownerName ?? '').trim();
    final parts = rawName.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final initials = parts.isEmpty
        ? '?'
        : parts.length == 1
            ? parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase()
            : (parts.first[0] + parts.last[0]).toUpperCase();

    Widget inner;
    if (t.isBot) {
      inner = Container(
        color: const Color(0xFFDBEAFE),
        alignment: Alignment.center,
        child: const Icon(Icons.smart_toy_rounded, size: 17, color: Color(0xFF1D4ED8)),
      );
    } else if (!hasHumanOwner) {
      inner = Container(
        color: const Color(0xFFF1F5F9),
        alignment: Alignment.center,
        child: const Icon(Icons.person_outline_rounded, size: 18, color: _muted),
      );
    } else {
      inner = Container(
        color: accent.withOpacity(0.16),
        child: Image.network(
          AppConfig.userAvatarUrl(t.ownerClientId!, 0),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Center(
            child: Text(
              initials,
              style: AppFonts.display(size: 11.5, color: _navyDark, tabular: false),
            ),
          ),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Center(
              child: Text(
                initials,
                style: AppFonts.display(size: 11.5, color: _navyDark, tabular: false),
              ),
            );
          },
        ),
      );
    }

    return SizedBox(
      width: 36,
      height: 36,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 36,
            height: 36,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ringColor, width: 2),
              boxShadow: hasHumanOwner
                  ? [
                      BoxShadow(
                        color: ringColor.withOpacity(0.28),
                        blurRadius: 6,
                      ),
                    ]
                  : null,
            ),
            child: ClipOval(child: inner),
          ),
          if (!widget.isSolo && hasHumanOwner)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 10.5,
                height: 10.5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: online ? _emerald : const Color(0xFFDC2626),
                  border: Border.all(color: Colors.white, width: 1.7),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTeamsTab(AuctionRoomSnapshot r) {
    final evalByTeam = <String, SquadEvaluation>{
      for (final e in r.evaluations) e.teamId: e,
    };
    final ranked = [...r.teams]..sort((a, b) {
        final ea = evalByTeam[a.id];
        final eb = evalByTeam[b.id];
        final scoreDiff = (eb?.overallScore ?? 0).compareTo(ea?.overallScore ?? 0);
        if (scoreDiff != 0) return scoreDiff;
        final ratingDiff = (eb?.avgRating ?? 0).compareTo(ea?.avgRating ?? 0);
        if (ratingDiff != 0) return ratingDiff;
        return b.players.length.compareTo(a.players.length);
      });
    final hasAnyPoints = ranked.any((t) => (evalByTeam[t.id]?.overallScore ?? 0) > 0);
    final totalSold = r.soldCount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 32),
      children: [
        // Slim Broadcast Leaderboard Banner
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF06102A), _navyDark, Color(0xFF16368C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _gold.withOpacity(0.55), width: 1.1),
            boxShadow: [
              BoxShadow(
                color: _navyDark.withOpacity(0.16),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: _gold.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.leaderboard_rounded, size: 15, color: _gold),
              ),
              const SizedBox(width: 9),
              const Text(
                'LIVE STANDINGS',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 0.9,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white.withOpacity(0.18)),
                ),
                child: Text(
                  '${ranked.length} TEAMS • $totalSold SOLD',
                  style: const TextStyle(
                    fontSize: 8.8,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFFDE68A),
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Premium Ranked Team Cards with Owner Profile Photo
        ...ranked.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final t = entry.value;
          final ev = evalByTeam[t.id];
          final pts = ev?.overallScore ?? 0;
          final grade = ev?.grade ?? '-';
          final isLeader = hasAnyPoints && rank == 1 && pts > 0;
          final accent = AuctionFormatters.hexToColor(t.color, fallback: _navy);
          final expanded = _expandedTeamId == t.id;
          final purseRatio = r.rules.purse > 0 ? (t.purse / r.rules.purse).clamp(0.0, 1.0).toDouble() : 0.0;
          final spent = max(0, r.rules.purse - t.purse);
          final hasHumanOwner = !t.isBot && t.ownerClientId != null && t.ownerClientId!.isNotEmpty;
          final ownerOnline = widget.isSolo ? true : (hasHumanOwner && _isTeamOwnerOnline(r, t));

          final List<Color> rankGrad = !hasAnyPoints || pts == 0
              ? [const Color(0xFFF1F5F9), const Color(0xFFE2E8F0)]
              : rank == 1
                  ? [const Color(0xFFFDE047), const Color(0xFFF5B700)]
                  : rank == 2
                      ? [const Color(0xFFE2E8F0), const Color(0xFF94A3B8)]
                      : rank == 3
                          ? [const Color(0xFFFCD34D), const Color(0xFFD97706)]
                          : [const Color(0xFFF1F5F9), const Color(0xFFE2E8F0)];
          final rankFg = !hasAnyPoints || pts == 0
              ? _muted
              : (rank == 1 || rank == 2 || rank == 3)
                  ? _navyDark
                  : _ink;

          return Container(
            margin: const EdgeInsets.only(bottom: 11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isLeader
                    ? _gold
                    : (expanded ? accent.withOpacity(0.65) : const Color(0xFFE2E8F0)),
                width: isLeader ? 1.8 : (expanded ? 1.4 : 1.1),
              ),
              boxShadow: [
                BoxShadow(
                  color: (isLeader ? _gold : (expanded ? accent : _navyDark)).withOpacity(isLeader ? 0.22 : 0.07),
                  blurRadius: isLeader ? 18 : 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                InkWell(
                  onTap: () => setState(() => _expandedTeamId = expanded ? null : t.id),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Left Franchise Accent Ribbon
                        Container(
                          width: 5.5,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [accent, accent.withOpacity(0.6)],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(11, 12, 12, 11),
                            child: Column(
                              children: [
                                // ROW 1: Rank Medal + Logo + Full Franchise Name + TOP | PTS Pill + Purse
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 30,
                                      height: 30,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: rankGrad,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: isLeader
                                            ? [
                                                BoxShadow(
                                                  color: _gold.withOpacity(0.42),
                                                  blurRadius: 8,
                                                ),
                                              ]
                                            : null,
                                      ),
                                      child: Text(
                                        '#$rank',
                                        style: AppFonts.display(size: 11.5, color: rankFg),
                                      ),
                                    ),
                                    const SizedBox(width: 9),
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isLeader ? _gold.withOpacity(0.75) : accent.withOpacity(0.28),
                                          width: 1.2,
                                        ),
                                      ),
                                      child: TeamLogoBadge(
                                        code: t.code,
                                        hexColor: t.color,
                                        textHexColor: t.textColor,
                                        size: 42,
                                        roundedCard: true,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            t.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w900,
                                              color: _ink,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: accent.withOpacity(0.14),
                                                  borderRadius: BorderRadius.circular(5),
                                                ),
                                                child: Text(
                                                  t.code,
                                                  style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: _ink),
                                                ),
                                              ),
                                              if (isLeader) ...[
                                                const SizedBox(width: 5),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                  decoration: BoxDecoration(
                                                    gradient: const LinearGradient(colors: [Color(0xFFFDE047), _gold]),
                                                    borderRadius: BorderRadius.circular(5),
                                                  ),
                                                  child: const Text(
                                                    '★ LEADER',
                                                    style: TextStyle(fontSize: 7.8, fontWeight: FontWeight.w900, color: _navyDark),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            gradient: pts > 0
                                                ? const LinearGradient(colors: [_navyDark, _navy])
                                                : null,
                                            color: pts > 0 ? null : const Color(0xFFF1F5F9),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            pts > 0 ? '$pts PTS • $grade' : '0 PTS',
                                            style: AppFonts.display(
                                              size: 10.5,
                                              color: pts > 0 ? _gold : _muted,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          AuctionFormatters.formatMoney(t.purse, r.rules.currencyMode),
                                          style: AppFonts.display(size: 13.5, color: _emerald),
                                        ),
                                        if ((ev?.purseBonus ?? 0) > 0)
                                          Text(
                                            '+${ev!.purseBonus} Bonus',
                                            style: const TextStyle(fontSize: 8.2, fontWeight: FontWeight.w900, color: Color(0xFF059669)),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 9),

                                // Purse Remaining Progress Track
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: purseRatio,
                                    minHeight: 5,
                                    backgroundColor: const Color(0xFFE2E8F0),
                                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                                  ),
                                ),

                                const SizedBox(height: 9),

                                // ROW 2: Owner Profile Strip (REAL Photo + Name + Status + View Button)
                                Container(
                                  padding: const EdgeInsets.fromLTRB(7, 6, 7, 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Row(
                                    children: [
                                      _buildOwnerAvatarCircle(r, t, accent),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'BIDDER / OWNER',
                                              style: TextStyle(
                                                fontSize: 7.4,
                                                fontWeight: FontWeight.w900,
                                                color: _muted,
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                            const SizedBox(height: 1),
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    t.ownerName ?? 'Open Slot',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w900,
                                                      color: (!widget.isSolo && hasHumanOwner && !ownerOnline)
                                                          ? const Color(0xFFDC2626)
                                                          : (t.ownerName != null ? _ink : _muted),
                                                    ),
                                                  ),
                                                ),
                                                if (!widget.isSolo && t.isBot) ...[
                                                  const SizedBox(width: 5),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFDBEAFE),
                                                      borderRadius: BorderRadius.circular(5),
                                                    ),
                                                    child: const Text(
                                                      'BOT',
                                                      style: TextStyle(fontSize: 7.5, fontWeight: FontWeight.w900, color: Color(0xFF1D4ED8)),
                                                    ),
                                                  ),
                                                ],
                                                if (!widget.isSolo && hasHumanOwner) ...[
                                                  const SizedBox(width: 5),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                                    decoration: BoxDecoration(
                                                      color: ownerOnline ? const Color(0xFFECFDF5) : const Color(0xFFFEE2E2),
                                                      borderRadius: BorderRadius.circular(5),
                                                    ),
                                                    child: Text(
                                                      ownerOnline ? 'LIVE' : 'LEFT',
                                                      style: TextStyle(
                                                        fontSize: 7.2,
                                                        fontWeight: FontWeight.w900,
                                                        color: ownerOnline ? const Color(0xFF059669) : const Color(0xFFDC2626),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                                        decoration: BoxDecoration(
                                          color: expanded ? _navy : Colors.white,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(
                                            color: expanded ? _gold.withOpacity(0.7) : _navy.withOpacity(0.22),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              expanded ? 'HIDE' : 'VIEW',
                                              style: TextStyle(
                                                fontSize: 9.2,
                                                fontWeight: FontWeight.w900,
                                                color: expanded ? _gold : _navy,
                                                letterSpacing: 0.4,
                                              ),
                                            ),
                                            const SizedBox(width: 1),
                                            Icon(
                                              expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                              size: 15,
                                              color: expanded ? _gold : _navy,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 8),

                                // ROW 3: Crisp 3-KPI Summary Strip (PLAYERS | OVERSEAS | SPENT)
                                Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 5.5),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEEF2FF),
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: Column(
                                          children: [
                                            const Text('SQUAD', style: TextStyle(fontSize: 7.4, fontWeight: FontWeight.w900, color: _navy, letterSpacing: 0.5)),
                                            Text('${t.players.length}/${r.rules.maxSquad}', style: AppFonts.display(size: 12, color: _navyDark)),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 5.5),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFFF1F2),
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: Column(
                                          children: [
                                            const Text('OVERSEAS', style: TextStyle(fontSize: 7.4, fontWeight: FontWeight.w900, color: Color(0xFFBE123C), letterSpacing: 0.5)),
                                            Text('${t.overseasCount}/${r.rules.maxOverseas}', style: AppFonts.display(size: 12, color: const Color(0xFFBE123C))),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 5.5),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFFFBEB),
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: Column(
                                          children: [
                                            const Text('SPENT', style: TextStyle(fontSize: 7.4, fontWeight: FontWeight.w900, color: Color(0xFFB45309), letterSpacing: 0.5)),
                                            Text(
                                              AuctionFormatters.formatMoney(spent, r.rules.currencyMode),
                                              style: AppFonts.display(size: 12, color: const Color(0xFF92400E)),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (expanded)
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      border: Border(top: BorderSide(color: _gold.withOpacity(0.35), width: 1)),
                    ),
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                    child: t.players.isEmpty
                        ? const Text(
                            'No players bought yet.',
                            style: TextStyle(fontSize: 11, color: _muted, fontWeight: FontWeight.w700),
                          )
                        : Column(
                            children: t.players.map((p) {
                              final rc = AuctionFormatters.roleColor(p.role);
                              final photoUrl = (p.photoUrl != null && p.photoUrl!.trim().isNotEmpty)
                                  ? p.photoUrl!.trim()
                                  : AppConfig.playerPhotoUrl(p.name);
                              final pParts = p.name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
                              final pInit = pParts.isEmpty
                                  ? '?'
                                  : pParts.length == 1
                                      ? pParts.first.substring(0, pParts.first.length >= 2 ? 2 : 1).toUpperCase()
                                      : (pParts.first[0] + pParts.last[0]).toUpperCase();
                              return Container(
                                margin: const EdgeInsets.only(bottom: 5.5),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(0xFF0F1D44),
                                        border: Border.all(color: rc.withOpacity(0.75), width: 1.4),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Image.network(
                                        photoUrl,
                                        fit: BoxFit.cover,
                                        alignment: Alignment.topCenter,
                                        errorBuilder: (_, __, ___) => Center(
                                          child: Text(pInit, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Colors.white)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: rc.withOpacity(0.14), borderRadius: BorderRadius.circular(6)),
                                      child: Text(p.role, style: TextStyle(fontSize: 8.2, fontWeight: FontWeight.w900, color: rc)),
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        '${p.name}${p.isRetained ? ' (R)' : ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _ink),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      AuctionFormatters.formatMoney(p.soldPrice ?? p.retentionPrice ?? 0, r.rules.currencyMode),
                                      style: AppFonts.display(size: 11.5, color: _navy),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                  ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMiniPlayerAvatar(AuctionPlayer p, {double size = 24}) {
    final rc = AuctionFormatters.roleColor(p.role);
    final photoUrl = (p.photoUrl != null && p.photoUrl!.trim().isNotEmpty)
        ? p.photoUrl!.trim()
        : AppConfig.playerPhotoUrl(p.name);
    final parts = p.name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final init = parts.isEmpty
        ? '?'
        : parts.length == 1
            ? parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase()
            : (parts.first[0] + parts.last[0]).toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0F1D44),
        border: Border.all(color: rc.withOpacity(0.85), width: 1.3),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        photoUrl,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        errorBuilder: (_, __, ___) => Center(
          child: Text(
            init,
            style: TextStyle(fontSize: size * 0.34, fontWeight: FontWeight.w900, color: Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _buildRuleGroupCard(String title, IconData icon, Color accent, List<WinningRuleItem> items) {
    final doneCount = items.where((i) => i.done).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: _navyDark.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              border: Border(bottom: BorderSide(color: const Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 14, color: accent),
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: _navyDark,
                    letterSpacing: 0.7,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: doneCount == items.length ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: doneCount == items.length
                          ? const Color(0xFF10B981).withOpacity(0.45)
                          : const Color(0xFFF59E0B).withOpacity(0.45),
                    ),
                  ),
                  child: Text(
                    '$doneCount/${items.length}',
                    style: TextStyle(
                      fontSize: 9.2,
                      fontWeight: FontWeight.w900,
                      color: doneCount == items.length ? const Color(0xFF059669) : const Color(0xFFB45309),
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF1F5F9)),
            Builder(
              builder: (_) {
                final item = items[i];
                final isDone = item.done;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Tick Mark (Done) or Pending Clock (Not bought yet)
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDone ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
                          border: Border.all(
                            color: isDone ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          isDone ? Icons.check_rounded : Icons.hourglass_bottom_rounded,
                          size: 15,
                          color: isDone ? const Color(0xFF059669) : const Color(0xFFD97706),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: isDone ? _ink : const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${item.current}/${item.target}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: isDone ? const Color(0xFF059669) : const Color(0xFFD97706),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2.5),
                            if (item.matchedPlayers.isNotEmpty)
                              Row(
                                children: [
                                  SizedBox(
                                    height: 20,
                                    width: item.matchedPlayers.take(3).length * 14.0 + 8,
                                    child: Stack(
                                      children: [
                                        for (var k = 0; k < item.matchedPlayers.take(3).length; k++)
                                          Positioned(
                                            left: k * 14.0,
                                            child: _buildMiniPlayerAvatar(item.matchedPlayers[k], size: 20),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      item.matchedPlayers.map((p) => p.name.split(' ').last).take(3).join(', ') +
                                          (item.matchedPlayers.length > 3 ? ' +${item.matchedPlayers.length - 3}' : ''),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 9.8,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Text(
                                item.hint,
                                style: TextStyle(
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w700,
                                  color: isDone ? const Color(0xFF059669) : const Color(0xFFB45309),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: isDone ? const Color(0xFFECFDF5) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isDone
                                ? const Color(0xFF10B981).withOpacity(0.45)
                                : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Text(
                          item.bonusLabel,
                          style: TextStyle(
                            fontSize: 9.2,
                            fontWeight: FontWeight.w900,
                            color: isDone ? const Color(0xFF047857) : _muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMySquadTab(AuctionRoomSnapshot r, AuctionTeam? myTeam) {
    final report = WinningTracker.evaluate(r, myTeam);
    final impactByPlayer = <String, PlayerPointsImpact>{
      for (final imp in report.playerImpacts) imp.player.id: imp,
    };

    return Column(
      children: [
        // Clean 2-Segment Toggle: Squad Grid | Winning Rules Checklist
        Container(
          margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          padding: const EdgeInsets.all(3.5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: _navyDark.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => setState(() => _squadSubTab = 0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      gradient: _squadSubTab == 0
                          ? const LinearGradient(colors: [_navyDark, _navy])
                          : null,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.grid_view_rounded,
                          size: 14,
                          color: _squadSubTab == 0 ? _gold : _muted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Squad (${myTeam?.players.length ?? 0})',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: _squadSubTab == 0 ? Colors.white : _muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => setState(() => _squadSubTab = 1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      gradient: _squadSubTab == 1
                          ? const LinearGradient(colors: [_navyDark, _navy])
                          : null,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.fact_check_rounded,
                          size: 14,
                          color: _squadSubTab == 1 ? _gold : _muted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Rules (${report.completedCount}/${report.totalCount})',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: _squadSubTab == 1 ? Colors.white : _muted,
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

        Expanded(
          child: _squadSubTab == 1
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 24),
                  children: [
                    // Live Overall Score & Pillar Progress Card
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF06102A), _navyDark, Color(0xFF16368C)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _gold.withOpacity(0.55), width: 1.2),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _gold.withOpacity(0.16),
                                  border: Border.all(color: _gold, width: 2.5),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${report.overallScore}',
                                      style: AppFonts.display(size: 17, color: _gold),
                                    ),
                                    const Text(
                                      'PTS',
                                      style: TextStyle(fontSize: 6.5, fontWeight: FontWeight.w900, color: Color(0xFFFDE68A)),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Text(
                                          'WINNING CHECKLIST',
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w900,
                                            color: Color(0xFFFDE68A),
                                            letterSpacing: 0.9,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: _gold,
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            'GRADE ${report.grade}',
                                            style: const TextStyle(fontSize: 7.5, fontWeight: FontWeight.w900, color: _navyDark),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${report.completedCount} of ${report.totalCount} Rules Complete  •  ${report.totalCount - report.completedCount} Pending',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white),
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: report.totalCount > 0 ? report.completedCount / report.totalCount : 0,
                                        minHeight: 5.5,
                                        backgroundColor: Colors.white.withOpacity(0.14),
                                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF34D399)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              for (final p in [
                                ('STATS', '${report.statsScore}', const Color(0xFF93C5FD)),
                                ('BALANCE', '${report.balanceScore}', const Color(0xFF6EE7B7)),
                                ('VALUE', '${report.valueScore}', const Color(0xFFFDE68A)),
                                ('CHEM', '${report.chemistryScore}', const Color(0xFFD8B4FE)),
                              ])
                                Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                                    padding: const EdgeInsets.symmetric(vertical: 5),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(p.$2, style: AppFonts.display(size: 13.5, color: p.$3)),
                                        Text(p.$1, style: const TextStyle(fontSize: 7.2, fontWeight: FontWeight.w800, color: Color(0xFFCBD5E1))),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // 3 Grouped Checklist Cards
                    _buildRuleGroupCard('ROLE REQUIREMENTS (35% BAL)', Icons.groups_rounded, const Color(0xFF2563EB), report.byCategory('ROLES')),
                    _buildRuleGroupCard('SPECIALIST TRAITS (35% BAL)', Icons.auto_awesome_rounded, const Color(0xFFD97706), report.byCategory('SPECIALISTS')),
                    _buildRuleGroupCard('CHEMISTRY & LEADERSHIP (10%)', Icons.shield_rounded, const Color(0xFF7C3AED), report.byCategory('CHEMISTRY')),

                    // Player-by-Player Points Impact Card
                    if (report.playerImpacts.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: _navyDark.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: const BoxDecoration(
                                color: Color(0xFFF8FAFC),
                                border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.trending_up_rounded, size: 15, color: Color(0xFF059669)),
                                  SizedBox(width: 7),
                                  Text(
                                    'PLAYER POINTS IMPACT',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      color: _navyDark,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (var i = 0; i < report.playerImpacts.length; i++) ...[
                              if (i > 0) const Divider(height: 1, color: Color(0xFFF1F5F9)),
                              Builder(
                                builder: (_) {
                                  final imp = report.playerImpacts[i];
                                  final p = imp.player;
                                  final ptsText = imp.marginalDelta > 0
                                      ? '+${imp.marginalDelta} PTS'
                                      : '+${imp.soloContribution} PTS';
                                  return Padding(
                                    padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
                                    child: Row(
                                      children: [
                                        _buildMiniPlayerAvatar(p, size: 34),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                p.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _ink),
                                              ),
                                              const SizedBox(height: 2.5),
                                              Wrap(
                                                spacing: 4,
                                                runSpacing: 3,
                                                children: [
                                                  for (final tag in imp.unlockedTags)
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFFEEF2FF),
                                                        borderRadius: BorderRadius.circular(5),
                                                      ),
                                                      child: Text(
                                                        tag,
                                                        style: const TextStyle(
                                                          fontSize: 8.0,
                                                          fontWeight: FontWeight.w800,
                                                          color: _navy,
                                                        ),
                                                      ),
                                                    ),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFFFFBEB),
                                                      borderRadius: BorderRadius.circular(5),
                                                    ),
                                                    child: Text(
                                                      'VAL ${imp.valueScore}',
                                                      style: const TextStyle(
                                                        fontSize: 8.0,
                                                        fontWeight: FontWeight.w900,
                                                        color: Color(0xFFB45309),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: imp.marginalDelta > 0
                                                  ? const [Color(0xFF059669), Color(0xFF047857)]
                                                  : const [Color(0xFF334155), Color(0xFF1E293B)],
                                            ),
                                            borderRadius: BorderRadius.circular(9),
                                          ),
                                          child: Text(
                                            ptsText,
                                            style: AppFonts.display(size: 10.5, color: Colors.white),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                )
              : (myTeam == null || myTeam.players.isEmpty)
                  ? const _EmptyTabState(
                      icon: Icons.workspace_premium_rounded,
                      title: 'Your squad is empty',
                      subtitle: 'Place winning bids in Bids tab to build your dream XI!',
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 9,
                        childAspectRatio: 0.63,
                      ),
                      itemCount: myTeam.players.length,
                      itemBuilder: (_, idx) {
                        final p = myTeam.players[idx];
                        final imp = impactByPlayer[p.id];
                        final rc = AuctionFormatters.roleColor(p.role);
                        final photoUrl = (p.photoUrl != null && p.photoUrl!.trim().isNotEmpty)
                            ? p.photoUrl!.trim()
                            : AppConfig.playerPhotoUrl(p.name);
                        final parts = p.name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
                        final initials = parts.isEmpty
                            ? '?'
                            : parts.length == 1
                                ? parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase()
                                : (parts.first[0] + parts.last[0]).toUpperCase();
                        final ptsBadge = imp != null
                            ? '+${imp.marginalDelta > 0 ? imp.marginalDelta : imp.soloContribution}'
                            : null;

                        return Container(
                          decoration: BoxDecoration(
                            color: _navyDark,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: p.isRetained ? _gold.withOpacity(0.8) : const Color(0xFF1E3A8A).withOpacity(0.45),
                              width: p.isRetained ? 1.5 : 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _navyDark.withOpacity(0.14),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Container(
                                      color: const Color(0xFF0F1D44),
                                      child: Image.network(
                                        photoUrl,
                                        fit: BoxFit.cover,
                                        alignment: Alignment.topCenter,
                                        loadingBuilder: (context, child, progress) {
                                          if (progress == null) return child;
                                          return Center(
                                            child: Text(
                                              initials,
                                              style: AppFonts.display(size: 20, color: Colors.white54, tabular: false),
                                            ),
                                          );
                                        },
                                        errorBuilder: (_, __, ___) => Center(
                                          child: Text(
                                            initials,
                                            style: AppFonts.display(size: 20, color: Colors.white70, tabular: false),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      height: 22,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [Colors.transparent, _navyDark],
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 5,
                                      left: 5,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                        decoration: BoxDecoration(
                                          color: rc.withOpacity(0.92),
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          p.role,
                                          style: const TextStyle(
                                            fontSize: 7.5,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (p.isRetained || p.overseas)
                                      Positioned(
                                        top: 5,
                                        right: 5,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (p.isRetained)
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: _gold,
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: const Text(
                                                  'R',
                                                  style: TextStyle(fontSize: 7.2, fontWeight: FontWeight.w900, color: _navyDark),
                                                ),
                                              ),
                                            if (p.isRetained && p.overseas) const SizedBox(width: 2.5),
                                            if (p.overseas)
                                              Container(
                                                padding: const EdgeInsets.all(2.5),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFBE123C),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: const Icon(Icons.flight_takeoff_rounded, size: 8.5, color: Colors.white),
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Container(
                                color: _navyDark,
                                padding: const EdgeInsets.fromLTRB(4, 3, 4, 5),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      p.name,
                                      maxLines: 2,
                                      softWrap: true,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 9.2,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        height: 1.12,
                                      ),
                                    ),
                                    const SizedBox(height: 2.5),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            AuctionFormatters.formatMoney(p.soldPrice ?? p.retentionPrice ?? 0, r.rules.currencyMode),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppFonts.display(size: 10.2, color: _gold),
                                          ),
                                        ),
                                        if (ptsBadge != null) ...[
                                          const SizedBox(width: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF059669).withOpacity(0.28),
                                              borderRadius: BorderRadius.circular(4),
                                              border: Border.all(color: const Color(0xFF34D399).withOpacity(0.55), width: 0.7),
                                            ),
                                            child: Text(
                                              ptsBadge,
                                              style: const TextStyle(
                                                fontSize: 7.4,
                                                fontWeight: FontWeight.w900,
                                                color: Color(0xFF6EE7B7),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildChatTab(AuctionRoomSnapshot r) {
    return Column(
      children: [
        // Admin-Only Live Voice Call Card (hidden on Solo & Completed rooms)
        if (!widget.isSolo && r.liveVoiceEnabled && r.status != 'COMPLETED')
          _buildChatLiveVoiceCard(r),
        // Compact Voice Chat status bar
        Container(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              Icon(
                _voiceChat.isMuted ? Icons.voice_over_off_rounded : Icons.record_voice_over_rounded,
                size: 18,
                color: _voiceChat.isMuted ? _muted : _emerald,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.isSolo
                      ? 'Voice Mic Test (Solo) • Live in Online Rooms!'
                      : (_voiceChat.isMuted
                          ? 'Friends voice auto-play muted'
                          : 'Push-to-Talk Voice Chat ON (Tap mic to speak)'),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _ink),
                ),
              ),
              GestureDetector(
                onTap: () => _voiceChat.toggleMute(),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: _voiceChat.isMuted ? const Color(0xFFF1F5F9) : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _voiceChat.isMuted ? 'UNMUTE' : 'AUTO-PLAY',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      color: _voiceChat.isMuted ? _muted : _emerald,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Full-Screen Chat & Voice Bubbles
        Expanded(
          child: r.chat.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.chat_bubble_outline_rounded, size: 42, color: Color(0xFFCBD5E1)),
                      const SizedBox(height: 8),
                      const Text('No messages yet', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _ink)),
                      const SizedBox(height: 3),
                      Text(
                        widget.isSolo ? 'Drop a reaction or message!' : 'Type a message or tap the mic to send a live voice note!',
                        style: const TextStyle(fontSize: 11.5, color: _muted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  itemCount: r.chat.length,
                  itemBuilder: (_, idx) {
                    final m = r.chat[idx];
                    if (m.isSystem) {
                      return Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0xFFFCD34D)),
                          ),
                          child: Text(
                            m.text,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF92400E)),
                          ),
                        ),
                      );
                    }

                    final isMe = m.senderId.isNotEmpty
                        ? m.senderId == AppConfig.clientId
                        : m.sender.toLowerCase() == AppConfig.userName.toLowerCase();
                    final isPlaying = m.isVoiceNote && _voiceChat.playingClipId == m.voiceClipId;
                    final secs = (m.voiceDurationMs / 1000).round().clamp(1, 15);

                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
                        decoration: BoxDecoration(
                          color: isMe ? _navy : Colors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft: Radius.circular(isMe ? 16 : 4),
                            bottomRight: Radius.circular(isMe ? 4 : 16),
                          ),
                          border: isMe ? null : Border.all(color: _border),
                          boxShadow: [
                            BoxShadow(color: _navyDark.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2)),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!isMe)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      m.sender,
                                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: _navy),
                                    ),
                                    if (m.teamCode.isNotEmpty) ...[
                                      const SizedBox(width: 5),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEEF2FF),
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          m.teamCode,
                                          style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: _navy),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            if (m.isVoiceNote)
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _voiceChat.togglePlayClip(m.voiceClipId!),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: isMe ? _gold : _emerald,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
                                        color: isMe ? _navyDark : Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 9),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: List.generate(
                                            10,
                                            (bi) => Container(
                                              width: 3,
                                              height: (bi.isEven ? 14 : 8) + ((bi * 3) % 6).toDouble(),
                                              margin: const EdgeInsets.only(right: 2.5),
                                              decoration: BoxDecoration(
                                                color: isMe
                                                    ? (isPlaying ? _gold : Colors.white70)
                                                    : (isPlaying ? _emerald : const Color(0xFF94A3B8)),
                                                borderRadius: BorderRadius.circular(999),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          isPlaying ? 'Playing...' : 'Voice • 0:${secs.toString().padLeft(2, '0')}',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            color: isMe ? Colors.white70 : _muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              )
                            else
                              Text(
                                m.text,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: isMe ? Colors.white : _ink,
                                  height: 1.32,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),

        // Bottom Input Bar: Recording Bar OR Text + Mic + Send
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: const Border(top: BorderSide(color: _border)),
          ),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: _voiceChat.isRecording
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.fiber_manual_record_rounded, color: Color(0xFFDC2626), size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Recording 0:${_voiceChat.recordElapsedSeconds.toString().padLeft(2, '0')} / 0:${VoiceChatService.maxSeconds}',
                          style: AppFonts.display(size: 13, color: const Color(0xFF991B1B)),
                        ),
                      ),
                      TextButton(
                        onPressed: _cancelVoiceRecord,
                        child: const Text('Cancel', style: TextStyle(color: _muted, fontWeight: FontWeight.w800)),
                      ),
                      FilledButton.icon(
                        onPressed: _finishAndSendVoiceNote,
                        style: FilledButton.styleFrom(
                          backgroundColor: _emerald,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.send_rounded, size: 16),
                        label: const Text('SEND', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                )
              : Row(
                  children: [
                    GestureDetector(
                      onTap: _toggleVoiceRecord,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: _emerald.withOpacity(0.28), blurRadius: 8, offset: const Offset(0, 3)),
                          ],
                        ),
                        child: _sendingVoice
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.mic_rounded, color: Colors.white, size: 22),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _chatCtrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) {
                          final txt = _chatCtrl.text.trim();
                          if (txt.isEmpty) return;
                          if (widget.isSolo) {
                            _local?.sendChat(txt);
                          } else {
                            _socket?.sendChat(r.code, txt);
                          }
                          _chatCtrl.clear();
                        },
                        style: const TextStyle(color: _ink, fontSize: 13.5, fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          hintText: widget.isSolo ? 'Say something...' : 'Message or tap mic to speak...',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _border)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _border)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: _navy, borderRadius: BorderRadius.circular(14)),
                      child: IconButton(
                        onPressed: () {
                          final txt = _chatCtrl.text.trim();
                          if (txt.isEmpty) return;
                          if (widget.isSolo) {
                            _local?.sendChat(txt);
                          } else {
                            _socket?.sendChat(r.code, txt);
                          }
                          _chatCtrl.clear();
                        },
                        icon: const Icon(Icons.send_rounded, color: _gold, size: 20),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _PlayerPortraitAvatar extends StatelessWidget {
  final String name;
  final int rating;
  final String photoUrl;
  final Color accentColor;

  const _PlayerPortraitAvatar({
    required this.name,
    required this.rating,
    required this.photoUrl,
    required this.accentColor,
  });

  String _initials(String raw) {
    final parts = raw.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          width: 130,
          height: 180,
          padding: const EdgeInsets.all(3.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              colors: [const Color(0xFFF5B700), const Color(0xFF0E2666), accentColor],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A1638).withOpacity(0.22),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Container(
              color: const Color(0xFF0F1A36),
              child: Image.network(
                photoUrl,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return _fallback();
                },
                errorBuilder: (_, __, ___) => _fallback(),
              ),
            ),
          ),
        ),
        // Blind Mode: star rating hidden during live auction so real stats & strategy win!
      ],
    );
  }

  Widget _fallback() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1E3A8A), Color(0xFF0A1638)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          _initials(name),
          style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w900, color: Color(0xFFFDE68A)),
        ),
      );
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int? badge;
  final bool active;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          decoration: BoxDecoration(
            gradient: active
                ? const LinearGradient(
                    colors: [Color(0xFF0E2666), Color(0xFF1D3FA0)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: active ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: active ? Border.all(color: const Color(0xFFF5B700).withOpacity(0.55)) : null,
            boxShadow: active
                ? [
                    BoxShadow(
                      color: const Color(0xFF0E2666).withOpacity(0.32),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: active ? const Color(0xFFF5B700) : const Color(0xFF64748B),
                  ),
                  if (badge != null && badge! > 0)
                    Positioned(
                      top: -5,
                      right: -9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: active ? const Color(0xFFF5B700) : const Color(0xFF0E2666),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badge! > 99 ? '99+' : '$badge',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            color: active ? const Color(0xFF0A1638) : Colors.white,
                          ),
                        ),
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
                  fontSize: 10,
                  fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                  color: active ? Colors.white : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyTabState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyTabState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Icon(icon, size: 26, color: const Color(0xFF0E2666)),
            ),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
            const SizedBox(height: 3),
            Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _StripKpi extends StatelessWidget {
  final String label;
  final String value;
  const _StripKpi({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, Color(0xFFF1F5FB)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFDCE4F2)),
        boxShadow: const [
          BoxShadow(color: Color(0x0F0A1638), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 7.5,
              fontWeight: FontWeight.w900,
              color: Color(0xFF64748B),
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  final Color bg;
  const _Badge({required this.label, required this.color, required this.bg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(label, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: color)),
    );
  }
}

class _TactilePassButton extends StatefulWidget {
  final String label;
  final bool enabled;
  final VoidCallback? onTap;

  const _TactilePassButton({
    required this.label,
    required this.enabled,
    this.onTap,
  });

  @override
  State<_TactilePassButton> createState() => _TactilePassButtonState();
}

class _TactilePassButtonState extends State<_TactilePassButton> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed != v && mounted) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    return GestureDetector(
      onTapDown: active ? (_) => _setPressed(true) : null,
      onTapUp: active
          ? (_) {
              _setPressed(false);
              HapticFeedback.lightImpact();
              widget.onTap?.call();
            }
          : null,
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: Duration(milliseconds: _pressed ? 80 : 160),
        curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 68,
          constraints: const BoxConstraints(minWidth: 74),
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            color: active
                ? (_pressed ? const Color(0xFFF8FAFC) : Colors.white)
                : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active ? const Color(0xFFCBD5E1) : const Color(0xFFE2E8F0),
              width: 1.4,
            ),
            boxShadow: active && !_pressed
                ? [
                    const BoxShadow(
                      color: Color(0x140A1638),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                    const BoxShadow(
                      color: Color(0xFFE2E8F0),
                      blurRadius: 0,
                      offset: Offset(0, 2.5),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFFEF2F2) : const Color(0xFFE2E8F0),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.block_rounded,
                  size: 14.5,
                  color: active ? const Color(0xFFDC2626) : const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 3.5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.45,
                    color: active ? const Color(0xFF334155) : const Color(0xFF94A3B8),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TactileAutoBidButton extends StatefulWidget {
  final bool active;
  final bool allPlayers;
  final String capLabel;
  final bool enabled;
  final VoidCallback onTap;

  const _TactileAutoBidButton({
    required this.active,
    required this.allPlayers,
    required this.capLabel,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_TactileAutoBidButton> createState() => _TactileAutoBidButtonState();
}

class _TactileAutoBidButtonState extends State<_TactileAutoBidButton> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed != v && mounted) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final canTap = widget.enabled || widget.active;
    final isOn = widget.active;
    return GestureDetector(
      onTapDown: canTap ? (_) => _setPressed(true) : null,
      onTapUp: canTap
          ? (_) {
              _setPressed(false);
              HapticFeedback.mediumImpact();
              widget.onTap();
            }
          : null,
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: Duration(milliseconds: _pressed ? 80 : 160),
        curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 68,
          constraints: const BoxConstraints(minWidth: 74),
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            gradient: isOn
                ? const LinearGradient(
                    colors: [Color(0xFF059669), Color(0xFF047857)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isOn
                ? null
                : (canTap
                    ? (_pressed ? const Color(0xFFF8FAFC) : Colors.white)
                    : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isOn
                  ? const Color(0xFFFDE047)
                  : (canTap ? const Color(0xFF0E2666).withOpacity(0.28) : const Color(0xFFE2E8F0)),
              width: isOn ? 2.0 : 1.4,
            ),
            boxShadow: (isOn || canTap) && !_pressed
                ? [
                    BoxShadow(
                      color: isOn ? const Color(0x44059669) : const Color(0x140A1638),
                      blurRadius: isOn ? 14 : 12,
                      offset: const Offset(0, 4),
                    ),
                    BoxShadow(
                      color: isOn ? const Color(0xFF065F46) : const Color(0xFFE2E8F0),
                      blurRadius: 0,
                      offset: const Offset(0, 2.5),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: isOn
                      ? Colors.white.withOpacity(0.22)
                      : (canTap ? const Color(0xFFEEF2FF) : const Color(0xFFE2E8F0)),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isOn ? Icons.stop_rounded : Icons.bolt_rounded,
                  size: 16,
                  color: isOn
                      ? const Color(0xFFFDE047)
                      : (canTap ? const Color(0xFF0E2666) : const Color(0xFF94A3B8)),
                ),
              ),
              const SizedBox(height: 3.5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  isOn ? 'AUTO ${widget.capLabel}' : 'AUTO',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: isOn ? 9.5 : 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                    color: isOn
                        ? Colors.white
                        : (canTap ? const Color(0xFF0E2666) : const Color(0xFF94A3B8)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderVoiceButton extends StatelessWidget {
  final bool joined;
  final bool joining;
  final bool muted;
  final bool speaking;
  final int count;
  final VoidCallback onTap;

  const _HeaderVoiceButton({
    required this.joined,
    required this.joining,
    required this.muted,
    required this.speaking,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color border;
    final String label;
    final IconData icon;

    if (joining) {
      bg = const Color(0x33FFFFFF);
      border = const Color(0x80F5B700);
      label = '';
      icon = Icons.headset_mic_rounded;
    } else if (!joined) {
      bg = const Color(0x1FFFFFFF);
      border = const Color(0x73F5B700);
      label = 'VOICE';
      icon = Icons.headset_mic_rounded;
    } else if (muted) {
      bg = const Color(0xFFDC2626);
      border = const Color(0xFFFCA5A5);
      label = 'MUTED';
      icon = Icons.mic_off_rounded;
    } else {
      bg = speaking ? const Color(0xFF059669) : const Color(0x33059669);
      border = const Color(0xFF6EE7B7);
      label = '$count LIVE';
      icon = Icons.mic_rounded;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: border, width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (joining)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF5B700)),
              )
            else
              Icon(icon, size: 16, color: Colors.white),
            if (!joining) ...[
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TactileBidButton extends StatefulWidget {
  final bool enabled;
  final bool isLeading;
  final String topLabel;
  final String amountText;
  final String badgeText;
  final VoidCallback? onTap;

  const _TactileBidButton({
    required this.enabled,
    required this.isLeading,
    required this.topLabel,
    required this.amountText,
    required this.badgeText,
    this.onTap,
  });

  @override
  State<_TactileBidButton> createState() => _TactileBidButtonState();
}

class _TactileBidButtonState extends State<_TactileBidButton> with SingleTickerProviderStateMixin {
  static const double _size = 116;

  bool _pressed = false;
  bool _flash = false;
  Timer? _flashTimer;
  late final AnimationController _strikeCtrl;
  late final Animation<double> _gavelSwing;
  late final Animation<double> _ringT;

  @override
  void initState() {
    super.initState();
    _strikeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    // Gavel strike: raise back, smash down, recoil, settle back.
    _gavelSwing = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -0.62).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 24,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -0.62, end: 0.34).chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 26,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.34, end: -0.14).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 24,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -0.14, end: 0.0).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 26,
      ),
    ]).animate(_strikeCtrl);
    _ringT = CurvedAnimation(
      parent: _strikeCtrl,
      curve: const Interval(0.42, 1.0, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _strikeCtrl.dispose();
    super.dispose();
  }

  void _setPressed(bool v) {
    if (_pressed != v && mounted) setState(() => _pressed = v);
  }

  void _handleTap() {
    _setPressed(false);
    HapticFeedback.mediumImpact();
    _strikeCtrl.forward(from: 0);
    _flashTimer?.cancel();
    setState(() => _flash = true);
    _flashTimer = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _flash = false);
    });
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    final leading = widget.isLeading;

    final gradColors = leading
        ? const [Color(0xFFFDE047), Color(0xFFF5B700), Color(0xFFD97706)]
        : active
            ? const [Color(0xFF10B981), Color(0xFF059669), Color(0xFF047857)]
            : const [Color(0xFFE2E8F0), Color(0xFFCBD5E1)];

    final lipColor = leading
        ? const Color(0xFFB45309)
        : active
            ? const Color(0xFF065F46)
            : const Color(0xFF94A3B8).withOpacity(0.35);

    final glowColor = leading
        ? const Color(0xFFF59E0B).withOpacity(0.38)
        : active
            ? const Color(0xFF059669).withOpacity(0.38)
            : Colors.transparent;

    final fgColor = leading
        ? const Color(0xFF0A1638)
        : active
            ? Colors.white
            : const Color(0xFF64748B);

    final ringColor = leading
        ? const Color(0xFFF59E0B)
        : active
            ? const Color(0xFF34D399)
            : const Color(0xFFCBD5E1);

    return SizedBox(
      width: _size,
      height: _size + 6,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          // Impact shockwave ring — gavel smash feedback
          Positioned(
            top: 3,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ringT,
                builder: (context, _) {
                  final t = _ringT.value;
                  if (t <= 0) return const SizedBox(width: _size, height: _size);
                  return Opacity(
                    opacity: (1 - t) * 0.55,
                    child: Transform.scale(
                      scale: 1 + 0.45 * t,
                      child: Container(
                        width: _size,
                        height: _size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: ringColor, width: 3.5),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          // Main round bid button
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: active ? (_) => _setPressed(true) : null,
            onTapUp: active ? (_) => _handleTap() : null,
            onTapCancel: () => _setPressed(false),
            child: AnimatedScale(
              scale: _pressed ? 0.93 : 1.0,
              duration: Duration(milliseconds: _pressed ? 75 : 170),
              curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: _size,
                height: _size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: gradColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: leading
                        ? const Color(0xFFFDE047).withOpacity(0.9)
                        : active
                            ? Colors.white.withOpacity(0.55)
                            : const Color(0xFFE2E8F0),
                    width: 1.6,
                  ),
                  boxShadow: [
                    if (active || leading)
                      BoxShadow(
                        color: glowColor,
                        blurRadius: _pressed ? 10 : 22,
                        offset: Offset(0, _pressed ? 2 : 9),
                      ),
                    BoxShadow(
                      color: lipColor,
                      blurRadius: 0,
                      offset: Offset(0, _pressed ? 1.5 : 4),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Stack(
                    children: [
                      // Studio glass top gloss sheen
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: _size * 0.5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withOpacity(leading ? 0.38 : (active ? 0.26 : 0.14)),
                                Colors.white.withOpacity(0.0),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                      ),
                      // Crisp tactile tap flash pulse
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _flash ? 0.34 : 0.0,
                            duration: const Duration(milliseconds: 130),
                            child: const ColoredBox(color: Colors.white),
                          ),
                        ),
                      ),
                      // Content
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: Text(
                                widget.topLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 8.4,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.7,
                                  color: fgColor.withOpacity(leading ? 0.8 : (active ? 0.9 : 0.8)),
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            // Animated gavel — swings back and smashes down on tap
                            AnimatedBuilder(
                              animation: _gavelSwing,
                              builder: (context, child) {
                                final a = _gavelSwing.value;
                                return Transform.translate(
                                  offset: Offset(0, a > 0 ? a * 6 : 0),
                                  child: Transform.rotate(
                                    angle: a,
                                    alignment: Alignment.bottomLeft,
                                    child: child,
                                  ),
                                );
                              },
                              child: Icon(
                                leading ? Icons.verified_rounded : Icons.gavel_rounded,
                                size: 31,
                                color: fgColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 190),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (child, anim) {
                                return FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.35),
                                      end: Offset.zero,
                                    ).animate(anim),
                                    child: child,
                                  ),
                                );
                              },
                              child: SizedBox(
                                width: double.infinity,
                                child: Text(
                                  widget.amountText,
                                  key: ValueKey('${leading ? 'L' : 'B'}-${widget.amountText}'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: AppFonts.display(
                                    size: 17.5,
                                    height: 1.06,
                                    color: fgColor,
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
              ),
            ),
          ),
          // Floating increment / status badge
          if (widget.badgeText.isNotEmpty)
            Positioned(
              top: -2,
              right: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                decoration: BoxDecoration(
                  color: leading ? const Color(0xFF0A1638) : const Color(0xFF059669),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: leading
                        ? const Color(0xFFFDE047).withOpacity(0.6)
                        : Colors.white.withOpacity(0.5),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0A1638).withOpacity(0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  widget.badgeText,
                  style: TextStyle(
                    fontSize: 9.6,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.3,
                    color: leading ? const Color(0xFFFDE047) : Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ControlBarBtn extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Color? tintBg;
  final bool filled;
  final VoidCallback? onTap;

  const _ControlBarBtn({
    required this.label,
    required this.icon,
    required this.color,
    this.tintBg,
    this.filled = false,
    this.onTap,
  });

  @override
  State<_ControlBarBtn> createState() => _ControlBarBtnState();
}

class _ControlBarBtnState extends State<_ControlBarBtn> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed != v && mounted) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onTap == null;
    final fg = disabled
        ? const Color(0xFF94A3B8)
        : (widget.filled ? Colors.white : widget.color);
    final bg = disabled
        ? const Color(0xFFF8FAFC)
        : (widget.filled ? null : (widget.tintBg ?? Colors.white));
    final borderCol = disabled
        ? const Color(0xFFE2E8F0)
        : (widget.filled ? widget.color : widget.color.withOpacity(0.28));

    return GestureDetector(
      onTapDown: disabled ? null : (_) => _setPressed(true),
      onTapUp: disabled
          ? null
          : (_) {
              _setPressed(false);
              HapticFeedback.selectionClick();
              widget.onTap?.call();
            },
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: Duration(milliseconds: _pressed ? 70 : 150),
        curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: bg,
            gradient: (!disabled && widget.filled)
                ? LinearGradient(
                    colors: [
                      widget.color,
                      Color.lerp(widget.color, const Color(0xFF0A1638), 0.25) ?? widget.color,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderCol, width: 1.15),
            boxShadow: (!disabled && widget.filled && !_pressed)
                ? [
                    BoxShadow(
                      color: widget.color.withOpacity(0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: disabled
                      ? const Color(0xFFE2E8F0)
                      : widget.filled
                          ? Colors.white.withOpacity(0.22)
                          : widget.color.withOpacity(0.14),
                ),
                child: Icon(widget.icon, size: 14.5, color: fg),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w900,
                    color: fg,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniHostBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _MiniHostBtn({
    required this.label,
    required this.icon,
    required this.onTap,
    this.color = const Color(0xFF0E2666),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ActionChip(
        avatar: Icon(icon, size: 15, color: color),
        label: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
        backgroundColor: Colors.white,
        side: BorderSide(color: color.withOpacity(0.35)),
        onPressed: onTap,
      ),
    );
  }
}

class _ProBidInsightBar extends StatelessWidget {
  final AuctionPlayer player;
  final int currentBid;
  final BidAdvice advice;
  final AuctionRules rules;
  final bool isAdmin;

  const _ProBidInsightBar({
    required this.player,
    required this.currentBid,
    required this.advice,
    required this.rules,
    required this.isAdmin,
  });

  (Color, Color, IconData) _verdictStyle() {
    switch (advice.verdict) {
      case 'STRONG_BUY':
        return (const Color(0xFF059669), const Color(0xFFECFDF5), Icons.trending_up_rounded);
      case 'BUY':
        return (const Color(0xFF0284C7), const Color(0xFFF0F9FF), Icons.thumb_up_alt_rounded);
      case 'FAIR':
        return (const Color(0xFFD97706), const Color(0xFFFFFBEB), Icons.balance_rounded);
      case 'BLOCKED':
        return (const Color(0xFFDC2626), const Color(0xFFFEF2F2), Icons.block_rounded);
      default:
        return (const Color(0xFFDC2626), const Color(0xFFFEF2F2), Icons.do_not_disturb_on_rounded);
    }
  }

  void _openDetailsSheet(BuildContext context) {
    const fmt = AuctionFormatters.formatMoney;
    final cur = rules.currencyMode;
    final (accent, softBg, icon) = _verdictStyle();
    final gaugeMin = player.basePrice.toDouble();
    final gaugeMax = max(advice.fairHigh, max(currentBid, advice.maxSafeBid)) * 1.18;
    final span = max(50.0, gaugeMax - gaugeMin);
    final lowFrac = ((advice.fairLow - gaugeMin) / span).clamp(0.06, 0.72);
    final highFrac = ((advice.fairHigh - gaugeMin) / span).clamp(lowFrac + 0.12, 0.90);
    final curFrac = ((currentBid - gaugeMin) / span).clamp(0.02, 0.98);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Theme(
        data: ThemeData.light(useMaterial3: true),
        child: SafeArea(
          bottom: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A1638),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.insights_rounded, size: 18, color: Color(0xFFF5B700)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            player.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                          ),
                          Text(
                            isAdmin ? 'Admin Rating ★ ${player.rating} • Bid Advisor' : 'Personal Bid Advisor',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: softBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: accent.withOpacity(0.45)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 12, color: accent),
                          const SizedBox(width: 4),
                          Text(
                            advice.verdictLabel,
                            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: accent),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Unified Price Gauge Summary
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'FAIR RANGE',
                                  style: TextStyle(fontSize: 8.8, fontWeight: FontWeight.w900, color: Color(0xFF64748B), letterSpacing: 0.6),
                                ),
                                Text(
                                  '${fmt(advice.fairLow, cur)} – ${fmt(advice.fairHigh, cur)}',
                                  style: AppFonts.display(size: 13.5, color: const Color(0xFF0F172A)),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'SAFE MAX BID',
                                style: TextStyle(fontSize: 8.8, fontWeight: FontWeight.w900, color: Color(0xFF64748B), letterSpacing: 0.6),
                              ),
                              Text(
                                advice.blockReason != null
                                    ? 'BLOCKED'
                                    : (advice.maxSafeBid > 0 ? fmt(advice.maxSafeBid, cur) : 'SKIP'),
                                style: AppFonts.display(size: 14.5, color: accent),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (ctx, c) {
                          final w = c.maxWidth;
                          final dotLeft = (w * curFrac - 6).clamp(0.0, (w - 12).clamp(0.0, w));
                          return SizedBox(
                            height: 12,
                            child: Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: SizedBox(
                                    height: 7,
                                    width: w,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: (lowFrac * 100).round().clamp(1, 100),
                                          child: const ColoredBox(color: Color(0xFF10B981)),
                                        ),
                                        Expanded(
                                          flex: ((highFrac - lowFrac) * 100).round().clamp(1, 100),
                                          child: const ColoredBox(color: Color(0xFFF5B700)),
                                        ),
                                        Expanded(
                                          flex: ((1 - highFrac) * 100).round().clamp(1, 100),
                                          child: const ColoredBox(color: Color(0xFFEF4444)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: dotLeft,
                                  child: Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0A1638),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2),
                                      boxShadow: [
                                        BoxShadow(color: const Color(0xFF0A1638).withOpacity(0.35), blurRadius: 4),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Base ${fmt(player.basePrice, cur)}', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                          Text('Now ${fmt(currentBid, cur)}', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                        ],
                      ),
                    ],
                  ),
                ),

                if (advice.blockReason != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    advice.blockReason!,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFDC2626)),
                  ),
                ],

                if (advice.reasons.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'WHY THIS SIGNAL',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFF64748B), letterSpacing: 0.7),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: advice.reasons
                        .map(
                          (reason) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: softBg,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: accent.withOpacity(0.35)),
                            ),
                            child: Text(
                              reason,
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: accent),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],

                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    'Min Reserve: ${fmt(advice.minReserveAfter, cur)}  •  Min Slots Left: ${advice.slotsNeededForMin}  •  OS Left: ${advice.overseasLeft}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                  ),
                ),

                if (advice.missingChecklist.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'SQUAD NEEDS',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFF64748B), letterSpacing: 0.7),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: advice.missingChecklist
                        .map(
                          (item) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF2FF),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: const Color(0xFFC7D2FE)),
                            ),
                            child: Text(
                              item,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF1E3A8A)),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const fmt = AuctionFormatters.formatMoney;
    final cur = rules.currencyMode;
    final (accent, softBg, icon) = _verdictStyle();
    final maxText = advice.blockReason != null
        ? 'BLOCKED'
        : (advice.maxSafeBid > 0 ? 'Max ${fmt(advice.maxSafeBid, cur)}' : 'Skip');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => _openDetailsSheet(context),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: accent.withOpacity(0.45), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A1638).withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A1638),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isAdmin ? Icons.star_rounded : Icons.lightbulb_rounded,
                      size: 11,
                      color: const Color(0xFFF5B700),
                    ),
                    const SizedBox(width: 2.5),
                    Text(
                      isAdmin ? '${player.rating}' : 'TIP',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFFDE68A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  isAdmin
                      ? '${fmt(advice.fairLow, cur)}–${fmt(advice.fairHigh, cur)}  •  $maxText'
                      : 'Safe $maxText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.display(size: 11.5, color: const Color(0xFF0F172A)),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: softBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: accent.withOpacity(0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 10.5, color: accent),
                    const SizedBox(width: 3),
                    Text(
                      advice.verdictLabel,
                      style: TextStyle(fontSize: 8.6, fontWeight: FontWeight.w900, color: accent),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.expand_more_rounded, size: 17, color: Color(0xFF64748B)),
            ],
          ),
        ),
      ),
    );
  }
}
