import AppIntents

/// 앱을 열지 않고 실행되는 동작들 (단축어 → 뒷면 탭 / 액션 버튼 / Siri에 연결)

struct BookmarkNowIntent: AppIntent {
    static let title: LocalizedStringResource = "지금 위치 북마크"
    static let description = IntentDescription("음악 앱에서 재생 중인 곡의 현재 위치를 북마크합니다.")
    static let openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let b = MusicController.shared.makeBookmark() else {
            return .result(dialog: "재생 중인 곡이 없습니다")
        }
        return .result(dialog: "\(b.title) \(fmt(b.time)) 북마크 완료")
    }
}

struct SkipBackIntent: AppIntent {
    static let title: LocalizedStringResource = "뒤로 건너뛰기"
    static let description = IntentDescription("설정한 간격(기본 5초)만큼 뒤로 갑니다.")
    static let openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let n = UserDefaults.standard.integer(forKey: "skip")
        MusicController.shared.skip(-Double(n > 0 ? n : 5))
        return .result()
    }
}

struct SkipForwardIntent: AppIntent {
    static let title: LocalizedStringResource = "앞으로 건너뛰기"
    static let description = IntentDescription("설정한 간격(기본 5초)만큼 앞으로 갑니다.")
    static let openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let n = UserDefaults.standard.integer(forKey: "skip")
        MusicController.shared.skip(Double(n > 0 ? n : 5))
        return .result()
    }
}

struct BookmarkShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: BookmarkNowIntent(),
                    phrases: ["\(.applicationName) 찍어줘", "\(.applicationName) 저장"],
                    shortTitle: "지금 북마크",
                    systemImageName: "bookmark.fill")
        AppShortcut(intent: SkipBackIntent(),
                    phrases: ["\(.applicationName) 뒤로"],
                    shortTitle: "뒤로 건너뛰기",
                    systemImageName: "gobackward")
        AppShortcut(intent: SkipForwardIntent(),
                    phrases: ["\(.applicationName) 앞으로"],
                    shortTitle: "앞으로 건너뛰기",
                    systemImageName: "goforward")
    }
}
