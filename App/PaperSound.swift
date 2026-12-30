import AVFoundation

/// Tiếng giấy. Tiếng xé cắt từ các bản Max tự thu (Tools/xe-giay.sh); các tiếng khác dựng thử từ
/// chính chất giấy đó (Tools/tieng-giay.py). Muốn thay thì chép đè tệp cùng tên trong App/Sounds.
/// Dùng nhóm "ambient" nên tắt theo nút im lặng và không cắt ngang nhạc đang nghe.
@MainActor
final class PaperSound {
    static let tear = PaperSound("xe")
    static let crumple = PaperSound("vo")
    static let basket = PaperSound("sot")
    static let floor = PaperSound("roi")
    static let crease = PaperSound("gap")
    static let launch = PaperSound("phong")
    static let pen = PaperSound("viet")

    private var players: [AVAudioPlayer] = []
    private var last = 0

    private init(_ name: String) {
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        while let url = Bundle.main.url(forResource: "\(name)\(players.count + 1)", withExtension: "wav"),
              let player = try? AVAudioPlayer(contentsOf: url) {
            player.prepareToPlay()
            players.append(player)
        }
    }

    /// Gọi trước lúc cần, để tiếng đầu tiên không làm khựng hình.
    static func warmUp(_ sounds: PaperSound...) {}

    /// Phát một tiếng khác lần trước. Trả về độ dài của nó để tờ giấy rời đi cùng nhịp.
    @discardableResult func play() -> TimeInterval {
        guard !players.isEmpty else { return 0.65 }
        if players.count > 1 { last = (last + Int.random(in: 1..<players.count)) % players.count }
        let player = players[last]
        player.currentTime = 0
        player.play()
        return player.duration
    }
}
