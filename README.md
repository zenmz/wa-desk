<p align="center">
  <img src="docs/assets/icon-256.png" width="128" height="128" alt="Icon WA Desk">
</p>

<h1 align="center">WA Desk</h1>

<p align="center">
  WhatsApp Desktop ringan untuk macOS. Engine WebKit bawaan sistem, tanpa Electron, tanpa dependency.<br>
  <sub>A lightweight native WhatsApp Web wrapper for macOS with privacy blur, local bookmarks, chat tags, quiet hours, and multi-account in one window.</sub>
</p>

<p align="center">
  <a href="https://github.com/zenmz/wa-desk/tags"><img src="https://img.shields.io/github/v/tag/zenmz/wa-desk?label=versi&color=059669" alt="Versi"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-111827" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Homebrew-zenmz%2Ftap%2Fwa--desk-f59e0b" alt="Homebrew">
  <img src="https://img.shields.io/badge/app-1.3%20MB-34D399" alt="Ukuran app">
</p>

---

## Kenapa WA Desk

WhatsApp Desktop resmi berbasis Electron: membawa Chromium sendiri, berat di RAM dan menyisakan
ratusan MB di disk. WA Desk hanya membungkus **web.whatsapp.com** dalam `WKWebView` (engine yang sama
dengan Safari) dan menambah fitur native yang tidak ada di WhatsApp Web.

| | WA Desk | WhatsApp Desktop resmi |
|---|---|---|
| Ukuran app | **1,3 MB** | ratusan MB (Electron) |
| RAM app native | **~48 MB** (proses `wa-desk`) | belum diukur di mesin ini |
| RAM WhatsApp Web (WebKit) | ~100 MB GPU + ~50 MB Networking + WebContent yang **tumbuh**: 1,2 GB setelah 4 jam, puncak 1,6 GB | belum diukur di mesin ini |
| Data lokal | 2,2 GB setelah 2,5 bulan (IndexedDB 0,9 GB, CacheStorage 0,85 GB, skrip Service Worker 0,45 GB) | 570 MB sisa container di mesin ini |
| Dependency | 0 | Electron + Chromium |

Angka `footprint` (kolom "Memory" Activity Monitor), diukur 2026-12-17 di 1 akun setelah app jalan 32 jam.
Hampir seluruh RAM dipakai WhatsApp Web sendiri (aplikasi JS milik Meta) di proses WebContent, bukan kode WA Desk,
dan terus bertambah selama sesi. **Hemat RAM** (aktif default) memulai ulang proses itu saat idle supaya tidak menumpuk;
footprint WebContent akun yang tampil terlihat di panel WA Desk dan di menu Tweaks.

## Fitur

**Inti**
- Notifikasi native macOS, klik membuka chat yang benar. Badge unread di Dock.
- Multi-akun dalam satu window: sesi login terpisah per akun, pindah lewat menu **Akun** (⌘1–⌘9) atau panel WA Desk.
- Panggilan suara/video (WebRTC WebKit), download ke `~/Downloads`, attach file, drag-drop.
- Link luar terbuka di browser default. Tutup window hanya menyembunyikan; pesan tetap masuk.

**Tweaks (menu Tweaks)**
- **Panel WA Desk** di bilah navigasi kiri WhatsApp (icon di bawah Meta AI): daftar akun (pindah, ganti nama, tambah, hapus) dan semua Tweaks di satu tempat.
- **Blur Privasi**: tiap baris chat, pesan, dan header dikaburkan sendiri-sendiri; yang di bawah kursor jelas.
- **Bookmark pesan** tanpa batas (pengganti pin yang dibatasi server WhatsApp), panel native, lompat ke pesan.
- **Tag chat** dengan titik warna dan filter, lokal di Mac.
- **Senyap**: senyap sekarang (30 menit, 1 jam, 2 jam, sampai dimatikan) dan jadwal senyap dengan editor jam.
- **Hemat RAM**: proses WhatsApp Web yang membengkak dimulai ulang otomatis saat kamu tidak sedang melihatnya.
- **Bersihkan Cache**: buang cache WhatsApp Web yang menumpuk di disk (bisa lebih dari 1 GB) tanpa logout.
- **Jawab otomatis AI** (menu AI, mati secara default): balasan disusun dari knowledge base akun dan dikirim
  otomatis kalau chat tidak kamu jawab selama 1 menit. Model apa pun lewat endpoint OpenAI-compatible.
