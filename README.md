# DuitKu

DuitKu adalah aplikasi Flutter untuk mencatat gaji, membagi uang ke pos anggaran, mencatat pengeluaran, dan mengelola tabungan. Data akun dan anggaran disimpan per pengguna di Firebase Authentication dan Firebase Realtime Database.

## Status proyek

**Status: MVP dengan fitur inti sudah terpasang; integrasi dan QA menyeluruh masih berjalan.** Catatan ini mencerminkan kondisi repo pada 11 Desember 2026.

### Fitur yang sudah tersedia

- Daftar akun dan masuk menggunakan email dan kata sandi Firebase.
- Opsi **Ingat saya** menyimpan email untuk login berikutnya.
- Halaman lupa sandi untuk meminta email reset Firebase.
- Halaman profil untuk mengubah nama, meminta verifikasi email baru, dan mengganti kata sandi.
- Dashboard siklus gaji yang menampilkan gaji, nominal terpakai, pos anggaran, dan sisa uang.
- Pengaturan siklus gajian mingguan atau bulanan, termasuk konfirmasi saat memulai siklus baru.
- Mengubah pengaturan siklus memperbarui settings dan metadata siklus aktif tanpa membuat transaksi tabungan; rollover tabungan dicatat saat siklus baru benar-benar dimulai.
- Pencatatan gaji dan pembagian nominal ke pos anggaran.
- Pengelolaan pos: buat, ubah, arsipkan, hapus, dan pindahkan alokasi.
- Nominal pos wajib lebih dari Rp 0. Pos harian mengurangi jatah siklus; tagihan bulanan wajib memiliki tanggal jatuh tempo, tetap terpisah dari jatah harian, dan dicatat sebagai debit tabungan saat dikonfirmasi.
- Tabungan Makeup khusus siklus mingguan: nominal sisihan otomatis per gajian mingguan bisa diatur dan dibatasi oleh sisa gaji setelah pos harian serta tagihan bulanan. Daftar perlengkapan dapat ditambah, diubah, dan dihapus; pembeliannya memotong saldo khusus, rekap tersedia per bulan, dan saldo terbawa ke bulan berikutnya.
- Pencatatan serta penghapusan transaksi pengeluaran.
- Buku besar tabungan dengan transaksi setor dan tarik; penarikan dapat diarahkan ke pos anggaran.
- Ganti akun, tema terang/gelap, format nominal rupiah, dan tata letak responsif.
- Sinkronisasi data anggaran melalui Firebase Realtime Database berdasarkan UID pengguna.

### Yang perlu dibereskan sebelum dianggap rilis

- Login di browser pernah menghasilkan HTTP 400 pada endpoint Firebase `signInWithPassword`. Penyebab pastinya belum terkonfirmasi; cek email/kata sandi, provider **Email/Password**, dan konfigurasi Firebase project yang dipakai.
- Pastikan Realtime Database sudah dibuat dan rules-nya membatasi setiap pengguna ke `users/{uid}` miliknya. File rules database belum ada di repo ini.
- Uji alur lengkap di browser dan perangkat Android dengan akun Firebase yang benar, termasuk reset sandi, ubah email, siklus gaji, dan tarik tabungan.
- `test/widget_test.dart` masih berisi smoke test lama yang mencari teks `DuitKu Envelope`, sedangkan judul aplikasi sekarang `DuitKu`. Perbarui test agar sesuai sebelum menjadikan hasil test sebagai pemeriksaan rilis.
- Fitur ganti akun saat ini menyimpan data akun, termasuk field password, melalui `SharedPreferences`. Ganti penyimpanan password ke penyimpanan aman perangkat atau jangan simpan password sebelum rilis.
- Pos bulanan lama akan dipisahkan dari alokasi harian saat aplikasi memuat data. Nominal diambil dari jatah aktif sebelumnya bila tersedia; tanggal jatuh tempo perlu diisi lewat Edit Pos.
- Runner Linux tersedia sebagai scaffold Flutter, tetapi konfigurasi Firebase yang dibuat saat ini mencakup Android, iOS, macOS, web, dan Windows. Linux perlu dikonfigurasi bila menjadi target.

## Teknologi dan arsitektur

