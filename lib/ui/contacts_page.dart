import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../app/controller.dart';
import '../domain/records.dart';

/// Dipakai untuk menu Pelanggan dan Supplier.
class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key, required this.controller, required this.kind});

  final AppController controller;
  final ContactKind kind;

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  String _query = '';

  String get _label =>
      widget.kind == ContactKind.pelanggan ? 'pelanggan' : 'supplier';

  Future<void> _edit(Contact? old) async {
    var name = old?.name ?? '';
    var phone = old?.phone ?? '';
    var address = old?.address ?? '';
    final result = await showDialog<Contact>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(old == null ? 'Tambah $_label' : 'Ubah $_label'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Nama'),
                onChanged: (v) => name = v,
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Nomor HP'),
                onChanged: (v) => phone = v,
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: address,
                decoration: const InputDecoration(labelText: 'Alamat'),
                onChanged: (v) => address = v,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (name.trim().isEmpty) return;
              Navigator.pop(
                context,
                Contact(
                  id: old?.id ?? const Uuid().v4(),
                  kind: widget.kind,
                  name: name.trim(),
                  phone: phone.trim(),
                  address: address.trim(),
                ),
              );
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (result != null) await widget.controller.saveContact(result);
  }

  Future<void> _delete(Contact contact) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hapus ${contact.name}?'),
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
      await widget.controller.saveContact(Contact(
        id: contact.id,
        kind: contact.kind,
        name: contact.name,
        phone: contact.phone,
        address: contact.address,
        deleted: true,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = widget.controller.user!.isOwner;
    final list = widget.controller
        .contactsOf(widget.kind)
        .where((c) => '${c.name} ${c.phone}'
            .toLowerCase()
            .contains(_query.toLowerCase()))
        .toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(null),
        icon: const Icon(Icons.add),
        label: Text('Tambah $_label'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
        children: [
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Cari nama atau nomor HP...',
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          if (list.isEmpty) ListTile(title: Text('Belum ada $_label.')),
          for (final c in list)
            Card(
              child: ListTile(
                title: Text(c.name),
                subtitle: Text(
                    [c.phone, c.address].where((s) => s.isNotEmpty).join(' • ')),
                onTap: () => _edit(c),
                trailing: owner
                    ? IconButton(
                        tooltip: 'Hapus',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(c),
                      )
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}
