/// 1500000 -> "Rp1.500.000"
String rupiah(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${value < 0 ? '-' : ''}Rp$buffer';
}

/// Mengambil angka saja: "Rp 10.000" -> 10000
int parseRupiah(String text) =>
    int.tryParse(text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

/// 50.0 -> "50%", 33.333 -> "33,3%"
String persen(double value) {
  final text = value.toStringAsFixed(1).replaceAll('.', ',');
  return '${text.endsWith(',0') ? text.substring(0, text.length - 2) : text}%';
}

/// Keuntungan per satuan. Persentase null jika pembaginya nol.
({int profit, double? ofCost, double? ofPrice}) hitungMargin(
    int price, int cost) {
  final profit = price - cost;
  return (
    profit: profit,
    ofCost: cost > 0 ? profit * 100 / cost : null,
    ofPrice: price > 0 ? profit * 100 / price : null,
  );
}

String tanggalJam(DateTime time) {
  String two(int n) => n.toString().padLeft(2, '0');
  final t = time.toLocal();
  return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
}