| Bagian | Teknologi / lokasi | Tugas |
| --- | --- | --- |
| UI | Flutter Material 3 | Layar login, dashboard, pengaturan, profil, dan tabungan |
| State | `flutter_riverpod` | Provider autentikasi, dashboard, repository, akun tersimpan, dan tema |
| Autentikasi | Firebase Authentication | Daftar, masuk, reset sandi, dan pengelolaan profil |
| Penyimpanan awan | Firebase Realtime Database | Siklus, pos anggaran, transaksi, dan buku besar tabungan |
| Preferensi lokal | `shared_preferences` | Email login yang diingat dan daftar akun untuk fitur ganti akun; saat ini field password juga ikut tersimpan |
| Format angka | `intl` | Tampilan nominal Rupiah |
| Kode aplikasi | `lib/` | Dikelompokkan menjadi `core` dan fitur `budget_tracker` dengan lapisan data, domain, dan presentation |

Repository menyimpan data anggaran di bawah UID pengguna. Bentuk path utamanya:

```text
users/
└── {uid}/
    ├── settings/
    ├── cycles/
    │   └── {cycleId}/
    │       └── allocations/{categoryId}
    ├── categories/{categoryId} # termasuk monthlyAmount dan dueDay untuk tagihan bulanan
    ├── expenses/
    ├── savings_ledger/         # termasuk mutasi scheduled_monthly_payment
    ├── makeup_items/           # daftar perlengkapan Makeup pilihan pengguna
    └── makeup_ledger/          # setoran mingguan dan pembelian perlengkapan Makeup
```

## Menjalankan aplikasi

Pastikan Flutter dan Dart sudah terpasang, lalu jalankan dari root repo:

```powershell
flutter pub get
```

Untuk menjalankan versi web di Chrome pada port `8080`:

```powershell
.\run_web_local.bat
```

Perintah yang setara:

```powershell
flutter run -d chrome --web-port=8080
```

Untuk menjalankan di perangkat Android yang terdeteksi Flutter:

```powershell
flutter run -d android
```

## Menyiapkan Firebase

Repo ini sudah memiliki `firebase.json`, `lib/firebase_options.dart`, dan konfigurasi Android `android/app/google-services.json`. Konfigurasi FlutterFire yang ada menunjuk ke project Firebase `duitku-budget`.

Di Firebase Console:

1. Aktifkan metode login **Email/Password** pada Authentication.
2. Buat atau aktifkan Realtime Database untuk project yang sama.
3. Atur rules agar pengguna yang login hanya bisa membaca dan menulis data pada UID-nya sendiri. Contoh awal:

```json
{
  "rules": {
    "users": {
      "$uid": {
        ".read": "auth != null && auth.uid === $uid",
        ".write": "auth != null && auth.uid === $uid"
      }
    }
  }
}
```

Jangan gunakan rules terbuka untuk data pengguna. Jika aplikasi diarahkan ke Firebase project lain, pasang Firebase CLI resmi, aktifkan FlutterFire CLI, lalu jalankan `flutterfire configure` dari root repo. Perintah FlutterFire memerlukan Firebase CLI (`firebase`) yang bisa dipanggil dari terminal.

## Struktur folder dan file

Berikut peta source code dan konfigurasi utama. File ikon berulang ditulis sebagai pola nama; folder output hasil build seperti `build/`, `.dart_tool/`, dan `ephemeral/` tidak dicantumkan karena dibuat otomatis oleh Flutter.

