/// Formats an amount in sen (1/100 ringgit) as "RM1,234.50".
///
/// Money is kept as integer sen everywhere to avoid floating-point rounding.
String formatRm(int sen) {
  final negative = sen < 0;
  final absolute = sen.abs();
  final ringgit = (absolute ~/ 100).toString();
  final cents = (absolute % 100).toString().padLeft(2, '0');

  final grouped = StringBuffer();
  for (var i = 0; i < ringgit.length; i++) {
    final remaining = ringgit.length - i;
    grouped.write(ringgit[i]);
    if (remaining > 1 && remaining % 3 == 1) grouped.write(',');
  }

  return '${negative ? '-' : ''}RM$grouped.$cents';
}
