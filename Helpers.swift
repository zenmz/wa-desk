import Foundation

// MARK: - Helpers murni (dites oleh --selftest)

let waHome = URL(string: "https://web.whatsapp.com/")!

/// "(3) WhatsApp" -> 3, "WhatsApp" -> 0. WhatsApp Web menaruh jumlah unread di judul halaman.
func unreadCount(_ title: String) -> Int {
    guard title.hasPrefix("("), let close = title.firstIndex(of: ")") else { return 0 }
    return Int(title[title.index(after: title.startIndex)..<close]) ?? 0
}

/// Buang id akun yang bukan UUID valid (UserDefaults bisa diedit/korup).
func validAccountIDs(_ raw: [String]) -> [String] {
    raw.filter { UUID(uuidString: $0) != nil }
}

/// Badge Dock: nil saat 0 supaya badge hilang, bukan menampilkan "0".
func badgeLabel(total: Int) -> String? { total > 0 ? String(total) : nil }

/// Hanya http(s) ke host selain web.whatsapp.com yang dibuka di browser default.
/// Skema lain (file, ssh, about:blank) dan URL tanpa host bukan external.
func isExternal(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
          let host = url.host?.lowercased() else { return false }
    return host != "web.whatsapp.com"
}

/// Nama file unik di dir: "a.jpg" → "a (1).jpg" → "a (2).jpg" … supaya download tidak menimpa. Nama disanitasi ke lastPathComponent (kosong → "download").
func uniqueURL(in dir: URL, name: String, exists: (URL) -> Bool) -> URL {
    let safeName = (name as NSString).lastPathComponent
    let name = ["", ".", "..", "/"].contains(safeName) ? "download" : safeName
    let base = (name as NSString).deletingPathExtension
    let ext = (name as NSString).pathExtension
    var candidate = dir.appendingPathComponent(name)
    var n = 1
    while exists(candidate) {
        candidate = dir.appendingPathComponent(ext.isEmpty ? "\(base) (\(n))" : "\(base) (\(n)).\(ext)")
        n += 1
    }
    return candidate
}

/// Jangan tampilkan notifikasi kalau user sedang melihat window akun itu (hindari dobel).
func shouldNotify(appActive: Bool, windowKey: Bool) -> Bool { !(appActive && windowKey) }

// MARK: Tweaks

let tagPalette = ["#34D399", "#60A5FA", "#F472B6", "#FBBF24", "#A78BFA", "#F87171"]

/// "22:00" → 1320, "7:5" → 425. Di luar 00:00–23:59 atau bukan angka → nil.
func minutesOfDay(_ hhmm: String) -> Int? {
    let parts = hhmm.split(separator: ":", omittingEmptySubsequences: false)
    guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]),
          (0...23).contains(h), (0...59).contains(m) else { return nil }
    return h * 60 + m
}

func minutesOfDay(_ date: Date, calendar: Calendar = .current) -> Int {
    let c = calendar.dateComponents([.hour, .minute], from: date)
    return (c.hour ?? 0) * 60 + (c.minute ?? 0)
}

/// Jadwal senyap. Mati, jam invalid, atau start == end → tidak aktif. Rentang boleh lewat tengah malam.
func dndActive(minutesNow now: Int, start: String, end: String, enabled: Bool) -> Bool {
    guard enabled, let s = minutesOfDay(start), let e = minutesOfDay(end), s != e else { return false }
    return s < e ? (now >= s && now < e) : (now >= s || now < e)
}

/// Bookmark dari dict hasil __wadesk.capture(). Butuh id dan chat non-kosong; sisanya opsional.
func bookmark(fromCapture d: [String: Any], savedAt: Date) -> Bookmark? {
    guard let id = d["id"] as? String, !id.isEmpty,
          let chat = d["chat"] as? String, !chat.isEmpty else { return nil }
    return Bookmark(id: id, chat: chat, jid: d["jid"] as? String,
                    text: String((d["text"] as? String ?? "").prefix(300)),
                    time: d["time"] as? String ?? "",
                    fromMe: d["fromMe"] as? Bool ?? false, savedAt: savedAt)
}

