import Foundation
import MediaPlayer
import SwiftUI

extension TrackSort {
    func apply(_ items: [MPMediaItem]) -> [MPMediaItem] {
        apply(items) { $0.title ?? "" }
    }
}

enum SleepMode: Equatable {
    case off
    case until(Date)
    case trackEnd
}

/// 아이폰 '음악' 앱을 직접 조작하는 부분
@MainActor
final class MusicController: ObservableObject {
    static let shared = MusicController()

    let player = MPMusicPlayerController.systemMusicPlayer

    @Published var authorized = MPMediaLibrary.authorizationStatus() == .authorized
    @Published var denied = MPMediaLibrary.authorizationStatus() == .denied
    @Published var nowItem: MPMediaItem?
    @Published var nowPlaylistName: String?
    @Published var nowPlaylist: MPMediaPlaylist?
    @Published var accent: Color = Color(hue: 0.78, saturation: 0.5, brightness: 0.55)
    @Published var time: Double = 0
    @Published var isPlaying = false
    @Published var playlists: [MPMediaPlaylist] = []
    @Published var sleep: SleepMode = .off
    @Published var sleepRemaining: Double = 0
    @Published var selectedTab = 0
    @Published var repeatOne = false
    @Published var abStart: Double?
    @Published var abEnd: Double?

    var seeking = false
    private var currentPlaylist: MPMediaPlaylist?
    private var ticker: Timer?
    private var observers: [NSObjectProtocol] = []
    private var tickCount = 0
    private var lookedUpID: UInt64?

    private init() {}

    // MARK: 권한 / 시작
    func requestAccess() {
        MPMediaLibrary.requestAuthorization { status in
            Task { @MainActor in
                let mc = MusicController.shared
                mc.authorized = status == .authorized
                mc.denied = status == .denied
                if mc.authorized { mc.start() }
            }
        }
    }

