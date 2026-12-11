import Foundation

/// 북마크·메모·이어듣기 위치를 아이폰 안(파일 앱 → 나의 iPhone → 북마크)에 저장
@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var data = AppData()
    let fileURL: URL

    private init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = dir.appendingPathComponent("bookmarks.json")
        load()
    }

    private func decoder() -> JSONDecoder {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d
    }

    func load() {
        guard let raw = try? Data(contentsOf: fileURL),
              let v = try? decoder().decode(AppData.self, from: raw) else { return }
        data = v
    }

    private func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        if let raw = try? enc.encode(data) {
            try? raw.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: 북마크
    func add(_ b: Bookmark) {
        data.bookmarks.append(b); save()
    }

    func update(_ b: Bookmark) {
        if let i = data.bookmarks.firstIndex(where: { $0.id == b.id }) {
            data.bookmarks[i] = b
        } else {
            data.bookmarks.append(b)
        }
        save()
    }

    func delete(_ id: UUID) {
        data.bookmarks.removeAll { $0.id == id }; save()
    }

    func bookmarks(forItem id: UInt64) -> [Bookmark] {
        data.bookmarks.filter { $0.itemID == id }.sorted { $0.time < $1.time }
    }

    func bookmarks(forPlaylist id: UInt64) -> [Bookmark] {
        data.bookmarks.filter { $0.playlistID == id }
    }

    // MARK: 이어 듣기
    func resume(for playlistID: UInt64) -> Resume? {
        data.resume[String(playlistID)]
    }

    func setResume(playlistID: UInt64, itemID: UInt64, time: Double) {
        let key = String(playlistID)
        if let old = data.resume[key], old.itemID == itemID, abs(old.time - time) < 3 { return }
        data.resume[key] = Resume(itemID: itemID, time: time, date: Date())
        save()
    }

    // MARK: 내보내기 / 불러오기
    func exportText() -> String {
        var out = "북마크 메모\n"
        let groups = Dictionary(grouping: data.bookmarks) { $0.playlistName ?? $0.album }
        for key in groups.keys.sorted() {
            out += "\n■ \(key)\n"
            for b in groups[key]!.sorted(by: { ($0.title, $0.time) < ($1.title, $1.time) }) {
                out += "- [\(b.title) \(fmt(b.time))] \(b.memo)\n"
            }
        }
        return out
    }

    func importBackup(from url: URL) -> Bool {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let raw = try? Data(contentsOf: url),
              let v = try? decoder().decode(AppData.self, from: raw) else { return false }
        for b in v.bookmarks where !data.bookmarks.contains(where: { $0.id == b.id }) {
            data.bookmarks.append(b)
        }
        for (k, r) in v.resume where data.resume[k] == nil { data.resume[k] = r }
        save()
        return true
    }
}
