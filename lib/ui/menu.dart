import 'package:flutter/material.dart';

import '../domain/models.dart';

enum AppMenu {
  dashboard('Dashboard', Icons.dashboard),
  kasir('Kasir', Icons.point_of_sale),
  barang('Data Barang', Icons.inventory_2),
  kategori('Kategori Barang', Icons.category, ownerOnly: true),
  stok('Stok Barang', Icons.warehouse, ownerOnly: true),
  pembelian('Pembelian Barang', Icons.shopping_cart, ownerOnly: true),
  pelanggan('Pelanggan', Icons.people),
  supplier('Supplier', Icons.local_shipping, ownerOnly: true),
  penjualan('Laporan Penjualan', Icons.receipt_long, ownerOnly: true),
  keuntungan('Laporan Keuntungan', Icons.trending_up, ownerOnly: true),
  pengeluaran('Pengeluaran', Icons.payments, ownerOnly: true),
  ai('Asisten AI', Icons.auto_awesome, ownerOnly: true),
  pengguna('Pengguna dan Hak Akses', Icons.admin_panel_settings,
      ownerOnly: true),
  pengaturan('Pengaturan', Icons.settings);

  const AppMenu(this.label, this.icon, {this.ownerOnly = false});

  final String label;
  final IconData icon;
  final bool ownerOnly;

  static List<AppMenu> forUser(AppUser user) =>
      values.where((m) => user.isOwner || !m.ownerOnly).toList();
}
