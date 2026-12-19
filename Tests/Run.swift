import Foundation

func test(_ check:@autoclosure () throws -> Bool, _ name:String) throws {
    guard try check() else { throw Issue("失败 \(name)") }
    print("✓ \(name)")
}
func rejected(_ name:String, _ action: () throws -> Void) throws {
    do { try action() } catch { print("✓ \(name)"); return }
    throw Issue("未拒绝 \(name)")
}

@main struct Run {
    static func main() {
        do { try run() } catch { print(error.localizedDescription); exit(1) }
    }
    static func run() throws {
        try testLanguages()
        if CommandLine.arguments.contains("--inspect") {
            let store = DiskStore(), scan = store.scan()
            print("真机只读扫描：匹配 \(scan.badges.count)，跳过 \(scan.warnings.count)")
            for warning in scan.warnings { print(warning.split(separator:"·").last ?? "未知") }
            for badge in scan.badges {
                _ = try badge.config.modified(localPreset)
                try test(try store.checked(badge).config.contents == badge.config.contents,"真机只读解析、内存预览，复核配置未改变")
            }
        }
        let demo = try Practice()
        defer { demo.close() }
        let store = demo.store, vault = store.vault
        let s = store.scan()
        try test(s.badges.count == 2 && s.warnings.isEmpty,"两个模拟盘")
        let a = s.badges[0], b = s.badges[1]
        let orig = a.config.contents
        let next = try a.config.modified(["DIVIDE":"1"])
        let expect = String(decoding:orig,as:UTF8.self).replacingOccurrences(of:"DIVIDE:300",with:"DIVIDE:1")
        try test(next == Data(expect.utf8),"CRLF、说明、未选项和未知字段原样保留")
        let marker = Data([239,187,191])
        let cfg = try Settings(marker+Data(Practice.sample.utf8))
        try test(try cfg.modified(["GAIN":"3"]) == cfg.contents,"UTF-8 BOM、LF、无结尾换行")
        for patch in [["DIVIDE":"0"],["TYPE":"4"],["WIFI":"x"],["SSID1":"alone"],["URL":"http://localhost/"],["URL":"https://a.invalid\nLED:1"],["PASSWORD2":"123","SSID2":"test"]] {
            try rejected("拦截非法参数 \(patch.keys.sorted()[0])") { _ = try a.config.modified(patch) }
        }
        try rejected("拒绝重复字段") { _ = try Settings(orig+Data("DIVIDE:1(1-999)".utf8)) }
        try rejected("拒绝不兼容定义") { _ = try Settings(Data(Practice.sample.replacingOccurrences(of:"1-999",with:"1-35").utf8)) }
        let wifi = ["SSID1":"DemoNew","PASSWORD1":"never-show-123","URL":"https://test.invalid/upload?key=demo-sentinel-987"]
        let changes = localPreset.merging(wifi,uniquingKeysWith:{ _, b in b })
        try vault.saveProfile("测试",changes:changes)
        let saved = try vault.profiles()
        try test(saved.count == 1 && saved.first?.changes == changes,"模板保存和读取")
        let plans = try s.badges.map { try Change($0,patch:changes) }
        try test(plans.flatMap(\.differences).allSatisfy { !$0.before.contains("demo-only") && !$0.after.contains("demo-sentinel-987") && !$0.after.contains("never-show") },"预览隐藏敏感值")
        try test(try Data(contentsOf:a.configURL) == orig,"预览无写入")
        for plan in plans { try store.apply(plan) }
        let after = store.scan().badges
        try test(after.count == 2 && after.map(\.config.contents) == plans.map(\.updated),"批量写入后逐台回读")
        try test(try Data(contentsOf:a.root.appendingPathComponent("SET.bin")) == Data("placeholder".utf8),"SET.bin 未改变")
        try rejected("过期计划不可重放") { try store.apply(plans[0]) }
        try store.apply(Change(after[0],patch:changes))
        let backs = vault.backups(after[0])
        try test(backs.count == 1 && vault.backups(after[1]).count == 1,"自动备份且未变更不写入")
        let data = try Data(contentsOf:backs[0])
        try test(data.range(of:Data("demo-only".utf8)) == nil,"备份无明文密码")
        try rejected("禁止跨设备恢复") { _ = try vault.recovery(backs[0],for:after[1]) }
        try store.apply(vault.recovery(backs[0],for:after[0]))
        try test(try Data(contentsOf:a.configURL) == orig && vault.backups(a).count == 2,"原样恢复及恢复前备份")
        try (data+Data([1])).write(to:backs[0])
        try rejected("备份损坏时拒绝恢复") { _ = try vault.recovery(backs[0],for:a) }
        try vault.delete(saved[0])
        try test(try vault.profiles().isEmpty,"删除已保存模板")
        let sn = a.root.appendingPathComponent("SN.txt")
        try Data(contentsOf:b.root.appendingPathComponent("SN.txt")).write(to:sn)
        try rejected("检测同名盘换机") { try store.apply(plans[0]) }
        try test(store.scan().badges.isEmpty,"排除重复设备号")
        try FileManager.default.removeItem(at:a.configURL)
        try FileManager.default.createSymbolicLink(at:a.configURL,withDestinationURL:b.configURL)
        try test(store.scan().badges.count == 1,"忽略指向其他磁盘的符号链接")
    }
}
