import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/services/account_switcher_service.dart';
import '../providers/budget_providers.dart';
import 'password_reset_screen.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  static const _rememberedEmailKey = 'duitku_login_remembered_email_v1';

  final _labelCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _isRegister = false;
  bool _rememberMe = false;
  bool _loading = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _restoreRememberedEmail();
  }

  Future<void> _restoreRememberedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedEmail = prefs.getString(_rememberedEmailKey);
      if (!mounted || savedEmail == null || savedEmail.isEmpty) return;

      if (_emailCtrl.text.isEmpty) _emailCtrl.text = savedEmail;
      setState(() => _rememberMe = true);
    } catch (_) {
      // Login remains usable if local preferences are unavailable.
    }
  }

  Future<void> _setRememberMe(bool remember) async {
    setState(() => _rememberMe = remember);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (remember) {
        final email = _emailCtrl.text.trim();
        if (email.isNotEmpty) {
          await prefs.setString(_rememberedEmailKey, email);
        }
      } else {
        await prefs.remove(_rememberedEmailKey);
      }
    } catch (_) {
      // Do not block authentication if saving the email fails.
    }
  }

  Future<void> _saveLoginEmail(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberMe) {
        await prefs.setString(_rememberedEmailKey, email);
      } else {
        await prefs.remove(_rememberedEmailKey);
      }
    } catch (_) {
      // Do not block authentication if saving the email fails.
    }
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;

    if (email.isEmpty || password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi email dan password minimal 6 karakter.'),
        ),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      UserCredential cred;
      if (_isRegister) {
        cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }

      final user = cred.user;
      if (user != null) {
        if (!_isRegister) await _saveLoginEmail(email);
        final rawLabel = _labelCtrl.text.trim();
        if (_isRegister && rawLabel.isNotEmpty) {
          await user.updateProfile(displayName: rawLabel);
        }

        final accounts = await ref.read(savedAccountsProvider.future);
        SavedAccount? existingAccount;
        for (final account in accounts) {
          if (account.uid == user.uid) {
            existingAccount = account;
            break;
          }
        }
        final label = _isRegister
            ? (rawLabel.isNotEmpty ? rawLabel : email.split('@').first)
            : (existingAccount?.label ??
                  user.displayName ??
                  email.split('@').first);
        await ref
            .read(savedAccountsProvider.notifier)
            .saveAccount(
              SavedAccount(
                uid: user.uid,
                email: email,
                label: label,
                password: password,
              ),
            );
      }
    } on FirebaseAuthException catch (e) {
      final msg = switch (e.code) {
        'user-not-found' ||
        'invalid-credential' => 'Email atau password salah.',
        'email-already-in-use' => 'Email ini sudah terdaftar, silakan masuk.',
        'weak-password' => 'Password terlalu lemah (minimal 6 karakter).',
        'invalid-email' => 'Format email tidak valid.',
        _ => e.message ?? 'Gagal autentikasi.',
      };
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: Colors.red.shade700, content: Text(msg)),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111827) : Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF10B981), Color(0xFF059669)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                          child: Image.asset(
                            'assets/icon/app_icon.png',
                            width: 42,
                            height: 42,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DuitKu Cloud',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.4,
                            ),
                          ),
                          Text(
                            'Sinkron otomatis HP & Web',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _isRegister ? 'Buat Akun Baru' : 'Masuk ke Akun',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_isRegister) ...[
                    TextField(
                      controller: _labelCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nama pengguna (Opsional)',
                        hintText: 'Bisa diatur lagi lewat Profil',
                        prefixIcon: Icon(Icons.badge_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _passCtrl,
                    obscureText: _obscure,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  if (!_isRegister) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              visualDensity: const VisualDensity(
                                horizontal: -4,
                                vertical: -4,
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              title: const Text(
                                'Ingat saya',
                                style: TextStyle(fontSize: 13),
                              ),
                              value: _rememberMe,
                              onChanged: _loading
                                  ? null
                                  : (value) => _setRememberMe(value ?? false),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _loading
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const PasswordResetScreen(),
                                  ),
                                ),
                          child: const Text('Lupa sandi?'),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: Text(
                        _loading
                            ? 'Memproses...'
                            : (_isRegister ? 'Daftar & Masuk' : 'Masuk'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () => setState(() => _isRegister = !_isRegister),
                    child: Text(
                      _isRegister
                          ? 'Sudah punya akun? Masuk di sini'
                          : 'Belum punya akun? Daftar gratis',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