- Sembunyikan banner "Download WhatsApp for Mac", hotkey global tampil/sembunyi, selalu di atas, CSS kustom.

## Instalasi

### Homebrew (disarankan)

```sh
brew install zenmz/tap/wa-desk
ln -sfn "$(brew --prefix)/opt/wa-desk/WA Desk.app" "/Applications/WA Desk.app"
```

Formula membangun dari source saat install (sekitar 15 detik, butuh Command Line Tools:
`xcode-select --install`). Karena dibangun di Mac sendiri, tidak ada peringatan Gatekeeper.

- Update: `brew upgrade wa-desk`
- Versi pengembangan dari `main`: `brew install --HEAD zenmz/tap/wa-desk`
- Uninstall: `brew uninstall wa-desk && rm "/Applications/WA Desk.app"`. Data login ada di
  `~/Library/WebKit/dev.zen.wa`, bookmark/tag di `~/Library/Application Support/wa-desk`,
  setting di `defaults delete dev.zen.wa`.

### Dari source

```sh
git clone https://github.com/zenmz/wa-desk.git && cd wa-desk
./build.sh && open "WA Desk.app"
```

### Launch pertama

1. Scan QR dari HP seperti WhatsApp Web biasa.
2. macOS akan minta izin **notifikasi** saat launch, **folder Downloads** saat download pertama,
   dan **kamera/mikrofon** saat call pertama.
3. Tanpa internet saat launch window kosong; tekan ⌘R setelah online.

## Cara pakai

| Aksi | Shortcut |
|---|---|
| Akun baru (dalam window yang sama) | ⌘N |
| Pindah akun | ⌘1 … ⌘9, ⌃Tab / ⌃⇧Tab, atau panel WA Desk |
| Ganti nama akun | Akun → Ganti Nama Akun…, atau ✎ di panel |
| Hapus akun yang sedang dilihat (sesi + cache + bookmark/tag) | Akun → Hapus Akun Ini… |
| Sembunyikan window (pesan tetap masuk) | ⌘W; klik ikon Dock untuk kembali |
| Tampil/sembunyikan app dari mana saja | ⌥⌘W (global) |
| Zoom | ⌘= / ⌘- / ⌘0 |
| Reload | ⌘R |
| Keluar | ⌘Q |

## Tweaks

| Fitur | Cara | Catatan |
|---|---|---|
| Panel WA Desk | klik icon WA Desk di bilah kiri | semua aksi di bawah juga ada di panel; Esc menutup |
| Blur Privasi | ⇧⌘B | per baris chat, per pesan, dan header; hover untuk melihat |
| Sembunyikan Banner Download | Tweaks → centang | aktif secara default |
| Bookmark Pesan | arahkan kursor ke pesan, ⌘D | **Tampilkan Bookmark…** ⇧⌘D: Return/dobel-klik buka chat dan lompat ke pesan, ⌫ hapus |
| Tag Chat Ini | Tweaks → Tag Chat Ini | nama + warna; titik warna di daftar chat; **Filter Tag** meredupkan chat lain |
| Senyap sekarang | ⇧⌘M, atau Tweaks → Senyap → Senyap Sekarang | 30 menit / 1 jam / 2 jam / sampai dimatikan; ⇧⌘M lagi mematikan |
| Jadwal Senyap | Tweaks → Senyap → Atur Jadwal… | jam Mulai/Selesai, boleh lewat tengah malam; judul menu "Senyap ●" saat aktif |
| Suara Notifikasi | Tweaks → Suara Notifikasi, atau chip di panel | **Sistem** (default): suara WhatsApp Web diblokir, banner pakai suara macOS; **WhatsApp Web**; **Tanpa Suara**; **Kustom**: taruh `~/Library/Sounds/wa-desk.aiff` (atau .caf/.wav, ≤30 detik). "Tes Suara" mengirim notifikasi uji |
| Selalu di Atas | ⌥⌘T | untuk window utama |
| Hemat RAM saat Idle | Tweaks → centang | aktif secara default; lihat di bawah |
| Bersihkan Cache | Tweaks → Bersihkan Cache…, atau di panel | hapus CacheStorage, skrip Service Worker, dan cache HTTP semua akun, lalu muat ulang; toast menampilkan ukuran folder data sebelum → sesudah. Sesi login dan riwayat chat (IndexedDB, LocalStorage, cookie) tidak disentuh |
| CSS kustom | `~/.config/wa-desk/custom.css` lalu Tweaks → Muat Ulang CSS Kustom | ubah tampilan WhatsApp Web sesuka hati |
| Debug Selector | Tweaks → Debug Selector | toast jumlah elemen yang dikenali + tulis `debug-dom.txt` (lihat Troubleshooting) |

