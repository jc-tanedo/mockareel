import 'package:flutter/material.dart';
import '../model/project.dart';
import 'maps_export_panel.dart';

Future<void> showEditorExportSheet(
  BuildContext context, {
  required ReelProject project,
  required bool busy,
  required VoidCallback onExport,
  ValueChanged<int?>? onSetup,
  ValueChanged<bool>? onExportPng,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  builder: (context) => EditorExportPanel(
    project: project,
    busy: busy,
    onExport: onExport,
    onSetup: onSetup,
    onExportPng: onExportPng,
  ),
);
