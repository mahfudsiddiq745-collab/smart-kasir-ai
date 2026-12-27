import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../app/controller.dart';
import '../core/format.dart';
import '../domain/records.dart';

class ExpensesPage extends StatelessWidget {
  const ExpensesPage({super.key, required this.controller});

  final AppController controller;

  static const categories = [
    'Listrik & Air',
    'Gaji',
    'Sewa',
    'Kertas & Tinta',
    'Transportasi',
    'Lainnya',
  ];

  Future<void> _edit(BuildContext context, Expense? old) async {
    final result = await showDialog<Expense>(
      context: context,
      builder: (_) => _ExpenseDialog(old: old),
    );
    if (result != null) await controller.saveExpense(result);
  }

  Future<void> _delete(BuildContext context, Expense expense) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus pengeluaran?'),
        content: Text('${expense.category} ${rupiah(expense.amount)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await controller.saveExpense(expense.copyWith(deleted: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = controller.expenses;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Catat pengeluaran'),
      ),
      body: list.isEmpty
          ? const Center(child: Text('Belum ada pengeluaran.'))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final e = list[i];
                return Card(
                  child: ListTile(
                    title: Text('${e.category} • ${rupiah(e.amount)}'),
                    subtitle: Text([
                      tanggalJam(e.spentAt),
                      if (e.note.isNotEmpty) e.note,
                    ].join(' • ')),
                    onTap: () => _edit(context, e),
                    trailing: IconButton(
                      tooltip: 'Hapus',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(context, e),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _ExpenseDialog extends StatefulWidget {
  const _ExpenseDialog({this.old});

  final Expense? old;

  @override
  State<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<_ExpenseDialog> {
  late String _category = widget.old?.category ?? ExpensesPage.categories.first;
  late String _note = widget.old?.note ?? '';
  late String _amount = widget.old?.amount.toString() ?? '';
  late DateTime _date = widget.old?.spentAt.toLocal() ?? DateTime.now();

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2025),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _date = DateTime(
          picked.year, picked.month, picked.day, _date.hour, _date.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = parseRupiah(_amount);
    return AlertDialog(
      scrollable: true,
      title: Text(
          widget.old == null ? 'Catat pengeluaran' : 'Ubah pengeluaran'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Jenis'),
            items: [
              for (final name in {...ExpensesPage.categories, _category})
                DropdownMenuItem(value: name, child: Text(name)),
            ],
            onChanged: (v) => _category = v ?? _category,
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: _amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Jumlah (Rp)'),
            onChanged: (v) => setState(() => _amount = v),
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: _note,
            decoration: const InputDecoration(labelText: 'Catatan'),
            onChanged: (v) => _note = v,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today),
            label: Text('${_date.day}/${_date.month}/${_date.year}'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: amount <= 0
              ? null
              : () => Navigator.pop(
                    context,
                    Expense(
                      id: widget.old?.id ?? const Uuid().v4(),
                      spentAt: _date,
                      category: _category,
                      note: _note.trim(),
                      amount: amount,
                    ),
                  ),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
