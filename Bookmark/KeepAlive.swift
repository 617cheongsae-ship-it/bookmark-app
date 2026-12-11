import AVFoundation

/// 취침 타이머가 켜져 있는 동안만, 소리 없는 오디오를 음악 앱과 섞어 틀어서
/// 화면이 꺼져도 이 앱이 잠들지 않게 붙잡아 두는 장치
@MainActor
final class KeepAlive {
    static let shared = KeepAlive()
    private var silent: AVAudioPlayer?

    private init() {}

    func start() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
        if silent == nil {
            silent = try? AVAudioPlayer(data: Self.silentWAV())
            silent?.numberOfLoops = -1
        }
        silent?.play()
    }

    func stop() {
        silent?.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    /// 1초짜리 무음 WAV
    static func silentWAV() -> Data {
        let rate: UInt32 = 8000
        let count: UInt32 = 8000
        var d = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + count)
        d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(rate); u32(rate); u16(1); u16(8)
        d.append(contentsOf: Array("data".utf8)); u32(count)
        d.append(Data(repeating: 128, count: Int(count)))
        return d
    }
}
