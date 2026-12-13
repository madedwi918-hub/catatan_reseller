import 'package:intl/intl.dart';

/// Utility for formatting integer rupiah values in Indonesian notation.
class RupiahFormatter {
  RupiahFormatter._();

  static final NumberFormat _decimalFormatter = NumberFormat.decimalPattern(
    'id_ID',
  );

  /// Formats [amount] as rupiah without decimals (e.g. `Rp1.000`, `-Rp5.000`).
  static String format(int amount) {
    final formattedAbs = _decimalFormatter.format(amount.abs());
    return amount < 0 ? '-Rp$formattedAbs' : 'Rp$formattedAbs';
  }
}
