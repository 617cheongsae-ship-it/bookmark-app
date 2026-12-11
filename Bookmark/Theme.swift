import SwiftUI
import MediaPlayer

extension Color {
    static let bg = Color(red: 0.047, green: 0.051, blue: 0.071)
    static let card = Color(red: 0.098, green: 0.102, blue: 0.137)
    static let line = Color.white.opacity(0.09)
    static let amber = Color(red: 0.886, green: 0.663, blue: 0.357)
    static let amber2 = Color(red: 0.953, green: 0.788, blue: 0.541)
    static let violet = Color(red: 0.576, green: 0.529, blue: 0.851)
    static let sub = Color(red: 0.557, green: 0.541, blue: 0.592)
}

struct NightBackground: View {
    var body: some View {
        RadialGradient(colors: [Color(red: 0.15, green: 0.13, blue: 0.24), .bg],
                       center: .top, startRadius: 0, endRadius: 620)
            .ignoresSafeArea()
    }
}

/// 곡 표지. 표지가 없으면 제목 앞글자로 만든 표지
struct ArtworkView: View {
    let item: MPMediaItem?
    let size: CGFloat
    var title: String = ""

    private var hue: Double {
        Double(title.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 360 }) / 360
    }

    var body: some View {
        Group {
            if let img = item?.artwork?.image(at: CGSize(width: size * 2, height: size * 2)) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [Color(hue: hue, saturation: 0.32, brightness: 0.26),
                                            Color(hue: (hue + 0.14).truncatingRemainder(dividingBy: 1),
                                                  saturation: 0.38, brightness: 0.09)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Text(String(title.prefix(2)))
                        .font(.system(size: size * 0.28, design: .serif))
                        .foregroundStyle(Color.amber2)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.09, style: .continuous))
    }
}

/// 북마크 한 줄
struct BookmarkRow: View {
    let bookmark: Bookmark
    var showWhere = false
    var onTap: () -> Void
    var onEdit: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(fmt(bookmark.time))
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.amber2)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.amber.opacity(0.13)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.amber.opacity(0.3)))
            VStack(alignment: .leading, spacing: 4) {
                Text(whereText).font(.caption).foregroundStyle(Color.sub).lineLimit(2)
                Text(bookmark.memo.isEmpty ? "메모 없음" : bookmark.memo)
                    .font(.subheadline)
                    .foregroundStyle(bookmark.memo.isEmpty ? Color.sub.opacity(0.7) : .white)
            }
            Spacer(minLength: 0)
            Button(action: onEdit) {
                Image(systemName: "pencil").foregroundStyle(Color.sub)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }

    private var whereText: String {
        let date = bookmark.createdAt.formatted(.dateTime.year().month().day())
        if showWhere, let p = bookmark.playlistName { return "\(p) · \(bookmark.title) · \(date)" }
        return "\(bookmark.title) · \(date)"
    }
}
