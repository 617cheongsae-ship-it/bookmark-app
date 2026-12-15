import SwiftUI
import MediaPlayer

extension Color {
    static let bg = Color(red: 0.047, green: 0.051, blue: 0.071)
    static let card = Color.white.opacity(0.06)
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

func titleHue(_ title: String) -> Double {
    Double(title.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 360 }) / 360
}

/// 곡 표지. 표지가 없으면 제목으로 만든 기본 표지
struct ArtworkView: View {
    let item: MPMediaItem?
    let size: CGFloat
    var title: String = ""

    var body: some View {
        Group {
            if let img = item?.artwork?.image(at: CGSize(width: size * 2, height: size * 2)) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                FallbackCover(title: title, size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.08, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
            .stroke(Color.white.opacity(0.07), lineWidth: 0.5))
    }
}

/// 표지가 없을 때: 제목 색으로 만든 어두운 배경 + 음파 원 + 세리프 제목
struct FallbackCover: View {
    let title: String
    let size: CGFloat

    private var hue: Double { titleHue(title) }
    private var cleanTitle: String {
        let t = title.trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? "제목 없음" : t
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [Color(hue: hue, saturation: 0.32, brightness: 0.30),
                                    Color(hue: hue, saturation: 0.40, brightness: 0.09)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Color.clear
                .overlay(alignment: .topTrailing) {
                    ZStack {
                        ForEach(0..<4, id: \.self) { i in
                            Circle()
                                .stroke(Color.white.opacity(0.08 - Double(i) * 0.015), lineWidth: max(0.5, size * 0.006))
                                .frame(width: size * (0.35 + Double(i) * 0.25), height: size * (0.35 + Double(i) * 0.25))
                        }
                        Circle().fill(Color.amber.opacity(0.85)).frame(width: size * 0.05, height: size * 0.05)
                    }
                    .offset(x: size * 0.12, y: -size * 0.12)
                }
            if size >= 90 {
                VStack(alignment: .leading, spacing: size * 0.035) {
                    Rectangle().fill(Color.amber).frame(width: size * 0.12, height: max(1, size * 0.012))
                    Text(cleanTitle)
                        .font(.system(size: size * 0.11, weight: .black))
                        .foregroundStyle(Color.white.opacity(0.94))
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                    Text("AUDIO DRAMA")
                        .font(.system(size: size * 0.045, weight: .semibold))
                        .tracking(size * 0.01)
                        .foregroundStyle(Color.amber2.opacity(0.75))
                }
                .padding(size * 0.1)
            } else {
                Text(String(cleanTitle.prefix(1)))
                    .font(.system(size: size * 0.4, weight: .black))
                    .foregroundStyle(Color.amber2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

/// 재생 화면 배경: 표지를 흐리게 깔아 작품마다 분위기가 달라지게
struct PlayerBackground: View {
    let item: MPMediaItem?
    let title: String

    var body: some View {
        ZStack {
            Color.bg
            if let img = item?.artwork?.image(at: CGSize(width: 240, height: 240)) {
                Image(uiImage: img).resizable().scaledToFill()
                    .blur(radius: 70)
                    .opacity(0.45)
            } else {
                Color(hue: titleHue(title), saturation: 0.45, brightness: 0.32).opacity(0.55)
            }
            LinearGradient(colors: [Color.bg.opacity(0.15), Color.bg.opacity(0.85), Color.bg],
                           startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
    }
}

/// 얇은 재생 바: 북마크는 앰버 점, 구간 반복은 앰버 띠
struct Scrubber: View {
    let value: Double
    let total: Double
    let marks: [Double]
    let abStart: Double?
    let abEnd: Double?
    var onChanged: (Double) -> Void
    var onEnded: (Double) -> Void
    @State private var dragging = false

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let d = max(total, 1)
            let p = min(max(value / d, 0), 1)
            let h: CGFloat = dragging ? 6 : 3
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.14)).frame(height: h)
                if let a = abStart {
                    let x0: CGFloat = w * CGFloat(min(a / d, 1))
                    let endRatio: Double? = abEnd.map { min($0 / d, 1) }
                    let x1: CGFloat = endRatio.map { w * CGFloat($0) } ?? (x0 + 2)
                    Capsule().fill(Color.amber.opacity(0.45))
                        .frame(width: max(2, x1 - x0), height: h + 4)
                        .offset(x: x0)
                }
                Capsule().fill(Color.white.opacity(0.92)).frame(width: w * p, height: h)
                ForEach(Array(marks.enumerated()), id: \.offset) { _, m in
                    Circle().fill(Color.amber).frame(width: 6, height: 6)
                        .offset(x: w * min(m / d, 1) - 3)
                }
                Circle().fill(Color.white)
                    .frame(width: dragging ? 16 : 9, height: dragging ? 16 : 9)
                    .offset(x: w * p - (dragging ? 8 : 4.5))
            }
            .frame(height: 28)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        dragging = true
                        onChanged(min(max(v.location.x / w, 0), 1) * d)
                    }
                    .onEnded { v in
                        dragging = false
                        onEnded(min(max(v.location.x / w, 0), 1) * d)
                    }
            )
            .animation(.easeOut(duration: 0.15), value: dragging)
        }
        .frame(height: 28)
    }
}

/// 어두운 반투명 카드
struct GlassCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 0.5))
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


