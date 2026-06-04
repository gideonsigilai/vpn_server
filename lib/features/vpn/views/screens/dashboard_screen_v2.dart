import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wireguard_flutter_plus/wireguard_flutter_plus.dart';
import '../../controllers/vpn_controller_v2.dart';
import '../../models/server_model.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/routes/app_routes.dart';

// Import our custom widgets
import '../widgets/vpn_navigation.dart';
import '../widgets/stat_pill_widget.dart';
import '../widgets/speed_graph_widget.dart';
import '../widgets/world_map_widget.dart';
import '../widgets/analytics_charts.dart';
import '../widgets/server_list_item.dart';
import '../widgets/settings_components.dart';
import '../widgets/dashboard_components.dart';

class DashboardScreenV2 extends GetView<VpnControllerV2> {
  const DashboardScreenV2({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final currentTab = controller.currentTab.value;

      final Color bgColor = isDark ? AppColors.darkBackground : AppColors.lightBackground;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

      // Detect if desktop/wide screen
      final bool isWide = MediaQuery.of(context).size.width >= 900;

      return Scaffold(
        backgroundColor: bgColor,
        drawer: !isWide ? const Drawer(child: VpnSidebarWidget()) : null,
        appBar: AppBar(
          title: Text(
            currentTab.toUpperCase(),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: textPrimaryColor,
              letterSpacing: 1.5,
            ),
          ),
          backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          foregroundColor: textPrimaryColor,
          elevation: 0,
          leading: !isWide
              ? Builder(
                  builder: (context) => IconButton(
                    icon: const Icon(Icons.menu),
                    onPressed: () => Scaffold.of(context).openDrawer(),
                  ),
                )
              : null,
          actions: [
            IconButton(
              icon: Icon(
                isDark ? Icons.light_mode : Icons.dark_mode,
                color: AppColors.primary,
              ),
              onPressed: controller.toggleTheme,
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                if (controller.status.value == VpnStage.connected) {
                  await controller.disconnect();
                }
                final storage = Get.find<StorageService>();
                await storage.clearAuthData();
                Get.offAllNamed(AppRoutes.login);
              },
            ),
          ],
        ),
        body: SafeArea(
          child: Row(
            children: [
              if (isWide) const VpnSidebarWidget(),
              Expanded(
                child: Container(
                  color: bgColor,
                  child: _buildTabBody(currentTab, isWide),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: !isWide ? const VpnBottomNavBar() : null,
      );
    });
  }

  Widget _buildTabBody(String tab, bool isWide) {
    switch (tab) {
      case 'dashboard':
        return _DashboardView(isWide: isWide);
      case 'servers':
        return const _ServersView();
      case 'analytics':
        return _AnalyticsView(isWide: isWide);
      case 'settings':
        return const _SettingsView();
      default:
        return _DashboardView(isWide: isWide);
    }
  }
}

// ======================== DASHBOARD TAB VIEW ========================
class _DashboardView extends StatelessWidget {
  final bool isWide;

  const _DashboardView({required this.isWide});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final double totalDl = controller.totalDownload.value;
      final double totalUl = controller.totalUpload.value;
      final selectedServer = controller.selectedServer;

      final Widget statsRow = GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: isWide ? 2 : 1,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 3.5,
        children: [
          StatPillWidget(
            icon: Icons.arrow_downward,
            label: 'Total Download',
            value: _formatBytes(totalDl),
            iconColor: AppColors.primary,
          ),
          StatPillWidget(
            icon: Icons.arrow_upward,
            label: 'Total Upload',
            value: _formatBytes(totalUl),
            iconColor: AppColors.warning,
          ),
        ],
      );

      final Widget connectionDetailsCard = Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: controller.isDark.value ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: controller.isDark.value ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ACTIVE LOCATION',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  selectedServer.flag,
                  style: const TextStyle(fontSize: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedServer.city,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        selectedServer.country,
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${selectedServer.ping}ms',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

      if (isWide) {
        // Desktop Layout (Split Grid Columns)
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    const VpnPowerButton(),
                    const SizedBox(height: 24),
                    connectionDetailsCard,
                    const SizedBox(height: 24),
                    statsRow,
                    const SizedBox(height: 24),
                    const SpeedTestCard(),
                    const SizedBox(height: 24),
                    const ThreatProtectionCard(),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 6,
                child: Column(
                  children: const [
                    WorldMapWidget(),
                    SizedBox(height: 24),
                    SpeedGraphWidget(),
                    SizedBox(height: 24),
                    SecurityStatusCard(),
                  ],
                ),
              ),
            ],
          ),
        );
      } else {
        // Mobile Layout (Vertical List Scroll)
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const VpnPowerButton(),
              const SizedBox(height: 24),
              connectionDetailsCard,
              const SizedBox(height: 16),
              statsRow,
              const SizedBox(height: 16),
              const WorldMapWidget(),
              const SizedBox(height: 16),
              const SpeedGraphWidget(),
              const SizedBox(height: 16),
              const SpeedTestCard(),
              const SizedBox(height: 16),
              const SecurityStatusCard(),
              const SizedBox(height: 16),
              const ThreatProtectionCard(),
            ],
          ),
        );
      }
    });
  }

  String _formatBytes(double bytes) {
    if (bytes < 1024) return '${bytes.toStringAsFixed(0)} B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

// ======================== SERVERS TAB VIEW ========================
class _ServersView extends StatelessWidget {
  const _ServersView();

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();
    final TextEditingController searchController = TextEditingController();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      final String query = controller.searchQuery.value.toLowerCase();
      // Use live API server list; fall back gracefully while loading
      final List<ServerModel> allServers =
          controller.servers.isNotEmpty ? controller.servers : ServerModel.defaultServers;

      final List<ServerModel> filtered = allServers.where((server) {
        return server.city.toLowerCase().contains(query) ||
            server.country.toLowerCase().contains(query);
      }).toList();

      final List<ServerModel> recommended = filtered.where((s) => s.recommended).toList();
      final List<ServerModel> standard = filtered.where((s) => !s.recommended).toList();

      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Search input bar
          TextField(
            controller: searchController,
            onChanged: (val) => controller.searchQuery.value = val,
            style: TextStyle(color: textPrimaryColor),
            decoration: InputDecoration(
              hintText: 'Search VPN nodes by city or country...',
              prefixIcon: Icon(Icons.search, color: textSecondaryColor),
              filled: true,
              fillColor: cardColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.primary),
              ),
            ),
          ),
          if (controller.serversLoading.value)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            ),
          const SizedBox(height: 24),
          // Recommended section
          if (recommended.isNotEmpty) ...[
            Text(
              'RECOMMENDED LOCATIONS',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: textSecondaryColor,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),
            ...recommended.map((s) => ServerListItemWidget(server: s)),
            const SizedBox(height: 20),
          ],
          // All Locations section
          if (standard.isNotEmpty) ...[
            Text(
              'ALL GLOBAL NODES',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: textSecondaryColor,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),
            ...standard.map((s) => ServerListItemWidget(server: s)),
          ],
          if (filtered.isEmpty && !controller.serversLoading.value)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Text(
                  'No VPN locations found matching "$query"',
                  style: TextStyle(color: textSecondaryColor),
                ),
              ),
            ),
        ],
      );
    });
  }
}

