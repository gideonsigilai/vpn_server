import 'dart:async';
import 'dart:math';
import 'package:get/get.dart';
import 'package:wireguard_flutter_plus/wireguard_flutter_plus.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/vpn_config_model.dart';
import '../models/server_model.dart';
import '../models/analytics_model.dart';
import '../models/client_settings_model.dart';
import '../services/vpn_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/api_service.dart';

class VpnControllerV2 extends GetxController {
  final VpnService _service = Get.find<VpnService>();
  final StorageService _storage = Get.find<StorageService>();
  final ApiService _apiService = ApiService();

  // Basic Connection States
  final status = VpnStage.disconnected.obs;
  final isRealConnected = false.obs;
  final isLoading = false.obs;
  final totalDownload = 0.0.obs;
  final totalUpload = 0.0.obs;

  // Active Tab & Theme States
  final currentTab = 'dashboard'.obs;
  final isDark = true.obs;

  // Servers & Selection
  final servers = <ServerModel>[].obs; // live list from API
  final selectedServerId = 'us-ny'.obs;
  final favorites = <String>{}.obs;

  // Live Bandwidth Fluctuations
  final currentDlSpeed = 0.0.obs;
  final currentUlSpeed = 0.0.obs;
  final rxHistory = <double>[].obs;
  final txHistory = <double>[].obs;

  // Settings State Variables
  final protocol = 'wireguard'.obs;
  final port = '51820'.obs;
  final killSwitch = false.obs;
  final dnsLeak = true.obs;
  final ipv6Protection = true.obs;
  final webrtcProtection = true.obs;
  final obfuscation = false.obs;
  final autoConnect = false.obs;
  final multiHop = false.obs;
  final customDns = false.obs;
  final customDnsValue = '1.1.1.1'.obs;
  final threatProtection = true.obs;
  final adBlock = true.obs;
  final malwareBlock = true.obs;
  final trackerBlock = true.obs;
  final notifications = true.obs;
  final splitTunneling = false.obs;
  final startOnBoot = false.obs;
  final minimizeToTray = false.obs;
  final searchQuery = ''.obs;

  // Speed Test States
  final speedTestRunning = false.obs;
  final speedTestDlResult = 0.0.obs;
  final speedTestUlResult = 0.0.obs;
  final speedTestPingResult = 0.0.obs;

  // Indicates a server fetch is in progress
  final serversLoading = false.obs;

  // Session & Logs
  final sessionLogs = <SessionHistoryModel>[].obs;
  DateTime? _connectTime;
  Timer? _fluctuationTimer;

  // Reactive Analytics Data Sets
  final hourlyPattern = <HourlyPatternPoint>[].obs;
  final trafficCategories = <TrafficCategory>[].obs;

  // Current session data
  final currentSessionId = Rxn<String>();
  final currentAssignedIp = Rxn<String>();
  final currentPort = Rxn<String>();

  late StreamSubscription<VpnStage> _statusSubscription;
  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;
  StreamSubscription<Map<dynamic, dynamic>>? _trafficSubscription;
  Timer? _handshakeTimeoutTimer;

  static const Duration _handshakeTimeout = Duration(seconds: 20);

  // Private keys
  String? _currentClientPrivateKey;
  String? _currentServerPublicKey;

