import Foundation

func testLanguages() throws {
    let preferences = ["zh-CN":"zh-Hans","zh-TW":"zh-Hant","zh-HK":"zh-Hant","ja-JP":"ja","ko-KR":"ko","fr-FR":"en"]
    for (pref,code) in preferences {
        try test(Languages.resolve("system",preferences:[pref]) == code, "System locale \(pref) → \(code)")
    }
    let en = Languages.tables["en"] ?? [:]
    try test(en.count > 180, "English catalog")
    func tokens(_ value: String) -> [String] {
        let ns = value as NSString
        return Languages.token.matches(in:value, range:NSRange(location:0,length:ns.length)).map {
            ns.substring(with:$0.range)
        }.sorted()
    }
    for code in Languages.codes {
        try test(Languages.resolve(code,preferences:["de-DE"]) == code, "Explicit language \(code)")
        let localized = Languages.tables[code] ?? [:]
        try test(Set(en.keys) == Set(localized.keys), "Complete \(code) catalog")
        for (key,base) in en {
            let s = localized[key] ?? ""
            guard tokens(base) == tokens(s), !s.isEmpty || (key == "unit.level" && code == "en")
                else { throw Issue("Check \(code) / \(key)") }
        }
        let name = "🎙 {0} %@"
        try test(Languages.format("preset.removeQuestion",[name],language:code).contains(name),
                 "Keep user text literal in \(code)")
        let message = Languages.format("error.range",["GAIN",1,7],language:code)
        try test(["GAIN","1","7"].allSatisfy { message.contains($0) }, "Substitutions in \(code)")
        let usage = URL(fileURLWithPath:"Resources/\(code).lproj/InfoPlist.strings")
        let info = try PropertyListSerialization.propertyList(from: Data(contentsOf:usage),format:nil) as? [String:String]
        try test(info?["NSRemovableVolumesUsageDescription"]?.contains("SET.txt") == true, "USB disclosure in \(code)")
    }
    let swift = try FileManager.default.subpathsOfDirectory(atPath:"Sources").filter { $0.hasSuffix(".swift") }
    let pattern = try NSRegularExpression(pattern:#"\btr\("([^"]+)""#)
    for file in swift {
        let content = try String(contentsOfFile:"Sources/" + file,encoding:.utf8) as NSString
        for match in pattern.matches(in:content as String,range:NSRange(location:0,length:content.length)) {
            let key = content.substring(with:match.range(at:1))
            if en[key] == nil { throw Issue("Missing translation: \(file), \(key)") }
        }
    }
}
