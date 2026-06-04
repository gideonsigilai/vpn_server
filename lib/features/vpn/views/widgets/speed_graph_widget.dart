import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../controllers/vpn_controller_v2.dart';
import '../../../../core/theme/app_colors.dart';

class SpeedGraphWidget extends StatelessWidget {
  const SpeedGraphWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      final List<double> rxPoints = controller.rxHistory;
      final List<double> txPoints = controller.txHistory;

      // Stable dynamic scaling: round maximum to the nearest 20 (min 40) to prevent gridlines from jumping
      double maxRaw = 20.0;
      for (final double val in rxPoints) {
        if (val > maxRaw) maxRaw = val;
      }
      for (final double val in txPoints) {
        if (val > maxRaw) maxRaw = val;
      }
      double maxVal = ((maxRaw / 20).ceil() * 20).toDouble();
      if (maxVal < 40) maxVal = 40;

      final List<FlSpot> rxSpots = List<FlSpot>.generate(
        rxPoints.length,
        (i) => FlSpot(i.toDouble(), rxPoints[i]),
      );

      final List<FlSpot> txSpots = List<FlSpot>.generate(
        txPoints.length,
        (i) => FlSpot(i.toDouble(), txPoints[i]),
      );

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
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 12,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BANDWIDTH ACTIVITY',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: textSecondaryColor,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Realtime Throughput',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: textPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                  // Legends
                  Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      _LegendItem(
                        label: 'Down: ${controller.currentDlSpeed.value.toStringAsFixed(1)} Mbps',
                        color: AppColors.primary,
                      ),
                      _LegendItem(
                        label: 'Up: ${controller.currentUlSpeed.value.toStringAsFixed(1)} Mbps',
                        color: AppColors.warning,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // The fl_chart LineChart wrapper
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: false),
                  titlesData: FlTitlesData(
                    show: true,
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 36,
                        interval: maxVal / 2,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) return const SizedBox();
                          return Text(
                            '${value.toInt()} M',
                            style: TextStyle(
                              color: textSecondaryColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  minX: 0,
                  maxX: 19,
                  minY: 0,
                  maxY: maxVal,
                  lineTouchData: const LineTouchData(enabled: false),
                  lineBarsData: [
                    // Download Speed (Indigo)
                    LineChartBarData(
                      spots: rxSpots,
                      isCurved: true,
                      color: AppColors.primary,
                      barWidth: 2,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.primary.withValues(alpha: 0.06),
                      ),
                    ),
                    // Upload Speed (Warning / Amber)
                    LineChartBarData(
                      spots: txSpots,
                      isCurved: true,
                      color: AppColors.warning,
                      barWidth: 2,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.warning.withValues(alpha: 0.06),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;

  const _LegendItem({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
