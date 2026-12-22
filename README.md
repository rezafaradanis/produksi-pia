# Perencana Produksi Pia

Aplikasi web statis (satu file `index.html`) dengan database Supabase. Dipakai leader untuk melihat rencana mesin dan man power, mengisi hasil produksi aktual, dan melihat loss capacity dari histori.

## Isi folder
- `index.html` — aplikasi.
- `schema.sql` — tabel, login, dan aturan akses. Sudah dijalankan di proyek Supabase `produksi-pia`.

## Langkah pasang
1. Settings > Pages > Deploy from branch (main, folder root).
2. Supabase > Authentication > URL Configuration: isi Site URL dengan alamat GitHub Pages.
3. **Orang pertama yang mendaftar otomatis menjadi admin.** Daftar sendiri lebih dulu sebelum membagikan link.
4. Leader lain mendaftar sendiri, lalu admin menyetujui di tab Pengaturan > Pengguna.

## Aturan akses
- Leader yang disetujui: membaca dan menyimpan histori, membaca data master.
- Admin: semua itu, ditambah menghapus histori, menyimpan data master, dan menyetujui pengguna.
- Publishable key aman ada di halaman web, karena semua data dilindungi aturan akses di database.

## Tema
Warna ada di blok `:root` paling atas pada CSS (`--brand`, `--brand-2`, `--accent`). Ganti dengan kode warna perusahaan.
