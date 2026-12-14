import SwiftUI
import MediaPlayer
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var mc: MusicController

    var body: some View {
        Group {
            if mc.authorized {
                ZStack(alignment: .bottom) {
                    TabView(selection: $mc.selectedTab) {
                        NowPlayingView().modifier(BarSpace())
                            .toolbar(.hidden, for: .tabBar).tag(0)
                        PlaylistsView().modifier(BarSpace())
                            .toolbar(.hidden, for: .tabBar).tag(1)
                        RecordsView().modifier(BarSpace())
                            .toolbar(.hidden, for: .tabBar).tag(2)
                        MyDataView().modifier(BarSpace())
                            .toolbar(.hidden, for: .tabBar).tag(3)
                        SettingsView().modifier(BarSpace())
                            .toolbar(.hidden, for: .tabBar).tag(4)
                    }
                    VStack(spacing: 8) {
                        if mc.selectedTab != 0 && mc.nowItem != nil {
                            MiniPlayer().transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                        GlassTabBar(selection: $mc.selectedTab)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)
                    .animation(.easeInOut(duration: 0.25), value: mc.selectedTab)
                }
                .tint(.amber)
            } else {
                AccessView()
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - 처음 실행: 음악 앱 접근 허락
struct AccessView: View {
    @EnvironmentObject var mc: MusicController

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 18) {
                Image(systemName: "bookmark.fill").font(.system(size: 52)).foregroundStyle(Color.amber)
                Text("북마크").font(.system(size: 30, weight: .semibold, design: .serif))
                Text("음악 앱의 플레이리스트를 불러오고\n듣는 위치를 기록하려면 접근 허락이 필요합니다.")
                    .multilineTextAlignment(.center).foregroundStyle(Color.sub)
                if mc.denied {
                    Link("설정에서 허락하기", destination: URL(string: UIApplication.openSettingsURLString)!)
                        .buttonStyle(.borderedProminent).tint(.amber).foregroundStyle(.black)
                } else {
                    Button("음악 앱 연결하기") { mc.requestAccess() }
                        .buttonStyle(.borderedProminent).tint(.amber).foregroundStyle(.black)
                }
            }
            .padding(30)
        }
    }
}

// MARK: - 재생 화면
struct NowPlayingView: View {
    @EnvironmentObject var mc: MusicController
    @EnvironmentObject var store: Store
    @AppStorage("skip") private var skip: Int = 5
    @AppStorage("showWorkTracks") private var showTracks = true
    @AppStorage("trackSort") private var sortRaw = TrackSort.original.rawValue
    @State private var scrubValue: Double?
    @State private var editing: Bookmark?

    private var sort: TrackSort { TrackSort(rawValue: sortRaw) ?? .original }
    private var current: Double { scrubValue ?? mc.time }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let item = mc.nowItem {
                    content(item)
                } else {
                    emptyState
                }
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editing) { b in BookmarkEditView(bookmark: b) }
        }
    }

    private func content(_ item: MPMediaItem) -> some View {
        let d = max(item.playbackDuration, 1)
        let marks = store.bookmarks(forItem: item.persistentID)
        let coverSize = min(UIScreen.main.bounds.width - 72, 330)
        let list = mc.nowPlaylist.map { sort.apply($0.items) } ?? []
        let index = list.firstIndex { $0.persistentID == item.persistentID }

        return VStack(spacing: 0) {
            // 머리말
            VStack(spacing: 3) {
                Text("NOW PLAYING").font(.system(size: 10, weight: .semibold)).tracking(1.6)
                    .foregroundStyle(Color.sub)
                Text(mc.nowPlaylistName ?? item.albumTitle ?? "").font(.footnote).lineLimit(1)
            }
            .padding(.top, 8)

            ArtworkView(item: item, size: coverSize, title: mc.nowPlaylistName ?? item.albumTitle ?? item.title ?? "")
                .shadow(color: mc.accent.opacity(0.55), radius: 40, y: 14)
                .padding(.top, 20)

            // 제목 + 북마크 버튼
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title ?? "제목 없음").font(.title3.weight(.semibold)).lineLimit(2)
                    if let i = index {
                        Text("\(i + 1) / \(list.count) 트랙").font(.footnote).foregroundStyle(Color.sub)
                    }
                }
                Spacer(minLength: 0)
                Button {
                    if let b = mc.makeBookmark() { editing = b }
                } label: {
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color.amber2)
                        .frame(width: 46, height: 46)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 0.5))
                }
                .accessibilityLabel("북마크")
            }
            .padding(.top, 28)

            // 재생 바
            Scrubber(value: current, total: d, marks: marks.map { $0.time },
                     abStart: mc.abStart, abEnd: mc.abEnd,
                     onChanged: { v in scrubValue = v; mc.seeking = true },
                     onEnded: { v in mc.seek(to: v); scrubValue = nil; mc.seeking = false })
                .padding(.top, 18)
            HStack {
                Text(fmt(current))
                Spacer()
                Text("-" + fmt(d - current))
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(Color.sub)

            controls.padding(.top, 14)
            iconRow.padding(.top, 22)

            if mc.nowPlaylist != nil { tracksCard(item, list: list).padding(.top, 26) }
            bookmarksCard(marks).padding(.top, 12)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 36)
    }

    private func skipIcon(_ back: Bool) -> String {
        let n = [5, 10, 15, 30].contains(skip) ? skip : 5
        return (back ? "gobackward." : "goforward.") + "\(n)"
    }

    private var controls: some View {
        HStack {
            Button { mc.previous() } label: {
                Image(systemName: "backward.end.fill").font(.system(size: 20)).foregroundStyle(Color.sub)
            }
            Spacer()
            Button { mc.skip(-Double(skip)) } label: { Image(systemName: skipIcon(true)).font(.system(size: 28)) }
            Spacer()
            Button { mc.togglePlay() } label: {
                Image(systemName: mc.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 28))
                    .frame(width: 70, height: 70)
                    .background(Circle().fill(Color.white.opacity(0.94)))
                    .foregroundStyle(Color.bg)
            }
            Spacer()
            Button { mc.skip(Double(skip)) } label: { Image(systemName: skipIcon(false)).font(.system(size: 28)) }
            Spacer()
            Button { mc.next() } label: {
                Image(systemName: "forward.end.fill").font(.system(size: 20)).foregroundStyle(Color.sub)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 4)
    }

    private func iconLabel(_ icon: String, _ text: String, on: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 19))
            Text(text).font(.caption2.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(on ? Color.amber : Color.sub)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private var iconRow: some View {
        HStack(spacing: 0) {
            Button { mc.toggleRepeat() } label: {
                iconLabel("repeat.1", mc.repeatOne ? "한 곡 반복" : "반복", on: mc.repeatOne)
            }
            Button { mc.tapAB() } label: {
                iconLabel("repeat", mc.abStart == nil ? "구간 반복" : mc.abLabel, on: mc.abStart != nil)
            }
            Menu {
                if mc.sleep != .off { Button("타이머 끄기", role: .destructive) { mc.cancelSleep() } }
                ForEach([5, 15, 30, 45, 60, 90], id: \.self) { m in
                    Button(m < 60 ? "\(m)분" : (m == 60 ? "1시간" : "1시간 30분")) { mc.setSleep(minutes: m) }
                }
                Button("이 트랙 끝까지") { mc.setSleepTrackEnd() }
            } label: {
                iconLabel(mc.sleep == .off ? "moon" : "moon.zzz.fill",
                          mc.sleep == .off ? "취침" : mc.sleepLabel, on: mc.sleep != .off)
            }
            Menu {
                Picker("건너뛰기", selection: $skip) {
                    ForEach([5, 10, 15, 30], id: \.self) { Text("\($0)초").tag($0) }
                }
            } label: {
                iconLabel("arrow.left.and.right", "\(skip)초", on: false)
            }
        }
    }

    private func tracksCard(_ item: MPMediaItem, list: [MPMediaItem]) -> some View {
        GlassCard {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showTracks.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Text("이 작품의 트랙").font(.footnote.weight(.medium))
                        Text("\(list.count)").font(.footnote).foregroundStyle(Color.sub)
                        Image(systemName: showTracks ? "chevron.up" : "chevron.down").font(.caption2)
                    }
                    .foregroundStyle(.white)
                }
                Spacer()
                Menu {
                    Picker("정렬", selection: $sortRaw) {
                        ForEach(TrackSort.allCases, id: \.rawValue) { Text($0.label).tag($0.rawValue) }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(sort.label).font(.caption)
                        Image(systemName: "chevron.down").font(.system(size: 9))
                    }
                    .foregroundStyle(Color.sub)
                }
            }
            .padding(.bottom, showTracks ? 8 : 0)

            if showTracks, let pl = mc.nowPlaylist {
                ForEach(Array(list.enumerated()), id: \.element.persistentID) { i, it in
                    let isNow = it.persistentID == item.persistentID
                    let hasMarks = !store.bookmarks(forItem: it.persistentID).isEmpty
                    HStack(spacing: 12) {
                        Group {
                            if isNow && mc.isPlaying {
                                Image(systemName: "waveform").symbolEffect(.variableColor.iterative, isActive: true)
                            } else {
                                Text("\(i + 1)")
                            }
                        }
                        .font(.caption.monospacedDigit())
                        .frame(width: 22, alignment: .leading)
                        .foregroundStyle(isNow ? Color.amber : Color.sub.opacity(0.7))
                        Text(it.title ?? "제목 없음").font(.subheadline).lineLimit(1)
                            .foregroundStyle(isNow ? Color.amber2 : Color.white.opacity(0.82))
                        Spacer(minLength: 4)
                        if hasMarks {
                            Circle().fill(Color.amber).frame(width: 5, height: 5)
                        }
                        Text(fmt(it.playbackDuration)).font(.caption2.monospacedDigit())
                            .foregroundStyle(Color.sub.opacity(0.8))
                    }
                    .padding(.vertical, 9)
                    .padding(.horizontal, 10)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isNow ? Color.amber.opacity(0.11) : Color.clear))
                    .padding(.horizontal, -10)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if !isNow { mc.play(playlist: pl, from: it, at: nil) }
                    }
                }
            }
        }
    }

    private func bookmarksCard(_ marks: [Bookmark]) -> some View {
        GlassCard {
            HStack(spacing: 6) {
                Text("이 트랙의 북마크").font(.footnote.weight(.medium))
                Text("\(marks.count)").font(.footnote).foregroundStyle(Color.sub)
            }
            .padding(.bottom, 8)
            if marks.isEmpty {
                Text("오른쪽 위 북마크 버튼을 누르면 지금 위치가 저장됩니다.")
                    .font(.caption).foregroundStyle(Color.sub)
                    .padding(.vertical, 6)
            }
            ForEach(marks) { b in
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text(fmt(b.time)).font(.caption.monospacedDigit().weight(.medium))
                        .foregroundStyle(Color.amber)
                        .frame(width: 44, alignment: .leading)
                    Text(b.memo.isEmpty ? "메모 없음" : b.memo)
                        .font(.subheadline)
                        .foregroundStyle(b.memo.isEmpty ? Color.sub.opacity(0.7) : Color.white.opacity(0.9))
                        .lineLimit(3)
                    Spacer(minLength: 0)
                    Button { editing = b } label: {
                        Image(systemName: "pencil").font(.caption).foregroundStyle(Color.sub)
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .onTapGesture {
                    mc.seek(to: b.time)
                    if !mc.isPlaying { mc.togglePlay() }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "moon.stars").font(.system(size: 46)).foregroundStyle(Color.amber)
            Text("재생 중인 곡이 없습니다").font(.headline)
            Text("음악 앱에서 재생하거나\n‘작품’ 탭에서 골라 주세요.")
                .multilineTextAlignment(.center).font(.subheadline).foregroundStyle(Color.sub)
            Button("작품 고르기") { mc.selectedTab = 1 }
                .buttonStyle(.borderedProminent).tint(.amber).foregroundStyle(.black)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 160)
    }
}

// MARK: - 작품(플레이리스트) 목록
struct PlaylistsView: View {
    @EnvironmentObject var mc: MusicController
    @EnvironmentObject var store: Store
    @State private var mode = 0

    private var recent: [(MPMediaPlaylist, Resume)] {
        store.data.resume.compactMap { key, r -> (MPMediaPlaylist, Resume)? in
            guard let id = UInt64(key), let pl = mc.playlists.first(where: { $0.persistentID == id }) else { return nil }
            return (pl, r)
        }
        .sorted { $0.1.date > $1.1.date }
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("", selection: $mode) {
                    Text("전체 작품").tag(0)
                    Text("최근 들은 작품").tag(1)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)

                if mode == 0 {
                    if mc.playlists.isEmpty {
                        Text("음악 앱에 플레이리스트가 없습니다.").foregroundStyle(Color.sub)
                            .listRowBackground(Color.card)
                    }
                    ForEach(mc.playlists, id: \.persistentID) { pl in
                        NavigationLink {
                            PlaylistDetailView(playlist: pl)
                        } label: {
                            HStack(spacing: 14) {
                                ArtworkView(item: pl.representativeItem, size: 56, title: pl.name ?? "")
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(pl.name ?? "이름 없음").font(.body.weight(.medium)).lineLimit(2)
                                    Text("\(pl.count)트랙 · 북마크 \(store.bookmarks(forPlaylist: pl.persistentID).count)")
                                        .font(.caption).foregroundStyle(Color.sub)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowBackground(Color.card)
                    }
                } else {
                    if recent.isEmpty {
                        Text("아직 들은 작품이 없습니다.").foregroundStyle(Color.sub)
                            .listRowBackground(Color.card)
                    }
                    ForEach(recent, id: \.0.persistentID) { pl, r in
                        let item = pl.items.first { $0.persistentID == r.itemID }
                        let index = pl.items.firstIndex { $0.persistentID == r.itemID }
                        NavigationLink {
                            PlaylistDetailView(playlist: pl)
                        } label: {
                            HStack(spacing: 14) {
                                ArtworkView(item: pl.representativeItem, size: 56, title: pl.name ?? "")
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(pl.name ?? "이름 없음").font(.body.weight(.medium)).lineLimit(2)
                                    Text("\(index.map { "\($0 + 1). " } ?? "")\(item?.title ?? "") · \(fmt(r.time))")
                                        .font(.caption).foregroundStyle(Color.amber2).lineLimit(1)
                                    Text(r.date.formatted(.dateTime.month().day().hour().minute()))
                                        .font(.caption2).foregroundStyle(Color.sub)
                                }
                                Spacer()
                                Button {
                                    mc.play(playlist: pl, from: item, at: r.time)
                                } label: {
                                    Image(systemName: "play.circle").font(.title2).foregroundStyle(Color.amber)
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowBackground(Color.card)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("작품")
            .refreshable { mc.loadPlaylists() }
        }
    }
}

struct PlaylistDetailView: View {
    let playlist: MPMediaPlaylist
    @EnvironmentObject var mc: MusicController
    @EnvironmentObject var store: Store
    @State private var tab = 0
    @State private var editing: Bookmark?
    @State private var pendingDelete: Bookmark?

    @AppStorage("trackSort") private var sortRaw = TrackSort.original.rawValue
    private var sort: TrackSort { TrackSort(rawValue: sortRaw) ?? .original }
    private var items: [MPMediaItem] { sort.apply(playlist.items) }

    private func bookmarkChip(_ b: Bookmark, item: MPMediaItem) -> some View {
        HStack(spacing: 0) {
            Button {
                mc.play(playlist: playlist, from: item, at: b.time)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "bookmark.fill").font(.caption2).foregroundStyle(Color.amber)
                    Text(fmt(b.time)).font(.caption.monospacedDigit())
                    if !b.memo.isEmpty {
                        Image(systemName: "text.bubble").font(.caption2).foregroundStyle(Color.sub)
                    }
                }
                .padding(.leading, 10).padding(.trailing, 8).padding(.vertical, 6)
            }
            .buttonStyle(.borderless)
            .contextMenu { Button("메모 보기·수정") { editing = b } }
            Rectangle().fill(Color.line).frame(width: 1, height: 18)
            Button {
                pendingDelete = b
            } label: {
                Image(systemName: "xmark").font(.caption2).foregroundStyle(Color.sub)
                    .padding(.horizontal, 8).padding(.vertical, 6)
            }
            .buttonStyle(.borderless)
        }
        .foregroundStyle(.white)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.line))
    }

    private var bms: [Bookmark] {
        let order = Dictionary(items.enumerated().map { ($0.element.persistentID, $0.offset) }, uniquingKeysWith: { a, _ in a })
        return store.bookmarks(forPlaylist: playlist.persistentID)
            .sorted { (order[$0.itemID] ?? 0, $0.time) < (order[$1.itemID] ?? 0, $1.time) }
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 12) {
                    ArtworkView(item: playlist.representativeItem, size: 190, title: playlist.name ?? "")
                        .shadow(color: .black.opacity(0.45), radius: 18, y: 10)
                    Text(playlist.name ?? "").font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                    Text("\(items.count)트랙 · \(fmtDur(items.reduce(0) { $0 + $1.playbackDuration }))")
                        .font(.footnote).foregroundStyle(Color.sub)
                    resumeButton
                    Picker("", selection: $tab) {
                        Text("트랙").tag(0)
                        Text("북마크 \(bms.count)").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            if tab == 0 {
                ForEach(Array(items.enumerated()), id: \.element.persistentID) { i, it in
                    VStack(alignment: .leading, spacing: 10) {
                        trackRow(i, it)
                            .contentShape(Rectangle())
                            .onTapGesture { mc.play(playlist: playlist, from: it, at: nil) }
                        let chips = store.bookmarks(forItem: it.persistentID)
                        if !chips.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(chips) { b in bookmarkChip(b, item: it) }
                                }
                                .padding(.leading, 38)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                    .listRowBackground(Color.card)
                }
            } else {
                if bms.isEmpty {
                    Text("아직 북마크가 없습니다.").foregroundStyle(Color.sub).listRowBackground(Color.card)
                }
                ForEach(bms) { b in
                    BookmarkRow(bookmark: b, onTap: {
                        mc.play(itemID: b.itemID, playlistID: b.playlistID, at: b.time)
                    }, onEdit: { editing = b })
                    .listRowBackground(Color.card)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu {
                Picker("정렬", selection: $sortRaw) {
                    ForEach(TrackSort.allCases, id: \.rawValue) { Text($0.label).tag($0.rawValue) }
                }
            } label: {
                Label(sort == .original ? "정렬" : sort.label, systemImage: "arrow.up.arrow.down")
                    .labelStyle(.titleAndIcon)
            }
        }
        .sheet(item: $editing) { b in BookmarkEditView(bookmark: b) }
        .confirmationDialog("이 북마크를 삭제할까요?",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("삭제", role: .destructive) {
                if let b = pendingDelete { store.delete(b.id) }
                pendingDelete = nil
            }
        } message: {
            if let b = pendingDelete, !b.memo.isEmpty { Text("메모도 함께 지워집니다: \(b.memo)") }
        }
    }

    @ViewBuilder
    private var resumeButton: some View {
        if let r = store.resume(for: playlist.persistentID),
           let it = items.first(where: { $0.persistentID == r.itemID }) {
            Button {
                mc.play(playlist: playlist, from: it, at: r.time)
            } label: {
                VStack(spacing: 2) {
                    Text("이어 듣기").font(.headline)
                    Text("\(it.title ?? "") · \(fmt(r.time))").font(.caption).lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).tint(.amber).foregroundStyle(.black)
        } else {
            Button {
                mc.play(playlist: playlist, from: items.first, at: 0)
            } label: {
                Text("처음부터 듣기").font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).tint(.amber).foregroundStyle(.black)
        }
    }

    private func trackRow(_ i: Int, _ it: MPMediaItem) -> some View {
        let isNow = mc.nowItem?.persistentID == it.persistentID
        let count = store.bookmarks(forItem: it.persistentID).count
        return HStack(spacing: 12) {
            Group {
                if isNow && mc.isPlaying {
                    Image(systemName: "speaker.wave.2.fill")
                } else {
                    Text("\(i + 1)")
                }
            }
            .font(.footnote.monospacedDigit())
            .frame(width: 26, alignment: .trailing)
            .foregroundStyle(isNow ? Color.amber : Color.sub)
            VStack(alignment: .leading, spacing: 2) {
                Text(it.title ?? "제목 없음").lineLimit(1)
                    .foregroundStyle(isNow ? Color.amber : .white)
                Text(fmt(it.playbackDuration)).font(.caption).foregroundStyle(Color.sub)
            }
            Spacer()
            if count > 0 {
                Label("\(count)", systemImage: "bookmark.fill")
                    .font(.caption).foregroundStyle(Color.violet)
            }
        }
    }
}

// MARK: - 기록 (작품별 북마크)
struct WorkGroup: Identifiable {
    let id: String
    let name: String
    let playlistID: UInt64?
    let bookmarks: [Bookmark]
    var latest: Date { bookmarks.map(\.createdAt).max() ?? .distantPast }
}

func workGroups(_ bms: [Bookmark]) -> [WorkGroup] {
    Dictionary(grouping: bms) { b in b.playlistID.map { "p\($0)" } ?? "a\(b.album)" }
        .map { key, list in
            let first = list[0]
            let name = first.playlistName ?? (first.album.isEmpty ? "기타" : first.album)
            return WorkGroup(id: key, name: name, playlistID: first.playlistID, bookmarks: list)
        }
        .sorted { $0.latest > $1.latest }
}

struct RecordsView: View {
    @EnvironmentObject var mc: MusicController
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var editing: Bookmark?
    @State private var notFound = false

    private var searchResults: [Bookmark] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return store.data.bookmarks
            .filter { b in [b.memo, b.title, b.album, b.playlistName ?? ""].contains { $0.lowercased().contains(q) } }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        NavigationStack {
            List {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    let recents = recentTracks(mc: mc, store: store, limit: 5)
                    if !recents.isEmpty {
                        Section {
                            ForEach(recents) { r in
                                RecentTrackRow(track: r)
                            }
                            NavigationLink {
                                RecentTracksView()
                            } label: {
                                Text("최근 재생 기록 전체 보기").font(.footnote).foregroundStyle(Color.amber)
                            }
                        } header: {
                            Text("최근 들은 트랙")
                        }
                        .listRowBackground(Color.card)
                    }
                    let groups = workGroups(store.data.bookmarks)
                    if groups.isEmpty {
                        Text("아직 북마크가 없습니다.\n재생 화면에서 북마크를 누르면 작품별로 모입니다.")
                            .font(.subheadline).foregroundStyle(Color.sub)
                            .listRowBackground(Color.card)
                    }
                    ForEach(groups) { g in
                        NavigationLink {
                            WorkBookmarksView(groupID: g.id)
                        } label: {
                            WorkGroupRow(group: g)
                        }
                        .listRowBackground(Color.card)
                    }
                } else {
                    Section("검색 결과 \(searchResults.count)") {
                        if searchResults.isEmpty {
                            Text("검색 결과가 없습니다.").foregroundStyle(Color.sub)
                        }
                        ForEach(searchResults) { b in
                            BookmarkRow(bookmark: b, showWhere: true, onTap: {
                                if !mc.play(itemID: b.itemID, playlistID: b.playlistID, at: b.time) { notFound = true }
                            }, onEdit: { editing = b })
                        }
                    }
                    .listRowBackground(Color.card)
                }
            }
            .searchable(text: $query, prompt: "메모, 작품, 트랙 검색")
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("기록")
            .toolbar {
                ShareLink(item: store.exportText()) { Image(systemName: "square.and.arrow.up") }
            }
            .sheet(item: $editing) { b in BookmarkEditView(bookmark: b) }
            .alert("음악 앱에서 이 곡을 찾을 수 없습니다", isPresented: $notFound) { Button("확인") {} }
        }
    }
}

/// 최근 들은 트랙 한 줄에 필요한 정보
struct RecentTrack: Identifiable {
    let id: UInt64
    let item: MPMediaItem
    let playlist: MPMediaPlaylist?
    let date: Date
    let time: Double?
}

/// 북마크 앱에서 기록한 재생 위치 + 음악 앱의 '마지막 재생 날짜'를 합쳐 최신순으로
@MainActor
func recentTracks(mc: MusicController, store: Store, limit: Int) -> [RecentTrack] {
    var map: [UInt64: (MPMediaItem, MPMediaPlaylist)] = [:]
    for pl in mc.playlists {
        for it in pl.items where map[it.persistentID] == nil { map[it.persistentID] = (it, pl) }
    }
    var result: [UInt64: RecentTrack] = [:]
    for h in store.data.history {
        let found = map[h.itemID]
        guard let item = found?.0 ?? MusicController.item(id: h.itemID) else { continue }
        let pl = h.playlistID.flatMap { pid in mc.playlists.first { $0.persistentID == pid } } ?? found?.1
        result[h.itemID] = RecentTrack(id: h.itemID, item: item, playlist: pl, date: h.date, time: h.time)
    }
    for (id, pair) in map {
        guard let last = pair.0.lastPlayedDate else { continue }
        if let existing = result[id] {
            if last > existing.date.addingTimeInterval(60) {
                result[id] = RecentTrack(id: id, item: pair.0, playlist: pair.1, date: last, time: nil)
            }
        } else {
            result[id] = RecentTrack(id: id, item: pair.0, playlist: pair.1, date: last, time: nil)
        }
    }
    return Array(result.values.sorted { $0.date > $1.date }.prefix(limit))
}

struct RecentTrackRow: View {
    let track: RecentTrack
    @EnvironmentObject var mc: MusicController

    var body: some View {
        Button {
            if let pl = track.playlist {
                mc.play(playlist: pl, from: track.item, at: track.time)
            } else {
                mc.play(itemID: track.id, playlistID: nil, at: track.time ?? 0)
            }
        } label: {
            HStack(spacing: 12) {
                ArtworkView(item: track.item, size: 44, title: track.playlist?.name ?? track.item.title ?? "")
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.item.title ?? "제목 없음").font(.subheadline).lineLimit(1)
                        .foregroundStyle(.white)
                    Text("\(track.playlist?.name ?? track.item.albumTitle ?? "") · \(track.date.formatted(.relative(presentation: .named)))")
                        .font(.caption).foregroundStyle(Color.sub).lineLimit(1)
                }
                Spacer(minLength: 4)
                if let t = track.time {
                    Text("\(fmt(t))까지")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Color.amber2)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(Color.amber.opacity(0.13)))
                } else {
                    Text("다 들음").font(.caption).foregroundStyle(Color.sub)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct RecentTracksView: View {
    @EnvironmentObject var mc: MusicController
    @EnvironmentObject var store: Store

    var body: some View {
        let list = recentTracks(mc: mc, store: store, limit: 50)
        List {
            if list.isEmpty {
                Text("아직 재생 기록이 없습니다.").foregroundStyle(Color.sub)
            }
            ForEach(list) { r in RecentTrackRow(track: r) }
        }
        .listRowBackground(Color.card)
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle("최근 재생 기록")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 작품 한 줄: 표지 + 제목 + 북마크 수 + 마지막 기록 날짜
struct WorkGroupRow: View {
    let group: WorkGroup
    @EnvironmentObject var mc: MusicController

    private var artworkItem: MPMediaItem? {
        if let pid = group.playlistID, let pl = mc.playlists.first(where: { $0.persistentID == pid }) {
            return pl.representativeItem
        }
        return group.bookmarks.first.flatMap { MusicController.item(id: $0.itemID) }
    }

    var body: some View {
        HStack(spacing: 14) {
            ArtworkView(item: artworkItem, size: 64, title: group.name)
            VStack(alignment: .leading, spacing: 4) {
                Text(group.name).font(.body.weight(.medium)).lineLimit(2)
                Text("북마크 \(group.bookmarks.count) · \(group.latest.formatted(.dateTime.month().day()))")
                    .font(.caption).foregroundStyle(Color.sub)
                if let last = group.bookmarks.max(by: { $0.createdAt < $1.createdAt }), !last.memo.isEmpty {
                    Text(last.memo).font(.caption).foregroundStyle(Color.amber2.opacity(0.85)).lineLimit(1)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// 작품 하나의 북마크를 트랙(회차) 순서대로
struct WorkBookmarksView: View {
    let groupID: String
    @EnvironmentObject var mc: MusicController
    @EnvironmentObject var store: Store
    @State private var editing: Bookmark?
    @State private var notFound = false

    private struct TrackSection: Identifiable {
        let id: UInt64
        let title: String
        let items: [Bookmark]
    }

    private var group: WorkGroup? { workGroups(store.data.bookmarks).first { $0.id == groupID } }

    private var playlist: MPMediaPlaylist? {
        guard let pid = group?.playlistID else { return nil }
        return mc.playlists.first { $0.persistentID == pid }
    }

    private func sections(_ g: WorkGroup) -> [TrackSection] {
        var order: [UInt64: Int] = [:]
        if let items = playlist.map({ TrackSort.current.apply($0.items) }) {
            for (i, it) in items.enumerated() where order[it.persistentID] == nil { order[it.persistentID] = i }
        }
        let byTrack = Dictionary(grouping: g.bookmarks) { $0.itemID }
        return byTrack.map { id, list in
            let sorted = list.sorted { $0.time < $1.time }
            let title = order[id].map { "\($0 + 1). \(sorted[0].title)" } ?? sorted[0].title
            return TrackSection(id: id, title: title, items: sorted)
        }
        .sorted { a, b in
            switch (order[a.id], order[b.id]) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.title < b.title
            }
        }
    }

    var body: some View {
        List {
            if let g = group {
                Section {
                    VStack(spacing: 10) {
                        ArtworkView(item: playlist?.representativeItem ?? MusicController.item(id: g.bookmarks[0].itemID),
                                    size: 150, title: g.name)
                            .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
                        Text(g.name).font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                        Text("북마크 \(g.bookmarks.count)").font(.footnote).foregroundStyle(Color.sub)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
                ForEach(sections(g)) { sec in
                    Section(sec.title) {
                        ForEach(sec.items) { b in
                            BookmarkRow(bookmark: b, onTap: {
                                if !mc.play(itemID: b.itemID, playlistID: b.playlistID, at: b.time) { notFound = true }
                            }, onEdit: { editing = b })
                        }
                        .onDelete { idx in
                            idx.map { sec.items[$0].id }.forEach { store.delete($0) }
                        }
                    }
                    .listRowBackground(Color.card)
                }
            } else {
                Text("이 작품의 북마크가 없습니다.").foregroundStyle(Color.sub)
                    .listRowBackground(Color.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { b in BookmarkEditView(bookmark: b) }
        .alert("음악 앱에서 이 곡을 찾을 수 없습니다", isPresented: $notFound) { Button("확인") {} }
    }
}

// MARK: - 북마크 메모 편집
struct BookmarkEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var bookmark: Bookmark
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(bookmark.title).font(.headline)
                        if let p = bookmark.playlistName {
                            Text(p).font(.footnote).foregroundStyle(Color.sub)
                        }
                    }
                    HStack {
                        Text("위치")
                        Spacer()
                        Text(fmt(bookmark.time)).monospacedDigit().foregroundStyle(Color.amber2)
                    }
                    HStack(spacing: 8) {
                        ForEach([-5, -1, 1, 5], id: \.self) { d in
                            Button(d > 0 ? "+\(d)초" : "−\(-d)초") {
                                bookmark.time = max(0, bookmark.time + Double(d))
                            }
                            .buttonStyle(.bordered)
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                Section("메모") {
                    TextEditor(text: $bookmark.memo)
                        .frame(minHeight: 170)
                }
                Section {
                    Button("북마크 삭제", role: .destructive) { confirmDelete = true }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.bg)
            .navigationTitle("북마크")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { store.update(bookmark); dismiss() }.bold()
                }
            }
            .confirmationDialog("이 북마크를 삭제할까요?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("삭제", role: .destructive) { store.delete(bookmark.id); dismiss() }
            }
        }
        .preferredColorScheme(.dark)
        .tint(.amber)
    }
}

// MARK: - 마이 데이터
struct MyDataView: View {
    @EnvironmentObject var mc: MusicController
    @EnvironmentObject var store: Store

    private struct TrackStat: Identifiable {
        let id: UInt64
        let item: MPMediaItem
        let workName: String
        let plays: Int
    }

    private var uniqueTracks: [TrackStat] {
        var seen = Set<UInt64>()
        var out: [TrackStat] = []
        for pl in mc.playlists {
            for it in pl.items where !seen.contains(it.persistentID) {
                seen.insert(it.persistentID)
                out.append(TrackStat(id: it.persistentID, item: it, workName: pl.name ?? "", plays: it.playCount))
            }
        }
        return out
    }

    private var thisMonth: MonthStat { store.data.monthly[monthKey()] ?? MonthStat() }

    private var lastSixMonths: [(label: String, seconds: Double, current: Bool)] {
        let cal = Calendar.current
        return (0..<6).reversed().compactMap { back in
            guard let d = cal.date(byAdding: .month, value: -back, to: Date()) else { return nil }
            let m = cal.component(.month, from: d)
            return ("\(m)월", store.data.monthly[monthKey(d)]?.seconds ?? 0, back == 0)
        }
    }

    private var topWorks: [(MPMediaPlaylist, Double, Int)] {
        let month = thisMonth
        return month.playlistSeconds.compactMap { key, sec -> (MPMediaPlaylist, Double, Int)? in
            guard let id = UInt64(key), let pl = mc.playlists.first(where: { $0.persistentID == id }) else { return nil }
            return (pl, sec, month.playlistPlays[key] ?? 0)
        }
        .sorted { $0.1 > $1.1 }
        .prefix(5).map { $0 }
    }

    var body: some View {
        let tracks = uniqueTracks
        let totalPlays = tracks.reduce(0) { $0 + $1.plays }
        let totalSeconds = tracks.reduce(0.0) { $0 + Double($1.plays) * $1.item.playbackDuration }
        let topTracks = tracks.filter { $0.plays > 0 }.sorted { $0.plays > $1.plays }.prefix(5)
        let maxMonth = max(lastSixMonths.map { $0.seconds }.max() ?? 0, 1)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // 이번 달
                    VStack(alignment: .leading, spacing: 4) {
                        Text("이번 달 감상").font(.caption).foregroundStyle(Color.sub)
                        Text(fmtDur(thisMonth.seconds)).font(.system(size: 30, weight: .semibold)).foregroundStyle(Color.amber2)
                        Text("완청 \(thisMonth.plays)화").font(.caption).foregroundStyle(Color.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color(red: 0.14, green: 0.125, blue: 0.18)))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.line))

                    // 누적
                    HStack(spacing: 10) {
                        statCard("누적 완청", "\(totalPlays)화")
                        statCard("누적 청취 시간", fmtDur(totalSeconds))
                    }

                    // 월별 그래프
                    Text("월별 청취 시간").font(.caption).foregroundStyle(Color.sub).padding(.top, 6)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(lastSixMonths, id: \.label) { m in
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(m.current ? Color.amber : Color.white.opacity(0.16))
                                    .frame(height: max(4, 90 * m.seconds / maxMonth))
                                Text(m.label).font(.caption2).foregroundStyle(m.current ? Color.amber : Color.sub)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 112, alignment: .bottom)

                    // 이번 달 많이 들은 작품
                    sectionTitle("이번 달 많이 들은 작품")
                    if topWorks.isEmpty {
                        emptyLine("이번 달 기록이 쌓이면 여기에 나타납니다.")
                    }
                    ForEach(Array(topWorks.enumerated()), id: \.element.0.persistentID) { i, w in
                        rankRow(i, item: w.0.representativeItem, title: w.0.name ?? "",
                                sub: "\(fmtDur(w.1)) · 완청 \(w.2)화")
                    }

                    // 가장 많이 들은 트랙
                    sectionTitle("가장 많이 들은 트랙")
                    if topTracks.isEmpty {
                        emptyLine("끝까지 들은 트랙이 생기면 여기에 나타납니다.")
                    }
                    ForEach(Array(topTracks.enumerated()), id: \.element.id) { i, t in
                        rankRow(i, item: t.item, title: t.item.title ?? "",
                                sub: "\(t.workName) · \(t.plays)회")
                    }

                    Text("누적 기록은 음악 앱이 세는 '끝까지 들은 횟수'를 바탕으로 한 대략적인 값입니다. 이번 달·월별 기록은 이 기능을 설치한 뒤부터 쌓입니다.")
                        .font(.caption2).foregroundStyle(Color.sub.opacity(0.8))
                        .padding(.top, 10)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
            .background(AppBackground())
            .navigationTitle("마이 데이터")
            .refreshable { mc.loadPlaylists(); mc.updateStats() }
        }
    }

    private func statCard(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption2).foregroundStyle(Color.sub)
            Text(value).font(.title3.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.card))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.line))
    }

    private func sectionTitle(_ t: String) -> some View {
        Text(t).font(.caption).foregroundStyle(Color.sub).padding(.top, 10)
    }

    private func emptyLine(_ t: String) -> some View {
        Text(t).font(.footnote).foregroundStyle(Color.sub.opacity(0.8)).padding(.vertical, 6)
    }

    private func rankRow(_ i: Int, item: MPMediaItem?, title: String, sub: String) -> some View {
        HStack(spacing: 12) {
            Text("\(i + 1)").font(.subheadline.weight(.semibold))
                .foregroundStyle(i == 0 ? Color.amber2 : Color.sub)
                .frame(width: 16)
            ArtworkView(item: item, size: 40, title: title)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).lineLimit(1)
                Text(sub).font(.caption).foregroundStyle(Color.sub).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 설정
struct SettingsView: View {
    @EnvironmentObject var store: Store
    @AppStorage("skip") private var skip = 5
    @State private var importing = false
    @State private var importResult: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("건너뛰기 간격") {
                    Picker("간격", selection: $skip) {
                        ForEach([5, 10, 15, 30], id: \.self) { Text("\($0)초").tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("뒷면 탭으로 북마크하기") {
                    Text("1. 단축어 앱 → ＋ → ‘북마크’ 앱의 ‘지금 위치 북마크’ 추가 → 저장\n2. 설정 → 손쉬운 사용 → 터치 → 뒷면 탭 → 이중 탭 → 방금 만든 단축어 선택\n\n같은 방법으로 ‘뒤로 건너뛰기’를 삼중 탭에 연결할 수 있습니다.")
                        .font(.footnote).foregroundStyle(Color.sub)
                }
                Section("백업") {
                    ShareLink(item: store.fileURL) {
                        Label("백업 파일 내보내기", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        importing = true
                    } label: {
                        Label("백업 불러오기", systemImage: "square.and.arrow.down")
                    }
                    Text("기록은 ‘파일’ 앱 → 나의 iPhone → 북마크 폴더에도 저장되어 있습니다.")
                        .font(.footnote).foregroundStyle(Color.sub)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("설정")
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                if case .success(let url) = result {
                    importResult = store.importBackup(from: url) ? "백업을 불러왔습니다" : "백업 파일을 읽을 수 없습니다"
                }
            }
            .alert(importResult ?? "", isPresented: Binding(get: { importResult != nil }, set: { if !$0 { importResult = nil } })) {
                Button("확인") {}
            }
        }
    }
}
