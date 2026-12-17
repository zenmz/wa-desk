import Cocoa
import Security
import ImageIO
import PDFKit

// MARK: - Pengaturan AI

/// Pengaturan provider: endpoint OpenAI-compatible (OpenAI, OpenRouter, Ollama, LM Studio), model, dan kunci.
/// Semua model dipakai lewat API yang sama, jadi model apa pun yang endpoint-nya mendukung chat completions bisa dipakai.
enum AIConfig {
    private static let d = UserDefaults.standard

    static var baseURL: String {
        get {
            let v = (d.string(forKey: "aiBaseURL") ?? "").trimmingCharacters(in: .whitespaces)
            return v.isEmpty ? "https://api.openai.com/v1" : v
        }
        set { d.set(newValue.trimmingCharacters(in: .whitespaces), forKey: "aiBaseURL") }
    }
    static var model: String {
        get { d.string(forKey: "aiModel") ?? "" }
        set { d.set(newValue, forKey: "aiModel") }
    }
    /// Jawab otomatis: kirim sendiri setelah `delaySeconds` tanpa balasan. Mati secara default.
    static var autoReply: Bool {
        get { d.bool(forKey: "aiAutoReply") }
        set { setAndAnnounce("aiAutoReply", newValue) }
    }
    static var delaySeconds: Int {
        get { let v = d.integer(forKey: "aiDelaySeconds"); return v >= 20 ? v : 60 }
        set { d.set(max(20, newValue), forKey: "aiDelaySeconds") }
    }
    static var includeGroups: Bool {
        get { d.bool(forKey: "aiIncludeGroups") }
        set { d.set(newValue, forKey: "aiIncludeGroups") }
    }
    /// Batas balasan otomatis per jam (semua akun), pengaman kalau percakapan berbalas terus.
    static var hourlyCap: Int {
        get { let v = d.integer(forKey: "aiHourlyCap"); return v > 0 ? v : 20 }
        set { d.set(max(1, newValue), forKey: "aiHourlyCap") }
    }
    static var extraInstructions: String {
        get { d.string(forKey: "aiInstructions") ?? "" }
        set { d.set(newValue, forKey: "aiInstructions") }
    }
    /// Kunci API di Keychain (bukan UserDefaults, bukan halaman WhatsApp: skrip halaman tidak bisa membacanya).
    static var apiKey: String {
        get { keychainGet() ?? "" }
        set { keychainSet(newValue) }
    }
    static var isConfigured: Bool { !model.isEmpty && aiEndpoint(baseURL, "chat/completions") != nil }

    static func setAndAnnounce(_ key: String, _ value: Bool) { d.set(value, forKey: key) }

    private static let keychainService = "dev.zen.wa"
    private static let keychainAccount = "aiKey"

    private static func keychainGet() -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: keychainService,
                                kSecAttrAccount as String: keychainAccount, kSecReturnData as String: true,
                                kSecMatchLimit as String: kSecMatchLimitOne]
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func keychainSet(_ value: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: keychainService,
                                kSecAttrAccount as String: keychainAccount]
        SecItemDelete(q as CFDictionary)
        guard !value.isEmpty else { return }
        var add = q
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }
}

// MARK: - Helper murni (diselftest)

/// Gabungkan base URL dengan path API; base dengan atau tanpa "/" di akhir sama-sama boleh.
func aiEndpoint(_ base: String, _ path: String) -> URL? {
    let b = base.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    guard !b.isEmpty, let url = URL(string: b + "/" + path), let scheme = url.scheme?.lowercased(),
          scheme == "http" || scheme == "https" else { return nil }
    return url
}

/// Body request chat completions. Kunci tambahan model (temperature, max_tokens) sengaja tidak dikirim:
/// sebagian model menolaknya, dan bawaan provider umumnya sudah cukup.
func aiChatBody(model: String, messages: [[String: Any]], maxTokens: Int? = nil) -> Data {
    var body: [String: Any] = ["model": model, "messages": messages]
    if let maxTokens { body["max_tokens"] = maxTokens }
    return (try? JSONSerialization.data(withJSONObject: body, options: [])) ?? Data()
}

