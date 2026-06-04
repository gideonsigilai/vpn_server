import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wireguard_flutter_plus/wireguard_flutter_plus.dart';
import '../../controllers/vpn_controller.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_colors.dart';

class VpnScreen extends GetView<VpnController> {
  const VpnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.appName)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStatusCard(),
            const SizedBox(height: 16),
            _buildConfigForm(),
            const SizedBox(height: 24),
            _buildConnectButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return Obx(() {
      final stage = controller.status.value;
      final isConnected = stage == VpnStage.connected;
      final isReal = controller.isRealConnected.value;

      Color color;
      String statusText;
      String subText = '';

      if (isConnected) {
        if (isReal) {
          color = AppColors.success;
          statusText = AppStrings.realConnected;
          subText = 'Connection Verified';
        } else {
          color = AppColors.error;
          statusText = AppStrings.noInternet;
          subText = 'Waiting for handshake...';
        }
      } else if (stage == VpnStage.connecting || controller.isLoading.value) {
        color = AppColors.warning;
        statusText = AppStrings.connecting;
        subText = 'Establishing tunnel...';
      } else {
        color = AppColors.textSecondary;
        statusText = AppStrings.disconnected;
        subText = 'Tap to connect';
      }

      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              _buildStatusIcon(isConnected, isReal, color),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    Text(
                      subText,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildStatusIcon(bool isConnected, bool isReal, Color color) {
    if (isConnected && isReal) {
      return Icon(Icons.verified_user, color: color, size: 32);
    }
    if (isConnected && !isReal) {
      return const SizedBox(
        width: 32,
        height: 32,
        child: CircularProgressIndicator(strokeWidth: 3),
      );
    }
    return Icon(Icons.vpn_lock, color: color, size: 32);
  }

  Widget _buildConfigForm() {
    return Column(
      children: [
        TextField(
          controller: controller.serverAddressController,
          decoration: const InputDecoration(
            labelText: AppStrings.serverAddress,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller.portController,
          decoration: const InputDecoration(labelText: AppStrings.port),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller.serverPublicKeyController,
          decoration: const InputDecoration(
            labelText: AppStrings.serverPublicKey,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller.clientPrivateKeyController,
          decoration: const InputDecoration(
            labelText: AppStrings.clientPrivateKey,
          ),
          obscureText: true,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller.clientIpController,
          decoration: const InputDecoration(labelText: AppStrings.clientIp),
        ),
      ],
    );
  }

  Widget _buildConnectButton() {
    return Obx(() {
      final stage = controller.status.value;
      final isTunnelUp = stage == VpnStage.connected;
      final isReal = controller.isRealConnected.value;

      // Treat the tunnel as "active" for the toggle when it is either fully
      // verified OR still waiting for handshake. In the waiting state the
      // label reads "Cancel" so the user is not misled into thinking the
      // connection is established.
      final String label;
      if (isTunnelUp && isReal) {
        label = AppStrings.disconnect;
      } else if (isTunnelUp && !isReal) {
        label = 'Cancel';
      } else {
        label = AppStrings.connect;
      }

      return ElevatedButton(
        onPressed: controller.isLoading.value
            ? null
            : controller.toggleConnection,
        style: ElevatedButton.styleFrom(
          backgroundColor: isTunnelUp ? AppColors.error : AppColors.primary,
        ),
        child: Text(label),
      );
    });
  }
}
