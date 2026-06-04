import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/vpn_controller_v2.dart';
import '../../models/server_model.dart';
import '../../../../core/theme/app_colors.dart';

class WorldMapWidget extends StatefulWidget {
  const WorldMapWidget({super.key});

  @override
  State<WorldMapWidget> createState() => _WorldMapWidgetState();
}

class _WorldMapWidgetState extends State<WorldMapWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      final selectedServer = controller.selectedServer;

      return Container(
        height: 310,
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              // Abstract dot-grid background and server nodes
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return CustomPaint(
                    size: Size.infinite,
                    painter: WorldMapPainter(
                      selectedServer: selectedServer,
                      pulseVal: _pulseController.value,
                      isDark: isDark,
                    ),
                  );
                },
              ),
              // Compact selected server card overlay
              Positioned(
                bottom: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Text(
                        selectedServer.flag,
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            selectedServer.city,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: textPrimaryColor,
                            ),
                          ),
                          Text(
                            selectedServer.country,
                            style: TextStyle(
                              fontSize: 10,
                              color: textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 6),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.success.withValues(alpha: 0.12)
                              : AppColors.success.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${selectedServer.ping}ms',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class WorldMapPainter extends CustomPainter {
  final ServerModel selectedServer;
  final double pulseVal;
  final bool isDark;

  WorldMapPainter({
    required this.selectedServer,
    required this.pulseVal,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Color gridColor = isDark
        ? AppColors.darkTextSecondary.withValues(alpha: 0.04)
        : AppColors.lightTextSecondary.withValues(alpha: 0.05);

    // 1. Draw a clean background dot-matrix grid (representing geographic latitude/longitude grid)
    final double spacing = 12.0;
    final Paint gridPaint = Paint()
      ..color = gridColor
      ..style = PaintingStyle.fill;

    for (double x = spacing / 2; x < size.width; x += spacing) {
      for (double y = spacing / 2; y < size.height; y += spacing) {
        // Simple shape checks to cluster dots visually in basic continent shapes
        if (_isContinentPoint(x / size.width, y / size.height)) {
          canvas.drawCircle(Offset(x, y), 1.5, gridPaint);
        }
      }
    }

    // 2. Draw all default servers
    final Paint serverPaint = Paint()
      ..color = isDark ? Colors.white.withValues(alpha: 0.5) : Colors.black.withValues(alpha: 0.3)
      ..style = PaintingStyle.fill;

    for (final server in ServerModel.defaultServers) {
      if (server.id == selectedServer.id) continue;

      final offset = _mapCoordinates(server.latitude, server.longitude, size);
      canvas.drawCircle(offset, 4.0, serverPaint);
    }

    // 3. Draw active/selected server with pulse rings
    final offset = _mapCoordinates(selectedServer.latitude, selectedServer.longitude, size);

    // Inner glowing core
    final Paint corePaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.fill;
    canvas.drawCircle(offset, 6.0, corePaint);

    // Pulse Ring 1
    final Paint pulse1 = Paint()
      ..color = AppColors.primary.withValues(alpha: (1.0 - pulseVal).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(offset, 6.0 + (pulseVal * 16), pulse1);

    // Pulse Ring 2
    final double pulseVal2 = (pulseVal + 0.5) % 1.0;
    final Paint pulse2 = Paint()
      ..color = AppColors.primary.withValues(alpha: (1.0 - pulseVal2).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(offset, 6.0 + (pulseVal2 * 16), pulse2);
  }

  // Simple mathematical representation of abstract global landmasses
  bool _isContinentPoint(double x, double y) {
    // North America & South America
    if (x > 0.1 && x < 0.35) {
      if (y > 0.18 && y < 0.42 && x < 0.32) return true; // North America
      if (y >= 0.42 && y < 0.85 && x > 0.2 && x < 0.32 - (y - 0.42) * 0.15) return true; // South America
    }
    // Eurasia & Africa
    if (x > 0.42 && x < 0.8) {
      if (y > 0.12 && y < 0.48 && x > 0.45) return true; // Eurasia
      if (y >= 0.48 && y < 0.82 && x < 0.62 - (y - 0.48) * 0.15) return true; // Africa
    }
    // Australia
    if (x > 0.78 && x < 0.95 && y > 0.6 && y < 0.82) return true;
    // Greenland / Northern islands
    if (x > 0.28 && x < 0.4 && y > 0.08 && y < 0.18) return true;

    return false;
  }

  // Projects [lat, lng] coordinates onto a 2D canvas size using simple mapping
  Offset _mapCoordinates(double lat, double lng, Size size) {
    // Latitude ranges roughly from 70 to -40 mapped on canvas height
    final double yNorm = 1.0 - (lat + 40.0) / 110.0;
    // Longitude ranges roughly from -120 to 155 mapped on canvas width
    final double xNorm = (lng + 120.0) / 275.0;

    final double x = (xNorm * size.width).clamp(0.0, size.width);
    final double y = (yNorm * size.height).clamp(0.0, size.height);

    return Offset(x, y);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