/// Ambil teks jawaban dari respons chat completions; (teks, pesan galat).
func aiParseReply(_ data: Data) -> (String?, String?) {
    guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        return (nil, "respons bukan JSON")
    }
    if let err = obj["error"] as? [String: Any] {
        return (nil, err["message"] as? String ?? "galat provider")
    }
    guard let choices = obj["choices"] as? [[String: Any]], let first = choices.first else { return (nil, "respons tanpa choices") }
    let message = first["message"] as? [String: Any] ?? [:]
    if let s = message["content"] as? String, !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return (s.trimmingCharacters(in: .whitespacesAndNewlines), nil)
    }
    if let parts = message["content"] as? [[String: Any]] {
        let text = parts.compactMap { $0["text"] as? String }.joined()
        if !text.isEmpty { return (text, nil) }
    }
    let reason = first["finish_reason"] as? String ?? "kosong"
    return (nil, "jawaban kosong (finish_reason: \(reason))")
}

/// Daftar id model dari `GET /models`, terurut.
func aiParseModels(_ data: Data) -> [String] {
    guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let list = obj["data"] as? [[String: Any]] else { return [] }
    return list.compactMap { $0["id"] as? String }.sorted()
}

/// Pecah teks panjang per paragraf; hanya dipakai kalau sumber KB melebihi anggaran satu request.
func aiChunk(_ text: String, max: Int) -> [String] {
    guard max > 0, text.count > max else { return text.isEmpty ? [] : [text] }
    var out: [String] = []
    var current = ""
    for para in text.components(separatedBy: "\n") {
        if current.count + para.count + 1 > max {
            if !current.isEmpty { out.append(current); current = "" }
            // Satu paragraf sendiri lebih panjang dari anggaran: potong kasar.
            var rest = para
            while rest.count > max { out.append(String(rest.prefix(max))); rest = String(rest.dropFirst(max)) }
            current = rest
        } else {
            current += (current.isEmpty ? "" : "\n") + para
        }
    }
    if !current.isEmpty { out.append(current) }
    return out
}

/// Waktu tunggu balasan otomatis sudah lewat.
func autoReplyDue(now: Date, since: Date, delay: TimeInterval) -> Bool { now.timeIntervalSince(since) >= delay }

/// Boleh mengirim balasan otomatis untuk pesan terakhir di thread ini?
func shouldAutoReply(lastFromMe: Bool, isGroup: Bool, allowGroups: Bool, composerBusy: Bool) -> Bool {
    !lastFromMe && !composerBusy && (allowGroups || !isGroup)
}

// MARK: - Klien OpenAI-compatible

struct AIError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct AIClient {
    var baseURL = AIConfig.baseURL
    var apiKey = AIConfig.apiKey
    var model = AIConfig.model
    var timeout: TimeInterval = 120

    private func request(_ path: String, method: String = "GET", body: Data? = nil) throws -> URLRequest {
        guard let url = aiEndpoint(baseURL, path) else { throw AIError(message: "Base URL tidak valid: \(baseURL)") }
        var r = URLRequest(url: url, timeoutInterval: timeout)
        r.httpMethod = method
        if !apiKey.isEmpty { r.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
        if let body {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = body
        }
        return r
    }

    private func send(_ r: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: r)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw AIError(message: "HTTP \(status): \(body.prefix(400))")
        }
        return data
    }

    func models() async throws -> [String] {
        let data = try await send(try request("models"))
        let list = aiParseModels(data)
        if list.isEmpty { throw AIError(message: "Daftar model kosong; periksa base URL dan kunci API") }
        return list
    }

    func chat(_ messages: [[String: Any]], maxTokens: Int? = nil, model: String? = nil) async throws -> String {
        let m = model ?? self.model
        guard !m.isEmpty else { throw AIError(message: "Model belum dipilih") }
        let data = try await send(try request("chat/completions", method: "POST", body: aiChatBody(model: m, messages: messages, maxTokens: maxTokens)))
        let (text, error) = aiParseReply(data)
        if let text { return text }
        throw AIError(message: error ?? "jawaban kosong")
    }
}

