import 'package:flutter/material.dart';

import '../app/controller.dart';

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key, required this.controller});

  final AppController controller;

  Future<String?> _askName(BuildContext context, String title,
      [String initial = '']) {
    var text = initial;
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Nama kategori'),
          onChanged: (v) => text = v,
          onFieldSubmitted: (v) => Navigator.pop(context, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, String name) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hapus kategori $name?'),
        content: const Text('Barang di dalamnya dipindah ke "Lainnya".'),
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
    if (yes == true) await controller.removeCategory(name);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final name = await _askName(context, 'Tambah kategori');
          if (name != null && name.isNotEmpty) {
            await controller.addCategory(name);
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('Tambah kategori'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
        children: [
          for (final name in controller.categories)
            Card(
              child: ListTile(
                title: Text(name),
                subtitle: Text(
                    '${controller.products.where((p) => p.category == name).length} barang'),
                trailing: name == AppController.otherCategory
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Ubah nama',
                            icon: const Icon(Icons.edit),
                            onPressed: () async {
                              final next = await _askName(
                                  context, 'Ubah nama kategori', name);
                              if (next != null && next.isNotEmpty) {
                                await controller.renameCategory(name, next);
                              }
                            },
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            icon: const Icon(Icons.delete),
                            onPressed: () => _delete(context, name),
                          ),
                        ],
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
