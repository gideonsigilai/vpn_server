class VpnConfigModel {
  final String serverAddress;
  final int port;
  final String serverPublicKey;
  final String clientPrivateKey;
  final String clientIp;
  final String dns;

  const VpnConfigModel({
    required this.serverAddress,
    required this.port,
    required this.serverPublicKey,
    required this.clientPrivateKey,
    required this.clientIp,
    this.dns = '1.1.1.1',
  });

  factory VpnConfigModel.fromJson(Map<String, dynamic> json) {
    return VpnConfigModel(
      serverAddress: json['server_address'] as String,
      port: json['port'] as int,
      serverPublicKey: json['server_public_key'] as String,
      clientPrivateKey: json['client_private_key'] as String,
      clientIp: json['client_ip'] as String,
      dns: json['dns'] as String? ?? '1.1.1.1',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'server_address': serverAddress,
      'port': port,
      'server_public_key': serverPublicKey,
      'client_private_key': clientPrivateKey,
      'client_ip': clientIp,
      'dns': dns,
    };
  }
}
