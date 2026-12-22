# Perencana Produksi Pia

Aplikasi web statis (satu file `index.html`) dengan database Supabase. Dipakai leader untuk melihat rencana mesin dan man power, mengisi hasil produksi aktual, dan melihat loss capacity dari histori.

## Isi folder
- `index.html` — aplikasi. Kunci Supabase ada di `CFG` dekat awal skrip.
- `img/` — gambar tema (logo, kemasan, latar).
- `schema.sql` — tabel, login, dan aturan akses. Dijalankan sekali di proyek Supabase.

## Alur kerja
1. Admin mengisi **Rencana hari ini**: varian, target karton per line, jam kerja dan jam istirahat (normal 7 dan 1, bisa 10 dan 2).
2. Di awal shift, tiap leader area mengisi absen man power dan jumlah mesin jalan per line untuk areanya.
3. Di akhir shift, tiap leader mengisi hasil produksi areanya, lalu aplikasi menghitung kecepatan aktual dan loss capacity.
4. Tab **Man Power** menampilkan absen dan kebutuhan semua area, tab **Histori** merekap per hari.

Area: cooker, mixer, encrusting, oven dan aging, wrapping, packing.

## Langkah pasang
1. Proyek Supabase `produksi-pia` sudah dibuat dan `schema.sql` sudah dijalankan.
2. Unggah isi folder ke repo GitHub, lalu Settings > Pages > Deploy from branch (main, folder root).
3. Supabase > Authentication > URL Configuration: isi Site URL dengan alamat GitHub Pages.
4. **Orang pertama yang mendaftar otomatis menjadi admin.**
5. Tujuh akun: 1 admin dan 6 leader. Leader mendaftar sendiri, lalu admin menyetujui dan memilih areanya di Pengaturan > Pengguna.

## Aturan akses
- Leader yang disetujui: membaca semua data, tetapi hanya bisa menulis isian areanya sendiri.
- Admin: semua itu, ditambah rencana harian, menghapus histori, data master, persetujuan dan area pengguna.
- Publishable key aman ada di halaman web, karena semua data dilindungi aturan akses di database.