// MARK: - 표지 색 뽑기
extension UIImage {
    /// 이미지를 1×1로 줄여 평균 색을 구함
    var averageColor: UIColor? {
        guard let cg = cgImage else { return nil }
        var px = [UInt8](repeating: 0, count: 4)
        let ok: Bool = px.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                                      bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard ok else { return nil }
        return UIColor(red: CGFloat(px[0]) / 255, green: CGFloat(px[1]) / 255, blue: CGFloat(px[2]) / 255, alpha: 1)
    }
}

/// 배경에 쓸 색: 표지가 있으면 표지 평균 색, 없으면 제목으로 정한 색. 너무 칙칙하거나 밝지 않게 보정
func accentColor(for item: MPMediaItem?, title: String) -> Color {
    var h: CGFloat = 0, sat: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    if let ui = item?.artwork?.image(at: CGSize(width: 60, height: 60))?.averageColor,
       ui.getHue(&h, saturation: &sat, brightness: &b, alpha: &a) {
        return Color(hue: Double(h), saturation: Double(min(max(sat, 0.35), 0.85)), brightness: 0.62)
    }
    return Color(hue: titleHue(title), saturation: 0.55, brightness: 0.6)
}

/// 앱 전체 배경: 위는 지금 듣는 작품 표지 색, 아래로 갈수록 검정
struct AppBackground: View {
    @EnvironmentObject var mc: MusicController

    var body: some View {
        ZStack {
            Color(red: 0.03, green: 0.03, blue: 0.04)
            LinearGradient(colors: [mc.accent.opacity(0.85), mc.accent.opacity(0.28), .clear],
                           startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.62))
            RadialGradient(colors: [mc.accent.opacity(0.45), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 460)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.8), value: mc.accent)
    }
}

/// 떠 있는 유리 탭 바
struct GlassTabBar: View {
    @Binding var selection: Int
    private let items: [(String, String)] = [
        ("play.fill", "재생"), ("square.stack.fill", "작품"), ("bookmark.fill", "기록"),
        ("chart.bar.fill", "마이 데이터"), ("gearshape.fill", "설정")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { i in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { selection = i }
                } label: {
                    Image(systemName: items[i].0)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(selection == i ? Color.white : Color.white.opacity(0.45))
                        .frame(width: 50, height: 50)
                        .background {
                            if selection == i {
                                Circle().fill(Color.white.opacity(0.18))
                                    .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 0.5))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(items[i].1)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.35), radius: 22, y: 10)
    }
}

/// 유리 미니 플레이어 (재생 탭이 아닐 때)
struct MiniPlayer: View {
    @EnvironmentObject var mc: MusicController

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(item: mc.nowItem, size: 42, title: mc.nowPlaylistName ?? mc.nowItem?.title ?? "")
            VStack(alignment: .leading, spacing: 2) {
                Text(mc.nowItem?.title ?? "").font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(mc.nowPlaylistName ?? mc.nowItem?.albumTitle ?? "")
                    .font(.caption).foregroundStyle(Color.white.opacity(0.6)).lineLimit(1)
            }
            Spacer(minLength: 6)
            Button { mc.togglePlay() } label: {
                Image(systemName: mc.isPlaying ? "pause.fill" : "play.fill").font(.title3)
                    .frame(width: 40, height: 40)
            }
            Button { mc.next() } label: {
                Image(systemName: "forward.fill").font(.body).frame(width: 34, height: 40)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation { mc.selectedTab = 0 } }
    }
}

/// 떠 있는 탭 바·미니 플레이어에 내용이 가리지 않도록 아래 여백
struct BarSpace: ViewModifier {
    @EnvironmentObject var mc: MusicController
    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: (mc.selectedTab != 0 && mc.nowItem != nil) ? 140 : 76)
        }
    }
}
