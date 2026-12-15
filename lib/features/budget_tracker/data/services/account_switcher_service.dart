import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SavedAccount {
  final String uid;
  final String email;
  final String label;
  final String? cycleHint;
  final String? password;

  const SavedAccount({
    required this.uid,
    required this.email,
    required this.label,
    this.cycleHint,
    this.password,
  });

  SavedAccount copyWith({String? label, String? cycleHint, String? password}) {
    return SavedAccount(
      uid: uid,
      email: email,
      label: label ?? this.label,
      cycleHint: cycleHint ?? this.cycleHint,
      password: password ?? this.password,
    );
  }

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'email': email,
    'label': label,
    'cycleHint': cycleHint,
    'password': password,
  };

  factory SavedAccount.fromJson(Map<String, dynamic> json) {
    return SavedAccount(
      uid: json['uid']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      label: json['label']?.toString() ?? 'Akun',
      cycleHint: json['cycleHint']?.toString(),
      password: json['password']?.toString(),
    );
  }
}

class AccountSwitcherService {
  static const _storageKey = 'duitku_saved_accounts_v1';
  static String? _memoryFallbackRaw;

  Future<String?> _readRaw() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getString(_storageKey);
      if (val != null) _memoryFallbackRaw = val;
      return val ?? _memoryFallbackRaw;
    } catch (_) {
      return _memoryFallbackRaw;
    }
  }

  Future<void> _writeRaw(String raw) async {
    _memoryFallbackRaw = raw;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, raw);
    } catch (_) {
      // Tetap aman di memori sesi jika plugin belum ter-register sebelum restart penuh
    }
  }

  Future<List<SavedAccount>> loadAccounts() async {
    final raw = await _readRaw();
    final list = <SavedAccount>[];

    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              list.add(
                SavedAccount.fromJson(
                  item.map((k, v) => MapEntry(k.toString(), v)),
                ),
              );
            }
          }
        }
      } catch (_) {}
    }

    // Pastikan akun yang sedang aktif login selalu muncul di daftar
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null && currentUser.email != null) {
      final currentAccountIndex = list.indexWhere(
        (account) => account.uid == currentUser.uid,
      );
      final currentDisplayName = currentUser.displayName?.trim();
      final defaultLabel = currentDisplayName?.isNotEmpty == true
          ? currentDisplayName!
          : currentUser.email!.split('@').first;

      if (currentAccountIndex < 0) {
        list.insert(
          0,
          SavedAccount(
            uid: currentUser.uid,
            email: currentUser.email!,
            label: defaultLabel,
          ),
        );
        await _saveList(list);
      } else if (currentDisplayName?.isNotEmpty == true &&
          list[currentAccountIndex].label != currentDisplayName) {
        // Nama profil Firebase menjadi sumber utama untuk akun yang sedang aktif.
        list[currentAccountIndex] = list[currentAccountIndex].copyWith(
          label: currentDisplayName,
        );
        await _saveList(list);
      }
    }

    return list;
  }

  Future<void> _saveList(List<SavedAccount> accounts) async {
    final encoded = jsonEncode(accounts.map((a) => a.toJson()).toList());
    await _writeRaw(encoded);
  }

  Future<void> saveOrUpdateAccount(SavedAccount account) async {
    final list = await loadAccounts();
    final idx = list.indexWhere((a) => a.uid == account.uid);
    if (idx >= 0) {
      list[idx] = account.copyWith(
        password: account.password ?? list[idx].password,
        cycleHint: account.cycleHint ?? list[idx].cycleHint,
      );
    } else {
      list.add(account);
    }
    await _saveList(list);
  }

  Future<void> updateAccountMeta({
    required String uid,
    String? label,
    String? cycleHint,
  }) async {
    final list = await loadAccounts();
    final idx = list.indexWhere((a) => a.uid == uid);
    if (idx >= 0) {
      list[idx] = list[idx].copyWith(label: label, cycleHint: cycleHint);
      await _saveList(list);
    }
  }

  Future<void> updateAccountCredentials({
    required String uid,
    String? email,
    String? password,
  }) async {
    final list = await loadAccounts();
    final idx = list.indexWhere((account) => account.uid == uid);
    if (idx < 0) return;

    final current = list[idx];
    list[idx] = SavedAccount(
      uid: current.uid,
      email: email ?? current.email,
      label: current.label,
      cycleHint: current.cycleHint,
      password: password ?? current.password,
    );
    await _saveList(list);
  }

  Future<void> removeAccount(String uid) async {
    final list = await loadAccounts();
    list.removeWhere((a) => a.uid == uid);
    await _saveList(list);
  }

  Future<void> switchToAccount(SavedAccount account) async {
    if (FirebaseAuth.instance.currentUser?.uid == account.uid) return;
    if (account.password == null || account.password!.isEmpty) {
      await FirebaseAuth.instance.signOut();
      return;
    }
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: account.email,
      password: account.password!,
    );
  }
}
