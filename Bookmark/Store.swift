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

    // MARK: 최근 재생 기록
    func recordHistory(itemID: UInt64, playlistID: UInt64?, time: Double) {
        if let first = data.history.first, first.itemID == itemID, abs(first.time - time) < 3 { return }
        data.history.removeAll { $0.itemID == itemID }
        data.history.insert(HistoryEntry(itemID: itemID, playlistID: playlistID, time: time, date: Date()), at: 0)
        if data.history.count > 100 { data.history.removeLast(data.history.count - 100) }
        save()
    }

    // MARK: 청취 통계
    struct PlayEntry {
        let itemID: UInt64
        let playCount: Int
        let duration: Double
        let playlistKey: String?
    }

    /// 음악 앱의 재생 횟수를 지난번 값과 비교해서 늘어난 만큼 이번 달 기록에 더함
    func recordPlays(_ entries: [PlayEntry]) {
        var changed = false
        let key = monthKey()
        var month = data.monthly[key] ?? MonthStat()
        for e in entries {
            let id = String(e.itemID)
            if let old = data.playSnapshots[id] {
                let delta = e.playCount - old
                if delta > 0 {
                    month.plays += delta
                    month.seconds += Double(delta) * e.duration
                    if let pk = e.playlistKey {
                        month.playlistSeconds[pk, default: 0] += Double(delta) * e.duration
                        month.playlistPlays[pk, default: 0] += delta
                    }
                }
                if delta != 0 { data.playSnapshots[id] = e.playCount; changed = true }
            } else {
                data.playSnapshots[id] = e.playCount   // 처음 본 곡은 기준값만 저장
                changed = true
            }
        }
        if changed {
            data.monthly[key] = month
            save()
        }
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
