import Foundation
import AVFAudio

func testNewFeatures() throws {
    let demo = try Practice()
    defer { demo.close() }
    let store = demo.store
    let badge = store.scan().badges[0]
    let serial = Data(badge.serial.utf8)
    try test(badge.tag == digest(serial).prefix(6).uppercased() && badge.maskedSerial != badge.serial, "SN 与六位短码分别展示")
    try test(badge.suggestedVolume.utf8.count == 11 && badge.suggestedVolume.hasPrefix("HV-" + badge.tag), "便于识别的短卷名")
    let sample = "http://demo.invalid:8766/long-key?token=never-show"
    try test(present("URL",sample) == "http://demo.invalid:8766/••••", "保留协议、域名和端口，隐藏路径与查询")
    try test(!present("URL","http://admin:never-show@demo.invalid/test").contains("never-show"), "不展示 URL 内用户信息")
    try test(Difference("URL",sample,sample+"2").after == tr("value.hidden"),"同主机不同路径不能误报未变更")
    let draft = ["URL":sample,"GAIN":"7","SSID1":"Demo","PASSWORD1":"demo-only","DIVIDE":"17"]
    let distinct = Set(QuickSetup.allCases.map(\.values))
    try test(distinct.count == 4, "四组快速配置")
    for preset in QuickSetup.allCases {
        let new = preset.applying(to:draft)
        let settings = try Settings(badge.config.modified(new))
        try test(preset.values.count == 4 && new["URL"] == sample && new["GAIN"] == "7" &&
                 new["PASSWORD1"] == "demo-only" && new["SSID1"] == "Demo" &&
                 preset.values.allSatisfy { settings.values[$0.key] == $0.value }, "快速配置仅合并四项 \(preset.rawValue)")
    }
    try testMicGroups(badge)
    let records = try store.recordings(badge)
    try test(records.count == 3 && records.allSatisfy(\.fromName), "模拟盘可列出三段带录音时间的测试音")
    let smallFirst = RecordingFile.Order.size.sorted(records,descending:false)
    let recent = RecordingFile.Order.time.sorted(records,descending:true)
    let byName = RecordingFile.Order.name.sorted(records,descending:false)
    try test(smallFirst.map(\.bytes) == [32044,48044,80044] && recent.first?.name.hasPrefix("0003") == true &&
             byName.first?.name.hasPrefix("0001") == true, "日期、大小和文件名排序")
    let f = RecordingFile.formatter("yyyyMMddHHmmss")
    try test(RecordingFile.start("0032-20240229235959.WAV",using:f) != nil &&
             RecordingFile.start("0032-20250229235959.WAV",using:f) == nil, "严格识别日历日期与闰日")
    let dir = badge.root.appendingPathComponent("RECORD")
    let file = dir.appendingPathComponent(smallFirst[0].name)
    let bytes = try store.audio(smallFirst[0],on:badge)
    let player = try AVAudioPlayer(data:bytes)
    try test(player.duration == 2 && player.numberOfChannels == 1,"播放前可打开演练音频")
    try test(try Data(contentsOf:file) == bytes,"读取 PCM 保留原录音")
    try bytes.write(to:dir.appendingPathComponent("unknown.WAV"))
    try bytes.write(to:dir.appendingPathComponent("._fake.wav"))
    try bytes.write(to:dir.appendingPathComponent("other.txt"))
    let fm = FileManager.default
    try fm.createSymbolicLink(at:dir.appendingPathComponent("linked.wav"),withDestinationURL:file)
    let more = try store.recordings(badge)
    try test(more.count == 4 && more.first(where: { $0.name=="unknown.WAV" })?.fromName == false,"时间回退有标识，忽略隐藏文件、链接及非录音")
    try (bytes + Data([1])).write(to:file)
    try rejected("列表生成后录音改变，拒绝播放") { _ = try store.audio(smallFirst[0],on:badge) }
    let original = try store.recordings(badge).first { $0.name == file.lastPathComponent }!
    try fm.removeItem(at:file)
    try fm.createSymbolicLink(at:file,withDestinationURL:badge.configURL)
    try rejected("拦截试听前替换的链接") { _ = try store.audio(original,on:badge) }
    try store.backup(badge)
    let backup = store.vault.backups(badge)[0]
    try store.renameVolume(badge)
    let renamed = store.scan().badges.first { $0.identity == badge.identity }!
    try test(renamed.volumeName == badge.suggestedVolume && renamed.serial == badge.serial &&
             renamed.config.contents == badge.config.contents && renamed.id != badge.id,"模拟盘改名保持 SN 和配置")
    let restored = try store.vault.recovery(backup,for:renamed)
    try test(!restored.changed && store.vault.backups(renamed).count == 1, "改名后仍识别原备份")
    try rejected("磁盘已改名，旧路径失效") { _ = try store.recordings(badge) }
    try rejected("已使用建议卷名时禁止重复改名") { try store.renameVolume(renamed) }
    var wave = Data("RIFF".utf8)
    func push(_ x:Int, _ n:Int=2) { for j in 0..<n { wave.append(UInt8(truncatingIfNeeded:x >> (8*j))) } }
    push(78,4); wave.append(contentsOf:"WAVEfmt ".utf8); push(50,4)
    push(2); push(1); push(16000,4); push(32000,4); push(8); push(4); push(32); push(4); push(7)
    push(256); wave.append(Data(repeating:0,count:26)); wave.append(contentsOf:"data".utf8)
    push(8,4); push(0,1); push(16); push(110); push(100); push(0x1f,1)
    let decoded = try BadgeWave.playable(wave)
    try test(decoded.suffix(8) == Data([100,0,110,0,126,0,110,0]),"MS ADPCM 预测与有符号半字节解码")
    try rejected("截断的 ADPCM") { _ = try BadgeWave.playable(wave.dropLast()) }
    wave[78] = 7
    try rejected("无效的 ADPCM 预测器") { _ = try BadgeWave.playable(wave) }
}

