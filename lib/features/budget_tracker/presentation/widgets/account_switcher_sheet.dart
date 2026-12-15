import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/account_switcher_service.dart';
import '../providers/budget_providers.dart';

class AccountSwitcherSheet extends ConsumerStatefulWidget {
  const AccountSwitcherSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 420),
          child: AccountSwitcherSheet(),
        ),
      ),
    );
  }

  @override
  ConsumerState<AccountSwitcherSheet> createState() =>
      _AccountSwitcherSheetState();
}

class _AccountSwitcherSheetState extends ConsumerState<AccountSwitcherSheet> {
  bool _showAddForm = false;
  bool _isRegister = false;
  bool _busy = false;
  String? _switchingUid;

  final _labelCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void dispose() {
    _labelCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _switchTo(SavedAccount target) async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == target.uid) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _busy = true;
      _switchingUid = target.uid;
    });

    try {
      await ref.read(savedAccountsProvider.notifier).switchToAccount(target);
      refreshAllBudgetProviders(ref);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF059669),
            content: Text('Berhasil pindah ke akun ${target.label}'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text('Gagal ganti akun: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _switchingUid = null;
        });
      }
    }
  }

  Future<void> _addAndSwitchAccount() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi email & password minimal 6 karakter.'),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final cred = _isRegister
          ? await FirebaseAuth.instance.createUserWithEmailAndPassword(
              email: email,
              password: pass,
            )
          : await FirebaseAuth.instance.signInWithEmailAndPassword(
              email: email,
              password: pass,
            );

      final user = cred.user;
      if (user != null) {
        final label = _labelCtrl.text.trim().isNotEmpty
            ? _labelCtrl.text.trim()
            : email.split('@').first;
        await ref
            .read(savedAccountsProvider.notifier)
            .saveAccount(
              SavedAccount(
                uid: user.uid,
                email: email,
                label: label,
                password: pass,
                cycleHint: 'Bulanan',
              ),
            );
        refreshAllBudgetProviders(ref);
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              backgroundColor: const Color(0xFF059669),
              content: Text('Akun $label ditambahkan & aktif!'),
            ),
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(e.message ?? 'Gagal menambah akun.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final accountsAsync = ref.watch(savedAccountsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.switch_account_rounded,
                  color: Color(0xFF10B981),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Ganti Akun Instan',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Pindah langsung antara akun kamu & pasangan tanpa logout.',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 16),
            accountsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('Error: $e'),
              data: (accounts) {
                final effectiveList = [...accounts];
                if (currentUser != null &&
                    !effectiveList.any((a) => a.uid == currentUser.uid)) {
                  effectiveList.insert(
                    0,
                    SavedAccount(
                      uid: currentUser.uid,
                      email: currentUser.email ?? 'Akun Aktif',
                      label: (currentUser.email ?? 'Akun').split('@').first,
                      password: '',
                    ),
                  );
                }

                return Column(
                  children: effectiveList.map((acc) {
                    final isActive = acc.uid == currentUser?.uid;
                    final isSwitching = _switchingUid == acc.uid;
                    final currentDisplayName = currentUser?.displayName?.trim();
                    final displayLabel = isActive &&
                            currentDisplayName?.isNotEmpty == true
                        ? currentDisplayName!
                        : acc.label;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: isActive
                            ? const Color(0xFF10B981).withValues(alpha: 0.12)
                            : (isDark
                                  ? Colors.white.withValues(alpha: 0.04)
                                  : const Color(0xFFF8FAFC)),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isActive
                              ? const Color(0xFF10B981)
                              : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : const Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          onTap: _busy ? null : () => _switchTo(acc),
                          leading: CircleAvatar(
                            backgroundColor: isActive
                                ? const Color(0xFF10B981)
                                : Colors.blueGrey.shade700,
                            child: Text(
                              displayLabel.isNotEmpty
                                  ? displayLabel[0].toUpperCase()
                                  : 'A',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          title: Text(
                            displayLabel,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${acc.email} • ${acc.cycleHint}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: isSwitching
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : isActive
                              ? const Chip(
                                  label: Text(
                                    'Aktif',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                )
                              : const Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 15,
                                ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 6),
            if (!_showAddForm)
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => setState(() => _showAddForm = true),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Tambah / Login Akun Pasangan'),
              )
            else ...[
              const Divider(height: 24),
              Text(
                _isRegister ? 'Buat Akun Baru' : 'Login Akun Tambahan',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _labelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Panggilan (Misal: Pasangan)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Akun',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _isRegister = !_isRegister),
                    child: Text(
                      _isRegister ? 'Sudah punya akun?' : 'Daftar akun baru?',
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _showAddForm = false),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: _busy ? null : _addAndSwitchAccount,
                    child: Text(_busy ? 'Memproses...' : 'Simpan & Pindah'),
                  ),
                ],
              ),
            ],
            const Divider(height: 24),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
              onPressed: _busy
                  ? null
                  : () async {
                      Navigator.of(context).pop();
                      await FirebaseAuth.instance.signOut();
                    },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Keluar dari Semua Akun (Logout)'),
            ),
          ],
        ),
      ),
    );
  }
}
