import Cocoa
import UniformTypeIdentifiers

// MARK: - komponen kecil

private func caption(_ s: String, bold: Bool = false, dim: Bool = false) -> NSTextField {
    let l = NSTextField(labelWithString: s)
    l.font = bold ? .systemFont(ofSize: 13, weight: .semibold) : .systemFont(ofSize: 12)
    if dim { l.textColor = .secondaryLabelColor }
    return l
}

private func field(_ value: String, placeholder: String = "") -> NSTextField {
    let f = NSTextField(string: value)
    f.placeholderString = placeholder
    f.font = .systemFont(ofSize: 12)
    f.lineBreakMode = .byTruncatingTail
    return f
}

/// Area teks multiline dengan scroll.
private func textArea(_ height: CGFloat, editable: Bool = true, mono: Bool = true) -> (NSScrollView, NSTextView) {
    let tv = NSTextView()
    tv.isRichText = false
    tv.isEditable = editable
    tv.font = mono ? .monospacedSystemFont(ofSize: 12, weight: .regular) : .systemFont(ofSize: 12)
    tv.textContainerInset = NSSize(width: 6, height: 6)
    tv.autoresizingMask = [.width]
    let scroll = NSScrollView()
    scroll.hasVerticalScroller = true
    scroll.borderType = .bezelBorder
    scroll.documentView = tv
    scroll.translatesAutoresizingMaskIntoConstraints = false
    scroll.heightAnchor.constraint(equalToConstant: height).isActive = true
    return (scroll, tv)
}

private func stack(_ views: [NSView], spacing: CGFloat = 8) -> NSStackView {
    let s = NSStackView(views: views)
    s.orientation = .vertical
    s.alignment = .leading
    s.spacing = spacing
    s.translatesAutoresizingMaskIntoConstraints = false
    return s
}

private func wide(_ v: NSView) -> NSView {
    v.translatesAutoresizingMaskIntoConstraints = false
    v.widthAnchor.constraint(equalToConstant: 560).isActive = true
    return v
}

// MARK: - Pengaturan AI

