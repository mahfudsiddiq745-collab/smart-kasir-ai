import 'package:flutter/material.dart';

/// Rentang [days] hari terakhir termasuk hari ini.
DateTimeRange lastDays(int days) {
  final now = DateTime.now();
  return DateTimeRange(
    start: DateTime(now.year, now.month, now.day - days + 1),
    end: DateTime(now.year, now.month, now.day),
  );
}

/// Batas akhir eksklusif: awal hari setelah [range] berakhir.
DateTime endOfRange(DateTimeRange range) =>
    DateTime(range.end.year, range.end.month, range.end.day + 1);

class DateRangeBar extends StatelessWidget {
  const DateRangeBar(
      {super.key, required this.range, required this.onChanged});

  final DateTimeRange range;
  final ValueChanged<DateTimeRange> onChanged;

  String _date(DateTime d) => '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, days) in const [
              ('Hari ini', 1),
              ('7 hari', 7),
              ('30 hari', 30),
            ])
              ActionChip(
                  label: Text(label),
                  onPressed: () => onChanged(lastDays(days))),
            ActionChip(
              label: const Text('Pilih tanggal'),
              onPressed: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2025),
                  lastDate: DateTime.now(),
                  initialDateRange: range,
                );
                if (picked != null) onChanged(picked);
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text('${_date(range.start)} sampai ${_date(range.end)}'),
      ],
    );
  }
}
