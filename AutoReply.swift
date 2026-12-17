import Cocoa

/// Jawab otomatis: begitu pesan masuk dari chat yang belum dibalas selama `AIConfig.delaySeconds`, minta model
/// menyusun jawaban dari knowledge base akun itu lalu klik tombol kirim WhatsApp. Hanya berjalan kalau saklar
/// "Jawab Otomatis" dinyalakan user; WA Desk tidak menyalakannya sendiri.
///
/// Pengaman: satu balasan per chat per pesan masuk, batal kalau pesan terakhir sudah dari kita (mis. dibalas dari HP),
/// batal kalau kolom ketik sudah ada isinya (user sedang mengetik), batas balasan per jam, dan tidak menyentuh grup
/// kecuali diizinkan.
final class AutoReplyEngine {
    static let shared = AutoReplyEngine()

    private struct Pending {
        let accountID: String
        let chat: String
        var since: Date
        var postponed = 0
    }

    private var pending: [String: Pending] = [:]
    private var running = false
    private var sentAt: [Date] = []

    private static func key(_ accountID: String, _ chat: String) -> String { accountID + "\u{1}" + chat }

    /// Dipanggil dari handler notifikasi (semua pesan masuk lewat shim Notification WhatsApp Web).
    func noteIncoming(accountID: String, chat: String) {
        guard AIConfig.autoReply else { return }
        let chat = chat.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !chat.isEmpty else { return }
        let k = Self.key(accountID, chat)
        if pending[k] == nil { pending[k] = Pending(accountID: accountID, chat: chat, since: Date()) }
    }

    /// Saklar dimatikan → buang semua antrean.
    func clear() { pending.removeAll() }

    /// Dipanggil timer 5 detik. Memproses satu chat per tick supaya tidak berebut satu webView.
    func tick() {
        guard AIConfig.autoReply else {
            if !pending.isEmpty { pending.removeAll() }
            return
        }
        guard !running else { return }
        let now = Date()
        sentAt = sentAt.filter { now.timeIntervalSince($0) < 3600 }
        guard let (key, p) = pending.first(where: { autoReplyDue(now: now, since: $0.value.since, delay: TimeInterval(AIConfig.delaySeconds)) })
        else { return }
        process(key: key, pending: p, now: now)
    }

    // MARK: langkah

    private func process(key: String, pending p: Pending, now: Date) {
        guard let app = NSApp.delegate as? AppDelegate,
              let account = app.accounts.first(where: { $0.id == p.accountID }) else { return finish(key, "akun tidak ada") }
        guard AIConfig.isConfigured else { return finish(key, "AI belum diatur (base URL/model)") }
        guard sentAt.count < AIConfig.hourlyCap else { return finish(key, "batas \(AIConfig.hourlyCap) balasan/jam") }
        // User sedang melihat chat ini: beri kesempatan dia menjawab sendiri.
        if account.isBeingViewed && account.openChatTitle == p.chat {
            var p2 = p
            p2.since = now
            p2.postponed += 1
            if p2.postponed > 5 { return finish(key, "ditunda 5x, dibatalkan") }
            pending[key] = p2
            return
        }
        running = true
        account.tweak("prepareReply", ["chat": p.chat, "n": 12]) { [weak self] result in
            guard let self else { return }
            guard let r = result as? [String: Any] else { return self.finish(key, "gagal baca chat") }
            let status = r["status"] as? String ?? "error"
            guard status == "ok" else { return self.finish(key, status == "missing" ? "chat tidak ditemukan" : "baca chat: \(status)") }
            let messages = r["messages"] as? [[String: Any]] ?? []
            let isGroup = r["isGroup"] as? Bool ?? false
            let lastFromMe = (messages.last?["fromMe"] as? Bool) ?? false
            let draft = r["draft"] as? String ?? ""
            guard shouldAutoReply(lastFromMe: lastFromMe, isGroup: isGroup,
                                  allowGroups: AIConfig.includeGroups, composerBusy: !draft.isEmpty) else {
                return self.finish(key, lastFromMe ? "sudah dijawab" : (isGroup ? "grup (tidak diizinkan)" : "kolom ketik ada isi"))
            }
            let instructions = AIKnowledge.replyInstructions(accountName: account.name, kb: AIKnowledge.kb(account.id))
            let prompt = AIKnowledge.replyPrompt(chat: p.chat, messages: messages)
            Task {
                do {
                    let raw = try await AIClient().chat([
                        ["role": "system", "content": instructions],
                        ["role": "user", "content": prompt],
                    ], maxTokens: 400)
                    let text = String(AIKnowledge.clean(raw).prefix(800))
                    guard !text.isEmpty else { return await MainActor.run { self.finish(key, "jawaban kosong") } }
                    await MainActor.run { self.deliver(key: key, chat: p.chat, text: text, account: account) }
                } catch {
                    await MainActor.run { self.finish(key, "AI: \(error.localizedDescription)") }
                }
            }
        }
    }

    /// Periksa ulang (bisa saja dari HP sudah dibalas) lalu ketik dan kirim.
    private func deliver(key: String, chat: String, text: String, account: Account) {
        account.tweak("prepareReply", ["chat": chat, "n": 4]) { [weak self] result in
            guard let self else { return }
            let r = result as? [String: Any]
            let lastFromMe = ((r?["messages"] as? [[String: Any]])?.last?["fromMe"] as? Bool) ?? true
            guard r != nil, !lastFromMe else { return self.finish(key, "batal: sudah dijawab") }
            account.tweak("sendReply", ["chat": chat, "text": text]) { [weak self] out in
                guard let self else { return }
                let status = (out as? [String: Any])?["status"] as? String ?? "error"
                if status == "sent" {
                    self.sentAt.append(Date())
                    Self.log(account: account, chat: chat, text: text, status: status)
                    account.tweak("toast", ["msg": "AI membalas \(chat)"])
                }
                self.finish(key, "kirim: \(status)")
            }
        }
    }

    private func finish(_ key: String, _ status: String) {
        running = false
        let p = pending.removeValue(forKey: key)
        FileHandle.standardError.write(Data("AI \(p?.chat ?? key): \(status)\n".utf8))
    }

    /// Catatan balasan yang benar-benar terkirim (bukan isi percakapan), untuk ditinjau user.
    static func logURL() -> URL {
        AIKnowledge.root().appendingPathComponent("replies.log")
    }

    static func log(account: Account, chat: String, text: String, status: String) {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let line = "\(f.string(from: Date()))\t\(account.name)\t\(chat)\t\(status)\t\(text.replacingOccurrences(of: "\n", with: " "))\n"
        let url = logURL()
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close()
        } else {
            try? line.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
