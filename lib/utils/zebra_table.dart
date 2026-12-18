import 'package:material_ui/material_ui.dart';

/// Applies subtle alternating backgrounds to Excel-like DataTable rows.
List<DataRow> zebraRows(BuildContext context, List<DataRow> rows) {
  final colors = Theme.of(context).colorScheme;
  return [
    for (var index = 0; index < rows.length; index++)
      DataRow(
        key: rows[index].key,
        selected: rows[index].selected,
        onSelectChanged: rows[index].onSelectChanged,
        onLongPress: rows[index].onLongPress,
        mouseCursor: rows[index].mouseCursor,
        color: WidgetStatePropertyAll(
          index.isEven ? colors.surfaceContainerLow : colors.surface,
        ),
        cells: rows[index].cells,
      ),
  ];
}