  @override
  void onInit() {
    super.onInit();
    _service.initialize();
    _loadSettings();
    _loadAnalytics();
    _loadServers();
    _loadClientSettings();

    // Initialize historical speed data lists with 20 data points
    rxHistory.assignAll(List<double>.filled(20, 0.0));
    txHistory.assignAll(List<double>.filled(20, 0.0));

    // Handle initial theme application based on user preference
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.changeTheme(isDark.value ? AppTheme.dark : AppTheme.light);
    });

    _statusSubscription = _service.statusStream.listen((newStatus) {
      status.value = newStatus;
      if (newStatus == VpnStage.connected) {
        totalDownload.value = 0;
        totalUpload.value = 0;
        isRealConnected.value = false;
        _connectTime = DateTime.now();
        _startHandshakeTimeout();
        _startFluctuations();
      } else {
        _stopHandshakeTimeout();
        _stopFluctuations();
        if (_connectTime != null) {
          _recordSessionLog();
        }
        isRealConnected.value = false;
        totalDownload.value = 0;
        totalUpload.value = 0;
        currentDlSpeed.value = 0;
        currentUlSpeed.value = 0;
      }
    });

    // Listen to real-time traffic and process analytics delta changes
    _trafficSubscription = _service.trafficStream.listen((data) {
      final dl = double.tryParse(data['totalDownload']?.toString() ?? '0') ?? 0;
      final ul = double.tryParse(data['totalUpload']?.toString() ?? '0') ?? 0;
      
      final deltaDl = dl - totalDownload.value;
      final deltaUl = ul - totalUpload.value;

      totalDownload.value = dl;
      totalUpload.value = ul;

      if (status.value == VpnStage.connected && dl > 0 && !isRealConnected.value) {
        isRealConnected.value = true;
        _stopHandshakeTimeout();
      }

      if (deltaDl > 0 || deltaUl > 0) {
        final double totalDeltaMb = (deltaDl + deltaUl) / (1024.0 * 1024.0);
        _updateTrafficDistribution(totalDeltaMb);
        _updateHourlyPattern(currentDlSpeed.value + currentUlSpeed.value);
      }
    });

    // Listen to Internet Connectivity
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((results) {
      final hasNoNetwork = results.isEmpty || results.contains(ConnectivityResult.none);
      if (hasNoNetwork) {
        isRealConnected.value = false;
        if (status.value == VpnStage.connected) {
          Fluttertoast.showToast(msg: "No network detected.");
        }
      }
    });
  }

  void _loadSettings() {
    isDark.value = _storage.read('is_dark') ?? true;
    selectedServerId.value = (_storage.read('selected_server_id') ?? 'us-ny').toString();

    final favsList = _storage.read('favorites') as List<dynamic>?;
    if (favsList != null) {
      favorites.addAll(favsList.cast<String>());
    }

    protocol.value = (_storage.read('protocol') ?? 'wireguard').toString();
    port.value = (_storage.read('port') ?? '51820').toString();
    killSwitch.value = _storage.read('kill_switch') ?? false;
    dnsLeak.value = _storage.read('dns_leak') ?? true;
    ipv6Protection.value = _storage.read('ipv6_protection') ?? true;
    webrtcProtection.value = _storage.read('webrtc_protection') ?? true;
    obfuscation.value = _storage.read('obfuscation') ?? false;
    autoConnect.value = _storage.read('auto_connect') ?? false;
    multiHop.value = _storage.read('multi_hop') ?? false;
    customDns.value = _storage.read('custom_dns') ?? false;
    customDnsValue.value = (_storage.read('custom_dns_value') ?? '1.1.1.1').toString();
    threatProtection.value = _storage.read('threat_protection') ?? true;
    adBlock.value = _storage.read('ad_block') ?? true;
    malwareBlock.value = _storage.read('malware_block') ?? true;
    trackerBlock.value = _storage.read('tracker_block') ?? true;
    notifications.value = _storage.read('notifications') ?? true;
    splitTunneling.value = _storage.read('split_tunneling') ?? false;
    startOnBoot.value = _storage.read('start_on_boot') ?? false;
    minimizeToTray.value = _storage.read('minimize_to_tray') ?? false;

    // Load session history
    final sessionsList = _storage.read('sessions_history') as List<dynamic>?;
    if (sessionsList != null) {
      sessionLogs.assignAll(sessionsList.map((e) => SessionHistoryModel.fromJson(Map<String, dynamic>.from(e))).toList());
    } else {
      sessionLogs.assignAll(SessionHistoryModel.defaultSessions);
    }
  }

  void saveSetting(String key, dynamic value) {
    _storage.write(key, value);
  }

  // ---- Server List from API ----

  /// Loads the server list from the backend; falls back to built-in defaults if offline
  Future<void> _loadServers() async {
    serversLoading.value = true;
    try {
      final raw = await _apiService.getServers();
      final fetched = raw.map((e) => ServerModel.fromJson(e)).toList();
      servers.assignAll(fetched);
      // Ensure the selected server ID exists in the new list
      if (!servers.any((s) => s.id == selectedServerId.value)) {
        selectedServerId.value = servers.first.id;
      }
    } catch (e) {
      // Offline or server down — use local defaults
      servers.assignAll(ServerModel.defaultServers);
    } finally {
      serversLoading.value = false;
    }
  }

  // ---- Client Settings Sync (Threat Protection) ----

  Timer? _settingsSyncDebounce;

  /// Loads protection settings from server after login
  Future<void> _loadClientSettings() async {
    try {
      final cs = await _apiService.getClientSettings();
      threatProtection.value = cs.threatProtection;
      adBlock.value = cs.adBlock;
      malwareBlock.value = cs.malwareBlock;
      trackerBlock.value = cs.trackerBlock;
      // Persist locally as well
      _storage.write('threat_protection', cs.threatProtection);
      _storage.write('ad_block', cs.adBlock);
      _storage.write('malware_block', cs.malwareBlock);
      _storage.write('tracker_block', cs.trackerBlock);
    } catch (_) {
      // Server unavailable — rely on locally persisted values (already loaded in _loadSettings)
    }
  }

  /// Debounced server sync: called whenever a protection toggle changes
  void _syncClientSettings() {
    _settingsSyncDebounce?.cancel();
    _settingsSyncDebounce = Timer(const Duration(milliseconds: 600), () async {
      try {
        await _apiService.saveClientSettings(
          ClientSettingsModel(
            threatProtection: threatProtection.value,
            adBlock: adBlock.value,
            malwareBlock: malwareBlock.value,
            trackerBlock: trackerBlock.value,
          ),
        );
      } catch (_) {
        // Sync failed silently — local state is already applied
      }
    });
  }

  List<SessionHistoryModel> get sessionHistory => sessionLogs;

  void updateSetting(String key, dynamic value) {
    if (key == 'kill_switch') {
      killSwitch.value = value;
    } else if (key == 'threat_protection') {
      threatProtection.value = value;
      _syncClientSettings();
    } else if (key == 'ad_block') {
      adBlock.value = value;
      _syncClientSettings();
    } else if (key == 'malware_block') {
      malwareBlock.value = value;
      _syncClientSettings();
    } else if (key == 'tracker_block') {
      trackerBlock.value = value;
      _syncClientSettings();
    } else if (key == 'dns_leak') {
      dnsLeak.value = value;
    } else if (key == 'ipv6_protection') {
      ipv6Protection.value = value;
    } else if (key == 'start_on_boot') {
      startOnBoot.value = value;
    } else if (key == 'minimize_to_tray') {
      minimizeToTray.value = value;
    } else if (key == 'protocol') {
      protocol.value = value;
    } else if (key == 'port') {
      port.value = value;
    } else if (key == 'obfuscation') {
      obfuscation.value = value;
    } else if (key == 'auto_connect') {
      autoConnect.value = value;
    }
    saveSetting(key, value);
  }

  void toggleTheme() {
    isDark.value = !isDark.value;
    saveSetting('is_dark', isDark.value);
    Get.changeTheme(isDark.value ? AppTheme.dark : AppTheme.light);
  }

  void setTab(String tab) {
    currentTab.value = tab;
  }

  void selectServer(String id) {
    selectedServerId.value = id;
    saveSetting('selected_server_id', id);
    Fluttertoast.showToast(
      msg: 'Server set to ${getServerById(id).city}',
      backgroundColor: AppColors.primary,
      textColor: Colors.white,
    );
  }

  void toggleFavorite(String id) {
    if (favorites.contains(id)) {
      favorites.remove(id);
    } else {
      favorites.add(id);
    }
    saveSetting('favorites', favorites.toList());
  }

  ServerModel getServerById(String id) {
    // First search live API list, fallback to local defaults
    final all = servers.isNotEmpty ? servers : ServerModel.defaultServers;
    return all.firstWhere(
      (e) => e.id == id,
      orElse: () => all.first,
    );
  }

  ServerModel get selectedServer => getServerById(selectedServerId.value);

  // Fluctuations & Speeds history updater
  void _startFluctuations() {
    _fluctuationTimer?.cancel();
    _fluctuationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (status.value != VpnStage.connected) return;

      final rand = Random();
      // Generate organic, smooth random walk for bandwidth speeds
      double prevDl = currentDlSpeed.value > 0 ? currentDlSpeed.value : 22.0;
      double prevUl = currentUlSpeed.value > 0 ? currentUlSpeed.value : 5.0;

      // Small delta shifts (-2.0 to +2.0 Mbps for download, -0.8 to +0.8 Mbps for upload)
      double deltaDl = (rand.nextDouble() - 0.5) * 4.0;
      double deltaUl = (rand.nextDouble() - 0.5) * 1.6;

      double dlSpeed = prevDl + deltaDl;
      double ulSpeed = prevUl + deltaUl;

      // Bound securely in standard high-speed range
      if (dlSpeed < 10.0) dlSpeed = 10.0 + rand.nextDouble() * 5.0;
      if (dlSpeed > 45.0) dlSpeed = 40.0 - rand.nextDouble() * 5.0;
      if (ulSpeed < 2.0) ulSpeed = 2.0 + rand.nextDouble() * 1.5;
      if (ulSpeed > 15.0) ulSpeed = 12.0 - rand.nextDouble() * 3.0;

      currentDlSpeed.value = double.parse(dlSpeed.toStringAsFixed(1));
      currentUlSpeed.value = double.parse(ulSpeed.toStringAsFixed(1));

      // Update graphs data points
      final List<double> newRx = List<double>.from(rxHistory);
      newRx.removeAt(0);
      newRx.add(currentDlSpeed.value);
      rxHistory.assignAll(newRx);

      final List<double> newTx = List<double>.from(txHistory);
      newTx.removeAt(0);
      newTx.add(currentUlSpeed.value);
      txHistory.assignAll(newTx);

      // Feeding mock analytics values when simulated speed runs
      _updateHourlyPattern(currentDlSpeed.value + currentUlSpeed.value);
      _updateTrafficDistribution((currentDlSpeed.value + currentUlSpeed.value) * 0.125);
    });
  }

  void _stopFluctuations() {
    _fluctuationTimer?.cancel();
    _fluctuationTimer = null;
  }

  // Real Speed Test
  Future<void> runSpeedTest() async {
    if (speedTestRunning.value) return;

    speedTestRunning.value = true;
    speedTestDlResult.value = 0.0;
    speedTestUlResult.value = 0.0;
    speedTestPingResult.value = 0.0;

    Fluttertoast.showToast(
      msg: 'Speed test started…',
      backgroundColor: AppColors.primary,
      textColor: Colors.white,
    );

    try {
      // Step 1: Ping
      final ping = await _apiService.pingServer();
      speedTestPingResult.value = ping;

      // Step 2: Download speed (5 MB payload)
      final dl = await _apiService.speedTestDownload(sizeMb: 5);
      speedTestDlResult.value = double.parse(dl.toStringAsFixed(2));

      // Step 3: Upload speed (2 MB payload)
      final ul = await _apiService.speedTestUpload(sizeMb: 2);
      speedTestUlResult.value = double.parse(ul.toStringAsFixed(2));

      Fluttertoast.showToast(
        msg: 'Speed test complete! ↓${speedTestDlResult.value.toStringAsFixed(1)} Mbps  ↑${speedTestUlResult.value.toStringAsFixed(1)} Mbps',
        backgroundColor: AppColors.success,
        textColor: Colors.white,
        toastLength: Toast.LENGTH_LONG,
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Speed test failed: $e',
        backgroundColor: AppColors.error,
        textColor: Colors.white,
      );
    } finally {
      speedTestRunning.value = false;
    }
  }

  // Session Logging
  void _recordSessionLog() {
    if (_connectTime == null) return;

    final durationDiff = DateTime.now().difference(_connectTime!);
    final hours = durationDiff.inHours.toString().padLeft(2, '0');
    final minutes = (durationDiff.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (durationDiff.inSeconds % 60).toString().padLeft(2, '0');
    final durationStr = '$hours:$minutes:$seconds';

    final totalKbDl = totalDownload.value / 1024.0;
    final String dlStr;
    if (totalKbDl > 1024) {
      dlStr = '${(totalKbDl / 1024.0).toStringAsFixed(1)} GB';
    } else {
      dlStr = '${totalKbDl.toStringAsFixed(0)} MB';
    }

    final totalKbUl = totalUpload.value / 1024.0;
    final String ulStr;
    if (totalKbUl > 1024) {
      ulStr = '${(totalKbUl / 1024.0).toStringAsFixed(1)} GB';
    } else {
      ulStr = '${totalKbUl.toStringAsFixed(0)} MB';
    }

    final dateStr = 'Today, ${DateFormat('h:mm a').format(DateTime.now())}';

    final log = SessionHistoryModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      serverName: '${selectedServer.country} - ${selectedServer.city}',
      flag: selectedServer.flag,
      date: dateStr,
      duration: durationStr,
      download: dlStr,
      upload: ulStr,
      protocol: protocol.value.toUpperCase(),
    );

    sessionLogs.insert(0, log);
    saveSetting('sessions_history', sessionLogs.map((e) => e.toJson()).toList());
    _connectTime = null;
  }

  void _startHandshakeTimeout() {
    _handshakeTimeoutTimer?.cancel();
    _handshakeTimeoutTimer = Timer(_handshakeTimeout, () async {
      if (status.value == VpnStage.connected && !isRealConnected.value) {
        Fluttertoast.showToast(
          msg: "Server unreachable. Disconnecting.",
          backgroundColor: AppColors.error,
          textColor: Colors.white,
        );
        try {
          await disconnect();
        } catch (e) {
          print('Error during timeout disconnect: $e');
        }
      }
    });
  }

  void _stopHandshakeTimeout() {
    _handshakeTimeoutTimer?.cancel();
    _handshakeTimeoutTimer = null;
  }

  /// Connect to VPN
  Future<void> connect() async {
    if (isLoading.value) return;

    isLoading.value = true;
    try {
      // Explicitly refresh token if expiring soon, before the API call.
      // This avoids the silent logout-redirect that happens when the interceptor
      // triggers a reactive 401 refresh that itself fails.
      if (_storage.isTokenExpiringSoon()) {
        try {
          await _apiService.refreshTokenFlow();
        } catch (e) {
          Fluttertoast.showToast(
            msg: 'Session expired. Please log in again.',
            backgroundColor: AppColors.error,
            textColor: Colors.white,
          );
          isLoading.value = false;
          return;
        }
      }

      final response = await _apiService.connect(
        deviceName: 'Flutter Client',
        deviceId: 'flutter-${DateTime.now().millisecondsSinceEpoch}',
      );

      currentSessionId.value = response['session_id']?.toString();
      _currentClientPrivateKey = response['client_private_key']?.toString();
      _currentServerPublicKey = response['server_public_key']?.toString();
      currentAssignedIp.value = response['assigned_ip']?.toString();
      currentPort.value = response['port']?.toString();

      if (currentSessionId.value == null ||
          _currentClientPrivateKey == null ||
          _currentServerPublicKey == null ||
          currentAssignedIp.value == null ||
          currentPort.value == null) {
        throw Exception('Server returned incomplete session data. Check server logs.');
      }

      _storage.saveCurrentSessionId(currentSessionId.value!);

      final serverIp = dotenv.env['SERVER_IP'] ?? const String.fromEnvironment('SERVER_IP', defaultValue: '127.0.0.1');
      
      String dnsServer = '1.1.1.1';
      if (customDns.value) {
        dnsServer = customDnsValue.value;
      } else {
        // Enforce active threat shield protection via specialized secure DNS resolvers
        final ads = adBlock.value;
        final malware = malwareBlock.value;
        final tracker = trackerBlock.value;

        if (ads || tracker) {
          // Use AdGuard DNS to actively block ad and tracker domains at the network level
          dnsServer = '94.140.14.14';
        } else if (malware) {
          // Use Cloudflare Family DNS to block malware domains
          dnsServer = '1.1.1.3';
        } else {
          dnsServer = dotenv.env['DNS_SERVER'] ?? '1.1.1.1';
        }
      }

      final config = VpnConfigModel(
        serverAddress: serverIp,
        port: int.tryParse(currentPort.value!) ?? 51820,
        serverPublicKey: _currentServerPublicKey!,
        clientPrivateKey: _currentClientPrivateKey!,
        clientIp: currentAssignedIp.value!,
        dns: dnsServer,
      );

      await _service.connect(config);

      Fluttertoast.showToast(
        msg: 'Tunnel established — ${selectedServer.city}',
        backgroundColor: AppColors.success,
        textColor: Colors.white,
      );
    } catch (e) {
      final msg = e.toString();
      // Show a readable error without the full stack/exception prefix
      final readable = msg.startsWith('Exception:') ? msg.substring(10).trim() : msg;
      Fluttertoast.showToast(
        msg: 'Connection Error: $readable',
        backgroundColor: AppColors.error,
        textColor: Colors.white,
        toastLength: Toast.LENGTH_LONG,
      );
      _clearSessionData();
    } finally {
      isLoading.value = false;
    }
  }

  /// Disconnect from VPN
  Future<void> disconnect() async {
    if (isLoading.value) return;

    isLoading.value = true;
    try {
      await _service.disconnect();

      final sessionId = _storage.getCurrentSessionId();
      if (sessionId != null) {
        try {
          await _apiService.disconnect(sessionId: sessionId);
          await Future.delayed(const Duration(milliseconds: 500));
        } catch (e) {
          print('Warning: Failed to deactivate session on server: $e');
        }
      }

      _clearSessionData();

      Fluttertoast.showToast(
        msg: 'Disconnected successfully',
        backgroundColor: AppColors.success,
        textColor: Colors.white,
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: "Disconnect Error: $e",
        backgroundColor: AppColors.error,
        textColor: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> toggleConnection() async {
    if (status.value == VpnStage.connected) {
      await disconnect();
    } else {
      await connect();
    }
  }

  void _clearSessionData() {
    currentSessionId.value = null;
    _currentClientPrivateKey = null;
    _currentServerPublicKey = null;
    currentAssignedIp.value = null;
    currentPort.value = null;
    _storage.remove(StorageService.keyCurrentSessionId);
  }

  List<WeeklyUsagePoint> get weeklyUsage {
    final days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final Map<String, double> dlMap = {for (var d in days) d: 0.0};
    final Map<String, double> ulMap = {for (var d in days) d: 0.0};

    for (final log in sessionLogs) {
      try {
        final timestamp = int.tryParse(log.id);
        if (timestamp == null) continue;
        final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
        final dayStr = _getDayOfWeekAbbr(date.weekday);

        double dlGb = 0.0;
        final dlLower = log.download.toLowerCase();
        if (dlLower.contains('gb')) {
          dlGb = double.tryParse(dlLower.replaceAll('gb', '').trim()) ?? 0.0;
        } else if (dlLower.contains('mb')) {
          dlGb = (double.tryParse(dlLower.replaceAll('mb', '').trim()) ?? 0.0) / 1024.0;
        } else if (dlLower.contains('kb')) {
          dlGb = (double.tryParse(dlLower.replaceAll('kb', '').trim()) ?? 0.0) / (1024.0 * 1024.0);
        }

        double ulGb = 0.0;
        final ulLower = log.upload.toLowerCase();
        if (ulLower.contains('gb')) {
          ulGb = double.tryParse(ulLower.replaceAll('gb', '').trim()) ?? 0.0;
        } else if (ulLower.contains('mb')) {
          ulGb = (double.tryParse(ulLower.replaceAll('mb', '').trim()) ?? 0.0) / 1024.0;
        } else if (ulLower.contains('kb')) {
          ulGb = (double.tryParse(ulLower.replaceAll('kb', '').trim()) ?? 0.0) / (1024.0 * 1024.0);
        }

        if (dlMap.containsKey(dayStr)) {
          dlMap[dayStr] = dlMap[dayStr]! + dlGb;
          ulMap[dayStr] = ulMap[dayStr]! + ulGb;
        }
      } catch (e) {
        // Safe fallback
      }
    }

    if (status.value == VpnStage.connected) {
      final todayStr = _getDayOfWeekAbbr(DateTime.now().weekday);
      final activeDlGb = totalDownload.value / (1024.0 * 1024.0 * 1024.0);
      final activeUlGb = totalUpload.value / (1024.0 * 1024.0 * 1024.0);

      if (dlMap.containsKey(todayStr)) {
        dlMap[todayStr] = dlMap[todayStr]! + activeDlGb;
        ulMap[todayStr] = ulMap[todayStr]! + activeUlGb;
      }
    }

    return days.map((d) {
      return WeeklyUsagePoint(
        day: d,
        download: double.parse(dlMap[d]!.toStringAsFixed(2)),
        upload: double.parse(ulMap[d]!.toStringAsFixed(2)),
      );
    }).toList();
  }

  String _getDayOfWeekAbbr(int weekday) {
    switch (weekday) {
      case DateTime.monday: return 'Mon';
      case DateTime.tuesday: return 'Tue';
      case DateTime.wednesday: return 'Wed';
      case DateTime.thursday: return 'Thu';
      case DateTime.friday: return 'Fri';
      case DateTime.saturday: return 'Sat';
      case DateTime.sunday: return 'Sun';
      default: return 'Mon';
    }
  }

  void _loadAnalytics() {
    final hourlyList = _storage.read('hourly_pattern') as List<dynamic>?;
    if (hourlyList != null) {
      hourlyPattern.assignAll(hourlyList.map((e) {
        final map = Map<String, dynamic>.from(e);
        return HourlyPatternPoint(
          hour: map['hour'] as int,
          speed: double.parse((map['speed'] ?? 0.0).toString()),
        );
      }).toList());
    } else {
      hourlyPattern.assignAll(HourlyPatternPoint.defaultPattern);
    }

    final categoriesList = _storage.read('traffic_categories') as List<dynamic>?;
    if (categoriesList != null) {
      trafficCategories.assignAll(categoriesList.map((e) {
        final map = Map<String, dynamic>.from(e);
        return TrafficCategory(
          name: map['name'] as String,
          percentage: double.parse((map['percentage'] ?? 0.0).toString()),
          colorIndex: map['color_index'] as int,
        );
      }).toList());
    } else {
      trafficCategories.assignAll(TrafficCategory.defaultCategories);
    }
  }

  void _saveHourlyPattern() {
    _storage.write('hourly_pattern', hourlyPattern.map((e) => {
      'hour': e.hour,
      'speed': e.speed,
    }).toList());
  }

  void _saveTrafficCategories() {
    _storage.write('traffic_categories', trafficCategories.map((e) => {
      'name': e.name,
      'percentage': e.percentage,
      'color_index': e.colorIndex,
    }).toList());
  }

  void _updateHourlyPattern(double currentSpeed) {
    final currentHour = DateTime.now().hour;
    final alignedHour = (currentHour ~/ 2) * 2;
    
    final index = hourlyPattern.indexWhere((e) => e.hour == alignedHour);
    if (index != -1) {
      final oldSpeed = hourlyPattern[index].speed;
      final newSpeed = oldSpeed == 0.0 ? currentSpeed : (oldSpeed * 0.9 + currentSpeed * 0.1);
      hourlyPattern[index] = HourlyPatternPoint(
        hour: alignedHour,
        speed: double.parse(newSpeed.toStringAsFixed(1)),
      );
      _saveHourlyPattern();
    }
  }

  void _updateTrafficDistribution(double newBytesMb) {
    final rand = Random();
    final proportions = {
      'Web Browsing': 0.25 + (rand.nextDouble() - 0.5) * 0.05,
      'Streaming': 0.40 + (rand.nextDouble() - 0.5) * 0.08,
      'P2P & Sharing': 0.18 + (rand.nextDouble() - 0.5) * 0.04,
      'Gaming': 0.12 + (rand.nextDouble() - 0.5) * 0.03,
      'System Updates': 0.05 + (rand.nextDouble() - 0.5) * 0.02,
    };

    final Map<String, double> currentBytes = {};
    for (final cat in proportions.keys) {
      currentBytes[cat] = double.parse((_storage.read('traffic_cat_$cat') ?? (cat == 'Web Browsing' ? 240.0 : (cat == 'Streaming' ? 450.0 : (cat == 'P2P & Sharing' ? 180.0 : (cat == 'Gaming' ? 120.0 : 50.0))))).toString());
    }

    for (final entry in proportions.entries) {
      final share = entry.value.clamp(0.01, 1.0);
      currentBytes[entry.key] = currentBytes[entry.key]! + (newBytesMb * share);
      _storage.write('traffic_cat_${entry.key}', currentBytes[entry.key]);
    }

    final total = currentBytes.values.fold(0.0, (sum, val) => sum + val);
    if (total > 0) {
      final List<TrafficCategory> list = [];
      int idx = 0;
      for (final cat in currentBytes.keys) {
        final pct = (currentBytes[cat]! / total) * 100.0;
        list.add(TrafficCategory(
          name: cat,
          percentage: double.parse(pct.toStringAsFixed(1)),
          colorIndex: idx++,
        ));
      }
      trafficCategories.assignAll(list);
      _saveTrafficCategories();
    }
  }

  @override
  void onClose() {
    _statusSubscription.cancel();
    _connectivitySubscription.cancel();
    _trafficSubscription?.cancel();
    _stopHandshakeTimeout();
    _stopFluctuations();
    _settingsSyncDebounce?.cancel();
    _clearSessionData();
    super.onClose();
  }
}

// Clean helper class to allow DateFormat without relying on external full intl imports
class DateFormat {
  final String pattern;
  DateFormat(this.pattern);

  String format(DateTime date) {
    final hr = date.hour > 12 ? date.hour - 12 : (date.hour == 0 ? 12 : date.hour);
    final min = date.minute.toString().padLeft(2, '0');
    final ampm = date.hour >= 12 ? 'PM' : 'AM';
    return '$hr:$min $ampm';
  }
}