```text
duitku/
├── README.md                         # Panduan, arsitektur, struktur, dan status proyek
├── pubspec.yaml                      # Nama aplikasi, versi, SDK, dan dependencies
├── pubspec.lock                      # Versi dependency yang terkunci
├── analysis_options.yaml             # Aturan static analyzer dan lint Dart
├── firebase.json                     # Pemetaan konfigurasi FlutterFire
├── duitku.iml                        # Metadata project IDE
├── run_web_local.bat                 # Menjalankan aplikasi web di Chrome port 8080
├── lib/
│   ├── main.dart                     # Inisialisasi Firebase, tema, ProviderScope, dan gate auth
│   ├── firebase_options.dart         # Opsi Firebase per platform (dibuat FlutterFire CLI)
│   ├── core/
│   │   └── utils/
│   │       ├── currency_formatter.dart # Format dan parsing nominal Rupiah
│   │       └── responsive_layout.dart  # Helper tata letak responsif
│   └── features/
│       └── budget_tracker/
│           ├── data/
│           │   ├── repositories/
│           │   │   └── firebase_budget_repository.dart # Implementasi operasi anggaran di RTDB
│           │   └── services/
│           │       └── account_switcher_service.dart   # Penyimpanan akun untuk fitur ganti akun
│           ├── domain/
│           │   ├── entities/
│           │   │   ├── active_cycle_dashboard.dart # Model dashboard dan hasil pergantian siklus
│           │   │   ├── budget_contracts.dart       # Input, kontrak, validasi, dan model anggaran
│           │   │   ├── category_envelope.dart      # Model serta status pos anggaran
│           │   │   ├── makeup_savings_item.dart    # Item perlengkapan Makeup milik pengguna
│           │   │   ├── makeup_savings_summary.dart # Saldo, transaksi, dan rekap bulanan Makeup
│           │   │   ├── payday_settings.dart        # Model pengaturan gajian mingguan/bulanan
│           │   │   └── savings_entry.dart          # Model transaksi buku besar tabungan
│           │   └── repositories/
│           │       └── budget_repository.dart # Kontrak operasi data budget
│           └── presentation/
│               ├── providers/
│               │   └── budget_providers.dart # Provider Riverpod untuk state dan dependensi
│               ├── screens/
│               │   ├── auth_screen.dart            # Login dan pendaftaran akun
│               │   ├── cycle_allocation_screen.dart # Pos anggaran dan alokasi per siklus
│               │   ├── dashboard_screen.dart       # Ringkasan siklus dan transaksi
│               │   ├── makeup_savings_screen.dart  # Tabungan mingguan dan pembelian Makeup
│               │   ├── password_reset_screen.dart  # Form permintaan reset sandi
│               │   ├── payday_settings_screen.dart # Pilihan jadwal/siklus gajian
│               │   ├── profile_screen.dart         # Nama, email, dan kata sandi akun
│               │   └── savings_history_screen.dart # Riwayat, setor, dan tarik tabungan
│               └── widgets/
│                   ├── account_switcher_sheet.dart # Panel tambah/pindah akun
│                   ├── envelope_card.dart          # Kartu ringkasan pos anggaran
│                   ├── expense_input_modal.dart    # Form input pengeluaran
│                   ├── monthly_obligations_section.dart # Tagihan, jatuh tempo, dan konfirmasi bayar
│                   ├── payday_action_banner.dart  # Aksi dan pengingat siklus gaji
│                   ├── payday_confirm_dialog.dart # Konfirmasi mulai siklus baru
│                   └── salary_input_dialog.dart   # Form input dan ubah gaji
├── test/
│   └── widget_test.dart              # Smoke test widget (perlu disesuaikan dengan UI terbaru)
├── web/
│   ├── index.html                    # HTML host Flutter Web
│   ├── manifest.json                 # Metadata Progressive Web App
│   ├── favicon.png                   # Ikon tab browser
│   ├── drift_worker.js               # Worker web dependency
│   ├── sqlite3.wasm                  # SQLite WebAssembly dependency
│   └── icons/                        # Ikon PWA 192/512 px dan maskable
├── android/
│   ├── app/
│   │   ├── build.gradle.kts          # Konfigurasi Gradle aplikasi Android
│   │   ├── google-services.json      # Konfigurasi Firebase untuk Android
│   │   └── src/
│   │       ├── main/
│   │       │   ├── AndroidManifest.xml # Deklarasi aplikasi Android
│   │       │   ├── java/io/flutter/plugins/GeneratedPluginRegistrant.java # Registrasi plugin
│   │       │   ├── kotlin/com/example/duitku/MainActivity.kt # Activity host Flutter
│   │       │   └── res/              # Splash screen, tema, dan ikon launcher
│   │       ├── debug/AndroidManifest.xml
│   │       └── profile/AndroidManifest.xml
│   ├── build.gradle.kts              # Konfigurasi Gradle root
│   ├── settings.gradle.kts           # Plugin dan modul Gradle
│   ├── gradle.properties             # Opsi build Android
│   ├── gradle/wrapper/               # Versi Gradle wrapper
│   ├── gradlew, gradlew.bat          # Wrapper untuk Unix dan Windows
│   ├── local.properties              # Path SDK lokal mesin (file lokal Flutter)
│   └── duitku_android.iml            # Metadata module IDE
├── ios/
│   ├── Flutter/                      # Konfigurasi build Flutter iOS
│   ├── Runner.xcodeproj/             # Project, workspace, dan scheme Xcode
│   ├── Runner.xcworkspace/           # Workspace Xcode
│   ├── Runner/
│   │   ├── AppDelegate.swift         # Entry point aplikasi iOS
│   │   ├── SceneDelegate.swift       # Siklus scene iOS
│   │   ├── Info.plist                # Metadata dan permission aplikasi
│   │   ├── Runner-Bridging-Header.h  # Bridging header Swift/Objective-C
│   │   ├── Base.lproj/               # Storyboard launch dan main
│   │   └── Assets.xcassets/          # App icon dan launch image
│   └── RunnerTests/RunnerTests.swift # Kerangka test native iOS
├── macos/
│   ├── Flutter/                      # Konfigurasi build dan registrant plugin
│   ├── Runner.xcodeproj/             # Project, workspace, dan scheme Xcode
│   ├── Runner.xcworkspace/           # Workspace Xcode
│   ├── Runner/
│   │   ├── AppDelegate.swift         # Entry point aplikasi macOS
│   │   ├── MainFlutterWindow.swift   # Window Flutter
│   │   ├── Info.plist                # Metadata aplikasi
│   │   ├── Configs/                  # Konfigurasi build dan warning
│   │   ├── Assets.xcassets/          # App icon berbagai ukuran
│   │   └── Base.lproj/MainMenu.xib   # Menu utama macOS
│   └── RunnerTests/RunnerTests.swift # Kerangka test native macOS
├── linux/
│   ├── CMakeLists.txt                # Konfigurasi CMake Linux
│   ├── flutter/                      # Build Flutter dan registrant plugin Linux
│   └── runner/                       # Entry point dan window GTK
└── windows/
    ├── CMakeLists.txt                # Konfigurasi CMake Windows
    ├── flutter/                      # Build Flutter dan registrant plugin Windows
    └── runner/                       # Window Win32, entry point, resource, dan app icon
```