**Hemat RAM** memeriksa tiap 30 detik. Proses WebContent sebuah akun dimatikan lalu WhatsApp dimuat ulang di proses baru
(memori lama kembali utuh ke sistem) hanya kalau semua ini terpenuhi: footprint-nya ≥ 1024 MB, akun itu tidak tampil di layar
(atau kamu tidak menyentuh keyboard/mouse) selama ≥ 10 menit, halaman terakhir dimuat ≥ 1 jam lalu, dan tidak sedang
memuat atau call. Ubah ambang dengan `defaults write dev.zen.wa memoryReloadMB -int 800` (berlaku tanpa restart).

Senyap menahan banner notifikasi dan memblokir suara notifikasi yang diputar WhatsApp Web di dalam halaman
(voice note/video yang kamu klik tetap bersuara); badge Dock tetap berjalan. Senyap sementara tersimpan dan
tetap berlaku setelah app di-restart.

## AI (menu AI)

Fitur opsional, **mati secara default**. Semua model dipakai lewat API OpenAI-compatible, jadi OpenAI,
OpenRouter, Ollama (`http://localhost:11434/v1`), LM Studio, dsb. bisa dipakai tanpa perubahan kode.

| Langkah | Menu | Isi |
|---|---|---|
| 1 | AI → Pengaturan AI… | base URL, API key (disimpan di Keychain), model (tombol **Muat Model** mengambil daftar dari `GET /models`), jeda, batas per jam, instruksi tambahan. **Uji Koneksi** mengirim satu pesan pendek ke model |
| 2 | AI → Knowledge Base Akun Ini… | deskripsi bebas + dokumen (txt/md/csv/json/pdf/doc/docx/rtf/html) + gambar (png/jpg/heic/…) → **Buat KB dengan AI** menyusun satu dokumen markdown. Dokumen ikut disalin ke `~/Library/Application Support/wa-desk/ai/<akun>/sources/` supaya bisa dibuat ulang; hasilnya bisa diedit langsung |
| 3 | AI → Jawab Otomatis (⌘J) | dialog peringatan, lalu aktif. Balasan terkirim otomatis setelah jeda (default 60 detik) |

Saat menjawab, **seluruh KB dimasukkan ke prompt** — tidak ada retrieval, embedding, atau ringkasan di jalur balasan.
Gambar hanya dipakai saat membuat KB (butuh model yang mendukung input gambar).

Balasan otomatis berjalan begini: pesan masuk (lewat shim Notification halaman) masuk antrean per chat; setelah jeda,
WA Desk membuka chat itu, membaca 12 pesan terakhir, dan **batal** kalau pesan terakhir sudah dari kita (misalnya kamu
membalas dari HP), kalau kolom ketik sudah ada isinya (kamu sedang mengetik), atau kalau itu grup dan "Termasuk grup"
tidak dicentang. Kalau lanjut, model menyusun jawaban dari KB lalu WA Desk mengisi kolom ketik dan mengklik tombol kirim
WhatsApp, kemudian memastikan kolom kembali kosong. Pengaman lain: maksimal 20 balasan per jam (bisa diubah) dan chat yang
sedang kamu lihat ditunda dulu (maksimal 5 kali) supaya kamu sempat menjawab sendiri.

Semua balasan yang benar-benar terkirim dicatat di `~/Library/Application Support/wa-desk/ai/replies.log`
(AI → Buka Log Balasan). Isi percakapan tidak ditulis ke disk.

Uji koneksi dari terminal (tanpa membuka app), termasuk membuat KB dari file:

