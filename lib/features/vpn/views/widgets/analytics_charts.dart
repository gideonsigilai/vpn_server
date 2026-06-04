import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../controllers/vpn_controller_v2.dart';
import '../../models/analytics_model.dart';
import '../../../../core/theme/app_colors.dart';

class UsageChartWidget extends StatelessWidget {
  const UsageChartWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      final List<WeeklyUsagePoint> data = controller.weeklyUsage;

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
              'DATA TRANSFER HISTORY',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: textSecondaryColor,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Weekly Usage Breakdown',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textPrimaryColor,
                  ),
                ),
                // Legends
                Row(
                  children: [
                    _ChartLegend(label: 'Download', color: AppColors.primary),
                    const SizedBox(width: 12),
                    _ChartLegend(label: 'Upload', color: AppColors.warning),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: 15,
                  barTouchData: BarTouchData(enabled: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    show: true,
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            '${value.toInt()}GB',
                            style: TextStyle(
                              color: textSecondaryColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final int index = value.toInt();
                          if (index < 0 || index >= data.length) return const SizedBox();
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              data[index].day,
                              style: TextStyle(
                                color: textSecondaryColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(data.length, (i) {
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: data[i].download,
                          color: AppColors.primary,
                          width: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        BarChartRodData(
                          toY: data[i].upload,
                          color: AppColors.warning,
                          width: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class PatternChartWidget extends StatelessWidget {
  const PatternChartWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      final List<HourlyPatternPoint> data = controller.hourlyPattern;

      final List<FlSpot> spots = List<FlSpot>.generate(
        data.length,
        (i) => FlSpot(data[i].hour.toDouble(), data[i].speed),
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
            Text(
              'NETWORK SPEED DYNAMICS',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: textSecondaryColor,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Today's Hourly Pattern",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: textPrimaryColor,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 180,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  lineTouchData: const LineTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    show: true,
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            '${value.toInt()}M',
                            style: TextStyle(
                              color: textSecondaryColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 4,
                        getTitlesWidget: (value, meta) {
                          final int hour = value.toInt();
                          final String label;
                          if (hour == 12) {
                            label = '12 PM';
                          } else if (hour == 0) {
                            label = '12 AM';
                          } else if (hour > 12) {
                            label = '${hour - 12} PM';
                          } else {
                            label = '$hour AM';
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              label,
                              style: TextStyle(
                                color: textSecondaryColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  minX: 0,
                  maxX: 22,
                  minY: 0,
                  maxY: 100,
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: AppColors.primary,
                      barWidth: 2.5,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.primary.withValues(alpha: 0.06),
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

class TrafficChartWidget extends StatelessWidget {
  const TrafficChartWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      final List<TrafficCategory> data = controller.trafficCategories;

      final List<Color> colors = [
        AppColors.primary,
        AppColors.warning,
        AppColors.info,
        AppColors.success,
        AppColors.error,
      ];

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
              'CONTENT CLASSIFICATION',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: textSecondaryColor,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Traffic Distribution",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: textPrimaryColor,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: SizedBox(
                    height: 150,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 3,
                        centerSpaceRadius: 40,
                        sections: List.generate(data.length, (i) {
                          return PieChartSectionData(
                            color: colors[data[i].colorIndex % colors.length],
                            value: data[i].percentage,
                            title: '${data[i].percentage.toInt()}%',
                            radius: 30,
                            titleStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 6,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: List.generate(data.length, (i) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: colors[data[i].colorIndex % colors.length],
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                data[i].name,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimaryColor,
                                ),
                              ),
                            ),
                            Text(
                              '${data[i].percentage.toInt()}%',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: textSecondaryColor,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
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

class _ChartLegend extends StatelessWidget {
  final String label;
  final Color color;

  const _ChartLegend({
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
            borderRadius: BorderRadius.circular(2),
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
