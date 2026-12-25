import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../screens/login_screen.dart';
import '../screens/settings_screen.dart';
import 'modern_ui.dart';
import 'role_switcher_action.dart';

class SaasNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const SaasNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

/// Clean, Aadhaar-inspired public-service responsive shell (no Voice Assistant).
class SaasDashboardShell extends StatefulWidget {
  final String portalTitle;
  final String roleLabel;
  final IconData roleIcon;
  final List<SaasNavItem> navItems;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final Widget body;
  final List<Widget> extraActions;
  final List<Widget> extraSidebarItems;

  const SaasDashboardShell({
    super.key,
    required this.portalTitle,
    required this.roleLabel,
    required this.roleIcon,
    required this.navItems,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.body,
    this.extraActions = const [],
    this.extraSidebarItems = const [],
  });

  @override
  State<SaasDashboardShell> createState() => _SaasDashboardShellState();
}

class _SaasDashboardShellState extends State<SaasDashboardShell> {
  bool _collapsed = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;
    final isDesktop = MediaQuery.of(context).size.width >= 960;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentLabel = widget.navItems[widget.selectedIndex].label;
    final userName = auth.user?['full_name']?.toString() ?? widget.roleLabel;
    final userEmail = auth.user?['email']?.toString() ?? '';

    Widget buildSidebar({required bool isDrawer}) {
      final compact = !isDrawer && _collapsed;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        width: compact ? 76 : 248,
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(right: BorderSide(color: Theme.of(context).dividerColor)),
        ),
        child: Column(
          children: [
            Container(
              height: 66,
              padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 16),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
              ),
              child: Row(
                children: [
                  BrandLogoMark(size: 36, icon: widget.roleIcon),
                  if (!compact) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'FoodResQ Nexus',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            widget.roleLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  for (int i = 0; i < widget.navItems.length; i++)
                    _SidebarTile(
                      icon: widget.selectedIndex == i
                          ? widget.navItems[i].selectedIcon
                          : widget.navItems[i].icon,
                      label: widget.navItems[i].label,
                      selected: widget.selectedIndex == i,
                      compact: compact,
                      onTap: () {
                        widget.onSelectIndex(i);
                        if (isDrawer) Navigator.pop(context);
                      },
                    ),
                  if (widget.extraSidebarItems.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(),
                    ),
                    ...widget.extraSidebarItems,
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(),
                  ),
                  _SidebarTile(
                    icon: Icons.settings_outlined,
                    label: l10n.settingsTitle,
                    selected: false,
                    compact: compact,
                    onTap: () {
                      if (isDrawer) Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SettingsScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.all(compact ? 10 : 12),
              decoration: BoxDecoration(
                color: isDark ? scheme.surfaceContainerLow : const Color(0xFFF7F9F8),
                border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: isDark
                        ? scheme.primary.withValues(alpha: 0.22)
                        : const Color(0xFFE5F5ED),
                    child: Text(
                      userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                      style: TextStyle(color: scheme.primary, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            userName,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (userEmail.isNotEmpty)
                            Text(
                              userEmail,
                              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.logoutBtn,
                      icon: Icon(Icons.logout, size: 19, color: scheme.error),
                      onPressed: () async {
                        await auth.logout();
                        if (context.mounted) {
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(builder: (_) => const LoginScreen()),
                            (_) => false,
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      drawer: isDesktop ? null : Drawer(child: SafeArea(child: buildSidebar(isDrawer: true))),
      appBar: AppBar(
        leading: isDesktop
            ? IconButton(
                tooltip: _collapsed ? 'Expand Menu' : 'Collapse Menu',
                icon: Icon(_collapsed ? Icons.menu_open : Icons.menu),
                onPressed: () => setState(() => _collapsed = !_collapsed),
              )
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.portalTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(
              '${widget.roleLabel} • $currentLabel',
              style: TextStyle(
                fontSize: 11,
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          const RoleSwitcherAction(),
          const NotificationsButton(),
          ...widget.extraActions,
          if (isDesktop)
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: l10n.settingsTitle,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Row(
        children: [
          if (isDesktop) buildSidebar(isDrawer: false),
          Expanded(child: widget.body),
        ],
      ),
      bottomNavigationBar: isDesktop
          ? null
          : NavigationBar(
              selectedIndex: widget.selectedIndex,
              onDestinationSelected: widget.onSelectIndex,
              destinations: [
                for (final item in widget.navItems)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon),
                    label: item.label,
                  ),
              ],
            ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _SidebarTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = selected
        ? (isDark ? scheme.primary.withValues(alpha: 0.2) : const Color(0xFFE5F5ED))
        : Colors.transparent;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: 11),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 21,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              if (!compact) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? scheme.primary : scheme.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