/// Window pengaturan provider + jawab otomatis. Semua nilai disimpan saat tombol Simpan.
final class AISettingsWindow: NSWindow {
    private let base = field(AIConfig.baseURL)
    private let key = NSSecureTextField(string: "")
    private let model = NSComboBox(string: AIConfig.model)
    private let delay = field(String(AIConfig.delaySeconds))
    private let cap = field(String(AIConfig.hourlyCap))
    private let auto = NSButton(checkboxWithTitle: "Jawab otomatis setelah tidak dibalas selama … detik", target: nil, action: nil)
    private let groups = NSButton(checkboxWithTitle: "Termasuk chat grup", target: nil, action: nil)
    private let status = caption("", dim: true)
    private let instructions = textArea(90).1

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 620, height: 620), styleMask: [.titled, .closable],
                   backing: .buffered, defer: false)
        title = "Pengaturan AI"
        isReleasedWhenClosed = false
        key.placeholderString = AIConfig.apiKey.isEmpty ? "sk-… (opsional untuk server lokal)" : "•••••••• (tersimpan)"
        key.translatesAutoresizingMaskIntoConstraints = false
        key.widthAnchor.constraint(equalToConstant: 560).isActive = true
        model.translatesAutoresizingMaskIntoConstraints = false
        model.widthAnchor.constraint(equalToConstant: 420).isActive = true
        model.completes = false
        auto.state = AIConfig.autoReply ? .on : .off
        groups.state = AIConfig.includeGroups ? .on : .off
        instructions.string = AIConfig.extraInstructions
        delay.translatesAutoresizingMaskIntoConstraints = false
        delay.widthAnchor.constraint(equalToConstant: 60).isActive = true
        cap.translatesAutoresizingMaskIntoConstraints = false
        cap.widthAnchor.constraint(equalToConstant: 60).isActive = true

        let modelRow = NSStackView(views: [model, button("Muat Model", #selector(loadModels)), button("Uji Koneksi", #selector(test))])
        modelRow.orientation = .horizontal
        modelRow.spacing = 8
        let delayRow = NSStackView(views: [caption("Detik:"), delay])
        delayRow.orientation = .horizontal
        delayRow.spacing = 6
        let capRow = NSStackView(views: [caption("Batas balasan per jam:"), cap])
        capRow.orientation = .horizontal
        capRow.spacing = 6
        let buttons = NSStackView(views: [button("Simpan", #selector(save), key: "\r"), button("Hapus Kunci API", #selector(clearKey))])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        let warning = caption("Balasan otomatis mengirim pesan tanpa ditinjau. WhatsApp melarang pesan otomatis dari akun pribadi; "
                              + "risiko pembatasan akun ada di tangan pemilik akun.", dim: true)
        warning.maximumNumberOfLines = 3
        warning.lineBreakMode = .byWordWrapping
        warning.preferredMaxLayoutWidth = 560

        let content = stack([
            caption("Provider (OpenAI-compatible)", bold: true),
            caption("Base URL — OpenAI, OpenRouter, Ollama (http://localhost:11434/v1), LM Studio, dsb.", dim: true),
            wide(base),
            caption("API key (disimpan di Keychain; kosong = pakai yang tersimpan)", dim: true),
            key,
            caption("Model", dim: true),
            modelRow,
            warning,
            NSBox.separator(),
            caption("Jawab Otomatis", bold: true),
            auto, delayRow, groups, capRow,
            caption("Instruksi tambahan (gaya bahasa, larangan, nama pemilik akun)", dim: true),
            wide(instructions.enclosingScrollView ?? instructions),
            NSBox.separator(),
            buttons,
            status,
        ], spacing: 6)
        content.translatesAutoresizingMaskIntoConstraints = false
        let host = NSView()
        host.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -20),
            content.topAnchor.constraint(equalTo: host.topAnchor, constant: 16),
            content.bottomAnchor.constraint(lessThanOrEqualTo: host.bottomAnchor, constant: -16),
        ])
        contentView = host
        setContentSize(NSSize(width: 620, height: content.fittingSize.height + 32))
        center()
    }

    private func button(_ title: String, _ action: Selector, key: String = "") -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.bezelStyle = .rounded
        if !key.isEmpty { b.keyEquivalent = key }
        return b
    }

    @objc private func save() {
        AIConfig.baseURL = base.stringValue
        AIConfig.model = model.stringValue
        if !key.stringValue.isEmpty { AIConfig.apiKey = key.stringValue }
        AIConfig.autoReply = auto.state == .on
        AIConfig.delaySeconds = Int(delay.stringValue) ?? 60
        AIConfig.includeGroups = groups.state == .on
        AIConfig.hourlyCap = Int(cap.stringValue) ?? 20
        AIConfig.extraInstructions = instructions.string
        key.stringValue = ""
        key.placeholderString = AIConfig.apiKey.isEmpty ? "sk-… (opsional untuk server lokal)" : "•••••••• (tersimpan)"
        status.stringValue = AIConfig.isConfigured ? "Tersimpan." : "Tersimpan, tapi model belum dipilih."
        if !AIConfig.autoReply { AutoReplyEngine.shared.clear() }
        (NSApp.delegate as? AppDelegate)?.pushPanelState()
    }

    @objc private func clearKey() {
        AIConfig.apiKey = ""
        key.placeholderString = "sk-… (opsional untuk server lokal)"
        status.stringValue = "Kunci API dihapus."
    }

    @objc private func loadModels() {
        status.stringValue = "Memuat model…"
        Task {
            do {
                let list = try await AIClient().models()
                await MainActor.run {
                    self.model.removeAllItems()
                    self.model.addItems(withObjectValues: list)
                    if self.model.stringValue.isEmpty, let first = list.first { self.model.stringValue = first }
                    self.status.stringValue = "\(list.count) model. Pilih satu lalu Simpan."
                }
            } catch {
                await MainActor.run { self.status.stringValue = "Gagal: \(error.localizedDescription)" }
            }
        }
    }

    @objc private func test() {
        let base = base.stringValue, m = model.stringValue
        let k = key.stringValue.isEmpty ? AIConfig.apiKey : key.stringValue
        status.stringValue = "Menguji…"
        Task {
            var client = AIClient()
            client.baseURL = base.isEmpty ? AIConfig.baseURL : base
            client.apiKey = k
            client.model = m
            do {
                let models = try await client.models()
                let pick = m.isEmpty ? (models.first ?? "") : m
                client.model = pick
                let t0 = Date()
                let reply = try await client.chat([["role": "user", "content": "Balas hanya dengan kata: OK"]], maxTokens: 10)
                let secs = String(format: "%.1f", Date().timeIntervalSince(t0))
                await MainActor.run { self.status.stringValue = "OK — \(models.count) model, \(pick) menjawab dalam \(secs)s: \(reply.prefix(60))" }
            } catch {
                await MainActor.run { self.status.stringValue = "Gagal: \(error.localizedDescription)" }
            }
        }
    }
}

extension NSBox {
    /// Garis pemisah tipis.
    static func separator() -> NSBox {
        let b = NSBox()
        b.boxType = .separator
        b.translatesAutoresizingMaskIntoConstraints = false
        b.widthAnchor.constraint(equalToConstant: 560).isActive = true
        return b
    }
}

// MARK: - Knowledge base akun

/// Window KB satu akun: deskripsi + dokumen/gambar sebagai masukan, tombol "Buat dengan AI" menghasilkan teks KB
/// yang dipakai apa adanya saat menjawab (tanpa retrieval/ringkasan).
final class KnowledgeBaseWindow: NSWindow, NSTableViewDataSource, NSTableViewDelegate {
    private let account: Account
    private var sources: [URL] = []
    private let table = NSTableView()
    private let descText: NSTextView
    private let result: NSTextView
    private let status = caption("", dim: true)
    private let spinner = NSProgressIndicator()

