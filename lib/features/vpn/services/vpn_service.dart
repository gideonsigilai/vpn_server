import 'package:wireguard_flutter_plus/wireguard_flutter_plus.dart';
import '../models/vpn_config_model.dart';

class VpnService {
  final _wireguard = WireGuardFlutter.instance;

  bool _isInitialized = false;

  Future<void> initialize() async {
    if (_isInitialized) {
      print(
        'WireGuard already initialized, skipping duplicate initialize call.',
      );
      return;
    }
    print('Initializing WireGuard native interface: wgclient');
    await _wireguard.initialize(interfaceName: 'wgclient');
    _isInitialized = true;
  }

  Future<void> connect(VpnConfigModel config) async {
    // Ensure clean state before connecting
    try {
      await _wireguard.stopVpn();
      await Future.delayed(const Duration(milliseconds: 500));
    } catch (_) {
      // Ignore errors if already disconnected
    }

    // Initialize the interface name once if not already initialized
    await initialize();
    await Future.delayed(const Duration(milliseconds: 200));

    final wgConfig =
        '''
[Interface]
PrivateKey = ${config.clientPrivateKey}
Address = ${config.clientIp}/32
DNS = ${config.dns}

[Peer]
PublicKey = ${config.serverPublicKey}
Endpoint = ${config.serverAddress}:${config.port}
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
''';

    print('=== WireGuard Config ===');
    print('Client IP: ${config.clientIp}/32');
    print('Server Endpoint: ${config.serverAddress}:${config.port}');
    print('Server Public Key: ${config.serverPublicKey.substring(0, 20)}...');
    print('PersistentKeepalive: 25');
    print('========================');

    await _wireguard.startVpn(
      serverAddress: config.serverAddress,
      wgQuickConfig: wgConfig,
      providerBundleIdentifier: 'com.example.vpn_client',
    );

    print('WireGuard startVpn() called successfully');
  }

  Future<void> disconnect() async {
    try {
      await _wireguard.stopVpn();
      // Give the system time to clean up the interface
      await Future.delayed(const Duration(milliseconds: 800));
    } catch (e) {
      // Log but don't throw - disconnection should always succeed
      print('Disconnect warning: $e');
    }
  }

  Stream<VpnStage> get statusStream => _wireguard.vpnStageSnapshot;

  /// Real-time traffic stats emitted by the WireGuard engine.
  ///
  /// Each event is a map with keys: `downloadSpeed`, `uploadSpeed`,
  /// `totalDownload`, `totalUpload`, `duration`. The total counters are the
  /// authoritative signal that the peer is actually responding: if
  /// `totalDownload` stays at 0, the server never answered our handshake.
  Stream<Map<dynamic, dynamic>> get trafficStream => _wireguard.trafficSnapshot;
}
