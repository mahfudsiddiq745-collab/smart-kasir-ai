import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../core/theme.dart';
import '../domain/records.dart';
import 'cashier_page.dart';
import 'categories_page.dart';
import 'contacts_page.dart';
import 'dashboard_page.dart';
import 'expenses_page.dart';
import 'menu.dart';
import 'other_pages.dart';
import 'products_page.dart';
import 'profit_report_page.dart';
import 'purchases_page.dart';
import 'sales_report_page.dart';
import 'settings_page.dart';
import 'stock_page.dart';
import 'users_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  AppMenu _selected = AppMenu.dashboard;

  static const _bottom = [AppMenu.dashboard, AppMenu.kasir, AppMenu.barang];

  Widget _page() {
    final c = widget.controller;
    return switch (_selected) {
      AppMenu.dashboard => DashboardPage(controller: c),
      AppMenu.kasir => CashierPage(controller: c),
      AppMenu.barang => ProductsPage(controller: c),
      AppMenu.kategori => CategoriesPage(controller: c),
      AppMenu.stok => StockPage(controller: c),
      AppMenu.pembelian => PurchasesPage(controller: c),
      // Key berbeda agar pencarian tidak terbawa antar menu.
      AppMenu.pelanggan => ContactsPage(
          key: const ValueKey('pelanggan'),
          controller: c,
          kind: ContactKind.pelanggan),
      AppMenu.supplier => ContactsPage(
          key: const ValueKey('supplier'),
          controller: c,
          kind: ContactKind.supplier),
      AppMenu.penjualan => SalesReportPage(controller: c),
      AppMenu.keuntungan => ProfitReportPage(controller: c),
      AppMenu.pengeluaran => ExpensesPage(controller: c),
      AppMenu.pengguna => UsersPage(controller: c),
      AppMenu.ai => AiPage(controller: c),
      AppMenu.pengaturan => SettingsPage(controller: c),
    };
  }

  Widget _menuList({required bool inDrawer}) {
    final c = widget.controller;
    return Material(
      color: AppColors.navy,
      child: SafeArea(
        child: ListTileTheme(
          data: const ListTileThemeData(
            iconColor: Colors.white70,
            textColor: Colors.white,
            selectedColor: AppColors.lightBlue,
            selectedTileColor: Colors.white12,
          ),
          child: ListView(
            children: [
              const ListTile(
                title: Text('KASIR SANTOSA MANDIRI',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              for (final menu in AppMenu.forUser(c.user!))
                ListTile(
                  leading: Icon(menu.icon),
                  title: Text(menu.label),
                  selected: menu == _selected,
                  onTap: () {
                    setState(() => _selected = menu);
                    if (inDrawer) Navigator.pop(context);
                  },
                ),
              const Divider(color: Colors.white24),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Keluar'),
                onTap: c.signOut,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final status = !c.isCloud
        ? 'Mode demo'
        : c.syncing
            ? 'Menyinkronkan...'
            : c.outbox.isNotEmpty
                ? '${c.outbox.length} antrean'
                : c.online
                    ? 'Tersinkron'
                    : 'Offline';

    final scaffold = Scaffold(
      appBar: AppBar(
        title: Text(_selected.label),
        actions: [
          TextButton.icon(
            onPressed: c.isCloud ? c.sync : null,
            icon: const Icon(Icons.sync, color: Colors.white),
            label: Text(status, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
      drawer: wide
          ? null
          : Drawer(child: Builder(builder: (_) => _menuList(inDrawer: true))),
      body: _page(),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _bottom.contains(_selected)
                  ? _bottom.indexOf(_selected)
                  : _bottom.length,
              onDestinationSelected: (i) {
                if (i < _bottom.length) {
                  setState(() => _selected = _bottom[i]);
                } else {
                  _menuKey.currentState?.openDrawer();
                }
              },
              destinations: [
                for (final m in _bottom)
                  NavigationDestination(icon: Icon(m.icon), label: m.label),
                const NavigationDestination(
                    icon: Icon(Icons.menu), label: 'Menu'),
              ],
            ),
      key: wide ? null : _menuKey,
    );

    if (!wide) return scaffold;
    return Row(
      children: [
        SizedBox(width: 260, child: _menuList(inDrawer: false)),
        Expanded(child: scaffold),
      ],
    );
  }

  final _menuKey = GlobalKey<ScaffoldState>();
}
