import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../database/report_dao.dart';
import '../theme/app_theme.dart';
import '../utils/rupiah_formatter.dart';

/// Material 3 bar chart displaying monthly net profit including zero and negative values.
class MonthlyProfitChart extends StatelessWidget {
  const MonthlyProfitChart({
    super.key,
    required this.points,
    required this.selectedMonthKey,
    this.onSelectMonth,
  });

  final List<LabaBulananPoint> points;
  final String selectedMonthKey;
  final ValueChanged<String>? onSelectMonth;

  static const List<String> _shortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  String _formatShortMonth(String yearMonth) {
    final parts = yearMonth.split('-');
    if (parts.length != 2) return yearMonth;
    final month = int.tryParse(parts[1]);
    if (month == null || month < 1 || month > 12) return yearMonth;
    return _shortMonths[month - 1];
  }

  String _formatCompactRupiah(int value) {
    if (value == 0) return '0';
    final abs = value.abs();
    final sign = value < 0 ? '-' : '';
    if (abs >= 1000000) {
      final jt = abs / 1000000;
      final label = jt == jt.roundToDouble()
          ? jt.toStringAsFixed(0)
          : jt.toStringAsFixed(1);
      return '$sign${label}jt';
    }
    if (abs >= 1000) {
      final rb = abs / 1000;
      final label = rb == rb.roundToDouble()
          ? rb.toStringAsFixed(0)
          : rb.toStringAsFixed(1);
      return '$sign${label}rb';
    }
    return '$sign$abs';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final maxAbs = points.fold<int>(
      0,
      (prev, item) => math.max(prev, item.labaBersih.abs()),
    );

    return Card(
      key: const Key('laporan_profit_chart'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Grafik Laba Bulanan',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    _LegendDot(color: colorScheme.primary, label: 'Untung'),
                    _LegendDot(color: colorScheme.error, label: 'Rugi'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 176,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final point in points)
                    Expanded(
                      child: _MonthBarColumn(
                        key: Key('chart_bar_${point.bulan}'),
                        monthLabel: _formatShortMonth(point.bulan),
                        valueLabel: _formatCompactRupiah(point.labaBersih),
                        tooltip:
                            '${point.bulan}: ${RupiahFormatter.format(point.labaBersih)}',
                        value: point.labaBersih,
                        maxAbs: maxAbs,
                        isSelected: point.bulan == selectedMonthKey,
                        onTap: onSelectMonth == null
                            ? null
                            : () => onSelectMonth!(point.bulan),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthBarColumn extends StatelessWidget {
  const _MonthBarColumn({
    super.key,
    required this.monthLabel,
    required this.valueLabel,
    required this.tooltip,
    required this.value,
    required this.maxAbs,
    required this.isSelected,
    this.onTap,
  });

  final String monthLabel;
  final String valueLabel;
  final String tooltip;
  final int value;
  final int maxAbs;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final ratio = maxAbs == 0 ? 0.0 : (value.abs() / maxAbs).clamp(0.0, 1.0);
    const maxBarHeight = 52.0;
    final barHeight = value == 0 ? 0.0 : math.max(6.0, maxBarHeight * ratio);

    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          decoration: isSelected
              ? BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                )
              : null,
          child: Column(
            children: [
              // Positive region (above zero baseline)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (value >= 0)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          valueLabel,
                          maxLines: 1,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: value > 0
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    const SizedBox(height: 2),
                    if (value > 0)
                      Container(
                        width: 18,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colorScheme.primary
                              : colorScheme.primary.withValues(alpha: 0.72),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      )
                    else if (value == 0)
                      Container(
                        width: 14,
                        height: 3,
                        decoration: BoxDecoration(
                          color: colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.45,
                          ),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                  ],
                ),
              ),
              // Zero baseline
              Container(height: 1.5, color: AppTheme.borderColor),
              // Negative region (below zero baseline)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    if (value < 0) ...[
                      Container(
                        width: 18,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colorScheme.error
                              : colorScheme.error.withValues(alpha: 0.75),
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          valueLabel,
                          maxLines: 1,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  monthLabel,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