// ======================== ANALYTICS TAB VIEW ========================
class _AnalyticsView extends StatelessWidget {
  final bool isWide;

  const _AnalyticsView({required this.isWide});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      final history = controller.sessionHistory;

      final Widget chartsWrapper = isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(child: UsageChartWidget()),
                const SizedBox(width: 20),
                const Expanded(child: PatternChartWidget()),
              ],
            )
          : Column(
              children: [
                const UsageChartWidget(),
                const SizedBox(height: 16),
                const PatternChartWidget(),
              ],
            );

      final Widget historyList = Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'CONNECTION HISTORY LOGS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: textSecondaryColor,
                  letterSpacing: 1.1,
                ),
              ),
            ),
            const Divider(height: 1),
            if (history.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No session history recorded yet.',
                    style: TextStyle(color: textSecondaryColor, fontSize: 13),
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: history.length,
                separatorBuilder: (context, i) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final log = history[i];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    title: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          log.serverName,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: textPrimaryColor,
                          ),
                        ),
                        Text(
                          '${log.download} ↓ / ${log.upload} ↑',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Duration: ${log.duration}',
                            style: TextStyle(fontSize: 11, color: textSecondaryColor),
                          ),
                          Text(
                            log.date,
                            style: TextStyle(fontSize: 10, color: textSecondaryColor),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      );

      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Stat Overview Cards
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: isWide ? 4 : 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 2.2,
            children: [
              StatPillWidget(
                icon: Icons.shield_outlined,
                label: 'Secured Sessions',
                value: '${history.length + 3}',
              ),
              StatPillWidget(
                icon: Icons.speed,
                label: 'Avg Speed',
                value: '42.8 Mbps',
              ),
              StatPillWidget(
                icon: Icons.cloud_done_outlined,
                label: 'Active Days',
                value: '14 Days',
              ),
              StatPillWidget(
                icon: Icons.wifi_protected_setup_sharp,
                label: 'Integrity',
                value: '100% SECURE',
                iconColor: AppColors.success,
              ),
            ],
          ),
          const SizedBox(height: 20),
          chartsWrapper,
          const SizedBox(height: 20),
          const TrafficChartWidget(),
          const SizedBox(height: 20),
          historyList,
        ],
      );
    });
  }
}