```sh
WA_AI_BASE=https://api.openai.com/v1 WA_AI_KEY=sk-… WA_AI_MODEL=gpt-4o-mini \
WA_AI_DESC="Kafe Melati, kopi susu 18rb, buka 08.00–21.00" \
WA_AI_FILES=$HOME/Documents/menu.pdf:$HOME/Documents/papan-harga.png \
  "WA Desk.app/Contents/MacOS/wa-desk" --ai-test
```

Variabel `WA_AI_*` hanya dipakai `--ai-test`; app normal membaca Pengaturan AI. Server lokal tanpa kunci API cukup
`WA_AI_BASE=http://127.0.0.1:11434/v1`.

## Privasi & keamanan

- Tidak ada server perantara, telemetri, atau akun tambahan. Lalu lintas langsung ke WhatsApp seperti
  membuka web.whatsapp.com di Safari.
- Tweaks hanya menyuntik CSS, membaca DOM, dan mengirim klik sintetis setara klik pengguna. Tidak ada akses ke
  protokol WhatsApp. Otomasi kirim pesan hanya ada di fitur AI dan hanya kalau kamu menyalakannya.
- AI: dengan model lokal (Ollama/LM Studio) tidak ada data yang keluar dari Mac. Dengan provider cloud, isi chat
  yang dibalas dan knowledge base dikirim ke provider itu. Kunci API disimpan di Keychain, bukan di UserDefaults,
  dan tidak pernah dimasukkan ke halaman WhatsApp (skrip halaman tidak bisa membacanya).
- Bookmark dan tag disimpan sebagai JSON lokal per akun; tidak disinkronkan ke mana pun.
- App ditandatangani di Mac sendiri oleh `build.sh`. Tanpa sertifikat, tanda tangannya ad-hoc: setiap upgrade
  adalah identitas baru bagi macOS, jadi izin kamera/mikrofon dan dialog Keychain "WA Desk WebCrypto Master Key"
  (kunci sesi WhatsApp Web) ditanya lagi. Jalankan sekali `scripts/make-signing-cert.sh` (membuat sertifikat
  self-signed "WA Desk Signing" di Keychain login), lalu `brew reinstall wa-desk`: build berikutnya memakai
  identitas yang sama dan dialog itu berhenti muncul (muncul satu kali lagi saat beralih). Tanpa clone repo:
  `curl -fsSL https://raw.githubusercontent.com/zenmz/wa-desk/main/scripts/make-signing-cert.sh | sh`

## Batasan

- Tidak bisa menaikkan batas pin atau mengubah hal lain yang ditegakkan server WhatsApp; bookmark adalah
  pengganti lokal.
- Tag dicocokkan dengan nama chat: mengganti nama kontak melepas tagnya.
- Screen share saat call tidak tersedia (`getDisplayMedia` tidak ada di WKWebView).
- Hemat RAM memuat ulang WhatsApp Web selama beberapa detik. Pesan yang masuk dalam jeda itu tetap tersinkron dan badge
  ikut, tapi banner notifikasinya bisa tidak muncul. Footprint dibaca lewat SPI WebKit `_webProcessIdentifier`; kalau
  versi macOS mendatang menghapusnya, Hemat RAM berhenti diam-diam (tidak pernah memuat ulang).
- **Jawab otomatis mengirim pesan tanpa ditinjau**, dan WhatsApp menyatakan pesan otomatis dari akun pribadi
  melanggar ketentuannya: akun bisa dibatasi atau diblokir. Risikonya di tangan pemilik akun; fitur ini mati
  secara default dan menampilkan peringatan sebelum dinyalakan. Untuk balasan otomatis pelanggan, jalur resminya
  WhatsApp Business app atau WhatsApp Business Platform.
- KB dimasukkan utuh ke prompt; model dengan konteks kecil bisa memotong KB di 60.000 karakter pertama.
  Membuat KB dari gambar butuh model vision; kalau provider menolak, galatnya tampil di window KB.
- Selector DOM untuk membaca thread dan menekan tombol kirim bisa berubah kalau WhatsApp Web berubah. Kalau
  balasan berhenti terkirim, jalankan AI → Uji Koneksi (memastikan model) lalu lihat log balasan.
