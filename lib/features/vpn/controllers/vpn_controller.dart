import 'dart:async';
import 'package:get/get.dart';
import 'package:wireguard_flutter_plus/wireguard_flutter_plus.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/vpn_config_model.dart';
import '../services/vpn_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/storage_service.dart';

class VpnController extends GetxController {
  final VpnService _service = Get.find<VpnService>();
  final StorageService _storage = Get.find<StorageService>();

  final status = VpnStage.disconnected.obs;
  final isRealConnected = false.obs;
  final isLoading = false.obs;

  // Bytes received from the server in the current session. As long as this is
  // zero while the tunnel is up, the server has not responded to a handshake.
  final totalDownload = 0.0.obs;
  final totalUpload = 0.0.obs;

  late StreamSubscription<VpnStage> _statusSubscription;
  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;
  StreamSubscription<Map<dynamic, dynamic>>? _trafficSubscription;
  Timer? _handshakeTimeoutTimer;

  // How long to wait after the WireGuard tunnel reports "connected" for the
  // first byte to come back from the server. If nothing arrives within this
  // window the peer is treated as unreachable and we auto-disconnect.
  static const Duration _handshakeTimeout = Duration(seconds: 15);

  // Form Controllers
  final serverAddressController = TextEditingController();
  final portController = TextEditingController();
  final serverPublicKeyController = TextEditingController();
  final clientPrivateKeyController = TextEditingController();
  final clientIpController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    _loadConfigFromAuth();
    _service.initialize();

    // Listen to WireGuard Stage
    _statusSubscription = _service.statusStream.listen((newStatus) {
      status.value = newStatus;
      if (newStatus == VpnStage.connected) {
        // The OS tunnel is up locally, but that does NOT mean the server is
        // reachable. Reset traffic counters for the new session and start the
        // handshake timeout: if no bytes come back from the server within the
        // window, auto-disconnect.
        totalDownload.value = 0;
        totalUpload.value = 0;
        isRealConnected.value = false;
        _startHandshakeTimeout();
      } else {
        _stopHandshakeTimeout();
        isRealConnected.value = false;
        totalDownload.value = 0;
        totalUpload.value = 0;
      }
    });

    // Listen to real-time traffic from the WireGuard engine. Any bytes
    // downloaded means the server actually responded to our handshake; that
    // is the only authoritative signal for a real VPN connection.
    _trafficSubscription = _service.trafficStream.listen((data) {
      final dl = double.tryParse(data['totalDownload']?.toString() ?? '0') ?? 0;
      final ul = double.tryParse(data['totalUpload']?.toString() ?? '0') ?? 0;
      totalDownload.value = dl;
      totalUpload.value = ul;

      if (status.value == VpnStage.connected &&
          dl > 0 &&
          !isRealConnected.value) {
        isRealConnected.value = true;
        _stopHandshakeTimeout();
      }
    });

    // Listen to Internet Connectivity
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      results,
    ) {
      final hasNoNetwork =
          results.isEmpty || results.contains(ConnectivityResult.none);
      if (hasNoNetwork) {
        isRealConnected.value = false;
        if (status.value == VpnStage.connected) {
          Fluttertoast.showToast(msg: "No network detected.");
        }
      }
    });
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
          await _service.disconnect();
        } catch (_) {
          // Best-effort: ignore disconnect errors triggered by the timeout.
        }
      }
    });
  }

  void _stopHandshakeTimeout() {
    _handshakeTimeoutTimer?.cancel();
    _handshakeTimeoutTimer = null;
  }

  void _loadConfigFromAuth() async {
    final serverIp =
        dotenv.env['SERVER_IP'] ??
        const String.fromEnvironment('SERVER_IP', defaultValue: '127.0.0.1');

    serverAddressController.text = serverIp;
    portController.text = '51820';
    // Note: In V2, keys are obtained via /api/connect, not stored permanently
    // This is a placeholder until VPN Controller V2 is integrated
  }

  void _saveConfig() {
    _storage.write('server_address', serverAddressController.text);
    _storage.write('port', int.tryParse(portController.text) ?? 51820);
    _storage.write('server_public_key', serverPublicKeyController.text);
    _storage.write('client_private_key', clientPrivateKeyController.text);
    _storage.write('client_ip', clientIpController.text);
  }

  // Reject obviously broken configs before we even touch the tunnel.
  String? _validateConfig() {
    final serverAddr = serverAddressController.text.trim();
    final clientIp = clientIpController.text.trim();
    final pubKey = serverPublicKeyController.text.trim();
    final privKey = clientPrivateKeyController.text.trim();

    if (serverAddr.isEmpty) return "Server address is required.";
    if (pubKey.isEmpty) return "Server public key is required.";
    if (privKey.isEmpty) return "Client private key is required.";
    if (clientIp.isEmpty) return "Client IP is required.";
    // Client and server VPN IPs must differ, otherwise the kernel routes
    // packets to the local TUN interface instead of through the tunnel.
    if (clientIp == '10.0.0.1') {
      return "Client IP cannot be 10.0.0.1 (that is the server's VPN IP).";
    }
    if (int.tryParse(portController.text) == null) {
      return "Port must be a number.";
    }
    return null;
  }

  Future<void> toggleConnection() async {
    if (isLoading.value) return;

    isLoading.value = true;
    try {
      if (status.value == VpnStage.connected) {
        await _service.disconnect();
      } else {
        final err = _validateConfig();
        if (err != null) {
          Fluttertoast.showToast(
            msg: err,
            backgroundColor: AppColors.error,
            textColor: Colors.white,
          );
          return;
        }
        _saveConfig();
        final config = VpnConfigModel(
          serverAddress: serverAddressController.text.trim(),
          port: int.parse(portController.text),
          serverPublicKey: serverPublicKeyController.text.trim(),
          clientPrivateKey: clientPrivateKeyController.text.trim(),
          clientIp: clientIpController.text.trim(),
        );
        await _service.connect(config);
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: "VPN Error: $e",
        backgroundColor: AppColors.error,
        textColor: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _statusSubscription.cancel();
    _connectivitySubscription.cancel();
    _trafficSubscription?.cancel();
    _stopHandshakeTimeout();
    serverAddressController.dispose();
    portController.dispose();
    serverPublicKeyController.dispose();
    clientPrivateKeyController.dispose();
    clientIpController.dispose();
    super.onClose();
  }
}