// ======================== SETTINGS TAB VIEW ========================
class _SettingsView extends StatelessWidget {
  const _SettingsView();

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // 1. Connection Protocol Section
          SettingsSectionWidget(
            title: 'CONNECTION PROTOCOL',
            icon: Icons.swap_calls,
            children: [
              SettingsRowWidget(
                title: 'VPN Protocol Selector',
                description: 'Switch between optimized tunnel transmission protocols.',
                trailing: DropdownButton<String>(
                  value: controller.protocol.value,
                  dropdownColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  underline: const SizedBox(),
                  style: TextStyle(
                    color: textPrimaryColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'wireguard', child: Text('WireGuard (Default)')),
                    DropdownMenuItem(value: 'openvpn', child: Text('OpenVPN (TCP)')),
                    DropdownMenuItem(value: 'ikev2', child: Text('IKEv2')),
                  ],
                  onChanged: (val) {
                    if (val != null) controller.protocol.value = val;
                  },
                ),
              ),
            ],
          ),

          // 2. Security Shield Section
          SettingsSectionWidget(
            title: 'SECURITY SHIELD',
            icon: Icons.verified_user_outlined,
            children: [
              SettingsRowWidget(
                title: 'Automatic Kill Switch',
                description: 'Blocks all network access if the VPN connection drops unexpectedly.',
                trailing: Switch(
                  value: controller.killSwitch.value,
                  onChanged: (val) => controller.updateSetting('kill_switch', val),
                  activeThumbColor: AppColors.primary,
                ),
              ),
              SettingsRowWidget(
                title: 'Threat Protection',
                description: 'Master toggle for all threat blocking features.',
                trailing: Switch(
                  value: controller.threatProtection.value,
                  onChanged: (val) => controller.updateSetting('threat_protection', val),
                  activeThumbColor: AppColors.primary,
                ),
              ),
              SettingsRowWidget(
                title: 'Ad Blocker',
                description: 'Blocks intrusive and tracking advertisements network-wide.',
                trailing: Switch(
                  value: controller.adBlock.value,
                  onChanged: (val) => controller.updateSetting('ad_block', val),
                  activeThumbColor: AppColors.primary,
                ),
              ),
              SettingsRowWidget(
                title: 'Malware Protection',
                description: 'Blocks connections to known malicious and phishing domains.',
                trailing: Switch(
                  value: controller.malwareBlock.value,
                  onChanged: (val) => controller.updateSetting('malware_block', val),
                  activeThumbColor: AppColors.primary,
                ),
              ),
              SettingsRowWidget(
                title: 'Tracker Blocker',
                description: 'Prevents analytics and tracking scripts from following you.',
                trailing: Switch(
                  value: controller.trackerBlock.value,
                  onChanged: (val) => controller.updateSetting('tracker_block', val),
                  activeThumbColor: AppColors.primary,
                ),
              ),
              SettingsRowWidget(
                title: 'DNS Leak Prevention',
                description: 'Routes all name resolution requests securely through encrypted VPN DNS servers.',
                trailing: Switch(
                  value: controller.dnsLeak.value,
                  onChanged: (val) => controller.updateSetting('dns_leak', val),
                  activeThumbColor: AppColors.primary,
                ),
              ),
              SettingsRowWidget(
                title: 'IPv6 Protection Support',
                description: 'Disables or tunnels IPv6 leaks proactively to preserve total anonymity.',
                trailing: Switch(
                  value: controller.ipv6Protection.value,
                  onChanged: (val) => controller.updateSetting('ipv6_protection', val),
                  activeThumbColor: AppColors.primary,
                ),
              ),
            ],
          ),

          // 3. Application System Configuration
          SettingsSectionWidget(
            title: 'APPLICATION PREFERENCES',
            icon: Icons.palette_outlined,
            children: [
              SettingsRowWidget(
                title: 'Dark Mode System Interface',
                description: 'Toggle visual aesthetics preference immediately.',
                trailing: Switch(
                  value: controller.isDark.value,
                  onChanged: (val) => controller.toggleTheme(),
                  activeThumbColor: AppColors.primary,
                ),
              ),
              SettingsRowWidget(
                title: 'Launch on Boot',
                description: 'Start and initialize the client securely on system startup.',
                trailing: Switch(
                  value: controller.startOnBoot.value,
                  onChanged: (val) => controller.updateSetting('start_on_boot', val),
                  activeThumbColor: AppColors.primary,
                ),
              ),
              SettingsRowWidget(
                title: 'Minimize to System Tray',
                description: 'Closing the app window hides it securely in the system tray area.',
                trailing: Switch(
                  value: controller.minimizeToTray.value,
                  onChanged: (val) => controller.updateSetting('minimize_to_tray', val),
                  activeThumbColor: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      );
    });
  }
}
