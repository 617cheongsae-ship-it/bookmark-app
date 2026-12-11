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

struct AppData: Codable {
    var bookmarks: [Bookmark] = []
    var resume: [String: Resume] = [:]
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
