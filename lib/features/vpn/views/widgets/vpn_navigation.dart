import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wireguard_flutter_plus/wireguard_flutter_plus.dart';
import '../../controllers/vpn_controller_v2.dart';
import '../../../../core/theme/app_colors.dart';

class VpnSidebarWidget extends StatelessWidget {
  const VpnSidebarWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final currentTab = controller.currentTab.value;
      final isConnected = controller.status.value == VpnStage.connected;

      final Color bgColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color textPrimaryColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final Color textSecondaryColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      return Container(
        width: 260,
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(right: BorderSide(color: borderColor)),
        ),
        child: Column(
          children: [
            // Logo & Header
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
              child: Row(
                children: [
                  Image.asset(
                    'assets/logos/logo_no_bg.png',
                    width: 32,
                    height: 32,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'ANTIGRAVITY',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: textPrimaryColor,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Navigation Menu
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _SidebarItem(
                    title: 'Dashboard',
                    icon: Icons.dashboard_outlined,
                    activeIcon: Icons.dashboard,
                    isSelected: currentTab == 'dashboard',
                    onTap: () => controller.setTab('dashboard'),
                    isDark: isDark,
                  ),
                  const SizedBox(height: 4),
                  _SidebarItem(
                    title: 'Servers',
                    icon: Icons.public_outlined,
                    activeIcon: Icons.public,
                    isSelected: currentTab == 'servers',
                    onTap: () => controller.setTab('servers'),
                    isDark: isDark,
                  ),
                  const SizedBox(height: 4),
                  _SidebarItem(
                    title: 'Analytics',
                    icon: Icons.analytics_outlined,
                    activeIcon: Icons.analytics,
                    isSelected: currentTab == 'analytics',
                    onTap: () => controller.setTab('analytics'),
                    isDark: isDark,
                  ),
                  const SizedBox(height: 4),
                  _SidebarItem(
                    title: 'Settings',
                    icon: Icons.settings_outlined,
                    activeIcon: Icons.settings,
                    isSelected: currentTab == 'settings',
                    onTap: () => controller.setTab('settings'),
                    isDark: isDark,
                  ),
                ],
              ),
            ),
            // Quick Status Card
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isConnected ? AppColors.success : AppColors.error,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isConnected ? 'SECURELY PROTECTED' : 'UNPROTECTED',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isConnected ? AppColors.success : AppColors.error,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isConnected
                          ? 'Your connection is encrypted.'
                          : 'Encrypt your web traffic now.',
                      style: TextStyle(
                        fontSize: 11,
                        color: textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Theme Switcher & User Settings
            Divider(color: borderColor, height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isDark ? 'Dark Mode' : 'Light Mode',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: textPrimaryColor,
                    ),
                  ),
                  IconButton(
                    onPressed: controller.toggleTheme,
                    icon: Icon(
                      isDark ? Icons.light_mode : Icons.dark_mode,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _SidebarItem extends StatelessWidget {
  final String title;
  final IconData icon;
  final IconData activeIcon;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isDark;

  const _SidebarItem({
    required this.title,
    required this.icon,
    required this.activeIcon,
    required this.isSelected,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final Color activeColor = AppColors.primary;
    final Color inactiveColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final Color itemColor = isSelected ? activeColor : inactiveColor;
    final Color bgActiveColor = isDark
        ? activeColor.withValues(alpha: 0.08)
        : activeColor.withValues(alpha: 0.06);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? bgActiveColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: itemColor,
              size: 20,
            ),
            const SizedBox(width: 14),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
                    : itemColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VpnBottomNavBar extends StatelessWidget {
  const VpnBottomNavBar({super.key});

  @override
  Widget build(BuildContext context) {
    final VpnControllerV2 controller = Get.find<VpnControllerV2>();

    return Obx(() {
      final isDark = controller.isDark.value;
      final currentTab = controller.currentTab.value;

      final Color bgColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final Color borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      final Color activeColor = AppColors.primary;
      final Color inactiveColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      return Container(
        height: 64,
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(top: BorderSide(color: borderColor)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _NavBarButton(
              icon: Icons.dashboard_outlined,
              activeIcon: Icons.dashboard,
              label: 'Dashboard',
              isSelected: currentTab == 'dashboard',
              onTap: () => controller.setTab('dashboard'),
              activeColor: activeColor,
              inactiveColor: inactiveColor,
            ),
            _NavBarButton(
              icon: Icons.public_outlined,
              activeIcon: Icons.public,
              label: 'Servers',
              isSelected: currentTab == 'servers',
              onTap: () => controller.setTab('servers'),
              activeColor: activeColor,
              inactiveColor: inactiveColor,
            ),
            _NavBarButton(
              icon: Icons.analytics_outlined,
              activeIcon: Icons.analytics,
              label: 'Analytics',
              isSelected: currentTab == 'analytics',
              onTap: () => controller.setTab('analytics'),
              activeColor: activeColor,
              inactiveColor: inactiveColor,
            ),
            _NavBarButton(
              icon: Icons.settings_outlined,
              activeIcon: Icons.settings,
              label: 'Settings',
              isSelected: currentTab == 'settings',
              onTap: () => controller.setTab('settings'),
              activeColor: activeColor,
              inactiveColor: inactiveColor,
            ),
          ],
        ),
      );
    });
  }
}

class _NavBarButton extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Color activeColor;
  final Color inactiveColor;

  const _NavBarButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.activeColor,
    required this.inactiveColor,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isSelected ? activeIcon : icon,
            color: isSelected ? activeColor : inactiveColor,
            size: 22,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? activeColor : inactiveColor,
            ),
          ),
        ],
      ),
    );
  }
}
