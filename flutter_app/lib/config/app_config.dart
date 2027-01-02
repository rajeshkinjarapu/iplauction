import 'package:shared_preferences/shared_preferences.dart';
import '../models/auction_models.dart';

class AppConfig {
  static const String serverUrl = 'http://66.116.252.191:20100';
  static const String _userNameKey = 'ca_user_name';
  static const String _clientIdKey = 'ca_client_id';
  static const String _authTokenKey = 'ca_auth_token';
  static const String _userIdKey = 'ca_user_id';
  static const String _userMobileKey = 'ca_user_mobile';
  static const String _userRoleKey = 'ca_user_role';
  static const String _avatarVersionKey = 'ca_avatar_version';
  static const String _autoJoinVoiceKey = 'ca_auto_join_voice';

  static String userName = 'Auction Owner';
  static String clientId = 'm-guest';
  static String authToken = '';
  static String userId = '';
  static String userMobile = '';
  static String userRole = ''; // 'ADMIN' or 'PLAYER'
  static int coins = 0;
  static int entryFee = 10;
  static int avatarVersion = 0;
  static Map<String, int> playerPhotoVersions = {};
  static List<AuctionPlayer> customPlayers = [];
  static Set<String> hiddenPlayers = <String>{};

  static String playerPhotoUrl(String name) {
    final clean = name.trim();
    final key = clean.toLowerCase();
    final ver = playerPhotoVersions[key];
    final base = '$serverUrl/api/player-photo?name=${Uri.encodeComponent(clean)}';
    return ver != null ? '$base&v=$ver' : base;
  }

  static String userAvatarUrl(String id, [int? ver]) {
    final v = ver ?? avatarVersion;
    return '$serverUrl/api/user-avatar/${Uri.encodeComponent(id.trim())}?v=$v';
  }

  static bool get isLoggedIn => authToken.isNotEmpty && userId.isNotEmpty && userRole.isNotEmpty;
  static bool get isAdmin => userRole == 'ADMIN';
  static bool get canUseLiveVoice {
    if (isAdmin) return true;
    final digits = userMobile.replaceAll(RegExp(r'\D'), '');
    return digits == '9502924437' || (digits.length == 12 && digits.endsWith('9502924437'));
  }

  /// Winning Bot (auto-bid) is restricted to the same allowlisted account.
  static bool get canUseAutoBid {
    if (isAdmin) return true;
    final digits = userMobile.replaceAll(RegExp(r'\D'), '');
    return digits == '9502924437' || (digits.length == 12 && digits.endsWith('9502924437'));
  }

  /// Personal Bid Advisor card (read-only manual guide) — Admin & 9502924437 only.
  static bool get canUseBidAdvisor => canUseAutoBid;

  /// Auto-join the live voice call the moment a room opens (allowlisted accounts).
  /// Turning this off in the voice sheet is remembered across launches.
  static bool autoJoinVoice = true;

  static Future<void> setAutoJoinVoice(bool value) async {
    autoJoinVoice = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoJoinVoiceKey, value);
  }

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ca_server_url');
    userName = prefs.getString(_userNameKey)?.trim().isNotEmpty == true
        ? prefs.getString(_userNameKey)!.trim()
        : 'Auction Owner';

    authToken = prefs.getString(_authTokenKey) ?? '';
    userId = prefs.getString(_userIdKey) ?? '';
    userMobile = prefs.getString(_userMobileKey) ?? '';
    userRole = prefs.getString(_userRoleKey) ?? '';
    avatarVersion = prefs.getInt(_avatarVersionKey) ?? 0;
    autoJoinVoice = prefs.getBool(_autoJoinVoiceKey) ?? true;

    final savedId = prefs.getString(_clientIdKey);
    if (userId.isNotEmpty) {
      clientId = userId;
    } else if (savedId != null && savedId.isNotEmpty) {
      clientId = savedId;
    } else {
      clientId = 'm-${DateTime.now().millisecondsSinceEpoch}';
      await prefs.setString(_clientIdKey, clientId);
    }
  }

  static Future<void> saveSession({
    required String token,
    required String id,
    required String name,
    required String mobile,
    required String role,
    int? userCoins,
    int? userAvatarVersion,
  }) async {
    authToken = token;
    userId = id;
    userName = name.trim().isEmpty ? 'Owner' : name.trim();
    userMobile = mobile.trim();
    userRole = role.toUpperCase();
    clientId = id;
    if (userCoins != null) coins = userCoins;
    if (userAvatarVersion != null) avatarVersion = userAvatarVersion;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_authTokenKey, authToken);
    await prefs.setString(_userIdKey, userId);
    await prefs.setString(_userNameKey, userName);
    await prefs.setString(_userMobileKey, userMobile);
    await prefs.setString(_userRoleKey, userRole);
    await prefs.setString(_clientIdKey, clientId);
    await prefs.setInt(_avatarVersionKey, avatarVersion);
  }

  static Future<void> setAvatarVersion(int ver) async {
    avatarVersion = ver;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_avatarVersionKey, ver);
  }

  static Future<void> clearSession() async {
    authToken = '';
    userId = '';
    userMobile = '';
    userRole = '';
    coins = 0;
    avatarVersion = 0;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_authTokenKey);
    await prefs.remove(_userIdKey);
    await prefs.remove(_userMobileKey);
    await prefs.remove(_userRoleKey);
    await prefs.remove(_avatarVersionKey);
  }

  static Future<void> saveUserName(String name) async {
    final clean = name.trim();
    userName = clean.isEmpty ? 'Auction Owner' : clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userNameKey, userName);
  }
}