    init(account: Account) {
        self.account = account
        let (descScroll, desc) = textArea(80)
        descText = desc
        let (resScroll, res) = textArea(240)
        result = res
        super.init(contentRect: NSRect(x: 0, y: 0, width: 640, height: 720), styleMask: [.titled, .closable, .resizable],
                   backing: .buffered, defer: false)
        title = "Knowledge Base — \(account.name)"
        isReleasedWhenClosed = false
        descText.string = AIKnowledge.description(account.id)
        result.string = AIKnowledge.kb(account.id)
        sources = AIKnowledge.sources(account.id)

        let col = NSTableColumn(identifier: .init("name"))
        col.title = "Dokumen / gambar"
        table.addTableColumn(col)
        table.headerView = nil
        table.dataSource = self
        table.delegate = self
        table.usesAlternatingRowBackgroundColors = true
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.heightAnchor.constraint(equalToConstant: 110).isActive = true

        spinner.style = .spinning
        spinner.isDisplayedWhenStopped = false
        let srcButtons = NSStackView(views: [button("Tambah File…", #selector(addFiles)),
                                             button("Hapus File", #selector(removeFile)),
                                             button("Buka Folder", #selector(openFolder))])
        srcButtons.orientation = .horizontal
        srcButtons.spacing = 8
        let genRow = NSStackView(views: [button("Buat KB dengan AI", #selector(generate)), spinner, status])
        genRow.orientation = .horizontal
        genRow.spacing = 8
        let saveRow = NSStackView(views: [button("Simpan", #selector(save), key: "\r"), caption("KB masuk utuh ke prompt saat menjawab.", dim: true)])
        saveRow.orientation = .horizontal
        saveRow.spacing = 8

        let content = stack([
            caption("1. Deskripsi singkat (bisnis/kebutuhan, gaya bahasa, harga, jam buka, apa yang tidak boleh dijanjikan)", bold: true),
            wide(descScroll),
            caption("2. Dokumen & gambar pendukung (pdf, docx, txt, md, csv, png/jpg — dikirim ke model saat membuat KB)", bold: true),
            wide(scroll), srcButtons,
            caption("3. Hasil knowledge base — bisa diedit langsung", bold: true),
            genRow,
            wide(resScroll),
            saveRow,
        ], spacing: 8)
        let host = NSView()
        host.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -20),
            content.topAnchor.constraint(equalTo: host.topAnchor, constant: 16),
            content.bottomAnchor.constraint(lessThanOrEqualTo: host.bottomAnchor, constant: -16),
        ])
        contentView = host
        center()
    }

    private func button(_ title: String, _ action: Selector, key: String = "") -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.bezelStyle = .rounded
        if !key.isEmpty { b.keyEquivalent = key }
        return b
    }

    private func reloadSources() {
        sources = AIKnowledge.sources(account.id)
        table.reloadData()
    }

    func numberOfRows(in tableView: NSTableView) -> Int { sources.count }
    func tableView(_ tableView: NSTableView, objectValueFor column: NSTableColumn?, row: Int) -> Any? {
        sources[row].lastPathComponent
    }

    @objc private func addFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        let exts = AIKnowledge.textExtensions.union(AIKnowledge.imageExtensions)
        panel.allowedContentTypes = Array(exts).compactMap { UTType(filenameExtension: $0) }
        panel.beginSheetModal(for: self) { [weak self] resp in
            guard let self, resp == .OK else { return }
            for url in panel.urls { _ = try? AIKnowledge.addSource(url, accountID: self.account.id) }
            self.reloadSources()
        }
    }

    @objc private func removeFile() {
        let row = table.selectedRow
        guard sources.indices.contains(row) else { return }
        AIKnowledge.removeSource(sources[row])
        reloadSources()
    }

    @objc private func openFolder() {
        NSWorkspace.shared.activateFileViewerSelecting([AIKnowledge.sourcesDir(account.id)])
    }

    @objc private func save() {
        AIKnowledge.saveDescription(descText.string, accountID: account.id)
        AIKnowledge.saveKB(result.string, accountID: account.id)
        status.stringValue = "Tersimpan (\(result.string.count) karakter)."
    }

    @objc private func generate() {
        guard AIConfig.isConfigured else {
            status.stringValue = "Atur base URL dan model di Pengaturan AI dulu."
            return
        }
        save()   // masukan yang sedang diketik ikut dipakai
        spinner.startAnimation(nil)
        status.stringValue = "Menyusun knowledge base…"
        Task {
            do {
                let kb = try await AIKnowledge.generate(accountID: account.id, client: AIClient())
                AIKnowledge.saveKB(kb, accountID: account.id)
                await MainActor.run {
                    self.result.string = kb
                    self.spinner.stopAnimation(nil)
                    self.status.stringValue = "KB dibuat: \(kb.count) karakter."
                }
            } catch {
                await MainActor.run {
                    self.spinner.stopAnimation(nil)
                    self.status.stringValue = "Gagal: \(error.localizedDescription)"
                }
            }
        }
    }
}
