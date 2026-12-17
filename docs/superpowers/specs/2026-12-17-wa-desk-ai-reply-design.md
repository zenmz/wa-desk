# WA Desk — Saran balasan AI dengan knowledge base

Tanggal: 2026-12-17
Status: **diputuskan 2026-12-17 oleh pemilik akun: mode C (kirim otomatis) dipakai** dengan jeda 1 menit,
provider OpenAI-compatible, dan KB yang disusun AI dari deskripsi + dokumen + gambar. Bagian 2 di bawah
tetap dicatat sebagai risiko yang diterima pemilik akun.
Dasar: spec Tweaks (2026-10-01), spec panel (2026-10-01)

## 1. Tujuan

Membantu membalas chat dengan AI yang menjawab berdasarkan knowledge base (KB) lokal: FAQ, daftar harga,
kebijakan, catatan pribadi. Semua tetap di Mac kecuali user memilih provider cloud.

## 2. Batas dan risiko: mode harus dipilih dulu

WhatsApp menyatakan pesan otomatis dan massal selalu melanggar Terms of Service, dan akun diblokir oleh
classifier machine learning ([Help Center](https://faq.whatsapp.com/5957850900902049)). WhatsApp Web yang
mengetik dan mengirim sendiri adalah pesan otomatis dari akun pribadi. README WA Desk juga menjanjikan
"tidak ada otomasi kirim pesan". Karena itu:

| Mode | Cara kerja | Risiko akun | Rekomendasi |
|---|---|---|---|
| **A. Draf** | ⌘J (atau tombol di panel) di chat yang terbuka → AI membaca pesan terakhir + KB → draf masuk kolom ketik. User mengedit dan menekan Enter sendiri | setara mengetik biasa | **ya, tahap 1** |
| **B. Draf siap saat pesan masuk** | Pesan masuk (jalur notifikasi yang sudah ada) → draf disusun di latar → notifikasi "Saran balasan siap"; klik membuka chat dengan draf terisi. Tetap user yang mengirim | setara mengetik biasa | ya, tahap 2 |
| **C. Kirim otomatis** | Draf langsung dikirim untuk chat tertentu | tinggi: melanggar ToS, bisa banned permanen | **dipakai atas keputusan pemilik akun** (lihat Status) |

**Yang dibangun (2026-12-17):** `AI.swift` (klien OpenAI-compatible, Keychain, penyusun KB), `AutoReply.swift`
(antrean, jeda, pengaman), `AIWindows.swift` (Pengaturan AI + Knowledge Base), menu AI, panel, `--ai-test`.
Pengaman yang dipasang: saklar mati secara default + dialog peringatan; batal kalau pesan terakhir sudah dari kita,
kolom ketik terisi, atau chat berganti; grup dilewati kecuali diizinkan; maksimal 20 balasan/jam; chat yang sedang
dilihat ditunda maksimal 5 kali; log balasan terkirim. Mode A (draf) tidak dibangun karena digantikan C.

## 3. Alur mode A

1. User menekan ⌘J (Tweaks → Saran Balasan AI, atau tombol di panel) saat sebuah chat terbuka.
2. Native memanggil `__wadesk.readThread(20)` → `[{fromMe, author, text, time}]` dari `#main div[data-id]`
   (selector yang sama dengan `capture()`: `[data-pre-plain-text]`, `.selectable-text`, `message-out`).
3. Query KB = gabungan 1–3 pesan masuk terakhir → top-k potongan KB (bagian 5).
4. Prompt = instruksi (persona, bahasa, singkat, hanya fakta dari KB, kalau tidak tahu bilang akan dicek)
   + potongan KB + percakapan → model (bagian 4). Toast "Menyusun…"; Esc membatalkan.
5. `__wadesk.insertDraft(text)`: fokus ke `footer [contenteditable="true"]` lalu
   `document.execCommand("insertText", false, text)`, supaya editor WhatsApp (Lexical) mencatat input. Isi
   yang sudah ada di kolom tidak ditimpa: draf disisipkan di posisi kursor. Tidak ada `Enter`, tidak ada klik kirim.

## 4. Provider model

Protokol `ReplyModel { func reply(instructions:prompt:) async throws -> String }`, satu implementasi aktif:

| Provider | Kelebihan | Batasan |
|---|---|---|
| **Apple on-device** (FoundationModels) | gratis, offline, chat tidak keluar dari Mac, tanpa dependency | macOS 26+, Apple Silicon, Apple Intelligence harus aktif; konteks **4096 token per sesi** ([TN3193](https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window)); model kecil, kualitas bahasa Indonesia perlu diuji |
| **OpenAI-compatible lokal** (Ollama/LM Studio di `localhost`) | model lebih besar, tetap lokal | user memasang dan menjalankan server sendiri; makan RAM |
| **Cloud** (OpenAI/Anthropic/Gemini, kunci API di Keychain) | kualitas terbaik, konteks besar | isi chat kontak dikirim ke pihak ketiga; berbayar. Wajib opt-in eksplisit dengan peringatan |

Default: Apple on-device kalau `SystemLanguageModel.default.availability == .available`, selain itu fitur
meminta user memilih provider. Target build tetap macOS 14; kode FoundationModels di balik `#available(macOS 26, *)`.

Anggaran token on-device: instruksi ≈300, KB ≤1500, percakapan ≤1200 (dipotong dari yang terlama), jawaban
≤300; dihitung dengan `tokenCount(for:)`. Satu `LanguageModelSession` baru per saran (tanpa riwayat).

## 5. Knowledge base

- Folder `~/Library/Application Support/wa-desk/kb/` (global) dan `kb/<accountId>/` (khusus akun, opsional).
  Format: `.md`, `.txt`; `.pdf` lewat PDFKit. Menu: **Knowledge Base → Buka Folder…, Indeks Ulang**.
- Indeks: SQLite FTS5 (`import SQLite3` dari SDK, tanpa dependency) di `kb/index.sqlite`. Potongan ±800
  karakter dipecah per heading/paragraf, disimpan dengan path dan judul. Diindeks ulang saat launch dan
  lewat menu, hanya untuk file yang mtime-nya berubah.
- Pencarian: BM25 FTS5, top-4 dalam anggaran token. Tokenizer `unicode61 remove_diacritics 2` cocok untuk
  bahasa Indonesia. Embedding semantik (NLContextualEmbedding) ditunda sampai BM25 terbukti kurang.
- Persona/instruksi: `kb/persona.md` (nama, gaya bahasa, hal yang tidak boleh dijanjikan), ikut dimasukkan
  ke instruksi, bukan ke hasil pencarian.

## 6. Privasi

- Isi chat dan jawaban tidak pernah ditulis ke log atau disk; hanya KB milik user yang diindeks.
- Provider cloud: dialog persetujuan sekali per provider yang menyebut bahwa pesan kontak dikirim ke pihak
  tersebut; indikator di toast ("cloud: <provider>").
- Mode B hanya untuk chat yang di-allowlist (tag "AI" memakai sistem tag yang ada), bukan semua chat dan grup.

## 7. Tahapan implementasi

1. **Jembatan DOM**: `readThread(n)`, `insertDraft(text)` di `tweaksScriptBody`; selftest API JSContext;
   uji harness WKWebView dengan DOM tiruan (thread terbaca urut, draf masuk ke contenteditable, tidak terkirim).
2. **KB**: `KnowledgeBase.swift` (scan, chunk, FTS5, search); selftest chunking dan ranking pada folder temp.
3. **Model**: `ReplyModel` + `AppleOnDeviceModel` + `OpenAICompatibleModel` (lokal/cloud, Keychain); fungsi
   murni pembangun prompt dan pemotong anggaran token, diselftest.
4. **UI mode A**: menu Tweaks (Saran Balasan AI ⌘J, Knowledge Base, Provider), tombol di panel, toast status,
   batal dengan Esc.
5. **Mode B**: draf di latar untuk chat ber-tag "AI" + aksi notifikasi "Buka dengan draf".
6. README: fitur, batasan (kualitas model on-device, mode C sengaja tidak ada), privasi.

## 8. Keputusan (sudah diambil pemilik akun)

1. Mode: **C** — kirim otomatis setelah 1 menit tanpa balasan. Risiko pembatasan akun diterima.
2. Provider: **OpenAI-compatible** (model apa pun; OpenAI, OpenRouter, Ollama, LM Studio).
3. KB: disusun AI sekali dari deskripsi + dokumen + gambar, lalu dimasukkan utuh ke prompt saat menjawab.
   Per akun (`~/Library/Application Support/wa-desk/ai/<akun>/`). Sumber ikut disalin supaya bisa dibuat ulang.