### Rincian file platform

Bagian tree utama merangkum beberapa folder aset dan project native. File-file di dalamnya:

- **Android:** `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/example/duitku/MainActivity.kt`, `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java`, `android/app/src/main/res/drawable/launch_background.xml`, `android/app/src/main/res/drawable-v21/launch_background.xml`, `android/app/src/main/res/values/styles.xml`, dan `android/app/src/main/res/values-night/styles.xml`. Ikon launcher ada di `android/app/src/main/res/mipmap-{hdpi,mdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png`. Konfigurasi build: `android/app/build.gradle.kts`, `android/build.gradle.kts`, `android/settings.gradle.kts`, `android/gradle.properties`, `android/gradle/wrapper/gradle-wrapper.properties`, `android/gradle/wrapper/gradle-wrapper.jar`, `android/gradlew`, `android/gradlew.bat`, `android/app/src/debug/AndroidManifest.xml`, dan `android/app/src/profile/AndroidManifest.xml`. `android/local.properties` dan `android/duitku_android.iml` adalah file lokal/IDE.
- **iOS:** `ios/Flutter/AppFrameworkInfo.plist`, `ios/Flutter/Debug.xcconfig`, `ios/Flutter/Release.xcconfig`, `ios/Flutter/Generated.xcconfig`, dan `ios/Flutter/flutter_export_environment.sh`. Project Xcode: `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata`, `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist`, `ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme`, `ios/Runner.xcworkspace/contents.xcworkspacedata`, `ios/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist`, dan `ios/Runner/GeneratedPluginRegistrant.h` serta `.m`. Source runner: `ios/Runner/AppDelegate.swift`, `ios/Runner/SceneDelegate.swift`, `ios/Runner/Info.plist`, `ios/Runner/Runner-Bridging-Header.h`, `ios/Runner/Base.lproj/LaunchScreen.storyboard`, dan `ios/Runner/Base.lproj/Main.storyboard`. Aset: `ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json` dan `Icon-App-*.png`; `ios/Runner/Assets.xcassets/LaunchImage.imageset/Contents.json`, `LaunchImage.png`, `LaunchImage@2x.png`, `LaunchImage@3x.png`, dan `README.md`. Test native: `ios/RunnerTests/RunnerTests.swift`.
- **macOS:** `macos/Flutter/Flutter-Debug.xcconfig`, `macos/Flutter/Flutter-Release.xcconfig`, dan `macos/Flutter/GeneratedPluginRegistrant.swift`. Project Xcode: `macos/Runner.xcodeproj/project.pbxproj`, `macos/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist`, `macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme`, `macos/Runner.xcworkspace/contents.xcworkspacedata`, dan `macos/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist`. Source runner: `macos/Runner/AppDelegate.swift`, `macos/Runner/MainFlutterWindow.swift`, `macos/Runner/Info.plist`, `macos/Runner/Base.lproj/MainMenu.xib`, `macos/Runner/DebugProfile.entitlements`, `macos/Runner/Release.entitlements`, serta `macos/Runner/Configs/AppInfo.xcconfig`, `Debug.xcconfig`, `Release.xcconfig`, dan `Warnings.xcconfig`. Aset ikon ada di `macos/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json` dan `app_icon_*.png`. Test native: `macos/RunnerTests/RunnerTests.swift`.
- **Linux:** `linux/CMakeLists.txt`, `linux/flutter/CMakeLists.txt`, `linux/flutter/generated_plugin_registrant.cc`, `linux/flutter/generated_plugin_registrant.h`, `linux/flutter/generated_plugins.cmake`, `linux/runner/CMakeLists.txt`, `linux/runner/main.cc`, `linux/runner/my_application.cc`, dan `linux/runner/my_application.h`.
- **Windows:** `windows/CMakeLists.txt`, `windows/flutter/CMakeLists.txt`, `windows/flutter/generated_plugin_registrant.cc`, `windows/flutter/generated_plugin_registrant.h`, `windows/flutter/generated_plugins.cmake`, `windows/runner/CMakeLists.txt`, `windows/runner/flutter_window.cpp`, `windows/runner/flutter_window.h`, `windows/runner/main.cpp`, `windows/runner/resource.h`, `windows/runner/Runner.rc`, `windows/runner/runner.exe.manifest`, `windows/runner/utils.cpp`, `windows/runner/utils.h`, `windows/runner/win32_window.cpp`, `windows/runner/win32_window.h`, dan `windows/runner/resources/app_icon.ico`.
- **Web:** `web/index.html`, `web/manifest.json`, `web/favicon.png`, `web/drift_worker.js`, `web/sqlite3.wasm`, serta `web/icons/Icon-192.png`, `Icon-512.png`, `Icon-maskable-192.png`, dan `Icon-maskable-512.png`.

