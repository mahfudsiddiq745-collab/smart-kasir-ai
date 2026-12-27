import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../domain/models.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = [
      for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i),
    ];
    List<Sale> on(DateTime day) => controller.sales
        .where((s) => DateUtils.isSameDay(s.createdAt.toLocal(), day))
        .toList();

    final today = on(days.last);
    final revenue = [
      for (final d in days) on(d).fold<int>(0, (sum, s) => sum + s.total),
    ];
    final highest = revenue.fold<int>(1, (a, b) => b > a ? b : a);
    final low = controller.products.where((p) => p.isLowStock).toList();
    final owner = controller.user!.isOwner;
    final width = MediaQuery.sizeOf(context).width;

    final stats = [
      ('Omzet hari ini', rupiah(revenue.last), Icons.payments),
      ('Transaksi', '${today.length}', Icons.receipt_long),
      if (owner)
        (
          'Laba kotor hari ini',
          rupiah(today.fold<int>(0, (sum, s) => sum + s.profit)),
          Icons.trending_up
        ),
      ('Stok menipis', '${low.length}', Icons.warning_amber),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Halo, ${controller.user!.name}',
            style: Theme.of(context).textTheme.headlineSmall),
        const Text('Angka berdasarkan transaksi di perangkat ini.'),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: width >= 1200 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.5,
          children: [
            for (final (label, value, icon) in stats)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(icon, color: AppColors.blue),
                      FittedBox(
                        child: Text(value,
                            style: const TextStyle(
                                fontSize: 24, fontWeight: FontWeight.bold)),
                      ),
                      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Omzet 7 hari'),
                const SizedBox(height: 12),
                SizedBox(
                  height: 140,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < days.length; i++)
                        Expanded(
                          child: Tooltip(
                            message: rupiah(revenue[i]),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  height: 4 + 110 * revenue[i] / highest,
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 6),
                                  color: AppColors.blue,
                                ),
                                Text('${days[i].day}/${days[i].month}',
                                    style: const TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              const ListTile(title: Text('Barang perlu diisi ulang')),
              if (low.isEmpty) const ListTile(title: Text('Semua stok aman.')),
              for (final p in low)
                ListTile(
                  leading: const Icon(Icons.warning_amber),
                  title: Text(p.name),
                  trailing: Text('Sisa ${p.stock}'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
