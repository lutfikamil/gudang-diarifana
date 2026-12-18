/// Format angka Indonesia tanpa angka desimal.
/// Contoh: 1234 menjadi 1.234 dan -1234 menjadi -1.234.
String formatAngka(num value) {
  final integer = value.round();
  final digits = integer.abs().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );
  return integer < 0 ? '-$digits' : digits;
}

/// Format nominal Rupiah tanpa angka desimal.
String formatRupiah(num value) => 'Rp ${formatAngka(value)}';
