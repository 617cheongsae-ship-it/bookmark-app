import Foundation

/// 북마크 하나 = 음악 앱의 곡(itemID) + 그 곡 안의 시간(time) + 메모
struct Bookmark: Identifiable, Codable, Equatable {
    var id = UUID()
    var itemID: UInt64          // 음악 앱 곡의 고유 번호
    var title: String           // 곡(트랙) 제목
    var album: String
    var playlistID: UInt64?     // 어느 플레이리스트(작품)에 속하는지
    var playlistName: String?
    var time: Double            // 초 단위 위치
    var memo: String = ""
    var createdAt = Date()
}

/// 작품(플레이리스트)별 마지막 청취 위치
struct Resume: Codable {
    var itemID: UInt64
    var time: Double
    var date: Date
}

/// 최근 재생 기록 한 줄 (트랙별로 가장 최근 것만 보관)
struct HistoryEntry: Codable {
    var itemID: UInt64
    var playlistID: UInt64?
    var time: Double
    var date: Date
}

/// 한 달 동안의 청취 통계 (음악 앱의 '끝까지 들은 횟수' 증가분으로 계산)
struct MonthStat: Codable {
    var plays: Int = 0
    var seconds: Double = 0
    var playlistSeconds: [String: Double] = [:]
    var playlistPlays: [String: Int] = [:]
}

struct AppData: Codable {
    var bookmarks: [Bookmark] = []
    var resume: [String: Resume] = [:]
    var playSnapshots: [String: Int] = [:]   // 곡ID → 마지막으로 본 재생 횟수
    var monthly: [String: MonthStat] = [:]   // "2026-12" → 통계
    var history: [HistoryEntry] = []          // 최근 들은 트랙 (최신이 앞)

    init() {}

    // 예전 버전 파일에 없는 항목이 있어도 기존 기록이 지워지지 않도록
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bookmarks = (try? c.decodeIfPresent([Bookmark].self, forKey: .bookmarks)) ?? []
        resume = (try? c.decodeIfPresent([String: Resume].self, forKey: .resume)) ?? [:]
        playSnapshots = (try? c.decodeIfPresent([String: Int].self, forKey: .playSnapshots)) ?? [:]
        monthly = (try? c.decodeIfPresent([String: MonthStat].self, forKey: .monthly)) ?? [:]
        history = (try? c.decodeIfPresent([HistoryEntry].self, forKey: .history)) ?? []
    }
}

func monthKey(_ d: Date = Date()) -> String {
    let c = Calendar.current.dateComponents([.year, .month], from: d)
    return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
}

/// 작품 안 트랙 정렬 방식 (설정은 기기에 저장)
enum TrackSort: String, CaseIterable {
    case original, nameAsc, nameDesc

    var label: String {
        switch self {
        case .original: return "플레이리스트 순서"
        case .nameAsc: return "가나다순"
        case .nameDesc: return "가나다 역순"
        }
    }

    static var current: TrackSort {
        TrackSort(rawValue: UserDefaults.standard.string(forKey: "trackSort") ?? "") ?? .original
    }

    /// '2화'가 '10화'보다 앞에 오도록 숫자를 숫자로 비교
    func apply<T>(_ list: [T], title: (T) -> String) -> [T] {
        switch self {
        case .original: return list
        case .nameAsc: return list.sorted { title($0).localizedStandardCompare(title($1)) == .orderedAscending }
        case .nameDesc: return list.sorted { title($0).localizedStandardCompare(title($1)) == .orderedDescending }
        }
    }
}

/// 1:05 / 1:02:03 형식
func fmt(_ t: Double) -> String {
    let s = Int(max(0, t.isFinite ? t : 0))
    let h = s / 3600, m = s % 3600 / 60, sec = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
}

/// 1시간 20분 형식
func fmtDur(_ t: Double) -> String {
    let m = Int((t / 60).rounded())
    if m < 60 { return "\(m)분" }
    return m % 60 == 0 ? "\(m / 60)시간" : "\(m / 60)시간 \(m % 60)분"
}