// MARK: - Knowledge base per akun

/// KB disusun sekali oleh AI dari deskripsi + dokumen + gambar (mode "buat dengan AI"), lalu disimpan sebagai
/// satu teks dan dimasukkan utuh ke prompt setiap kali menjawab. Tidak ada retrieval atau ringkasan saat menjawab.
enum AIKnowledge {
    static func root() -> URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("wa-desk/ai")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    static func dir(_ accountID: String) -> URL {
        let base = root().appendingPathComponent(accountID)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }
    static func sourcesDir(_ accountID: String) -> URL {
        let u = dir(accountID).appendingPathComponent("sources")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    static func kbURL(_ accountID: String) -> URL { dir(accountID).appendingPathComponent("kb.md") }
    static func descriptionURL(_ accountID: String) -> URL { dir(accountID).appendingPathComponent("description.txt") }

    static func kb(_ accountID: String) -> String { (try? String(contentsOf: kbURL(accountID), encoding: .utf8)) ?? "" }
    static func description(_ accountID: String) -> String { (try? String(contentsOf: descriptionURL(accountID), encoding: .utf8)) ?? "" }

    static func saveKB(_ text: String, accountID: String) { try? text.write(to: kbURL(accountID), atomically: true, encoding: .utf8) }
    static func saveDescription(_ text: String, accountID: String) { try? text.write(to: descriptionURL(accountID), atomically: true, encoding: .utf8) }

    static func sources(_ accountID: String) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: sourcesDir(accountID), includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return files.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// Salin file masukan ke folder sources (nama unik) supaya KB bisa dibuat ulang kapan saja.
    @discardableResult
    static func addSource(_ url: URL, accountID: String) throws -> URL {
        let dst = sourcesDir(accountID).appendingPathComponent(url.lastPathComponent)
        if FileManager.default.fileExists(atPath: dst.path) { try FileManager.default.removeItem(at: dst) }
        try FileManager.default.copyItem(at: url, to: dst)
        return dst
    }

    static func removeSource(_ url: URL) { try? FileManager.default.removeItem(at: url) }

    static let textExtensions: Set<String> = ["txt", "md", "markdown", "csv", "json", "html", "htm", "rtf", "doc", "docx", "pdf"]
    static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "gif", "webp", "tiff", "bmp"]

