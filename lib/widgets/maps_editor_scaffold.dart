import 'package:flutter/material.dart';
import '../model/export_phase.dart';
import '../model/project.dart';
import 'creation_steps.dart';
import 'editor_app_bar.dart';
import 'editor_export_overlay.dart';
import 'editor_timeline.dart';
import 'editor_workspace.dart';

class MapsEditorScaffold extends StatelessWidget {
  final Widget inspector;
  final Widget? previewAction;
  final EditorTimeline? timeline;
  final EditorSection section;
  final bool saveFailed;
  final VoidCallback onExport;
  final ReelProject project;
  final bool dirty;
  final bool exporting;
  final String status;
  final ExportPhase exportPhase;
  final double? progress;
  final double exportPosition;
  final String exportFormat;
  final bool cancelled;
  final VoidCallback onCancelExport;
  final VoidCallback onBack;
  final VoidCallback onSave;
  final ValueChanged<String> onMenuSelected;
  final ValueChanged<EditorSection> onSectionSelected;
  final EditorPreviewBuilder previewBuilder;
  final Widget captureStage;
  final Widget exportPreview;

  const MapsEditorScaffold({
    super.key,
    required this.inspector,
    this.previewAction,
    this.timeline,
    required this.section,
    required this.saveFailed,
    required this.onExport,
    required this.project,
    required this.dirty,
    required this.exporting,
    required this.status,
    required this.exportPhase,
    required this.progress,
    required this.exportPosition,
    required this.exportFormat,
    required this.cancelled,
    required this.onCancelExport,
    required this.onBack,
    required this.onSave,
    required this.onMenuSelected,
    required this.onSectionSelected,
    required this.previewBuilder,
    required this.captureStage,
    required this.exportPreview,
  });

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      canPop: !exporting && !dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !exporting && dirty) onBack();
      },
      child: Stack(
        children: [
          captureStage,
          Scaffold(
            appBar: EditorAppBar(
              title: project.title,
              saveFailed: saveFailed,
              onExport: onExport,
              dirty: dirty,
              exporting: exporting,
              onBack: onBack,
              onSave: onSave,
              onMenuSelected: onMenuSelected,
              menuItems: EditorAppBar.standardMenuItems(
                extra: const [
                  PopupMenuItem(
                    value: 'settings',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.tune_outlined),
                      title: Text('Advanced · Google Maps'),
                    ),
                  ),
                ],
              ),
            ),
            body: exporting
                ? const SizedBox.expand()
                : EditorWorkspace(
                    key: const ValueKey('maps-workspace'),
                    keyboardVisible: keyboard,
                    previewAction: previewAction,
                    timeline: timeline,
                    previewBuilder: previewBuilder,
                    inspectorTabs: EditorNavigation(
                      selected: section,
                      onSelected: onSectionSelected,
                    ),
                    inspector: KeyedSubtree(
                      key: ValueKey(section),
                      child: inspector,
                    ),
                  ),
          ),
          if (exporting)
            EditorExportOverlay(
              title: project.title,
              status: status,
              phase: exportPhase,
              progress: progress,
              position: exportPosition,
              duration: project.duration,
              format: exportFormat,
              preview: exportPreview,
              cancelled: cancelled,
              onCancel: onCancelExport,
            ),
        ],
      ),
    );
  }
}
