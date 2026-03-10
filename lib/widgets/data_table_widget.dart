import 'package:flutter/material.dart';
import 'package:data_table_2/data_table_2.dart';
import '../../core/theme.dart';

class AppDataTable extends StatelessWidget {
  final List<DataColumn> columns;
  final List<DataRow> rows;
  final bool isLoading;

  const AppDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (rows.isEmpty) {
      return const Center(
        child: Text(
          'No hay datos disponibles',
          style: TextStyle(color: AppTheme.textSecondaryColor, fontSize: 16),
        ),
      );
    }

    return DataTable2(
      columnSpacing: 12,
      horizontalMargin: 16,
      minWidth: 600,
      headingRowColor: MaterialStateProperty.resolveWith(
        (states) => AppTheme.primaryColor.withOpacity(0.1),
      ),
      headingTextStyle: const TextStyle(
        fontWeight: FontWeight.bold,
        color: AppTheme.primaryColor,
      ),
      dataRowColor: MaterialStateProperty.resolveWith(
        (states) {
          if (states.contains(MaterialState.hovered)) {
            return AppTheme.primaryColor.withOpacity(0.05);
          }
          return Colors.transparent;
        },
      ),
      border: TableBorder(
        horizontalInside: BorderSide(
          color: AppTheme.textSecondaryColor.withOpacity(0.2),
          width: 1,
        ),
      ),
      columns: columns,
      rows: rows,
    );
  }
}
