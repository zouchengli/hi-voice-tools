import Foundation

struct Practice {
    let root: URL
    let store: DiskStore
    static let sample = """
    SSID1:DemoGuest
    PASSWORD1:demo-only-123
    SSID2:
    PASSWORD2:
    SSID3:
    PASSWORD3:
    URL:https://demo.invalid/api/common/uploadVoiceFileSN
    DIVIDE:300(1-999)
    GAIN:3(1-7)
    DENOISE:1(0-3)
    TYPE:1(0:WAV PCM 1:WAV ADPCM 2:MP3 3:OPS)
    SAMPLE_RATE:0(0:8000 1:16000)
    LED:5(0-60)
    RECORDING_TRANSFER:1(0-60)
    COUNTER_RESET:0(0-1)
    AUTO_UPGRADE:0(0-1)
    AGC:0(0-3)
    SCHEDULE_REV:1
    SCHEDULE_ENABLE:0
    SCHEDULE_START:
    SCHEDULE_MINUTES:30
    """
    init() throws {
        let fm = FileManager.default
        root = fm.temporaryDirectory.appendingPathComponent("HiVoiceTools-\(UUID().uuidString)",isDirectory:true)
        try fm.createDirectory(at:root,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        let disks = root.appendingPathComponent("Disks",isDirectory:true)
        store = DiskStore(demoBase:disks,vault:LocalVault(root:root.appendingPathComponent("Vault",isDirectory:true)))
        for i in 1...2 {
            let dir = disks.appendingPathComponent(tr("demo.drive", i),isDirectory:true)
            try fm.createDirectory(at:dir.appendingPathComponent("RECORD"),withIntermediateDirectories:true)
            try Data("DEMO-\(i)".utf8).write(to:dir.appendingPathComponent("SN.txt"))
            let lines = i == 1 ? Self.sample : Self.sample
                .replacingOccurrences(of:"DIVIDE:300",with:"DIVIDE:15")
                .replacingOccurrences(of:"/api/common/uploadVoiceFileSN",with:"/api/branch/uploadVoiceFileSN?shop=02")
                .replacingOccurrences(of:"SSID2:\nPASSWORD2:",with:"SSID2:DemoOffice\nPASSWORD2:demo-only-456")
            let data = Data((lines.replacingOccurrences(of:"\n",with:"\r\n") + "\r\n").utf8)
            try data.write(to:dir.appendingPathComponent("SET.txt"))
            try Data("placeholder".utf8).write(to:dir.appendingPathComponent("SET.bin"))
            for (index,seconds) in [2,5,3].enumerated() {
                let pcm = (0..<(8000*seconds)).map { sample -> Int16 in
                    let t = Double(sample)/8000
                    return Int16(1700 * min(1,t*20,(Double(seconds)-t)*20) * sin(2 * .pi * Double(220+index*110) * t)).littleEndian
                }
                let sound = BadgeWave.pcm(pcm.withUnsafeBytes { Data($0) },rate:8000)
                try sound.write(to:dir.appendingPathComponent("RECORD/000\(index+1)-2026010\(i)123\(index)00.wav"))
            }
        }
    }
    func close() {
        if root.lastPathComponent.hasPrefix("HiVoiceTools-"),
           root.deletingLastPathComponent().standardizedFileURL == FileManager.default.temporaryDirectory.standardizedFileURL {
            try? FileManager.default.removeItem(at:root)
        }
    }
}
