import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../core/format.dart';
import '../domain/records.dart';
import 'date_range_bar.dart';

class ProfitReportPage extends StatefulWidget {
  const ProfitReportPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProfitReportPage> createState() => _ProfitReportPageState();
}

class _ProfitReportPageState extends State<ProfitReportPage> {
  DateTimeRange _range = lastDays(1);
  late Future<ProfitReport> _report = _load();

  Future<ProfitReport> _load() => widget.controller
      .profitReport(_range.start, endOfRange(_range));

  Widget _row(String label, int value, {bool bold = false}) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      fontSize: bold ? 18 : 15,
      color: value < 0 ? Colors.red : null,
    );
    return ListTile(
      title: Text(label, style: style),
      trailing: Text(rupiah(value), style: style),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        DateRangeBar(
          range: _range,
          onChanged: (range) => setState(() {
            _range = range;
            _report = _load();
          }),
        ),
        FutureBuilder<ProfitReport>(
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
            final items = data.sales.topItems.toList()
              ..sort((a, b) => b.value.profit.compareTo(a.value.profit));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(data.complete
                    ? 'Data dari semua perangkat.'
                    : 'Data mungkin belum lengkap: server tidak terjangkau.'),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      _row('Omzet', data.sales.revenue),
                      _row('Harga modal barang terjual',
                          -data.sales.costOfGoods),
                      _row('Laba kotor', data.sales.profit),
                      _row('Pengeluaran', -data.expenseTotal),
                      const Divider(),
                      _row('Laba bersih', data.netProfit, bold: true),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    children: [
                      const ListTile(title: Text('Laba per barang')),
                      if (items.isEmpty)
                        const ListTile(title: Text('Belum ada penjualan.')),
                      for (final item in items.take(20))
                        ListTile(
                          title: Text(item.key),
                          subtitle: Text('${item.value.qty} terjual'),
                          trailing: Text(rupiah(item.value.profit)),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
