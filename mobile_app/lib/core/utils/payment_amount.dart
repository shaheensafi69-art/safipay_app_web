/// Parse ungrouped amounts only. Never guess whether a comma means cents
/// or thousands. Keep the existing API's double type at the boundary.
double? parsePaymentAmount(String? raw, {int decimals = 2}) {
  final input = raw?.trim() ?? '';
  if (input.isEmpty || input.length > 32) return null;
  final normalized = String.fromCharCodes(input.runes.map((c) {
    if (c >= 0x06f0 && c <= 0x06f9) return c - 0x06f0 + 48;
    if (c >= 0x0660 && c <= 0x0669) return c - 0x0660 + 48;
    return c == 0x066b ? 46 : c;
  }));
  if (!RegExp(r'^(?:[0-9]+|[0-9]*\.[0-9]+)$').hasMatch(normalized)) {
    return null;
  }
  final parts = normalized.split('.');
  if (parts.length == 2 && parts.last.length > decimals) return null;
  final amount = double.tryParse(normalized);
  if (amount == null || !amount.isFinite || amount <= 0) return null;
  // Reject values whose displayed precision would change on conversion.
  final whole = parts.first.replaceFirst(RegExp(r'^0+'), '');
  final fraction = parts.length == 2 ? parts.last : '';
  final expected =
      "${whole.isEmpty ? '0' : whole}.${fraction.padRight(decimals, '0')}";
  return amount.toStringAsFixed(decimals) == expected ? amount : null;
}
