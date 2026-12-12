import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/image_utils.dart';
import 'offline_banner.dart';

class _NavItem {
  final AppTab tab;
  final String label;
  final String group;
  final IconData icon;

  const _NavItem({
    required this.tab,
    required this.label,
    required this.group,
    required this.icon,
  });
}

const List<_NavItem> _navItems = [
  _NavItem(
    tab: AppTab.dashboard,
    label: 'Dashboard',
    group: 'Overview',
    icon: Icons.dashboard_rounded,
  ),
  _NavItem(
    tab: AppTab.invoices,
    label: 'Normal Invoice',
    group: 'Billing & Sales',
    icon: Icons.receipt_long_rounded,
  ),
  _NavItem(
    tab: AppTab.customers,
    label: 'Customers',
    group: 'Billing & Sales',
    icon: Icons.people_alt_rounded,
  ),
  _NavItem(
    tab: AppTab.payments,
    label: 'Payments',
    group: 'Billing & Sales',
    icon: Icons.payments_rounded,
  ),
  _NavItem(
    tab: AppTab.calculator,
    label: 'Cost Calculator',
    group: 'Costing & Profit',
    icon: Icons.calculate_rounded,
  ),
  _NavItem(
    tab: AppTab.expenses,
    label: 'Expenses',
    group: 'Costing & Profit',
    icon: Icons.account_balance_wallet_rounded,
  ),
  _NavItem(
    tab: AppTab.pnl,
    label: 'Monthly P&L',
    group: 'Costing & Profit',
    icon: Icons.bar_chart_rounded,
  ),
  _NavItem(
    tab: AppTab.reports,
    label: 'Month-End Reports',
    group: 'Costing & Profit',
    icon: Icons.summarize_rounded,
  ),
  _NavItem(
    tab: AppTab.settings,
    label: 'Settings',
    group: 'System',
    icon: Icons.settings_rounded,
  ),
];

String tabTitle(AppTab tab) {
  return _navItems
      .firstWhere((e) => e.tab == tab, orElse: () => _navItems.first)
      .label;
}

class AppShell extends StatefulWidget {
  final AppState appState;
  final Widget child;

  const AppShell({
    super.key,
    required this.appState,
    required this.child,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _sidebarCollapsed = false;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 960;
    final activeTab = widget.appState.activeTab;

    return PopScope(
      canPop: !widget.appState.canPopTabHistory,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          widget.appState.popTab();
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: NetzoneColors.bgLight,
        drawer: isWide
            ? null
            : Drawer(
                backgroundColor: NetzoneColors.navyPrimary,
                child: _SidebarContent(
                  appState: widget.appState,
                  collapsed: false,
                  onSelectTab: (t) {
                    Navigator.of(context).pop();
                    widget.appState.navigateTo(t);
                  },
                ),
              ),
        body: SafeArea(
          bottom: true,
          child: Row(
            children: [
              if (isWide)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: _sidebarCollapsed ? 76 : 246,
                  color: NetzoneColors.navyPrimary,
                  child: _SidebarContent(
                    appState: widget.appState,
                    collapsed: _sidebarCollapsed,
                    onToggleCollapse: () =>
                        setState(() => _sidebarCollapsed = !_sidebarCollapsed),
                    onSelectTab: widget.appState.navigateTo,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    // Top App Bar
                    Container(
                      height: 58,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: const BoxDecoration(
                        color: NetzoneColors.cardWhite,
                        border: Border(
                          bottom: BorderSide(color: NetzoneColors.borderSubtle),
                        ),
                      ),
                      child: Row(
                        children: [
                          if (!isWide)
                            IconButton(
                              onPressed: () =>
                                  _scaffoldKey.currentState?.openDrawer(),
                              icon: const Icon(
                                Icons.menu_rounded,
                                color: NetzoneColors.navyPrimary,
                              ),
                              tooltip: 'Menu',
                            ),
                          Expanded(
                            child: Text(
                              tabTitle(activeTab),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: NetzoneColors.navyPrimary,
                              ),
                            ),
                          ),
                          if (activeTab != AppTab.invoices)
                            ElevatedButton.icon(
                              onPressed: widget.appState.triggerNewInvoice,
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: Text(isWide ? 'New Invoice' : 'Invoice'),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!widget.appState.isOnline) const OfflineBanner(),
                    Expanded(
                      child: widget.child,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarContent extends StatelessWidget {
  final AppState appState;
  final bool collapsed;
  final VoidCallback? onToggleCollapse;
  final ValueChanged<AppTab> onSelectTab;

  const _SidebarContent({
    required this.appState,
    required this.collapsed,
    this.onToggleCollapse,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    final settings = appState.settings;
    final email = appState.user?.email ?? '';
    String? lastGroup;

    return SafeArea(
      child: Column(
        children: [
          // Brand Header
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? 10 : 16,
              vertical: 16,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              ),
            ),
            child: Row(
              mainAxisAlignment: collapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              children: [
                if (!collapsed)
                  Expanded(
                    child: Row(
                      children: [
                        buildBrandImageWidget(
                          settings.logoWhiteUrl,
                          fallbackAsset: defaultWhiteLogoAssetPath,
                          height: 32,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            settings.businessName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (onToggleCollapse != null)
                  IconButton(
                    onPressed: onToggleCollapse,
                    icon: Icon(
                      collapsed
                          ? Icons.chevron_right_rounded
                          : Icons.chevron_left_rounded,
                      color: NetzoneColors.textMutedDark,
                    ),
                    tooltip: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
                  ),
              ],
            ),
          ),

          // Navigation List
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              children: [
                for (final item in _navItems) ...[
                  if (!collapsed && item.group != lastGroup) ...[
                    Builder(
                      builder: (_) {
                        lastGroup = item.group;
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                          child: Text(
                            item.group.toUpperCase(),
                            style: const TextStyle(
                              color: NetzoneColors.textMutedDark,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.7,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Material(
                      color: appState.activeTab == item.tab
                          ? NetzoneColors.navySecondary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(9),
                        onTap: () => onSelectTab(item.tab),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: collapsed ? 0 : 12,
                            vertical: 11,
                          ),
                          child: Row(
                            mainAxisAlignment: collapsed
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.start,
                            children: [
                              Icon(
                                item.icon,
                                size: 20,
                                color: appState.activeTab == item.tab
                                    ? Colors.white
                                    : NetzoneColors.textSoftLight,
                              ),
                              if (!collapsed) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: appState.activeTab == item.tab
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: appState.activeTab == item.tab
                                          ? Colors.white
                                          : NetzoneColors.textSoftLight,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Footer User Info & Sign Out
          Container(
            padding: EdgeInsets.all(collapsed ? 10 : 14),
            decoration: BoxDecoration(
              color: NetzoneColors.navyDeep,
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              ),
            ),
            child: collapsed
                ? IconButton(
                    onPressed: appState.signOut,
                    icon: const Icon(
                      Icons.logout_rounded,
                      color: NetzoneColors.textSoftLight,
                    ),
                    tooltip: 'Sign Out',
                  )
                : Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: NetzoneColors.navyAccent,
                        child: Text(
                          email.isNotEmpty ? email[0].toUpperCase() : 'N',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Owner Account',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: NetzoneColors.textMutedDark,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: appState.signOut,
                        icon: const Icon(
                          Icons.logout_rounded,
                          size: 19,
                          color: NetzoneColors.textSoftLight,
                        ),
                        tooltip: 'Sign Out',
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
