# Panduan Pengguna Stackvane

*[All languages · 所有語言](README.md)*

## Instalasi

1. Unduh `Stackvane.dmg` dari [Releases](https://github.com/jackie30O7/Stackvane/releases/latest), buka, lalu seret **Stackvane** ke pintasan Applications.
2. Stackvane tidak dinotarisasi Apple (ditandatangani dengan sertifikat sendiri), jadi macOS memblokirnya pertama kali. Buka sekali, lalu di **Pengaturan Sistem → Privasi & Keamanan** klik **Tetap Buka**.
3. Wizard izin terbuka di tengah layar. Selesaikan dari atas ke bawah.

Stackvane ada di bar menu. Aplikasi ini menampilkan semua aplikasi dan paket di Mac Anda beserta sumber, versi, dan pembuatnya, memeriksa pembaruan, lalu memasangnya untuk Anda.

## Lampu di bar menu
- **Hijau**: semuanya terbaru. **Merah**: ada pembaruan. **Sian**: sedang memperbarui. **Kosong**: sedang memeriksa, atau belum diperiksa.
- Klik lampu untuk membuka panel.

## Panel bar menu
- Menampilkan semua yang punya pembaruan. Langsung ketik untuk mencari.
- **↑ ↓** memilih item, **Return** atau **klik dua kali** memperbaruinya, **klik kanan** menampilkan tindakan lain, **⌘F** pindah ke kolom pencarian.
- **Esc** membatalkan pilihan; tekan lagi untuk menutup panel.
- Pembaruan yang dimulai dari sini menampilkan kemajuannya di panel, tanpa membuka jendela utama.

## Jendela utama
- Bar samping menyaring menurut grup atau sumber. Kartu di atas (pembaruan, pembaruan besar, dan lainnya) bisa diklik untuk menampilkan itemnya.
- **⌘F**, **↑ ↓**, **Return**, **klik dua kali**, dan **klik kanan** bekerja seperti di panel. **Esc** membatalkan pilihan, lalu menghapus pencarian.
- **⌘-klik** atau **⇧-klik** untuk memilih beberapa item; **Return** atau tombol di kanan atas hanya memperbarui item tersebut.
- **Tidak dapat diperbarui** berisi item yang tidak dapat diperbarui Stackvane, dengan alasannya di kolom **Status**.
- Klik judul kolom (**Nama**, **Sumber**, **Versi**, atau **Status**) untuk mengurutkan. Klik lagi untuk membalik urutannya.
- **Ekspor Daftar…** di menu **Urutkan dan saring** menyimpan daftar yang sedang dilihat sebagai file CSV untuk Numbers atau Excel.

## Memperbarui
- Pembaruan berjalan di dalam Stackvane dengan bilah kemajuan.
- Jika pembaruan butuh kata sandi, Stackvane memintanya di jendelanya sendiri. Kata sandi hanya disimpan jika Anda memilih **Simpan di Rantai Kunci**.
- Beberapa aplikasi harus ditutup sebelum diperbarui. Stackvane akan bertanya dulu.
- Klik kanan item dan pilih **Lewati Versi …** agar tidak diingatkan lagi tentang versi itu.
- Pilih **Jangan Pernah Tampilkan Pembaruan** untuk menyembunyikan semua pembaruan suatu item. Batalkan di Pengaturan › **Versi yang Dilewati**.
- Klik kanan pembaruan lalu pilih **Yang Baru** untuk melihat perubahannya sebelum memperbarui. Pilihan ini hanya muncul jika Stackvane mengetahui halamannya.

## Memasang dan menghapus
- Klik **+** di bagian atas jendela utama (atau tekan **⌘N**) untuk membuka **Pasang Perangkat Lunak**, lalu ketik nama atau tempel alamat GitHub untuk memasang dengan Homebrew.
- Jika tidak ada di Homebrew, gunakan **Cari tap milik pembuatnya**. Asalnya ditampilkan sebelum pemasangan, dan hanya item itu yang dipercaya.
- Aktifkan **Cari juga di App Store** untuk menyertakan hasil dari App Store. Teks pencarian lalu dikirim ke Apple. App gratis dapat dipasang di sini; app berbayar dibuka di App Store. Ini memerlukan alat gratis mas.
- **Lainnya dari pembuat Stackvane** di bar samping menampilkan app lain dari pembuatnya. Jika Mac Anda tidak memiliki Homebrew, Stackvane menawarkan untuk mengunduh penginstal resminya.
- Untuk memakainya dari Terminal, aktifkan **Gunakan perintah “stackvane” di Terminal** di Pengaturan › Umum, lalu ketik `stackvane help`.
- Klik ikon tong sampah di akhir baris (atau klik kanan, **Hapus Instalan…**) untuk menghapus instalan. App ditampilkan bersama file yang ditinggalkannya; yang dipilih dipindahkan ke Tong Sampah. Item yang mungkin digunakan app lain tidak langsung dipilih. Data iCloud dan dokumen Anda tidak disentuh. Item Homebrew yang masih digunakan paket lain tidak dapat dihapus.
- Setiap file menampilkan alasan mengapa dianggap milik app. Data yang mungkin hanya ada di Mac ini, seperti pesan, penanda, atau mesin virtual, dicantumkan tetapi tidak dipilih. Setelah menghapus instalasi, klik **Kembalikan** di jendela yang sama atau di **Riwayat Pembaruan** untuk memulihkan file sampai Anda mengosongkan Tong Sampah. App yang dihapus Homebrew harus diinstal lagi.

## Dari mana pembaruan berasal
- **Pengelola paket**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts, dan ekstensi VS Code. Aplikasi dari Setapp, pip, Nix, dan conda hanya ditampilkan dan diserahkan ke alatnya sendiri.
- **Aplikasi yang diunduh dari web**: sumber pembaruan milik aplikasi (Sparkle atau Electron), server pembuatnya, resep komunitas OpenUpdater (disinkronkan sehari sekali), aturan Installomator, dan data Homebrew Cask.
- **Aplikasi buatan sendiri** di folder yang Anda atur di Pengaturan › Sumber › Folder aplikasi buatan sendiri: dibandingkan dengan folder kode sumbernya dan rilisnya di GitHub, Gitee, Codeberg, GitLab, dan situs serupa, lalu dibangun ulang dari kode sumber.
- Sumber yang belum berisi apa pun tetap mati, dan menyala sendiri begitu ada item.

## Pengaturan
- **Gaya**: sembilan tampilan untuk jendela Stackvane. **Bawaan** (bawaan) mengikuti mode terang atau gelap dan warna aksen Mac, seperti Finder.
- **Umum**: bahasa, buka saat masuk, dan asisten izin.
- **Pemeriksaan Pembaruan**: seberapa sering memeriksa, periksa saat dibuka, notifikasi, pasang otomatis pembaruan kecil alat pengembang (mati secara bawaan), dependensi Homebrew, dan sinkronisasi resep komunitas.
- **Sumber**: matikan sumber untuk menyembunyikannya dari daftar, jumlah pembaruan, dan lampu.
- **Riwayat Pembaruan**: apa yang diperbarui dan kapan.

## Izin
- Asisten izin terbuka saat Stackvane pertama kali dijalankan. Setelahnya buka dari **Pengaturan › Umum › Izin…**.
- **Manajemen App** memungkinkan Stackvane mengganti aplikasi saat memperbarui. **Otomatisasi** memungkinkan menutup aplikasi sebelum memperbaruinya. **Pemberitahuan** memberi tahu Anda tentang pembaruan baru.
- **Akses Disk Penuh**: Diperlukan untuk menghapus semua yang ditinggalkan aplikasi. Tanpanya, macOS menutup akses ke data aplikasi lain.
- Setiap tombol membuka halaman yang tepat di Pengaturan Sistem. Begitu izin aktif, muncul **Aktif** berwarna hijau.

## Tips
- Jika Anda masuk ke GitHub CLI (`gh`), Stackvane memakai akun itu untuk memeriksa GitHub, sehingga bisa memeriksa jauh lebih sering per jam.
- Menemukan masalah? Gunakan **Pengaturan › Bantuan & Dukungan › Laporkan Masalah…**.
