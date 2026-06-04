import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wireguard_flutter_plus/wireguard_flutter_plus.dart';
import '../../controllers/vpn_controller_v2.dart';
import '../../../../core/theme/app_colors.dart';

class VpnPowerButton extends StatefulWidget {
  const VpnPowerButton({super.key});

  @override
  State<VpnPowerButton> createState() => _VpnPowerButtonState();
}

class _VpnPowerButtonState extends State<VpnPowerButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final stage = controller.status.value;
      final isDark = controller.isDark.value;
      final isConnected = stage == VpnStage.connected;
      final isConnecting = stage == VpnStage.connecting || controller.isLoading.value;

      Color ringColor = isDark ? Colors.white12 : Colors.black12;
      Color coreColor = isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04);
      Color iconColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      if (isConnected) {
        ringColor = AppColors.success.withValues(alpha: 0.2);
        coreColor = AppColors.success.withValues(alpha: 0.1);
        iconColor = AppColors.success;
      } else if (isConnecting) {
        ringColor = AppColors.warning.withValues(alpha: 0.2);
        coreColor = AppColors.warning.withValues(alpha: 0.1);
        iconColor = AppColors.warning;
      }

      String statusText = 'DISCONNECTED';
      Color statusColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
      String subText = 'Tap to establish secure tunnel';

      if (isConnected) {
        if (controller.isRealConnected.value) {
          statusText = 'SECURELY CONNECTED';
          statusColor = AppColors.success;
          subText = 'Connection Verified & Encrypted';
        } else {
          statusText = 'NO INTERNET ACCESS';
          statusColor = AppColors.error;
          subText = 'Handshake pending response';
        }
      } else if (isConnecting) {
        statusText = 'ESTABLISHING TUNNEL';
        statusColor = AppColors.warning;
        subText = 'Configuring WireGuard interface';
      }

      return GestureDetector(
        onTap: controller.toggleConnection,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  // Outer radar ring
                  Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: ringColor, width: 2),
                    ),
                  ),
                  // Inner glowing core
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: coreColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isConnected
                            ? (controller.isRealConnected.value ? AppColors.success : AppColors.error)
                            : (isConnecting ? AppColors.warning : (isDark ? AppColors.darkBorder : AppColors.lightBorder)),
                        width: 3,
                      ),
                    ),
                    child: Icon(
                      Icons.power_settings_new_rounded,
                      color: isConnected
                          ? (controller.isRealConnected.value ? AppColors.success : AppColors.error)
                          : iconColor,
                      size: 48,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subText,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class SpeedTestCard extends StatelessWidget {
  const SpeedTestCard({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      final isRunning = controller.speedTestRunning.value;

      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PERFORMANCE PROFILING',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: textSecondaryColor,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Network Speed Test',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textPrimaryColor,
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: 32,
                  child: ElevatedButton(
                    onPressed: isRunning ? null : controller.runSpeedTest,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child: Text(
                      isRunning ? 'Running...' : 'Run Test',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _SpeedMetric(
                    label: 'Ping',
                    value: isRunning ? '--' : '${controller.speedTestPingResult.value.toStringAsFixed(0)} ms',
                    icon: Icons.timer_outlined,
                    iconColor: AppColors.info,
                  ),
                ),
                Container(width: 1, height: 40, color: borderColor),
                Expanded(
                  child: _SpeedMetric(
                    label: 'Download',
                    value: isRunning ? '--' : '${controller.speedTestDlResult.value.toStringAsFixed(1)} Mbps',
                    icon: Icons.download_outlined,
                    iconColor: AppColors.primary,
                  ),
                ),
                Container(width: 1, height: 40, color: borderColor),
                Expanded(
                  child: _SpeedMetric(
                    label: 'Upload',
                    value: isRunning ? '--' : '${controller.speedTestUlResult.value.toStringAsFixed(1)} Mbps',
                    icon: Icons.upload_outlined,
                    iconColor: AppColors.warning,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }
}

class _SpeedMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;

  const _SpeedMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: iconColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class ThreatProtectionCard extends StatelessWidget {
  const ThreatProtectionCard({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      final allEnabled = controller.adBlock.value &&
          controller.malwareBlock.value &&
          controller.trackerBlock.value;

      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'THREAT PROTECTION',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: textSecondaryColor,
                    letterSpacing: 1.1,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                  decoration: BoxDecoration(
                    color: allEnabled
                        ? AppColors.success.withValues(alpha: 0.1)
                        : (isDark ? Colors.white10 : Colors.black12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    allEnabled ? 'ALL ACTIVE' : 'PARTIAL',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: allEnabled ? AppColors.success : textSecondaryColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Protection Controls',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: textPrimaryColor,
              ),
            ),
            const SizedBox(height: 16),
            // Ad Blocker Row
            _ProtectionToggleRow(
              icon: Icons.block,
              label: 'Ad Blocker',
              description: 'Block intrusive ads',
              isEnabled: controller.adBlock.value,
              onChanged: (val) => controller.updateSetting('ad_block', val),
            ),
            Divider(height: 1, color: borderColor),
            // Malware Protection Row
            _ProtectionToggleRow(
              icon: Icons.bug_report_outlined,
              label: 'Malware Protection',
              description: 'Block malicious domains',
              isEnabled: controller.malwareBlock.value,
              onChanged: (val) => controller.updateSetting('malware_block', val),
            ),
            Divider(height: 1, color: borderColor),
            // Tracker Blocker Row
            _ProtectionToggleRow(
              icon: Icons.track_changes,
              label: 'Tracker Blocker',
              description: 'Stop tracking scripts',
              isEnabled: controller.trackerBlock.value,
              onChanged: (val) => controller.updateSetting('tracker_block', val),
            ),
          ],
        ),
      );
    });
  }
}

class _ProtectionToggleRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final bool isEnabled;
  final ValueChanged<bool> onChanged;

  const _ProtectionToggleRow({
    required this.icon,
    required this.label,
    required this.description,
    required this.isEnabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: isEnabled ? AppColors.success : Colors.grey,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(
                  description,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          Switch(
            value: isEnabled,
            onChanged: onChanged,
            activeThumbColor: AppColors.success,
          ),
        ],
      ),
    );
  }
}


class SecurityStatusCard extends StatelessWidget {
  const SecurityStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SECURITY COMPLIANCE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: textSecondaryColor,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Active Security Protocols',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: textPrimaryColor,
              ),
            ),
            const SizedBox(height: 20),
            _SecurityItemRow(
              label: 'Connection Protocol',
              value: controller.protocol.value.toUpperCase(),
              icon: Icons.security,
            ),
            _SecurityItemRow(
              label: 'Automatic Kill Switch',
              value: controller.killSwitch.value ? 'Enabled' : 'Disabled',
              icon: Icons.toggle_on_outlined,
              isActive: controller.killSwitch.value,
            ),
            _SecurityItemRow(
              label: 'DNS Leak Protection',
              value: controller.dnsLeak.value ? 'Protected' : 'Unprotected',
              icon: Icons.dns_outlined,
              isActive: controller.dnsLeak.value,
            ),
            _SecurityItemRow(
              label: 'IPv6 Protection',
              value: controller.ipv6Protection.value ? 'Protected' : 'Unprotected',
              icon: Icons.network_wifi_outlined,
              isActive: controller.ipv6Protection.value,
            ),
          ],
        ),
      );
    });
  }
}

class _SecurityItemRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool? isActive;

  const _SecurityItemRow({
    required this.label,
    required this.value,
    required this.icon,
    this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final Color valueColor = isActive == null
        ? AppColors.primary
        : (isActive! ? AppColors.success : AppColors.error);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
