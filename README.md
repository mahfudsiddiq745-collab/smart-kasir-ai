# KASIR SANTOSA MANDIRI

Aplikasi kasir untuk toko ATK, makanan, minuman, dan fotokopi (Android dan Web).

> Status: **tahap 1**. Build APK dan Web diuji lewat GitHub Actions.
> Jangan dipakai untuk transaksi sungguhan dulu.

## Cara termudah (tanpa memasang Flutter)

1. Buat akun di github.com, lalu pasang **GitHub Desktop** di komputer.
2. Ekstrak file ZIP proyek ini.
3. Di GitHub Desktop: *File > Add local repository*, pilih folder `smart-kasir-ai`,
   lalu klik **create a repository**, **Commit to main**, dan **Publish repository**.
4. Di halaman repository, buka tab **Actions** > **Uji dan Bangun**.
5. Tunggu sampai selesai. Centang hijau: unduh `smart-kasir-apk` di bagian *Artifacts*.
   Silang merah: buka langkah yang merah, salin pesan error, kirim ke Claude.
6. Pindahkan APK ke HP dan pasang (izinkan pemasangan dari sumber ini).

### Versi web / PWA

Repository **Settings > Pages > Source: GitHub Actions**, lalu **Settings > Secrets and
variables > Actions > Variables**, tambahkan `ENABLE_PAGES` = `true`, dan jalankan ulang
workflow. GitHub Pages gratis hanya untuk repository publik.
Buka situsnya dua kali saat online sebelum mencoba offline.

## Akun demo

Tanpa Supabase, aplikasi berjalan dalam mode demo:

| Email | Kata sandi |
|---|---|
| pemilik@demo.local | demo1234 |
| kasir@demo.local | demo1234 |

## Menghubungkan Supabase

1. Buat proyek di supabase.com.
2. **SQL Editor**: jalankan `supabase/migrations/0001_init.sql`, lalu `0002_barcode.sql`, `0003_stock_category.sql`, `0004_purchases_contacts.sql`, `0005_expenses_users.sql`, dan `0006_store_settings.sql`.
   Lalu pasang Edge Function `supabase/functions/manage-users`.
3. **Authentication**: matikan pendaftaran publik (*Allow new users to sign up*).
4. **Authentication > Users > Add user**: buat akun pemilik (email terkonfirmasi), salin UID.
5. **SQL Editor**, ganti UID dan nama:

   ```sql
   insert into public.profiles (id, name, role)
   values ('UID-DARI-LANGKAH-4', 'Nama Anda', 'pemilik');
   ```

6. Di GitHub, tambahkan *Variables*: `SUPABASE_URL`, `SUPABASE_ANON_KEY`
   (anon/publishable key), `STORE_NAME`. Jalankan ulang workflow.

**Jangan pernah** memasukkan `service_role`/secret key atau API Key Claude ke Variables,
file proyek, atau aplikasi.

## Mengaktifkan Asisten AI

1. Buat API Key di Claude Console (berbayar sesuai pemakaian).
2. Supabase > **Edge Functions > Secrets**: tambahkan `ANTHROPIC_API_KEY`.
3. Buat Edge Function bernama `ai-assistant`, tempel isi
   `supabase/functions/ai-assistant/index.ts`, lalu *Deploy*.

## Menjalankan di komputer sendiri (opsional)

Perlu Flutter 3.44.6, Python 3, dan Android Studio (untuk Android).

```bash
python tool/setup_platforms.py
flutter pub get
flutter test
flutter run -d chrome --dart-define-from-file=config/env.json
```

Salin `config/env.example.json` menjadi `config/env.json` lebih dulu.

## Struktur folder

```
lib/
  core/       konfigurasi, tema, format Rupiah
  domain/     model, aturan bisnis, kontrak, sinkronisasi, struk
  data/       database lokal (sembast), Supabase, mode demo
  platform/   kode khusus Android atau Web
  app/        penghubung tampilan dan logika
  ui/         halaman
test/         pengujian
web/          PWA dan service worker
supabase/     database dan backend AI
tool/         skrip penyiapan build
.github/      build otomatis
```

Folder `android/` dibuat otomatis oleh `tool/setup_platforms.py`.

## Barcode

- **Kamera:** ikon scan di halaman Kasir atau di form barang.
- **Alat scanner USB/Bluetooth** (mode keyboard, akhiran Enter): ketuk kotak pencarian di Kasir, lalu scan.

## Tombol keyboard di Kasir

**F8** membuka pembayaran, F8 lagi menyimpan (setelah uang diterima cukup), dan F8 sekali lagi memulai transaksi baru.

Di kotak pencarian: **tombol arah** memilih barang, **Enter** menambahkannya (tekan lagi untuk menambah jumlah), **Esc** menghapus pencarian.

Di **Data Barang**: **↑ ↓** memilih, **Enter** mengubah barang (khusus pemilik), **Esc** menghapus pencarian.

## Printer dan Excel

- **Android:** pasangkan printer di Pengaturan Bluetooth HP, lalu **Pengaturan > Printer struk > Pilih** dan **Tes cetak**.
- **Komputer:** pasang driver printer, tekan **Cetak struk**, pilih printer di dialog browser, skala 100% tanpa header/footer.
- **Excel:** **Pengaturan > Unduh data ke Excel** (khusus pemilik).

Barcode **wajib** saat menambah atau mengubah barang; tombol **Buat kode otomatis** untuk barang atau jasa tanpa barcode pabrik. Scan di kotak pencarian Data Barang membuka barang tersebut, atau form tambah jika belum terdaftar.

## Sinkronisasi

- Setiap transaksi punya UUID; server menolak penggandaan.
- Transaksi, stok, dan antrean disimpan sekaligus (atomik).
- Antrean hanya dihapus setelah server menjawab `accepted` atau `duplicate`.
- Perubahan barang memakai nomor versi; jika bentrok, muncul di **Pengaturan**.
- Sinkron otomatis tiap 30 detik selama aplikasi terbuka.

## Uji manual

1. Masuk sebagai pemilik, buka Kasir, jual 2 barang, periksa kembalian dan struk.
2. Tutup lalu buka aplikasi: transaksi dan stok harus tetap ada.
3. (Supabase) Matikan internet, buat transaksi: status "antrean". Nyalakan lagi:
   antrean kosong dan data muncul **satu kali** di tabel `sales`.

## Keterbatasan tahap 1

- APK ditandatangani dengan kunci sementara. APK baru mungkin **tidak bisa menimpa** yang lama,
  dan menghapus aplikasi ikut menghapus transaksi yang belum tersinkron.
- Printer USB thermal Android belum didukung langsung (hanya lewat dialog cetak Android).
- Ekspor Excel adalah laporan, bukan cadangan yang bisa dipulihkan.
- Laporan di Dashboard hanya dari transaksi di perangkat itu.
- Penambahan stok, pembelian, hapus barang, dan menu lain belum dibuat.
- Kasir dapat membaca harga modal langsung dari database.
- Koreksi transaksi yang ditolak server belum tersedia.
