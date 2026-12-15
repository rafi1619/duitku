import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/budget_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameController = TextEditingController();
  final _newEmailController = TextEditingController();
  final _emailPasswordController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  User? _user;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _user = FirebaseAuth.instance.currentUser;
    _nameController.text = _user?.displayName ?? '';
    _newEmailController.text = _user?.email ?? '';
    _reloadProfile();
  }

  Future<void> _reloadProfile() async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();
      final refreshedUser = FirebaseAuth.instance.currentUser;
      if (refreshedUser == null) return;

      if (mounted) {
        setState(() {
          _user = refreshedUser;
          _nameController.text = refreshedUser.displayName ?? '';
          _newEmailController.text = refreshedUser.email ?? '';
        });
      }

      final email = refreshedUser.email;
      if (email != null) {
        await ref
            .read(savedAccountsProvider.notifier)
            .updateCredentials(uid: refreshedUser.uid, email: email);
      }
    } catch (_) {
      // Profile editing remains available when a refresh cannot reach Firebase.
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _newEmailController.dispose();
    _emailPasswordController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool get _supportsPasswordAuth =>
      _user?.providerData.any(
        (provider) => provider.providerId == 'password',
      ) ??
      false;

  Future<User?> _reauthenticate(String password) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || !_supportsPasswordAuth) {
      _showMessage('Akun ini tidak mendukung autentikasi email dan sandi.');
      return null;
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    await user.reauthenticateWithCredential(credential);
    return auth.currentUser ?? user;
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    final user = FirebaseAuth.instance.currentUser;
    if (name.isEmpty) {
      _showMessage('Nama pengguna tidak boleh kosong.');
      return;
    }
    if (user == null) return;

    setState(() => _busy = true);
    try {
      await user.updateProfile(displayName: name);
      await user.reload();
      await ref
          .read(savedAccountsProvider.notifier)
          .updateMeta(uid: user.uid, label: name);
      if (!mounted) return;
      setState(() => _user = FirebaseAuth.instance.currentUser);
      _showMessage('Nama pengguna berhasil diperbarui.');
    } on FirebaseAuthException catch (error) {
      _showMessage(_authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestEmailChange() async {
    final newEmail = _newEmailController.text.trim();
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    if (newEmail.isEmpty || !newEmail.contains('@')) {
      _showMessage('Masukkan alamat email yang valid.');
      return;
    }
    if (newEmail.toLowerCase() == currentUser.email?.toLowerCase()) {
      _showMessage('Email tersebut sudah dipakai akun ini.');
      return;
    }
    if (_emailPasswordController.text.isEmpty) {
      _showMessage('Masukkan sandi saat ini untuk mengubah email.');
      return;
    }

    setState(() => _busy = true);
    try {
      final user = await _reauthenticate(_emailPasswordController.text);
      if (user == null) return;
      await user.verifyBeforeUpdateEmail(newEmail);
      _emailPasswordController.clear();
      if (mounted) {
        _showMessage(
          'Link verifikasi dikirim ke $newEmail. Email akun berubah setelah link dibuka.',
        );
      }
    } on FirebaseAuthException catch (error) {
      _showMessage(_authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePassword() async {
    final currentPassword = _currentPasswordController.text;
    final newPassword = _newPasswordController.text;
    if (currentPassword.isEmpty) {
      _showMessage('Masukkan sandi saat ini.');
      return;
    }
    if (newPassword.length < 6) {
      _showMessage('Sandi baru minimal 6 karakter.');
      return;
    }
    if (newPassword != _confirmPasswordController.text) {
      _showMessage('Konfirmasi sandi baru belum cocok.');
      return;
    }

    setState(() => _busy = true);
    try {
      final user = await _reauthenticate(currentPassword);
      if (user == null) return;
      await user.updatePassword(newPassword);
      await ref
          .read(savedAccountsProvider.notifier)
          .updateCredentials(uid: user.uid, password: newPassword);
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      if (mounted) _showMessage('Sandi berhasil diperbarui.');
    } on FirebaseAuthException catch (error) {
      _showMessage(_authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _authErrorMessage(FirebaseAuthException error) => switch (error.code) {
    'wrong-password' || 'invalid-credential' => 'Sandi saat ini salah.',
    'requires-recent-login' =>
      'Login ulang diperlukan. Keluar lalu masuk kembali, kemudian coba lagi.',
    'email-already-in-use' => 'Email tersebut sudah digunakan akun lain.',
    'invalid-email' => 'Format email tidak valid.',
    'weak-password' => 'Sandi baru terlalu lemah. Gunakan minimal 6 karakter.',
    'too-many-requests' => 'Terlalu banyak percobaan. Coba lagi nanti.',
    'network-request-failed' => 'Periksa koneksi internet lalu coba lagi.',
    'operation-not-allowed' => 'Perubahan ini belum diaktifkan di Firebase.',
    _ => error.message ?? 'Perubahan profil gagal. Coba lagi.',
  };

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    final email = user?.email ?? '';
    final name = user?.displayName?.trim();
    final title = name?.isNotEmpty == true ? name! : email.split('@').first;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: const Color(0xFF10B981),
                        child: Text(
                          title.isNotEmpty ? title[0].toUpperCase() : 'U',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _ProfileSectionCard(
                icon: Icons.badge_outlined,
                title: 'Nama pengguna',
                description: 'Nama ini ditampilkan sebagai identitas profil.',
                children: [
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _saveName,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Simpan nama'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ProfileSectionCard(
                icon: Icons.alternate_email_rounded,
                title: 'Email',
                description: 'Firebase mengirim link verifikasi ke email baru. Email akun berubah setelah link dibuka.',
                children: [
                  TextField(
                    controller: _newEmailController,
                    enabled: !_busy,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Email baru',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailPasswordController,
                    enabled: !_busy && _supportsPasswordAuth,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Sandi saat ini',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _busy || !_supportsPasswordAuth
                          ? null
                          : _requestEmailChange,
                      icon: const Icon(Icons.mark_email_read_outlined),
                      label: const Text('Verifikasi email baru'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ProfileSectionCard(
                icon: Icons.lock_reset_rounded,
                title: 'Kata sandi',
                description:
                    'Masukkan sandi saat ini untuk mengonfirmasi perubahan.',
                children: [
                  TextField(
                    controller: _currentPasswordController,
                    enabled: !_busy && _supportsPasswordAuth,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Sandi saat ini',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _newPasswordController,
                    enabled: !_busy && _supportsPasswordAuth,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Sandi baru (minimal 6 karakter)',
                      prefixIcon: Icon(Icons.password_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirmPasswordController,
                    enabled: !_busy && _supportsPasswordAuth,
                    obscureText: true,
                    onSubmitted: (_) => _busy ? null : _changePassword(),
                    decoration: const InputDecoration(
                      labelText: 'Ulangi sandi baru',
                      prefixIcon: Icon(Icons.password_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _busy || !_supportsPasswordAuth
                          ? null
                          : _changePassword,
                      icon: const Icon(Icons.key_rounded),
                      label: Text(_busy ? 'Memproses...' : 'Ubah sandi'),
                    ),
                  ),
                  if (!_supportsPasswordAuth)
                    const Text(
                      'Akun ini tidak memakai login email dan sandi.',
                      style: TextStyle(color: Colors.orange),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileSectionCard extends StatelessWidget {
  const _ProfileSectionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: const Color(0xFF10B981)),
                const SizedBox(width: 9),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