    /// Teks dari dokumen. pdf lewat PDFKit; doc/docx/rtf/html lewat textutil bawaan macOS.
    static func extractText(_ url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        if ext == "pdf" {
            return PDFDocument(url: url)?.string ?? ""
        }
        if ["doc", "docx", "rtf", "html", "htm"].contains(ext) {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/textutil")
            p.arguments = ["-convert", "txt", "-stdout", url.path]
            let pipe = Pipe()
            p.standardOutput = pipe
            p.standardError = Pipe()
            do { try p.run(); p.waitUntilExit() } catch { return "" }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8) ?? ""
        }
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    /// Bagian gambar untuk request vision (diperkecil supaya hemat token dan muat batas provider).
    static func imagePart(_ url: URL, maxSide: Int = 1400) -> [String: Any]? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceThumbnailMaxPixelSize: maxSide,
                                     kCGImageSourceCreateThumbnailWithTransform: true]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary),
              let data = NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.8])
        else { return nil }
        return ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(data.base64EncodedString())"]]
    }

    static let generateInstructions = """
    Kamu penyusun knowledge base untuk asisten WhatsApp. Dari deskripsi pemilik akun, dokumen, dan gambar yang
    diberikan, tulis SATU dokumen markdown berbahasa Indonesia yang jadi sumber jawaban asisten.
    Aturan: hanya tulis fakta yang ada di masukan, jangan mengarang; kelompokkan dengan heading (##) dan poin;
    sertakan harga, jam buka, kebijakan, prosedur, dan kontak persis seperti sumbernya; tulis padat tanpa basa-basi;
    akhiri dengan bagian "## Tidak boleh dijanjikan" berisi hal yang jelas tidak diketahui dari sumber.
    """

    /// Anggaran karakter teks sumber per request (di bawah batas konteks model kecil sekalipun).
    static let budget = 60_000

    /// Susun KB: satu request kalau muat, kalau tidak per kelompok dokumen lalu digabung.
    static func generate(accountID: String, client: AIClient) async throws -> String {
        let desc = description(accountID)
        let files = sources(accountID)
        var texts: [(String, String)] = []
        var images: [[String: Any]] = []
        for f in files {
            let ext = f.pathExtension.lowercased()
            if imageExtensions.contains(ext) {
                if let part = imagePart(f) { images.append(part) }
            } else if textExtensions.contains(ext) {
                let t = extractText(f)
                if !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { texts.append((f.lastPathComponent, t)) }
            }
        }
        guard !desc.isEmpty || !texts.isEmpty || !images.isEmpty else {
            throw AIError(message: "Isi dulu deskripsi atau tambahkan dokumen/gambar")
        }
        func userParts(_ docs: [(String, String)], _ imgs: [[String: Any]], _ intro: String) -> [[String: Any]] {
            var content: [[String: Any]] = [["type": "text", "text": intro]]
            for (name, text) in docs { content.append(["type": "text", "text": "### Dokumen: \(name)\n\(text)"]) }
            content += imgs
            return content
        }
        let head = "Deskripsi pemilik akun:\n\(desc.isEmpty ? "(tidak ada)" : desc)"
        let total = texts.reduce(0) { $0 + $1.1.count }
        let messages: [[String: Any]]
        if total <= budget {
            messages = [["role": "system", "content": generateInstructions],
                        ["role": "user", "content": userParts(texts, images, head)]]
            return clean(try await client.chat(messages, maxTokens: 4000))
        }
        // Terlalu besar: ringkas per kelompok (tetap mempertahankan fakta), lalu gabungkan.
        var partials: [String] = []
        var batch: [(String, String)] = [], size = 0
        func flush() async throws {
            guard !batch.isEmpty else { return }
            let m: [[String: Any]] = [["role": "system", "content": generateInstructions],
                                      ["role": "user", "content": userParts(batch, [], head)]]
            partials.append(clean(try await client.chat(m, maxTokens: 3000)))
            batch = []; size = 0
        }
        for doc in texts {
            if size + doc.1.count > budget { try await flush() }
            batch.append(doc); size += doc.1.count
        }
        try await flush()
        let merge = "Gabungkan catatan knowledge base berikut menjadi satu dokumen markdown yang konsisten, tanpa duplikasi."
        let m: [[String: Any]] = [["role": "system", "content": generateInstructions],
                                 ["role": "user", "content": userParts(partials.map { ("Catatan", $0) }, images, head + "\n\n" + merge)]]
        return clean(try await client.chat(m, maxTokens: 4000))
    }

    /// Buang pagar kode ``` kalau model membungkus jawaban.
    static func clean(_ text: String) -> String {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("```") {
            t = t.components(separatedBy: "\n").dropFirst().joined(separator: "\n")
            if let r = t.range(of: "```", options: .backwards) { t = String(t[..<r.lowerBound]) }
        }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Instruksi asisten: persona + seluruh KB + aturan bahasa dan panjang.
    static func replyInstructions(accountName: String, kb: String) -> String {
        var s = """
        Kamu yang menjawab chat WhatsApp pribadi atas nama \(accountName). Balas sebagai orang itu, bukan sebagai asisten AI.
        Gunakan bahasa yang sama dengan pesan terakhir lawan bicara (Indonesia informal kalau dia informal).
        Jawab singkat dan langsung, maksimal sekitar 3 kalimat. Jangan pakai markdown, bullet, atau salam pembuka berlebihan.
        Hanya pakai fakta dari knowledge base di bawah. Kalau jawabannya tidak ada di sana, katakan bahwa kamu cek dulu
        dan akan kabari, tanpa mengarang detail (harga, jadwal, alamat, janji).
        """
        if !AIConfig.extraInstructions.trimmingCharacters(in: .whitespaces).isEmpty {
            s += "\n\nInstruksi tambahan pemilik akun:\n" + AIConfig.extraInstructions
        }
        if !kb.isEmpty { s += "\n\nKnowledge base:\n" + String(kb.prefix(60_000)) }
        return s
    }

    /// Prompt percakapan: beberapa pesan terakhir, penanda siapa yang bicara.
    static func replyPrompt(chat: String, messages: [[String: Any]]) -> String {
        var lines = ["Chat dengan: \(chat)", "Percakapan terakhir:"]
        for m in messages {
            let who = (m["fromMe"] as? Bool) == true ? "Saya" : "Dia"
            let text = (m["text"] as? String) ?? ""
            if text.isEmpty { continue }
            lines.append("\(who): \(text)")
        }
        lines.append("")
        lines.append("Tulis balasan terakhir saja sebagai \"Saya\", tanpa label.")
        return lines.joined(separator: "\n")
    }
}

