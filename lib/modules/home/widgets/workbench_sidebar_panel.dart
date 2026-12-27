import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/models/home_workbench_layout.dart';
import 'package:oasx/modules/home/widgets/log_center_panel.dart';
import 'package:oasx/modules/home/widgets/resources_panel.dart';
import 'package:oasx/modules/home/widgets/statistics_panel.dart';
import 'package:oasx/translation/i18n_content.dart';

/// Hosts the desktop right sidebar for statistics, logs, and resources.
///
/// Tabs are created lazily on first visit and kept alive via [IndexedStack]
/// so switching tabs avoids redundant reloads and preserves scroll position.
class WorkbenchSidebarPanel extends StatefulWidget {
  /// Creates the right workbench sidebar.
  const WorkbenchSidebarPanel({
    super.key,
    required this.controller,
    required this.scriptName,
  });

  /// Dashboard controller that owns sidebar tab state.
  final HomeDashboardController controller;

  /// Active script rendered by the sidebar.
  final String scriptName;

  @override
  State<WorkbenchSidebarPanel> createState() => _WorkbenchSidebarPanelState();
}

class _WorkbenchSidebarPanelState extends State<WorkbenchSidebarPanel> {
  final Set<HomeWorkbenchTab> _visitedTabs = <HomeWorkbenchTab>{};

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Obx(() {
          final tabs = widget.controller.workbenchSidebarTabsFor(
            HomeWorkbenchLayoutMode.threePane,
          );
          final currentTab = widget.controller.displayedWorkbenchSidebarTabFor(
            HomeWorkbenchLayoutMode.threePane,
          );
          _visitedTabs.add(currentTab);
          final currentIndex = tabs.indexOf(currentTab);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: tabs
                    .map(
                      (tab) => ChoiceChip(
                        label: Text(_tabLabel(tab)),
                        showCheckmark: false,
                        selected: currentTab == tab,
                        onSelected: (_) => widget.controller
                            .setActiveWorkbenchSidebarTabValue(tab),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: currentIndex < 0
                    ? const SizedBox.shrink()
                    : IndexedStack(
                        index: currentIndex,
                        children: tabs
                            .map(
                              (tab) => _visitedTabs.contains(tab)
                                  ? _buildTabBody(tab)
                                  : const SizedBox.shrink(),
                            )
                            .toList(growable: false),
                      ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildTabBody(HomeWorkbenchTab tab) {
    return switch (tab) {
      HomeWorkbenchTab.stats => const ScriptStatisticsPanel(),
      HomeWorkbenchTab.logs => LogCenterPanel(scriptName: widget.scriptName),
      HomeWorkbenchTab.resources =>
        ResourcesPanel(scriptName: widget.scriptName),
      _ => const SizedBox.shrink(),
    };
  }

  /// Resolves a localized label for one sidebar tab.
  String _tabLabel(HomeWorkbenchTab value) {
    return switch (value) {
      HomeWorkbenchTab.stats => I18n.homeStatsTab.tr,
      HomeWorkbenchTab.logs => I18n.log.tr,
      HomeWorkbenchTab.resources => I18n.homeResourcesTab.tr,
      _ => '',
    };
  }
}