- Hotkey ⌥⌘W menimpa shortcut "Close All" app lain selama WA Desk berjalan; ganti konstanta di
  `GlobalHotkey` (`Tweaks.swift`) kalau mengganggu.
- WhatsApp Web bisa mengubah struktur halamannya sewaktu-waktu. Fitur inti tidak terpengaruh; Tweaks
  yang bergantung DOM (blur, bookmark, tag, banner) mungkin perlu penyesuaian selector.

## Troubleshooting

- **Blur/bookmark/tag tidak bekerja atau banner masih muncul**: jalankan Tweaks → Debug Selector. Toast
  menampilkan `pane:✓ main:✓ rows:N …`; ✗ atau `rows:0` berarti selector perlu diperbarui. Ringkasan DOM
  ditulis ke `~/Library/Application Support/wa-desk/debug-dom.txt`; lampirkan di issue.
- **Icon WA Desk tidak muncul di bilah kiri**: WhatsApp belum login (icon hanya ada setelah bilah navigasi tampil), atau struktur bilah berubah; jalankan Debug Selector dan lampirkan `debug-dom.txt`.
- **Window kosong**: offline saat launch, tekan ⌘R. Di versi sebelum 0.5.2, halaman QR/login bisa ikut tersembunyi oleh
  "Sembunyikan Banner Download" (WhatsApp mengubah tata letak login); matikan sementara di Tweaks atau `brew upgrade wa-desk`.
- **Notifikasi tidak muncul**: cek System Settings → Notifications → WA Desk, dan apakah Senyap aktif
  (judul menu "Senyap ●").
- **Mulai dari nol**: ⌘Q, lalu hapus `~/Library/WebKit/dev.zen.wa`, `~/Library/Application Support/wa-desk`,
  dan `defaults delete dev.zen.wa`.

## Untuk pengembang

```
main.swift           entry
Helpers.swift        fungsi murni (semua dites --selftest)
Selftest.swift       selftest: helper, store JSON, sintaks + API skrip inject (JavaScriptCore)
Accounts.swift       daftar akun di UserDefaults
Account.swift        satu akun: WKWebView + store + state, navigasi, download, notifikasi, jembatan tweak(), Hemat RAM
AI.swift             pengaturan AI + Keychain, klien OpenAI-compatible, knowledge base (susun, pecah, prompt), --ai-test
AutoReply.swift      antrean & pengaman jawab otomatis, catatan balasan terkirim
AIWindows.swift      window Pengaturan AI dan Knowledge Base
MainWindow.swift     satu window untuk semua akun (webView ditumpuk, satu tampil)
PanelScript.swift    icon di bilah navigasi + panel popover (JS/CSS), dirender dari state native
AppDelegate.swift    menu, badge, hotkey, aksi Tweaks
Tweaks.swift         setting, model Bookmark/Tag, store JSON, dan seluruh JS/CSS yang tahu DOM WhatsApp
BookmarksPanel.swift panel bookmark
icon/make-icon.swift icon digambar dengan CoreGraphics saat build
```

`./build.sh` mengompilasi semua file dengan `swiftc`, menggambar icon, membungkus `WA Desk.app`,
codesign ad-hoc, lalu menjalankan `wa-desk --selftest`; build gagal kalau selftest gagal.
`DEV=1 ./build.sh` menghasilkan bundle id `dev.zen.wa.dev` ("WA Desk Dev") dengan UserDefaults dan data
WebKit terpisah: pakai ini untuk menguji build sambil WA Desk terpasang tetap jalan. **Jangan** menjalankan dua
instance dengan bundle id yang sama pada saat bersamaan: keduanya membuka data store yang sama dan sesi login bisa rusak.
Semua ketergantungan pada DOM WhatsApp sengaja dikumpulkan di `Tweaks.swift` (`tweaksScript`,
`tweaksStyle`). Desain dan plan ada di `docs/superpowers/`.

Rilis: naikkan versi di `Info.plist`, tag `vX.Y.Z`, lalu perbarui `url` + `sha256` di
[zenmz/homebrew-tap](https://github.com/zenmz/homebrew-tap).

## Status

Proyek personal yang dipakai harian; bukan produk resmi dan tidak berafiliasi dengan WhatsApp/Meta.
Laporan masalah lewat GitHub Issues, sertakan `debug-dom.txt` bila terkait Tweaks.
