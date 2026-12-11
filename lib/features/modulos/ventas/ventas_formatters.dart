String formatVentasNumber(num value, {int decimals = 2}) {
  final fixed = value.toStringAsFixed(decimals);
  final negative = fixed.startsWith('-');
  final clean = negative ? fixed.substring(1) : fixed;
  final parts = clean.split('.');
  final integer = parts.first;
  final grouped = integer.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${negative ? '-' : ''}$grouped${parts.length > 1 ? '.${parts[1]}' : ''}';
}

String formatVentasMoney(num value) => '\$${formatVentasNumber(value)}';