### Isi folder domain dan data

- `domain/entities/` menyimpan model siklus aktif, pos anggaran, pengaturan hari gajian, dan transaksi tabungan. `budget_contracts.dart` juga menampung model input dan hasil operasi.
- `domain/repositories/budget_repository.dart` mendefinisikan operasi yang dibutuhkan fitur tanpa mengikat UI ke Firebase.
- `data/repositories/firebase_budget_repository.dart` membaca dan memperbarui path `users/{uid}` di Realtime Database.
- `presentation/providers/budget_providers.dart` menghubungkan repository dengan widget dan mengelola state asinkron.
- `presentation/screens/` berisi halaman utama aplikasi; `presentation/widgets/` berisi dialog, kartu, dan panel yang dipakai ulang.

## Dependency utama

Daftar dependency sumber ada di `pubspec.yaml`. Yang dipakai langsung oleh fitur aplikasi:

- `firebase_core`, `firebase_auth`, dan `firebase_database` untuk Firebase.
- `flutter_riverpod` untuk state management.
- `shared_preferences` untuk preferensi sederhana di perangkat.
- `intl` untuk format angka dan tanggal.

## Catatan konfigurasi dan keamanan

- Jangan memasukkan password akun Firebase ke dokumentasi atau repository.
- Firebase Realtime Database harus menggunakan rules berbasis `auth.uid`; jangan membuka akses baca/tulis ke semua pengguna.
- Perubahan email Firebase dapat membutuhkan verifikasi lewat email sebelum alamat baru aktif.
- `android/local.properties`, `ios/Flutter/Generated.xcconfig`, dan file sejenis dibuat atau disesuaikan per mesin. Jangan mengandalkan path lokal di dalamnya untuk komputer lain.
