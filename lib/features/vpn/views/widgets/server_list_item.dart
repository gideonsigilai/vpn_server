import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wireguard_flutter_plus/wireguard_flutter_plus.dart';
import '../../controllers/vpn_controller_v2.dart';
import '../../models/server_model.dart';
import '../../../../core/theme/app_colors.dart';

class ServerListItemWidget extends StatelessWidget {
  final ServerModel server;

  const ServerListItemWidget({
    super.key,
    required this.server,
  });

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final isSelected = controller.selectedServerId.value == server.id;
      final isConnected = controller.status.value == VpnStage.connected && isSelected;
      final isFavorite = controller.favorites.contains(server.id);

      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      // Color coding for ping and load
      final Color loadColor = server.load < 40
          ? AppColors.success
          : (server.load < 70 ? AppColors.warning : AppColors.error);

      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : borderColor,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            // Favorite Button
            IconButton(
              icon: Icon(
                isFavorite ? Icons.star : Icons.star_border,
                color: isFavorite ? AppColors.warning : textSecondaryColor,
              ),
              onPressed: () => controller.toggleFavorite(server.id),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            const SizedBox(width: 12),
            // Flag
            Text(
              server.flag,
              style: const TextStyle(fontSize: 24),
            ),
            const SizedBox(width: 16),
            // City / Country & Badges
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        server.city,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: textPrimaryColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Recommended/Best badge
                      if (server.recommended)
                        _ServerBadge(
                          label: 'BEST',
                          color: isDark
                              ? AppColors.success.withValues(alpha: 0.12)
                              : AppColors.success.withValues(alpha: 0.08),
                          textColor: AppColors.success,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        server.country,
                        style: TextStyle(
                          fontSize: 11,
                          color: textSecondaryColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Feature Badges
                      if (server.p2p)
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(Icons.swap_vertical_circle_outlined, size: 12, color: AppColors.info),
                        ),
                      if (server.streaming)
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(Icons.movie_outlined, size: 12, color: AppColors.info),
                        ),
                      if (server.multihop)
                        const Icon(Icons.layers_outlined, size: 12, color: AppColors.info),
                    ],
                  ),
                ],
              ),
            ),
            // Ping & Load Bars
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.signal_cellular_alt,
                      size: 12,
                      color: loadColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${server.ping} ms',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: textPrimaryColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      'Load: ${server.load}%',
                      style: TextStyle(
                        fontSize: 10,
                        color: textSecondaryColor,
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Utilitarian Load Level indicator bar
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white10 : Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: server.load / 100.0,
                        child: Container(
                          decoration: BoxDecoration(
                            color: loadColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(width: 16),
            // Action Switch / Connect Button
            SizedBox(
              height: 32,
              child: ElevatedButton(
                onPressed: controller.isLoading.value
                    ? null
                    : () {
                        if (isSelected) {
                          controller.toggleConnection();
                        } else {
                          controller.selectServer(server.id);
                          if (controller.status.value == VpnStage.connected) {
                            // Reconnect cleanly to selected server
                            controller.disconnect().then((_) => controller.connect());
                          }
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: isConnected
                      ? AppColors.error
                      : (isSelected ? AppColors.primary : (isDark ? Colors.white10 : Colors.black12)),
                  foregroundColor: isConnected
                      ? Colors.white
                      : (isSelected ? Colors.white : textPrimaryColor),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                child: Text(
                  isConnected ? 'Disconnect' : (isSelected ? 'Connect' : 'Select'),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _ServerBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;

  const _ServerBadge({
    required this.label,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 8,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }
}