/// Senyap sementara: aktif selama `until` masih di depan `now`. nil = tidak ada senyap sementara.
func muteActive(now: Date, until: Date?) -> Bool { until.map { $0 > now } ?? false }

/// "HH:mm" dari menit-dalam-hari (hasil pemilih jam), dibungkus ke 0–23.
func hhmm(fromMinutes m: Int) -> String { String(format: "%02d:%02d", (m / 60) % 24, ((m % 60) + 60) % 60) }

/// Nama tampilan akun: nama kustom (setelah trim) atau "Akun N" dari urutan daftar (index 0-based).
func accountLabel(custom: String?, index: Int) -> String {
    let c = (custom ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    return c.isEmpty ? "Akun \(index + 1)" : c
}

/// Nama file suara untuk UNNotificationSound dari setting + ketersediaan file kustom.
/// nil = tanpa suara native ("web" dan "none", atau "custom" tanpa file → "default" dipakai sebagai cadangan).
func notificationSoundName(setting: String, customFile: String?) -> String? {
    switch setting {
    case "system": return "default"
    case "custom": return customFile ?? "default"
    default: return nil
    }
}

/// Suara halaman WhatsApp diblokir kalau sedang senyap atau suara banner bukan "web".
func blockPageAudio(silenced: Bool, setting: String) -> Bool { silenced || setting != "web" }

// MARK: Hemat RAM

/// Akun harus tidak terlihat (atau user tidak menyentuh Mac) selama ini sebelum WebContent-nya boleh dimulai ulang.
let memoryIdleSeconds: TimeInterval = 10 * 60
/// Jarak minimum dari muatan halaman terakhir: WhatsApp Web yang memang sebesar ambang tidak dimuat ulang terus-menerus.
let memoryCooldownSeconds: TimeInterval = 60 * 60

/// Hemat RAM: mulai ulang proses WebContent hanya kalau footprint-nya diketahui dan ≥ ambang, akun sudah idle
/// ≥ memoryIdleSeconds, halaman dimuat ≥ memoryCooldownSeconds lalu, dan tidak sedang memuat atau call (busy).
func shouldReclaimMemory(footprintMB: Int?, thresholdMB: Int, unseenFor: TimeInterval, loadedFor: TimeInterval, busy: Bool) -> Bool {
    guard let mb = footprintMB, thresholdMB > 0, !busy else { return false }
    return mb >= thresholdMB && unseenFor >= memoryIdleSeconds && loadedFor >= memoryCooldownSeconds
}

/// Total ukuran file (alokasi disk) di bawah `url`, rekursif. Folder tidak ada → 0.
func directorySize(_ url: URL) -> Int64 {
    let keys: [URLResourceKey] = [.isRegularFileKey, .totalFileAllocatedSizeKey]
    guard let e = FileManager.default.enumerator(at: url, includingPropertiesForKeys: keys) else { return 0 }
    var total: Int64 = 0
    for case let file as URL in e {
        guard let v = try? file.resourceValues(forKeys: Set(keys)), v.isRegularFile == true else { continue }
        total += Int64(v.totalFileAllocatedSize ?? 0)
    }
    return total
}

/// Aksi dari panel di halaman. Hanya daftar ini yang diterima; argumen divalidasi di panelAction(from:).
enum PanelAction: Equatable {
    case open, switchAccount(String), newAccount, renameAccount(String), removeAccount
    case toggleBlur, toggleBanner, bookmark, showBookmarks, toggleTag(String), newTag, setFilter(String)
    case mute(Int), muteOff, toggleDND, editDND, toggleOnTop, reloadCSS, debug, toggleMemory, clearCache
    case toggleAIAuto, openAIKB
    case setSound(String), testSound
}

/// Parse pesan panel `{action, id?, tag?, color?, min?}`. Input dari halaman web: aksi tak dikenal atau argumen
/// tak valid → nil. Kepemilikan `id` dicek lagi di AppDelegate.
func panelAction(from d: [String: Any]) -> PanelAction? {
    let validID = (d["id"] as? String).flatMap { UUID(uuidString: $0) != nil ? $0 : nil }
    switch d["action"] as? String {
    case "panelOpen": return .open
    case "switchAccount": return validID.map { .switchAccount($0) }
    case "newAccount": return .newAccount
    case "renameAccount": return validID.map { .renameAccount($0) }
    case "removeAccount": return .removeAccount
    case "toggleBlur": return .toggleBlur
    case "toggleBanner": return .toggleBanner
    case "bookmark": return .bookmark
    case "showBookmarks": return .showBookmarks
    case "toggleTag":
        guard let t = d["tag"] as? String, tagNameValid(t) else { return nil }
        return .toggleTag(t)
    case "newTag": return .newTag
    case "setFilter":
        guard let c = d["color"] as? String, c.isEmpty || tagColorValid(c) else { return nil }
        return .setFilter(c)
    case "mute":
        guard let n = d["min"] as? NSNumber, CFGetTypeID(n) == CFNumberGetTypeID(),
              n.doubleValue == Double(n.intValue), [30, 60, 120, 0].contains(n.intValue) else { return nil }
        return .mute(n.intValue)
    case "muteOff": return .muteOff
    case "toggleDND": return .toggleDND
    case "editDND": return .editDND
    case "toggleOnTop": return .toggleOnTop
    case "reloadCSS": return .reloadCSS
    case "debug": return .debug
    case "toggleMemory": return .toggleMemory
    case "clearCache": return .clearCache
    case "toggleAIAuto": return .toggleAIAuto
    case "openAIKB": return .openAIKB
    case "setSound":
        guard let v = d["value"] as? String, notifySoundOptions.contains(v) else { return nil }
        return .setSound(v)
    case "testSound": return .testSound
    default: return nil
    }
}

func tagColorValid(_ hex: String) -> Bool { tagPalette.contains(hex) }

func tagNameValid(_ name: String) -> Bool {
    let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
    return (1...24).contains(t.count) && t.rangeOfCharacter(from: .newlines) == nil
}

/// Judul chat → warna semua tag yang masih ada di daftar tag, urut sesuai urutan tag di chat.
/// Chat tanpa tag valid tidak masuk. Titik di daftar chat memakai warna pertama; filter mencocokkan salah satunya.
func tagColors(_ data: TagData) -> [String: [String]] {
    let colors = Dictionary(data.tags.map { ($0.name, $0.color) }, uniquingKeysWith: { a, _ in a })
    var out: [String: [String]] = [:]
    for (chat, names) in data.chats {
        let found = names.compactMap { colors[$0] }
        if !found.isEmpty { out[chat] = found }
    }
    return out
}

/// WKWebView tidak punya window.Notification. Shim ini meneruskan ke native lewat message handler "notify".
let notificationShim = """
(() => {
  let seq = Date.now();
  const live = {};
  class Notification extends EventTarget {
    static get permission() { return "granted"; }
    static get maxActions() { return 0; }
    static requestPermission(cb) { if (cb) cb("granted"); return Promise.resolve("granted"); }
    constructor(title, opts = {}) {
      super();
      Object.assign(this, { body: "", tag: "", icon: "", data: null, silent: false }, opts);
      this.title = String(title);
      this.onclick = null; this.onclose = null; this.onshow = null; this.onerror = null;
      this._id = String(++seq);
      live[this._id] = this;
      try {
        window.webkit.messageHandlers.notify.postMessage({
          id: this._id, title: this.title,
          body: this.body == null ? "" : String(this.body),
          tag: this.tag == null ? "" : String(this.tag)
        });
      } catch (e) {}
    }
    close() { delete live[this._id]; this.dispatchEvent(new Event("close")); if (this.onclose) this.onclose(); }
  }
  window.Notification = Notification;
  window.__waNotifClick = (id) => {
    const n = live[id]; if (!n) return;
    const ev = new Event("click"); n.dispatchEvent(ev); if (n.onclick) n.onclick(ev);
  };
})();
"""

