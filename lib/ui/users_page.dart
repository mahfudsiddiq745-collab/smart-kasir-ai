import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../domain/contracts.dart';
import '../domain/models.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  Future<List<Account>>? _accounts;

  UserAdmin? get _admin => widget.controller.userAdmin;

  @override
  void initState() {
    super.initState();
    _accounts = _admin?.list();
  }

  void _refresh() => setState(() {
        _accounts = _admin?.list();
      });

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) _refresh();
    } on UserAdminException catch (e) {
      if (mounted) _message(e.message);
    }
  }

  Future<void> _add() async {
    var name = '';
    var email = '';
    var password = '';
    var role = UserRole.kasir;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Tambah pengguna'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(labelText: 'Nama'),
              onChanged: (v) => name = v,
            ),
            const SizedBox(height: 12),
            TextField(
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              onChanged: (v) => email = v,
            ),
            const SizedBox(height: 12),
            TextField(
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Kata sandi (minimal 8 karakter)'),
              onChanged: (v) => password = v,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<UserRole>(
              initialValue: role,
              decoration: const InputDecoration(labelText: 'Hak akses'),
              items: const [
                DropdownMenuItem(value: UserRole.kasir, child: Text('Kasir')),
                DropdownMenuItem(
                    value: UserRole.pemilik, child: Text('Pemilik')),
              ],
              onChanged: (v) => role = v ?? role,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _run(() => _admin!.create(
          name: name, email: email, password: password, role: role));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_admin == null) {
      return const Center(
          child: Text('Kelola pengguna membutuhkan koneksi Supabase.'));
    }
    final myId = widget.controller.user!.id;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add),
        label: const Text('Tambah pengguna'),
      ),
      body: FutureBuilder<List<Account>>(
        future: _accounts,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('${snapshot.error}',
                        textAlign: TextAlign.center),
                  ),
                  FilledButton(
                      onPressed: _refresh, child: const Text('Coba lagi')),
                ],
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
            children: [
              for (final a in snapshot.data!)
                Card(
                  child: ListTile(
                    title: Text(a.name),
                    subtitle: Text('${a.email}\n'
                        '${a.role == UserRole.pemilik ? 'Pemilik' : 'Kasir'}'
                        '${a.active ? '' : ' • Nonaktif'}'),
                    isThreeLine: true,
                    trailing: a.id == myId
                        ? const Text('Anda')
                        : PopupMenuButton<String>(
                            onSelected: (choice) => _run(() => _admin!.update(
                                  a.id,
                                  role: choice == 'role'
                                      ? (a.role == UserRole.kasir
                                          ? UserRole.pemilik
                                          : UserRole.kasir)
                                      : a.role,
                                  active:
                                      choice == 'active' ? !a.active : a.active,
                                )),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'role',
                                child: Text(a.role == UserRole.kasir
                                    ? 'Jadikan pemilik'
                                    : 'Jadikan kasir'),
                              ),
                              PopupMenuItem(
                                value: 'active',
                                child: Text(
                                    a.active ? 'Nonaktifkan' : 'Aktifkan'),
                              ),
                            ],
                          ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
