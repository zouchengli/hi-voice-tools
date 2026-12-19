import Foundation

enum Languages {
    static let codes = ["en", "zh-Hans", "zh-Hant", "ja", "ko"]
    static let names = ["en":"English", "zh-Hans":"简体中文", "zh-Hant":"繁體中文",
                        "ja":"日本語", "ko":"한국어"]

    static func resolve(_ override: String?, preferences: [String]) -> String {
        if let override, codes.contains(override) { return override }
        return Bundle.preferredLocalizations(from: codes, forPreferences: preferences).first ?? "en"
    }

    static let system = resolve(nil, preferences: Locale.preferredLanguages)
    static var current: String {
        let code = UserDefaults.standard.string(forKey:"uiLanguage") ?? ""
        return codes.contains(code) ? code : system
    }

    static let tables: [String:[String:String]] = {
        #if TESTING
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources")
        #else
        let root = Bundle.main.resourceURL!
        #endif
        var result: [String:[String:String]] = [:]
        for code in codes {
            let url = root.appendingPathComponent(code + ".lproj/Localizable.strings")
            if let data = try? Data(contentsOf: url),
               let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String:String] {
                result[code] = dict
            }
        }
        return result
    }()

    static let token = try! NSRegularExpression(pattern: #"\{([0-9]+)\}"#)
    static func format(_ key: String, _ args: [Any], language: String) -> String {
        let template = tables[language]?[key] ?? tables["en"]?[key] ?? key
        if args.isEmpty { return template }
        // Replace original tokens only. A preset name may itself contain "{0}" or "%@".
        let string = NSMutableString(string:template)
        for match in token.matches(in:template,range:NSRange(location:0,length:string.length)).reversed() {
            if let n = Int(string.substring(with:match.range(at:1))), args.indices.contains(n) {
                string.replaceCharacters(in:match.range,with:String(describing:args[n]))
            }
        }
        return string as String
    }
}

func tr(_ key: String, _ args: Any...) -> String {
    Languages.format(key, args, language:Languages.current)
}