    func start() {
        guard authorized else { return }
        loadPlaylists()
        updateStats()
        player.beginGeneratingPlaybackNotifications()
        if observers.isEmpty {
            let nc = NotificationCenter.default
            observers.append(nc.addObserver(forName: .MPMusicPlayerControllerNowPlayingItemDidChange,
                                            object: player, queue: .main) { _ in
                Task { @MainActor in MusicController.shared.refresh() }
            })
            observers.append(nc.addObserver(forName: .MPMusicPlayerControllerPlaybackStateDidChange,
                                            object: player, queue: .main) { _ in
                Task { @MainActor in MusicController.shared.refresh() }
            })
        }
        repeatOne = player.repeatMode == .one
        refresh()
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            Task { @MainActor in MusicController.shared.tick() }
        }
    }

    func loadPlaylists() {
        let cols = MPMediaQuery.playlists().collections as? [MPMediaPlaylist] ?? []
        playlists = cols.filter { $0.count > 0 }
    }

    /// 플레이리스트에 든 곡들의 재생 횟수를 통계에 반영
    func updateStats() {
        var seen = Set<UInt64>()
        var entries: [Store.PlayEntry] = []
        for pl in playlists {
            for it in pl.items where !seen.contains(it.persistentID) {
                seen.insert(it.persistentID)
                entries.append(.init(itemID: it.persistentID, playCount: it.playCount,
                                     duration: it.playbackDuration, playlistKey: String(pl.persistentID)))
            }
        }
        Store.shared.recordPlays(entries)
    }

    private func clean(_ t: TimeInterval) -> Double { t.isFinite && t >= 0 ? t : 0 }

    func refresh() {
        let item = player.nowPlayingItem
        if item?.persistentID != lookedUpID {
            if lookedUpID != nil { clearAB() }
            lookedUpID = item?.persistentID
            nowItem = item
            nowPlaylist = item.flatMap { playlistContaining($0) }
            nowPlaylistName = nowPlaylist?.name
            if let item {
                accent = accentColor(for: item, title: nowPlaylistName ?? item.albumTitle ?? item.title ?? "")
            }
        }
        isPlaying = player.playbackState == .playing
        if !seeking { time = clean(player.currentPlaybackTime) }
    }

    private func tick() {
        refresh()
        if let a = abStart, let b = abEnd, time >= b {
            player.currentPlaybackTime = a
            time = a
        }
        switch sleep {
        case .off:
            break
        case .until(let end):
            sleepRemaining = max(0, end.timeIntervalSinceNow)
            if sleepRemaining <= 0 { fireSleep() }
        case .trackEnd:
            if let d = nowItem?.playbackDuration, d > 0 {
                sleepRemaining = max(0, d - time)
                if isPlaying && d - time < 1.2 { fireSleep() }
            }
        }
        tickCount += 1
        if tickCount % 10 == 0 { saveResume() }
    }

    func saveResume() {
        guard let item = player.nowPlayingItem else { return }
        let t = clean(player.currentPlaybackTime)
        let pl = playlistContaining(item)
        if t > 1 {
            Store.shared.recordHistory(itemID: item.persistentID, playlistID: pl?.persistentID, time: t)
        }
        guard let pl else { return }
        Store.shared.setResume(playlistID: pl.persistentID, itemID: item.persistentID, time: t)
    }

    func playlistContaining(_ item: MPMediaItem) -> MPMediaPlaylist? {
        let id = item.persistentID
        if let p = currentPlaylist, p.items.contains(where: { $0.persistentID == id }) { return p }
        if playlists.isEmpty { loadPlaylists() }
        return playlists.first { $0.items.contains(where: { $0.persistentID == id }) }
    }

    // MARK: 재생 조작
    func togglePlay() {
        if player.playbackState == .playing { player.pause() } else { player.play() }
        Task { try? await Task.sleep(nanoseconds: 250_000_000); refresh() }
    }

    func skip(_ seconds: Double) {
        guard let item = player.nowPlayingItem else { return }
        let d = item.playbackDuration
        var t = clean(player.currentPlaybackTime) + seconds
        t = max(0, d > 0 ? min(t, d - 0.5) : t)
        player.currentPlaybackTime = t
        time = t
    }

    func seek(to t: Double) {
        player.currentPlaybackTime = t
        time = t
    }

    func next() { player.skipToNextItem() }

    func previous() {
        if player.currentPlaybackTime > 3 { player.skipToBeginning() } else { player.skipToPreviousItem() }
    }

    /// 플레이리스트(작품)를 특정 곡·시간부터 재생
    func play(playlist: MPMediaPlaylist, from item: MPMediaItem?, at t: Double?) {
        currentPlaylist = playlist
        lookedUpID = nil
        let ordered = TrackSort.current.apply(playlist.items)
        player.setQueue(with: MPMediaItemCollection(items: ordered))
        if let item { player.nowPlayingItem = item }
        startPlaying(at: t)
        selectedTab = 0
    }

    /// 북마크로 이동
    @discardableResult
    func play(itemID: UInt64, playlistID: UInt64?, at t: Double) -> Bool {
        if player.nowPlayingItem?.persistentID == itemID {
            seek(to: t)
            if player.playbackState != .playing { player.play() }
            selectedTab = 0
            return true
        }
        guard let item = Self.item(id: itemID) else { return false }
        if let pid = playlistID, let pl = playlists.first(where: { $0.persistentID == pid }) {
            play(playlist: pl, from: item, at: t)
        } else {
            currentPlaylist = nil
            player.setQueue(with: MPMediaItemCollection(items: [item]))
            player.nowPlayingItem = item
            startPlaying(at: t)
            selectedTab = 0
        }
        return true
    }

    private func startPlaying(at t: Double?) {
        player.prepareToPlay { _ in
            Task { @MainActor in
                let mc = MusicController.shared
                if let t, t > 0 { mc.player.currentPlaybackTime = t }
                mc.player.play()
                try? await Task.sleep(nanoseconds: 600_000_000)
                if let t, t > 0, abs(mc.player.currentPlaybackTime - t) > 2 {
                    mc.player.currentPlaybackTime = t
                }
                mc.refresh()
            }
        }
    }

    static func item(id: UInt64) -> MPMediaItem? {
        let q = MPMediaQuery()
        q.addFilterPredicate(MPMediaPropertyPredicate(value: NSNumber(value: id),
                                                      forProperty: MPMediaItemPropertyPersistentID))
        return q.items?.first
    }

    // MARK: 북마크
    /// 음악 앱에서 지금 재생 중인 곡과 위치를 바로 저장
    @discardableResult
    func makeBookmark() -> Bookmark? {
        guard let item = player.nowPlayingItem else { return nil }
        let pl = playlistContaining(item)
        let b = Bookmark(itemID: item.persistentID,
                         title: item.title ?? "제목 없음",
                         album: item.albumTitle ?? "",
                         playlistID: pl?.persistentID,
                         playlistName: pl?.name,
                         time: clean(player.currentPlaybackTime))
        Store.shared.add(b)
        return b
    }

    // MARK: 취침 타이머
    func setSleep(minutes: Int) {
        sleep = .until(Date().addingTimeInterval(Double(minutes) * 60))
        KeepAlive.shared.start()
        tick()
    }

    func setSleepTrackEnd() {
        sleep = .trackEnd
        KeepAlive.shared.start()
        tick()
    }

    func cancelSleep() {
        sleep = .off
        if abEnd == nil { KeepAlive.shared.stop() }
    }

    // MARK: 반복
    func toggleRepeat() {
        repeatOne.toggle()
        player.repeatMode = repeatOne ? .one : .none
    }

    /// 첫 번째 누르면 A, 두 번째 누르면 B, 세 번째 누르면 해제
    func tapAB() {
        if abStart == nil {
            abStart = time
        } else if abEnd == nil {
            guard let a = abStart, time > a + 1 else { return }
            abEnd = time
            KeepAlive.shared.start()
        } else {
            clearAB()
        }
    }

    func clearAB() {
        abStart = nil
        abEnd = nil
        if sleep == .off { KeepAlive.shared.stop() }
    }

    var abLabel: String {
        if let a = abStart, let b = abEnd { return "\(fmt(a))~\(fmt(b))" }
        if let a = abStart { return "A \(fmt(a))" }
        return "A-B"
    }

    private func fireSleep() {
        player.pause()
        cancelSleep()
    }

    var sleepLabel: String {
        switch sleep {
        case .off: return "취침 타이머"
        case .trackEnd: return "트랙 끝 · \(fmt(sleepRemaining))"
        case .until: return fmt(sleepRemaining)
        }
    }
}
