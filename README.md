# FastBooking

**Nama:** Muhammad Rafi Febrio
**NIM:** 24051214196

FastBooking adalah aplikasi reservasi meja dan pemesanan makanan untuk restoran Kenneth Resto. Pengguna dapat memilih meja, menentukan tanggal, jam, dan jumlah tamu, memesan menu, lalu membayar melalui aplikasi. Setelah pembayaran berhasil, pengguna menerima QR dan kode booking untuk ditunjukkan kepada pelayan saat tiba di restoran. Pengguna juga dapat memesan makanan langsung di tempat tanpa reservasi meja.

## Cara Menjalankan

Tech stack: Flutter, REST API (Node.js + Express), PostgreSQL.
Prasyarat: Flutter SDK, Node.js 18+, PostgreSQL.

Unduh atau clone repository ini, lalu buka foldernya pada VS Code. Seluruh perintah di bawah diketik pada terminal VS Code, satu baris pada satu waktu.

### 1. Database

Buka pgAdmin (Query Tool) atau psql, lalu buat database dengan nama `fastbooking`:

```
CREATE DATABASE fastbooking;
```

Selanjutnya jalankan seluruh file SQL pada folder `database` secara berurutan, yaitu semua file di `database/migrations` (001 sampai 019), kemudian semua file di `database/seeds` (001 sampai 004). Pada pgAdmin, buka Query Tool pada database `fastbooking`, tempel isi setiap file sesuai urutan, lalu jalankan.

Cara lain melalui PowerShell, dari folder utama proyek (sesuaikan lokasi `psql` dan password PostgreSQL):

```
$psql = "C:\Program Files\PostgreSQL\18\bin\psql.exe"
$env:PGPASSWORD = "password_postgresql"
Get-ChildItem database\migrations\*.sql | Sort-Object Name | ForEach-Object { & $psql -U postgres -d fastbooking -f $_.FullName }
Get-ChildItem database\seeds\*.sql | Sort-Object Name | ForEach-Object { & $psql -U postgres -d fastbooking -f $_.FullName }
```

Jalankan file seed satu kali saja, karena jika diulang datanya akan ganda.

### 2. Backend

```
cd backend
cp .env.example .env      # Windows: copy .env.example .env
```

Isi file `.env`: `DB_PASSWORD` (password PostgreSQL) dan `JWT_SECRET` (teks acak apa saja). Isian lainnya dibiarkan sesuai bawaan. Lalu:

```
npm install
npm start                 # API di http://localhost:3000
```

Pastikan server berjalan dengan membuka `http://localhost:3000/api/health`. Hasilnya harus berupa `{"status":"ok", ...}`.

Setelah backend menyala, buka terminal baru untuk menjalankan frontend.

### 3. Frontend

```
cd frontend
flutter pub get
flutter run -d chrome     # atau pilih emulator Android
```

Login memakai nomor telepon apa saja (contoh `812 3456 7890`). Kode OTP tampil pada pesan mengambang di bagian atas layar, lalu ketik kode tersebut untuk verifikasi. Pembayaran pada aplikasi ini bersifat simulasi: setelah memilih metode pembayaran, tekan **Saya Sudah Bayar**.

## Catatan

- Pengiriman OTP dan pembayaran disimulasikan, sehingga tidak diperlukan layanan SMS maupun penyedia pembayaran.
- Login dengan Google bersifat opsional, hanya berjalan pada aplikasi Android, dan memerlukan Client ID milik sendiri. Gunakan login nomor telepon sebagai cara utama.
- Setiap reservasi meja wajib disertai pesanan menu, dan meja VIP memiliki minimal order Rp 500.000.