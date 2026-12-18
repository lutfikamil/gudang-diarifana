import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _nameController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _loadingProfile = true;
  bool _savingName = false;
  bool _changingPassword = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  User? get _user => AuthService.currentUser;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = _user;
    if (user == null) return;
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
      _nameController.text =
          (doc.data()?['name'] as String?) ?? user.displayName ?? '';
    } catch (error) {
      _message('Gagal memuat profil: $error');
    } finally {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _saveName() async {
    final user = _user;
    final name = _nameController.text.trim();
    if (user == null || name.isEmpty) {
      _message('Nama wajib diisi');
      return;
    }
    setState(() => _savingName = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
        {'name': name, 'updatedAt': FieldValue.serverTimestamp()},
      );
      await user.updateDisplayName(name);
      await user.reload();
      if (!mounted) return;
      _message('Nama profil berhasil diperbarui');
    } catch (error) {
      _message('Gagal memperbarui profil: $error');
    } finally {
      if (mounted) setState(() => _savingName = false);
    }
  }

  Future<void> _changePassword() async {
    final user = _user;
    final email = user?.email;
    final currentPassword = _currentPasswordController.text;
    final newPassword = _newPasswordController.text;
    if (user == null || email == null) {
      _message(
        'Akun tidak memiliki email yang dapat digunakan untuk verifikasi',
      );
      return;
    }
    if (currentPassword.isEmpty) {
      _message('Masukkan password saat ini');
      return;
    }
    if (newPassword.length < 6) {
      _message('Password baru minimal 6 karakter');
      return;
    }
    if (newPassword != _confirmPasswordController.text) {
      _message('Konfirmasi password baru tidak sama');
      return;
    }
    if (currentPassword == newPassword) {
      _message('Password baru harus berbeda dari password saat ini');
      return;
    }

    setState(() => _changingPassword = true);
    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      if (!mounted) return;
      _message('Password berhasil diubah');
    } on FirebaseAuthException catch (error) {
      final message = switch (error.code) {
        'wrong-password' ||
        'invalid-credential' => 'Password saat ini tidak benar',
        'weak-password' => 'Password baru terlalu lemah',
        'requires-recent-login' =>
          'Silakan login ulang, lalu coba ubah password kembali',
        _ => error.message ?? 'Gagal mengubah password',
      };
      _message(message);
    } catch (error) {
      _message('Gagal mengubah password: $error');
    } finally {
      if (mounted) setState(() => _changingPassword = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body:
          _loadingProfile
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Center(
                    child: CircleAvatar(
                      radius: 38,
                      child: Icon(Icons.person, size: 42),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama pengguna',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: user?.email ?? '-',
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                      helperText: 'Email akun ditampilkan sebagai informasi',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _savingName ? null : _saveName,
                    icon:
                        _savingName
                            ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Icon(Icons.save_outlined),
                    label: const Text('Simpan profil'),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Ubah Password',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _currentPasswordController,
                    obscureText: _obscureCurrent,
                    decoration: InputDecoration(
                      labelText: 'Password saat ini',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        onPressed:
                            () => setState(
                              () => _obscureCurrent = !_obscureCurrent,
                            ),
                        icon: Icon(
                          _obscureCurrent
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _newPasswordController,
                    obscureText: _obscureNew,
                    decoration: InputDecoration(
                      labelText: 'Password baru',
                      helperText: 'Minimal 6 karakter',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        onPressed:
                            () => setState(() => _obscureNew = !_obscureNew),
                        icon: Icon(
                          _obscureNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirm,
                    decoration: InputDecoration(
                      labelText: 'Ulangi password baru',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        onPressed:
                            () => setState(
                              () => _obscureConfirm = !_obscureConfirm,
                            ),
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _changingPassword ? null : _changePassword,
                    icon:
                        _changingPassword
                            ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Icon(Icons.lock_reset),
                    label: const Text('Ubah password'),
                  ),
                ],
              ),
    );
  }
}
