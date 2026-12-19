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
            let lines = i == 1 ? Self.sample : Self.sample.replacingOccurrences(of:"DIVIDE:300",with:"DIVIDE:15")
            let data = Data((lines.replacingOccurrences(of:"\n",with:"\r\n") + "\r\n").utf8)
            try data.write(to:dir.appendingPathComponent("SET.txt"))
            try Data("placeholder".utf8).write(to:dir.appendingPathComponent("SET.bin"))
        }
    }
    func close() {
        if root.lastPathComponent.hasPrefix("HiVoiceTools-"),
           root.deletingLastPathComponent().standardizedFileURL == FileManager.default.temporaryDirectory.standardizedFileURL {
            try? FileManager.default.removeItem(at:root)
        }
    }
}
