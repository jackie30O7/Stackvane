# Bantuan Stackvane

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
- **{{Can't update}}** berisi item yang tidak dapat diperbarui Stackvane, dengan alasannya di kolom **{{Status}}**.
- Klik judul kolom (**{{Name}}**, **{{Source}}**, **{{Version}}**, atau **{{Status}}**) untuk mengurutkan. Klik lagi untuk membalik urutannya.
- **{{Export List…}}** di menu **{{Sort and filter}}** menyimpan daftar yang sedang dilihat sebagai file CSV untuk Numbers atau Excel.

## Memperbarui
- Pembaruan berjalan di dalam Stackvane dengan bilah kemajuan.
- Jika pembaruan butuh kata sandi, Stackvane memintanya di jendelanya sendiri. Kata sandi hanya disimpan jika Anda memilih **{{Save in Keychain}}**.
- Beberapa aplikasi harus ditutup sebelum diperbarui. Stackvane akan bertanya dulu.
- Klik kanan item dan pilih **{{Skip Version %@}}** agar tidak diingatkan lagi tentang versi itu.
- Pilih **{{Never Show Updates}}** untuk menyembunyikan semua pembaruan suatu item. Batalkan di {{Settings}} › **{{Skipped Versions}}**.
- Klik kanan pembaruan lalu pilih **{{What's New}}** untuk melihat perubahannya sebelum memperbarui. Pilihan ini hanya muncul jika Stackvane mengetahui halamannya.

## Memasang dan menghapus
- Klik **+** di bagian atas jendela utama (atau tekan **⌘N**) untuk membuka **{{Install Software}}**, lalu ketik nama atau tempel alamat GitHub untuk memasang dengan Homebrew.
- Jika tidak ada di Homebrew, gunakan **{{Look for the author's own tap}}**. Asalnya ditampilkan sebelum pemasangan, dan hanya item itu yang dipercaya.
- Aktifkan **{{Also search the App Store}}** untuk menyertakan hasil dari App Store. Teks pencarian lalu dikirim ke Apple. App gratis dapat dipasang di sini; app berbayar dibuka di App Store. Ini memerlukan alat gratis mas.
- **{{More from the author of Stackvane}}** di bar samping menampilkan app lain dari pembuatnya. Jika Mac Anda tidak memiliki Homebrew, Stackvane menawarkan untuk mengunduh penginstal resminya.
- Untuk memakainya dari Terminal, aktifkan **{{Use the “stackvane” command in Terminal}}** di {{Settings}} › {{General}}, lalu ketik `stackvane help`.
- Klik ikon tong sampah di akhir baris (atau klik kanan, **{{Uninstall…}}**) untuk menghapus instalan. App ditampilkan bersama file yang ditinggalkannya; yang dipilih dipindahkan ke Tong Sampah. Item yang mungkin digunakan app lain tidak langsung dipilih. Data iCloud dan dokumen Anda tidak disentuh. Item Homebrew yang masih digunakan paket lain tidak dapat dihapus.
- Setiap file menampilkan alasan mengapa dianggap milik app. Data yang mungkin hanya ada di Mac ini, seperti pesan, penanda, atau mesin virtual, dicantumkan tetapi tidak dipilih. Setelah menghapus instalasi, klik **{{Put Back}}** di jendela yang sama atau di **{{Update History}}** untuk memulihkan file sampai Anda mengosongkan Tong Sampah. App yang dihapus Homebrew harus diinstal lagi.

## Dari mana pembaruan berasal
- **Pengelola paket**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts, dan ekstensi VS Code. Aplikasi dari Setapp, pip, Nix, dan conda hanya ditampilkan dan diserahkan ke alatnya sendiri.
- **Aplikasi yang diunduh dari web**: sumber pembaruan milik aplikasi (Sparkle atau Electron), server pembuatnya, resep komunitas OpenUpdater (disinkronkan sehari sekali), aturan Installomator, dan data Homebrew Cask.
- **Aplikasi buatan sendiri** di folder yang Anda atur di {{Settings}} › {{Sources}} › {{Self-made apps folder}}: dibandingkan dengan folder kode sumbernya dan rilisnya di GitHub, Gitee, Codeberg, GitLab, dan situs serupa, lalu dibangun ulang dari kode sumber.
- Sumber yang belum berisi apa pun tetap mati, dan menyala sendiri begitu ada item.

## Pengaturan
- **{{Style}}**: sembilan tampilan untuk jendela Stackvane. **{{Native}}** (bawaan) mengikuti mode terang atau gelap dan warna aksen Mac, seperti Finder.
- **{{General}}**: bahasa, buka saat masuk, dan asisten izin.
- **{{Update Checks}}**: seberapa sering memeriksa, periksa saat dibuka, notifikasi, pasang otomatis pembaruan kecil alat pengembang (mati secara bawaan), dependensi Homebrew, dan sinkronisasi resep komunitas.
- **{{Sources}}**: matikan sumber untuk menyembunyikannya dari daftar, jumlah pembaruan, dan lampu.
- **{{Update History}}**: apa yang diperbarui dan kapan.

## Izin
- Asisten izin terbuka saat Stackvane pertama kali dijalankan. Setelahnya buka dari **{{Settings}} › {{General}} › {{Permissions…}}**.
- **{{App Management}}** memungkinkan Stackvane mengganti aplikasi saat memperbarui. **{{Automation}}** memungkinkan menutup aplikasi sebelum memperbaruinya. **{{Notifications}}** memberi tahu Anda tentang pembaruan baru.
- **{{Full Disk Access}}**: {{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- Setiap tombol membuka halaman yang tepat di Pengaturan Sistem. Begitu izin aktif, muncul **{{Enabled}}** berwarna hijau.

## Tips
- Jika Anda masuk ke GitHub CLI (`gh`), Stackvane memakai akun itu untuk memeriksa GitHub, sehingga bisa memeriksa jauh lebih sering per jam.
- Menemukan masalah? Gunakan **{{Settings}} › {{Help & Support}} › {{Report a Problem…}}**.
