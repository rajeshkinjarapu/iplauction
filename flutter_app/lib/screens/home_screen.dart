import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../config/app_config.dart';
import '../config/app_fonts.dart';
import '../models/auction_models.dart';
import '../services/socket_service.dart';
import '../widgets/app_logo_badge.dart';
import 'admin_users_screen.dart';
import 'create_room_screen.dart';
import 'lobby_screen.dart';
import 'login_screen.dart';
import 'players_directory_screen.dart';
import 'profile_screen.dart';
import 'rooms_screen.dart';
import 'rules_screen.dart';
import 'solo_setup_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _bgCanvas = Color(0xFFEEF3FA);
  static const _navyDark = Color(0xFF0A1638);
  static const _navy = Color(0xFF0E2666);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _gold = Color(0xFFF5B700);
  static const _emerald = Color(0xFF059669);

  final SocketService _socketService = SocketService();
  final TextEditingController _joinCodeCtrl = TextEditingController();
  List<PublicRoomSummary> _publicRooms = [];
  bool _loadingRooms = false;
  bool _uploadingAvatar = false;
  bool? _serverOnline;
  int _navIndex = 0; // 0: Home, 1: Rooms, 2: Players, 3: Wallet, 4: Profile
  int _walletRefreshTick = 0;

  @override
  void initState() {
    super.initState();
    _checkSessionAndRefresh();
  }

  Future<void> _checkSessionAndRefresh() async {
    final valid = await _socketService.verifySession();
    if (!valid && mounted) {
      await AppConfig.clearSession();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
      return;
    }
    _refreshStatus();
  }

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _uploadingAvatar = true);
      final name = picked.name.toLowerCase();
      final mime = name.endsWith('.png')
          ? 'image/png'
          : name.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      await _socketService.uploadMyAvatar(bytes: bytes, mimeType: mime);
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo updated!'), backgroundColor: _emerald),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _removeAvatar() async {
    try {
      setState(() => _uploadingAvatar = true);
      await _socketService.deleteMyAvatar();
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo removed.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  void _openAvatarSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Profile Photo',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _ink),
              ),
              const SizedBox(height: 4),
              const Text(
                'Upload a photo from gallery or camera.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _muted),
              ),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: const Color(0xFFF1F5F9),
                leading: const Icon(Icons.photo_library_rounded, color: _navy),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadAvatar(ImageSource.gallery);
                },
              ),
              if (!kIsWeb) ...[
                const SizedBox(height: 8),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  tileColor: const Color(0xFFF1F5F9),
                  leading: const Icon(Icons.camera_alt_rounded, color: _emerald),
                  title: const Text('Take a Photo', style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadAvatar(ImageSource.camera);
                  },
                ),
              ],
              if (AppConfig.avatarVersion > 0) ...[
                const SizedBox(height: 8),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  tileColor: const Color(0xFFFEF2F2),
                  leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626)),
                  title: const Text('Remove Photo', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFDC2626))),
                  onTap: () {
                    Navigator.pop(ctx);
                    _removeAvatar();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Theme(
        data: ThemeData.light(useMaterial3: true),
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Logout?', style: TextStyle(fontWeight: FontWeight.w900, color: _ink)),
          content: Text('Sign out from ${AppConfig.userName} (${AppConfig.userRole})?', style: const TextStyle(color: _muted)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Logout'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await AppConfig.clearSession();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  void dispose() {
    _joinCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    setState(() => _loadingRooms = true);
    final ok = await _socketService.checkHealth();
    List<PublicRoomSummary> list = [];
    if (ok) {
      try {
        await _socketService.verifySession();
      } catch (_) {}
      try {
        list = await _socketService.fetchPublicRooms();
      } catch (_) {}
      try {
        await _socketService.fetchMyWallet();
      } catch (_) {}
      try {
        await _socketService.fetchPlayerPhotoManifest();
      } catch (_) {}
      try {
        await _socketService.fetchCustomPlayers();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _serverOnline = ok;
      _publicRooms = list;
      _loadingRooms = false;
    });
  }

  void _openSoloTeamPicker() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SoloSetupScreen()),
    );
  }

  void _openProfile() {
    setState(() {
      _navIndex = 3; // Wallet tab
      _walletRefreshTick++;
    });
  }

  String _appBarTitle() {
    switch (_navIndex) {
      case 1:
        return 'Public Rooms (${_publicRooms.length})';
      case 2:
        return 'Auction Players (${(212 - AppConfig.hiddenPlayers.length).clamp(0, 212) + AppConfig.customPlayers.length})';
      case 3:
        return 'My Wallet';
      case 4:
        return 'My Profile';
      case 0:
      default:
        return 'IPL Auction';
    }
  }

  void _onRefreshTap() {
    _refreshStatus();
    if (_navIndex == 3) {
      setState(() => _walletRefreshTick++);
    }
  }

  String _userInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'P';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  bool _hasEnoughCoins([int? requiredFee]) {
    final fee = requiredFee ?? AppConfig.entryFee;
    if (AppConfig.isAdmin || fee <= 0) return true;
    if (AppConfig.coins >= fee) return true;
    showDialog(
      context: context,
      builder: (ctx) => Theme(
        data: ThemeData.light(useMaterial3: true),
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(
            children: [
              const Icon(Icons.monetization_on_rounded, color: _gold, size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Minimum $fee Coins Required',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _ink),
                ),
              ),
            ],
          ),
          content: Text(
            'Your wallet balance is ${AppConfig.coins} coins. This room requires $fee coins to enter.\n\nSolo vs Bots practice is FREE!',
            style: const TextStyle(fontSize: 13, color: _muted, height: 1.4),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _emerald, foregroundColor: Colors.white),
              onPressed: () {
                Navigator.pop(ctx);
                _openProfile();
              },
              icon: const Icon(Icons.add_circle_rounded, size: 18),
              label: const Text('Add Coins', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      ),
    );
    return false;
  }

  Future<void> _joinByCode(String rawCode, [int? requiredFee]) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a room code')),
      );
      return;
    }
    int? resolvedFee = requiredFee;
    if (resolvedFee == null && !AppConfig.isAdmin) {
      try {
        resolvedFee = await _socketService.fetchRoomEntryFee(code);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
        return;
      }
    }
    if (!mounted) return;
    if (!_hasEnoughCoins(resolvedFee)) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LobbyScreen(roomCode: code)),
    ).then((_) => _refreshStatus());
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _navIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _navIndex != 0) {
          setState(() => _navIndex = 0);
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
                    color: _navyDark.withOpacity(0.2),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  child: Row(
                    children: [
                      const SizedBox(width: 8),
                      const AppLogoBadge(size: 50),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _appBarTitle(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.display(size: 19, color: Colors.white, letterSpacing: 0.2),
                        ),
                      ),
                      if (_navIndex == 0)
                        IconButton(
                          tooltip: 'Auction Rules',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const RulesScreen()),
                            );
                          },
                          icon: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: Colors.white.withOpacity(0.18)),
                            ),
                            child: const Icon(Icons.menu_book_rounded, color: _gold, size: 18),
                          ),
                        ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
              ),
            ),
          ),
          body: IndexedStack(
            index: _navIndex,
            children: [
              _buildHomeTab(),
              RoomsScreen(
                rooms: _publicRooms,
                loading: _loadingRooms,
                serverOnline: _serverOnline,
                onRefresh: _refreshStatus,
                onOpenRoom: (r) => _joinByCode(r.code, r.status == 'COMPLETED' ? 0 : r.entryFee),
                onHostRoom: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CreateRoomScreen()),
                  ).then((_) => _refreshStatus());
                },
              ),
              const PlayersDirectoryScreen(embedded: true),
              ProfileScreen(
                embedded: true,
                showUserHeader: false,
                refreshTick: _walletRefreshTick,
                onWalletChanged: () {
                  if (mounted) setState(() {});
                },
              ),
              _buildProfileTab(),
            ],
          ),
          bottomNavigationBar: _buildBottomNav(),
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    final lowCoins = !AppConfig.isAdmin && AppConfig.coins < AppConfig.entryFee;
    final activeRoomsCount = _publicRooms.where((r) => r.status != 'COMPLETED').length;
    final items = <(IconData, IconData, String, bool, int)>[
      (Icons.home_outlined, Icons.home_rounded, 'Home', false, 0),
      (Icons.meeting_room_outlined, Icons.meeting_room_rounded, 'Rooms', false, activeRoomsCount),
      (Icons.groups_outlined, Icons.groups_rounded, 'Players', false, 0),
      (Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'Wallet', lowCoins, 0),
      (Icons.person_outline_rounded, Icons.person_rounded, 'Profile', false, 0),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: _border, width: 1.1)),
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
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: List.generate(items.length, (i) {
              final item = items[i];
              final active = _navIndex == i;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    setState(() {
                      _navIndex = i;
                      if (i == 3) _walletRefreshTick++;
                    });
                    if (i == 1) _refreshStatus();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                    decoration: BoxDecoration(
                      color: active ? _navy : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              active ? item.$2 : item.$1,
                              size: 22,
                              color: active ? _gold : _muted,
                            ),
                            if (item.$5 > 0)
                              Positioned(
                                right: -9,
                                top: -5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: active ? _gold : _emerald,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: active ? _navy : Colors.white,
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Text(
                                    item.$5 > 9 ? '9+' : '${item.$5}',
                                    style: TextStyle(
                                      fontSize: 8.2,
                                      fontWeight: FontWeight.w900,
                                      color: active ? _navyDark : Colors.white,
                                      height: 1.0,
                                    ),
                                  ),
                                ),
                              )
                            else if (item.$4 && !active)
                              Positioned(
                                right: -3,
                                top: -2,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF59E0B),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 1.3),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2.5),
                        Text(
                          item.$3,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                            color: active ? Colors.white : _muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileTab() {
    final isAdmin = AppConfig.isAdmin;
    final playerCount = (212 - AppConfig.hiddenPlayers.length).clamp(0, 212) + AppConfig.customPlayers.length;
    final serverOk = _serverOnline == true;
    final serverColor = serverOk
        ? const Color(0xFF34D399)
        : (_serverOnline == false ? const Color(0xFFF87171) : const Color(0xFFFDE68A));
    final serverText = serverOk ? 'Online' : (_serverOnline == false ? 'Offline' : 'Sync...');

    return RefreshIndicator(
      onRefresh: _refreshStatus,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
        children: [
          // ── Premium Stadium Hero Card ──
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF060E27), _navy, Color(0xFF173C99)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: _gold.withOpacity(0.55), width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: _navyDark.withOpacity(0.28),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: _gold.withOpacity(0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26.6),
              child: Stack(
                children: [
                  // Subtle ambient glow circles
                  Positioned(
                    top: -45,
                    right: -35,
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [_gold.withOpacity(0.20), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -55,
                    left: -40,
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [const Color(0xFF38BDF8).withOpacity(0.16), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Column(
                      children: [
                        // Centered Avatar with Gold Ring + Camera Badge
                        GestureDetector(
                          onTap: _uploadingAvatar ? null : _openAvatarSheet,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 92,
                                height: 92,
                                padding: const EdgeInsets.all(3.2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: isAdmin
                                        ? const [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFFB45309)]
                                        : const [Color(0xFF6EE7B7), Color(0xFF10B981), Color(0xFF047857)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (isAdmin ? _gold : _emerald).withOpacity(0.35),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _navyDark,
                                    border: Border.all(color: _navyDark, width: 2.2),
                                  ),
                                  child: ClipOval(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: isAdmin
                                              ? const [Color(0xFFFDE047), Color(0xFFF59E0B)]
                                              : const [Color(0xFF34D399), Color(0xFF059669)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: _uploadingAvatar
                                          ? CircularProgressIndicator(
                                              strokeWidth: 2.6,
                                              color: isAdmin ? _navyDark : Colors.white,
                                            )
                                          : (AppConfig.avatarVersion > 0 && AppConfig.userId.isNotEmpty)
                                              ? Image.network(
                                                  AppConfig.userAvatarUrl(AppConfig.userId, AppConfig.avatarVersion),
                                                  width: 84,
                                                  height: 84,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) => Text(
                                                    _userInitials(AppConfig.userName),
                                                    style: AppFonts.display(
                                                      size: 28,
                                                      color: isAdmin ? _navyDark : Colors.white,
                                                    ),
                                                  ),
                                                )
                                              : Text(
                                                  _userInitials(AppConfig.userName),
                                                  style: AppFonts.display(
                                                    size: 28,
                                                    color: isAdmin ? _navyDark : Colors.white,
                                                  ),
                                                ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFFFDE047), _gold],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: _navyDark, width: 2.2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.32),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(Icons.camera_alt_rounded, size: 13.5, color: _navyDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          AppConfig.userName,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.display(size: 22, color: Colors.white, letterSpacing: 0.2, tabular: false),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (isAdmin ? _gold : _emerald).withOpacity(0.18),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: (isAdmin ? _gold : const Color(0xFF6EE7B7)).withOpacity(0.55),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isAdmin ? Icons.verified_rounded : Icons.sports_cricket_rounded,
                                    size: 12.5,
                                    color: isAdmin ? const Color(0xFFFDE047) : const Color(0xFF6EE7B7),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAdmin ? 'ADMIN VERIFIED' : 'PRO PLAYER',
                                    style: TextStyle(
                                      fontSize: 9.8,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.6,
                                      color: isAdmin ? const Color(0xFFFDE047) : const Color(0xFF6EE7B7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (AppConfig.userMobile.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.10),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: Colors.white.withOpacity(0.18)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.phone_android_rounded, size: 12, color: Color(0xFFE2E8F0)),
                                    const SizedBox(width: 4),
                                    Text(
                                      '+91 ${AppConfig.userMobile}',
                                      style: const TextStyle(
                                        fontSize: 10.2,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFE2E8F0),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        // Glass Stat Row
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.09),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white.withOpacity(0.14)),
                                ),
                                child: _ProfileQuickStat(
                                  label: 'ROLE',
                                  value: AppConfig.userRole,
                                  color: isAdmin ? const Color(0xFFFDE68A) : const Color(0xFF6EE7B7),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                                decoration: BoxDecoration(
                                  color: _gold.withOpacity(0.13),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: _gold.withOpacity(0.32)),
                                ),
                                child: _ProfileQuickStat(
                                  label: 'COINS',
                                  value: isAdmin ? '∞' : '${AppConfig.coins}',
                                  color: const Color(0xFFFDE047),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.09),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white.withOpacity(0.14)),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: serverColor,
                                            boxShadow: [
                                              BoxShadow(
                                                color: serverColor.withOpacity(0.7),
                                                blurRadius: 6,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          serverText,
                                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: serverColor),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      'SERVER',
                                      style: TextStyle(
                                        fontSize: 8.8,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFCBD5E1),
                                        letterSpacing: 0.7,
                                      ),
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // ── Section 1: Account & Controls ──
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'ACCOUNT & CONTROLS',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                color: _muted,
                letterSpacing: 1.0,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _border, width: 1.1),
              boxShadow: [
                BoxShadow(
                  color: _navyDark.withOpacity(0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                if (isAdmin) ...[
                  _ProfileMenuTile(
                    icon: Icons.manage_accounts_rounded,
                    iconBg: const Color(0xFFFEF3C7),
                    iconColor: const Color(0xFFB45309),
                    title: 'Admin Panel & Fund Treasury',
                    subtitle: 'Users, coin approvals, commission & fund',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AdminUsersScreen()),
                    ),
                  ),
                  const Divider(height: 1, indent: 66, endIndent: 14, color: _border),
                ],
                _ProfileMenuTile(
                  icon: Icons.account_balance_wallet_rounded,
                  iconBg: const Color(0xFFECFDF5),
                  iconColor: _emerald,
                  title: 'My Wallet & Transfers',
                  subtitle: isAdmin ? 'Admin unlimited balance' : '${AppConfig.coins} Coins available • Add or Send',
                  onTap: () => setState(() {
                    _navIndex = 3;
                    _walletRefreshTick++;
                  }),
                ),
                const Divider(height: 1, indent: 66, endIndent: 14, color: _border),
                _ProfileMenuTile(
                  icon: Icons.add_a_photo_rounded,
                  iconBg: const Color(0xFFEEF2FF),
                  iconColor: _navy,
                  title: AppConfig.avatarVersion > 0 ? 'Change Profile Photo' : 'Add Profile Photo',
                  subtitle: 'Upload from gallery or take a photo',
                  onTap: _uploadingAvatar ? () {} : _openAvatarSheet,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Section 2: Auction & Tools ──
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'AUCTION & TOOLS',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                color: _muted,
                letterSpacing: 1.0,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _border, width: 1.1),
              boxShadow: [
                BoxShadow(
                  color: _navyDark.withOpacity(0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                _ProfileMenuTile(
                  icon: Icons.groups_rounded,
                  iconBg: const Color(0xFFEFF6FF),
                  iconColor: const Color(0xFF2563EB),
                  title: 'Auction Players List ($playerCount)',
                  subtitle: 'Browse stats, roles & base prices',
                  onTap: () => setState(() => _navIndex = 2),
                ),
                const Divider(height: 1, indent: 66, endIndent: 14, color: _border),
                _ProfileMenuTile(
                  icon: Icons.menu_book_rounded,
                  iconBg: const Color(0xFFF5F3FF),
                  iconColor: const Color(0xFF7C3AED),
                  title: 'Auction Rules & Payouts',
                  subtitle: 'Squad limits, points formula & rewards',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RulesScreen()),
                  ),
                ),
                const Divider(height: 1, indent: 66, endIndent: 14, color: _border),
                _ProfileMenuTile(
                  icon: Icons.refresh_rounded,
                  iconBg: const Color(0xFFF1F5F9),
                  iconColor: _navy,
                  title: 'Refresh Account & Rooms',
                  subtitle: 'Sync latest wallet balance and live lobbies',
                  onTap: _onRefreshTap,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ── Polished Logout Button ──
          Container(
            width: double.infinity,
            height: 54,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFDC2626).withOpacity(0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: FilledButton.icon(
              onPressed: _confirmLogout,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFEF2F2),
                foregroundColor: const Color(0xFFDC2626),
                elevation: 0,
                side: const BorderSide(color: Color(0xFFFECACA), width: 1.4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              icon: const Icon(Icons.logout_rounded, size: 20),
              label: const Text(
                'LOGOUT',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, letterSpacing: 0.9),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    final isAdmin = AppConfig.isAdmin;
    final activeRooms = _publicRooms.where((r) => r.status != 'COMPLETED').toList();
    final activeRoomsCount = activeRooms.length;
    final playerCount = (212 - AppConfig.hiddenPlayers.length).clamp(0, 212) + AppConfig.customPlayers.length;
    final serverOk = _serverOnline == true;
    final serverColor = serverOk
        ? const Color(0xFF34D399)
        : (_serverOnline == false ? const Color(0xFFF87171) : _gold);
    final serverLabel = serverOk ? 'Online' : (_serverOnline == false ? 'Offline' : 'Sync...');
    final hasAvatar = AppConfig.avatarVersion > 0 && AppConfig.userId.isNotEmpty;

    return RefreshIndicator(
      onRefresh: _refreshStatus,
      color: _navy,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
        children: [
          // ── 1. ROYAL STADIUM HERO BANNER (with Profile Photo + Glass KPI Strip) ──
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF050D26), _navy, Color(0xFF1740A6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _gold.withOpacity(0.55), width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: _navyDark.withOpacity(0.28),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: _gold.withOpacity(0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24.6),
              child: Stack(
                children: [
                  // Ambient radial glow orbs
                  Positioned(
                    top: -42,
                    right: -36,
                    child: Container(
                      width: 155,
                      height: 155,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [_gold.withOpacity(0.22), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -52,
                    left: -38,
                    child: Container(
                      width: 145,
                      height: 145,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [const Color(0xFF38BDF8).withOpacity(0.18), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                  // Subtle diagonal stadium light band
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: [
                              Colors.white.withOpacity(0.06),
                              Colors.transparent,
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.42, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top status badges row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (isAdmin ? _gold : _emerald).withOpacity(0.20),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: (isAdmin ? _gold : const Color(0xFF34D399)).withOpacity(0.8),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isAdmin ? Icons.verified_rounded : Icons.sports_cricket_rounded,
                                    size: 11.5,
                                    color: isAdmin ? const Color(0xFFFDE047) : const Color(0xFF6EE7B7),
                                  ),
                                  const SizedBox(width: 4.5),
                                  Text(
                                    isAdmin ? 'ADMIN' : 'PRO PLAYER',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      color: isAdmin ? const Color(0xFFFDE68A) : const Color(0xFF6EE7B7),
                                      letterSpacing: 0.9,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.11),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: Colors.white.withOpacity(0.16)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: serverColor,
                                      boxShadow: [
                                        BoxShadow(color: serverColor.withOpacity(0.8), blurRadius: 6),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    serverLabel,
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),

                        // Profile Image + Welcome Text Row
                        Row(
                          children: [
                            GestureDetector(
                              onTap: _uploadingAvatar ? null : _openAvatarSheet,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 68,
                                    height: 68,
                                    padding: const EdgeInsets.all(2.8),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        colors: isAdmin
                                            ? const [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFFB45309)]
                                            : const [Color(0xFFFDE047), Color(0xFF34D399), Color(0xFF059669)],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _gold.withOpacity(0.32),
                                          blurRadius: 14,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _navyDark,
                                        border: Border.all(color: _navyDark, width: 1.8),
                                      ),
                                      child: ClipOval(
                                        child: Container(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: isAdmin
                                                  ? const [Color(0xFFFDE047), Color(0xFFF59E0B)]
                                                  : const [Color(0xFF34D399), Color(0xFF059669)],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: _uploadingAvatar
                                              ? SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2.2,
                                                    color: isAdmin ? _navyDark : Colors.white,
                                                  ),
                                                )
                                              : hasAvatar
                                                  ? Image.network(
                                                      AppConfig.userAvatarUrl(AppConfig.userId, AppConfig.avatarVersion),
                                                      width: 62,
                                                      height: 62,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (_, __, ___) => Text(
                                                        _userInitials(AppConfig.userName),
                                                        style: AppFonts.display(
                                                          size: 22,
                                                          color: isAdmin ? _navyDark : Colors.white,
                                                        ),
                                                      ),
                                                    )
                                                  : Text(
                                                      _userInitials(AppConfig.userName),
                                                      style: AppFonts.display(
                                                        size: 22,
                                                        color: isAdmin ? _navyDark : Colors.white,
                                                      ),
                                                    ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    right: -1,
                                    bottom: -1,
                                    child: Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [Color(0xFFFDE047), _gold],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: _navyDark, width: 1.8),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.35),
                                            blurRadius: 4,
                                            offset: const Offset(0, 1.5),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(Icons.camera_alt_rounded, size: 11, color: _navyDark),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'WELCOME BACK',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFFFDE68A),
                                      letterSpacing: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AppConfig.userName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppFonts.display(
                                      size: 23,
                                      color: Colors.white,
                                      letterSpacing: 0.15,
                                      tabular: false,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Icon(
                                        AppConfig.userMobile.isNotEmpty
                                            ? Icons.phone_android_rounded
                                            : Icons.bolt_rounded,
                                        size: 12,
                                        color: const Color(0xFFCBD5E1),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          AppConfig.userMobile.isNotEmpty
                                              ? '+91 ${AppConfig.userMobile} • Live Ready'
                                              : 'Ready for live bidding',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Color(0xFFCBD5E1),
                                            fontWeight: FontWeight.w600,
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
                        const SizedBox(height: 16),

                        // Bottom Glass KPI Strip (Tappable!)
                        Row(
                          children: [
                            Expanded(
                              child: _HeroKpiTile(
                                icon: Icons.monetization_on_rounded,
                                iconColor: const Color(0xFFFDE047),
                                value: isAdmin ? '∞' : '${AppConfig.coins}',
                                label: 'COINS',
                                highlight: true,
                                onTap: () => setState(() {
                                  _navIndex = 3;
                                  _walletRefreshTick++;
                                }),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _HeroKpiTile(
                                icon: Icons.live_tv_rounded,
                                iconColor: const Color(0xFF6EE7B7),
                                value: '$activeRoomsCount',
                                label: 'LIVE ROOMS',
                                onTap: () {
                                  setState(() => _navIndex = 1);
                                  _refreshStatus();
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _HeroKpiTile(
                                icon: Icons.groups_rounded,
                                iconColor: const Color(0xFF7DD3FC),
                                value: '$playerCount',
                                label: 'PLAYERS',
                                onTap: () => setState(() => _navIndex = 2),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Thin bottom gold accent shimmer line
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

          // ── 2. PREMIUM ACTION MODE CARDS ──
          Row(
            children: [
              Expanded(
                child: _ActionTile(
                  icon: Icons.smart_toy_rounded,
                  title: 'Solo vs Bots',
                  subtitle: 'FREE Practice',
                  pill: 'OFFLINE',
                  gradient: const [Color(0xFF059669), Color(0xFF047857), Color(0xFF065F46)],
                  onTap: _openSoloTeamPicker,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionTile(
                  icon: Icons.add_circle_rounded,
                  title: 'Host Room',
                  subtitle: isAdmin ? 'Admin Free' : '${AppConfig.entryFee}+ Coins Entry',
                  pill: 'ONLINE',
                  gradient: const [Color(0xFFFACC15), Color(0xFFF59E0B), Color(0xFFD97706)],
                  darkText: true,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CreateRoomScreen()),
                    ).then((_) => _refreshStatus());
                  },
                ),
              ),
            ],
          ),

          // Admin-Only Users Management Card
          if (isAdmin) ...[
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminUsersScreen()),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFFBEB), Colors.white],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _gold.withOpacity(0.55), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: _navyDark.withOpacity(0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.manage_accounts_rounded, color: _navyDark, size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Manage Registered Users',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: _ink),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Users, coin approvals, roles & treasury',
                            style: TextStyle(fontSize: 11, color: _muted, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: _navyDark.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.chevron_right_rounded, color: _navy, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),

          // ── 3. JOIN LIVE ROOM CARD ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _border, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: _navyDark.withOpacity(0.06),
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
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _navy.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.gavel_rounded, color: _navy, size: 17),
                    ),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Join Live Room',
                            style: TextStyle(fontSize: 14.8, fontWeight: FontWeight.w900, color: _ink),
                          ),
                          Text(
                            'Enter the 6-character code from your host',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _joinCodeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        onSubmitted: (v) => _joinByCode(v),
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.6,
                        ),
                        decoration: InputDecoration(
                          hintText: 'e.g. FWNZQD',
                          hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13, letterSpacing: 0.4),
                          prefixIcon: const Icon(Icons.meeting_room_rounded, color: _navy, size: 19),
                          filled: true,
                          fillColor: const Color(0xFFF4F7FC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: _border, width: 1.2),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: _navy, width: 1.8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_navyDark, Color(0xFF173C99)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: _navyDark.withOpacity(0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _joinByCode(_joinCodeCtrl.text),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'JOIN',
                                  style: TextStyle(
                                    color: _gold,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(Icons.arrow_forward_rounded, color: _gold, size: 16),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ── 4. LIVE PUBLIC ROOMS PREVIEW ──
          Row(
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.podcasts_rounded, size: 15, color: _emerald),
                    SizedBox(width: 6),
                    Text(
                      'LIVE PUBLIC ROOMS',
                      style: TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w900,
                        color: _muted,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  setState(() => _navIndex = 1);
                  _refreshStatus();
                },
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'See All',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: _navy),
                      ),
                      SizedBox(width: 2),
                      Icon(Icons.chevron_right_rounded, size: 16, color: _navy),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (activeRooms.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.stadium_rounded, color: _navy, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No Live Rooms Right Now',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: _ink),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Host a new room or practice free in Solo vs Bots!',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            ...activeRooms.take(2).map(
              (room) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _HomeRoomPreviewCard(
                  room: room,
                  onJoin: () => _joinByCode(room.code, room.status == 'COMPLETED' ? 0 : room.entryFee),
                ),
              ),
            ),
          const SizedBox(height: 16),

          // ── 5. QUICK EXPLORE SHORTCUT STRIP ──
          const Padding(
            padding: EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              'QUICK EXPLORE',
              style: TextStyle(
                fontSize: 10.8,
                fontWeight: FontWeight.w900,
                color: _muted,
                letterSpacing: 1.0,
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _QuickShortcutTile(
                  icon: Icons.groups_rounded,
                  iconColor: const Color(0xFF2563EB),
                  iconBg: const Color(0xFFEFF6FF),
                  label: 'Players',
                  sub: '$playerCount listed',
                  onTap: () => setState(() => _navIndex = 2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickShortcutTile(
                  icon: Icons.menu_book_rounded,
                  iconColor: const Color(0xFF7C3AED),
                  iconBg: const Color(0xFFF5F3FF),
                  label: 'Rules',
                  sub: 'How to win',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RulesScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickShortcutTile(
                  icon: Icons.account_balance_wallet_rounded,
                  iconColor: _emerald,
                  iconBg: const Color(0xFFECFDF5),
                  label: 'Wallet',
                  sub: isAdmin ? 'Unlimited' : '${AppConfig.coins} Coins',
                  onTap: () => setState(() {
                    _navIndex = 3;
                    _walletRefreshTick++;
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileQuickStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _ProfileQuickStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppFonts.display(size: 14, color: color)),
        const SizedBox(height: 1),
        Text(label, style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Color(0xFFCBD5E1), letterSpacing: 0.5)),
      ],
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ProfileMenuTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: iconColor, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                  const SizedBox(height: 1),
                  Text(subtitle, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8), size: 22),
          ],
        ),
      ),
    );
  }
}

class _HeroKpiTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final bool highlight;
  final VoidCallback onTap;

  const _HeroKpiTile({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: highlight ? const Color(0xFFF5B700).withOpacity(0.14) : Colors.white.withOpacity(0.09),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: highlight ? const Color(0xFFF5B700).withOpacity(0.38) : Colors.white.withOpacity(0.14),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 13, color: iconColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.display(size: 14.5, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 1.5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 8.2,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFCBD5E1),
                  letterSpacing: 0.65,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeRoomPreviewCard extends StatelessWidget {
  final PublicRoomSummary room;
  final VoidCallback onJoin;

  const _HomeRoomPreviewCard({required this.room, required this.onJoin});

  @override
  Widget build(BuildContext context) {
    final isLive = room.status == 'LIVE';
    final isFree = room.entryFee <= 0;
    final badgeColor = isLive ? const Color(0xFF059669) : const Color(0xFFD97706);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onJoin,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A1638).withOpacity(0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0A1638), Color(0xFF173C99)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.sports_cricket_rounded, color: Color(0xFFF5B700), size: 22),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.8),
                          decoration: BoxDecoration(
                            color: badgeColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 5.5,
                                height: 5.5,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: badgeColor),
                              ),
                              const SizedBox(width: 3.5),
                              Text(
                                isLive ? 'LIVE' : room.status,
                                style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: badgeColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          room.code,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF475569),
                            letterSpacing: 0.9,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      room.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${room.humanTeams}/${room.teamsCount} Owners  •  ${isFree ? 'FREE' : '${room.entryFee} Coins'}',
                      style: const TextStyle(fontSize: 10.8, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E2666),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Text(
                  'JOIN',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFF5B700),
                    letterSpacing: 0.5,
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

class _QuickShortcutTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final String sub;
  final VoidCallback onTap;

  const _QuickShortcutTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A1638).withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
              ),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9.8, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? pill;
  final List<Color> gradient;
  final bool darkText;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
    this.pill,
    this.darkText = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = darkText ? const Color(0xFF0A1638) : Colors.white;
    final chipBg = darkText ? Colors.black.withOpacity(0.10) : Colors.white.withOpacity(0.18);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: darkText ? Colors.white.withOpacity(0.35) : Colors.white.withOpacity(0.18),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: gradient.last.withOpacity(0.30),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: Stack(
              children: [
                // Decorative ambient glow circle
                Positioned(
                  right: -22,
                  top: -22,
                  child: Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(darkText ? 0.22 : 0.12),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8.5),
                            decoration: BoxDecoration(
                              color: chipBg,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(icon, color: fg, size: 22),
                          ),
                          if (pill != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: chipBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                pill!,
                                style: TextStyle(
                                  fontSize: 8.2,
                                  fontWeight: FontWeight.w900,
                                  color: fg,
                                  letterSpacing: 0.55,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.display(size: 16, color: fg, tabular: false),
                            ),
                          ),
                          Icon(Icons.arrow_forward_rounded, size: 17, color: fg.withOpacity(0.85)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg.withOpacity(0.88),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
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
    );
  }
}