// MARK: - Uji koneksi (menu + CLI --ai-test)

/// Uji langsung ke endpoint: daftar model, satu chat singkat, dan (opsional) pembuatan KB dari file.
/// Env override untuk CLI: WA_AI_BASE, WA_AI_KEY, WA_AI_MODEL, WA_AI_DESC, WA_AI_FILES (dipisah ":").
func aiSelfTest() -> Int32 {
    let env = ProcessInfo.processInfo.environment
    var client = AIClient()
    if let b = env["WA_AI_BASE"], !b.isEmpty { client.baseURL = b }
    if let k = env["WA_AI_KEY"] { client.apiKey = k }
    if let m = env["WA_AI_MODEL"], !m.isEmpty { client.model = m }
    let semi = DispatchSemaphore(value: 0)
    var code: Int32 = 1
    Task {
        defer { semi.signal() }
        do {
            let models = try await client.models()
            print("models (\(models.count)): \(models.prefix(20).joined(separator: ", "))")
            if client.model.isEmpty {
                print("model kosong; pakai model pertama")
                client.model = models.first ?? ""
            }
            let t0 = Date()
            let reply = try await client.chat([["role": "user", "content": "Balas hanya dengan kata: OK"]], maxTokens: 10)
            print("chat OK (\(String(format: "%.1f", Date().timeIntervalSince(t0)))s): \(reply.prefix(200))")
            if let desc = env["WA_AI_DESC"] {
                let files = (env["WA_AI_FILES"] ?? "").split(separator: ":").map(String.init)
                let kb = try await kbFromFiles(description: desc, files: files, client: client)
                print("kb (\(kb.count) karakter):\n\(kb.prefix(1500))")
            }
            code = 0
        } catch {
            print("GAGAL: \(error.localizedDescription)")
        }
    }
    semi.wait()
    return code
}

/// Buat KB dari deskripsi + file langsung (dipakai --ai-test; UI memakai AIKnowledge.generate pada folder akun).
func kbFromFiles(description: String, files: [String], client: AIClient) async throws -> String {
    var docs: [[String: Any]] = [["type": "text", "text": "Deskripsi pemilik akun:\n\(description)"]]
    for path in files {
        let url = URL(fileURLWithPath: path)
        let ext = url.pathExtension.lowercased()
        if AIKnowledge.imageExtensions.contains(ext) {
            if let part = AIKnowledge.imagePart(url) { docs.append(part) }
        } else {
            let text = AIKnowledge.extractText(url)
            docs.append(["type": "text", "text": "### Dokumen: \(url.lastPathComponent)\n\(text.prefix(AIKnowledge.budget))"])
        }
    }
    let messages: [[String: Any]] = [["role": "system", "content": AIKnowledge.generateInstructions],
                                     ["role": "user", "content": docs]]
    return AIKnowledge.clean(try await client.chat(messages, maxTokens: 3000))
}
