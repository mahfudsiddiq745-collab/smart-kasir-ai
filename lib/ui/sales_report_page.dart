import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../core/env.dart';
import '../core/format.dart';
import '../domain/models.dart';
import '../domain/printing.dart';
import '../domain/records.dart';

class SalesReportPage extends StatefulWidget {
  const SalesReportPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<SalesReportPage> createState() => _SalesReportPageState();
}

class _SalesReportPageState extends State<SalesReportPage> {
  late DateTimeRange _range = _lastDays(1);
  late Future<({List<Sale> sales, bool complete})> _report = _load();

  DateTimeRange _lastDays(int days) {
    final now = DateTime.now();
    return DateTimeRange(
      start: DateTime(now.year, now.month, now.day - days + 1),
      end: DateTime(now.year, now.month, now.day),
    );
  }

  Future<({List<Sale> sales, bool complete})> _load() =>
      widget.controller.salesReport(
        _range.start,
        DateTime(_range.end.year, _range.end.month, _range.end.day + 1),
      );

  void _show(DateTimeRange range) => setState(() {
        _range = range;
        _report = _load();
      });

  Future<void> _pick() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime.now(),
      initialDateRange: _range,
    );
    if (picked != null && mounted) _show(picked);
  }

  String _date(DateTime d) => '${d.day}/${d.month}/${d.year}';

  void _detail(Sale sale) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: SingleChildScrollView(
          child: FittedBox(
            child: Text(
              buildReceipt(sale, Env.storeName, PaperSize.mm58).join('\n'),
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
                label: const Text('Hari ini'),
                onPressed: () => _show(_lastDays(1))),
            ActionChip(
                label: const Text('7 hari'),
                onPressed: () => _show(_lastDays(7))),
            ActionChip(
                label: const Text('30 hari'),
                onPressed: () => _show(_lastDays(30))),
            ActionChip(
                label: const Text('Pilih tanggal'), onPressed: _pick),
          ],
        ),
        const SizedBox(height: 8),
        Text('${_date(_range.start)} sampai ${_date(_range.end)}'),
        FutureBuilder<({List<Sale> sales, bool complete})>(
          future: _report,
          builder: (context, snapshot) {
            final data = snapshot.data;
            if (data == null ||
                snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final summary = SalesSummary(data.sales);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(data.complete
                    ? 'Data dari semua perangkat.'
                    : 'Server tidak terjangkau: hanya data di perangkat ini.'),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: const Text('Omzet'),
                        trailing: Text(rupiah(summary.revenue)),
                      ),
                      ListTile(
                        title: const Text('Jumlah transaksi'),
                        trailing: Text('${summary.count}'),
                      ),
                      ListTile(
                        title: const Text('Laba kotor'),
                        trailing: Text(rupiah(summary.profit)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    children: [
                      const ListTile(title: Text('Barang terlaris')),
                      for (final item in summary.topItems.take(10))
                        ListTile(
                          title: Text(item.key),
                          subtitle: Text('${item.value.qty} terjual'),
                          trailing: Text(rupiah(item.value.revenue)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Transaksi'),
                if (data.sales.isEmpty)
                  const ListTile(title: Text('Belum ada transaksi.')),
                for (final sale in data.sales.take(200))
                  Card(
                    child: ListTile(
                      title: Text(rupiah(sale.total)),
                      subtitle: Text([
                        tanggalJam(sale.createdAt),
                        if (sale.customerName.isNotEmpty) sale.customerName,
                        if (sale.status != SyncStatus.synced)
                          syncLabel(sale.status),
                      ].join(' • ')),
                      onTap: () => _detail(sale),
                    ),
                  ),
                if (data.sales.length > 200)
                  const Text('Hanya 200 transaksi terbaru yang ditampilkan.'),
              ],
            );
          },
        ),
      ],
    );
  }
}
