import 'package:flutter_test/flutter_test.dart';
import 'package:gudang_lagrosir/models/barang.dart';

void main() {
  test('Barang serializes the product name using nama_barang', () {
    final barang = Barang(id: 'barang-1', namaBarang: 'Celana', stok: 5);

    expect(barang.toMap(), {'nama_barang': 'Celana', 'stok': 5});
  });
}