func testMicGroups(_ badge:Badge) throws {
    let groups = MicTrial.allCases
    try test(groups.map(\.rawValue) == ["A","B","C","D","E","F"] &&
             groups.map(\.numbers) == ["3 / 1 / 0","2 / 1 / 0","4 / 1 / 0","3 / 0 / 0","3 / 2 / 0","3 / 1 / 1"],
             "收音组字母和三项数值固定")
    let baseline = MicTrial.reference.values
    let kept = ["LED":"12","URL":"https://trial.invalid/test","SSID1":"Trial","PASSWORD1":"example-only"]
    let base = QuickSetup.order.applying(to:kept)
    let raw = badge.config.values
    try test(MicTrial.shared([raw]) == .reference && MicTrial.shared([]) == nil &&
             MicTrial.shared([raw,MicTrial.gain4.values]) == nil,"仅同组设备显示已存的收音组")
    try test(!MicTrial.supported([raw,raw.filter { $0.key != "AGC" }]) && MicTrial.supported([raw]),
             "缺少固件字段时不允许套用收音组")
    try test(!MicTrial.consistentRecording([raw],draft:[:]) && MicTrial.consistentRecording([raw],draft:base) &&
             !MicTrial.consistentRecording([raw],draft:QuickSetup.offline.applying(to:base)),
             "检查生效草稿的采样率、格式、分段和上传频率")
    for preset in groups {
        let patch = preset.applying(to:base)
        let changed = preset.values.filter { $0.value != baseline[$0.key] }
        try test(Set(preset.values.keys) == Set(MicTrial.fields) &&
                 changed.count == (preset == .reference ? 0 : 1) &&
                 groups.allSatisfy { preset.applying(to:$0.applying(to:base)) == patch } &&
                 QuickSetup.order.applying(to:preset.applying(to:kept)) == patch,
                 "任意切组无残留，与点餐联调互不覆盖 \(preset.rawValue)")
        let updated = try Settings(badge.config.modified(preset.values))
        try test(updated.values == preset.applying(to:raw) &&
                 MicTrial.shared([updated.values]) == preset && preset.matches(updated.values) &&
                 (try Change(badge,patch:preset.values)).differences.count == changed.count,
                 "收音组预览和原文回读一致 \(preset.rawValue)")
    }
}
