import Foundation
import CryptoKit

struct Issue: LocalizedError {
    let message: String
    init(_ s: String) { message = s }
    var errorDescription: String? { message }
}

func digest(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

struct Parameter: Identifiable {
    let id: String
    let title: String
    let range: ClosedRange<Int>
    var choices: [String] = []
    var unit = ""
    func display(_ value: String) -> String {
        guard let i = Int(value), range.contains(i) else { return tr("value.unknown") }
        if !choices.isEmpty { return choices[i - range.lowerBound] }
        if id == "RECORDING_TRANSFER" { return i == 0 ? tr("value.off") : i == 1 ? tr("upload.single") : tr("upload.batch", i) }
        if id == "LED" && i == 0 { return tr("led.zero") }
        return "\(i)\(unit)"
    }
}

var parameters: [Parameter] { [
    Parameter(id:"DIVIDE", title:tr("field.duration"), range:1...999, unit:tr("unit.minutes")),
    Parameter(id:"TYPE", title:tr("field.format"), range:0...3, choices:["WAV PCM","WAV ADPCM","MP3","OPS"]),
    Parameter(id:"SAMPLE_RATE", title:tr("field.rate"), range:0...1, choices:["8 kHz","16 kHz"]),
    Parameter(id:"GAIN", title:tr("field.gain"), range:1...7, unit:tr("unit.level")),
    Parameter(id:"DENOISE", title:tr("field.denoise"), range:0...3, choices:[tr("value.off"),tr("level.one"),tr("level.two"),tr("level.three")]),
    Parameter(id:"AGC", title:tr("field.agc"), range:0...3, choices:["0","1","2","3"]),
    Parameter(id:"LED", title:tr("field.led"), range:0...60, unit:tr("unit.seconds")),
    Parameter(id:"RECORDING_TRANSFER", title:tr("field.autoUpload"), range:0...60)
] }
var parameterMap: [String:Parameter] { Dictionary(uniqueKeysWithValues: parameters.map { ($0.id, $0) }) }
let networks = (1...3).flatMap { ["SSID\($0)", "PASSWORD\($0)"] } + ["URL"]
let keyOrder = parameters.map(\.id) + networks
let localPreset = ["DIVIDE":"1", "TYPE":"0", "SAMPLE_RATE":"1", "RECORDING_TRANSFER":"0"]
typealias Patch = [String:String]

/// An SSID read from the device is a display value, never an edit by itself.
struct WiFiSlot {
    // Only the slot key and source are tracked by the reveal control, never a secret.
    enum PasswordTarget: Equatable {
        case saved(key:String)
        case draft(key:String)
    }

    let nameKey: String
    let passwordKey: String
    let savedName: String?
    let mixed: Bool
    let hasPassword: Bool
    private let savedPassword: String?
    let status: String

    init(_ index:Int, configurations:[Patch]) {
        let key = "SSID\(index)", password = "PASSWORD\(index)"
        nameKey = key
        passwordKey = password
        // An SSID is a byte sequence. Distinguish even visually equivalent names.
        let names = configurations.map { $0[key] }
        let distinct = Set(names.map { $0.map { Data($0.utf8) } })
        mixed = distinct.count > 1
        let common = mixed ? nil : (names.first ?? nil)
        savedName = common?.isEmpty == false ? common : nil
        hasPassword = savedName != nil && configurations.allSatisfy { $0[password]?.isEmpty == false }
        savedPassword = configurations.count == 1 && hasPassword ? configurations[0][password] : nil
        if configurations.isEmpty { status = "—" }
        else if mixed { status = tr("value.mixed") }
        else if common == nil { status = tr("value.missing") }
        else { status = savedName == nil ? tr("value.unset") : tr("network.saved") }
    }

    func displayedName(_ draft:Patch) -> String {
        if let value = draft[nameKey] { return value }
        // Never associate a pending password with another badge after a selection change.
        return draft[passwordKey] == nil ? savedName ?? "" : ""
    }

    func nameBeforeEdit(_ draft:Patch) -> String? {
        // Password edits pair the original SSID with the new password for writing.
        // Only show a comparison when the network name actually changes.
        guard let proposed = draft[nameKey] else { return nil }
        if mixed { return status }
        guard let savedName, !savedName.utf8.elementsEqual(proposed.utf8) else { return nil }
        return savedName
    }

    func passwordTarget(_ draft:Patch) -> PasswordTarget? {
        if let replacement = draft[passwordKey] {
            return replacement.isEmpty ? nil : .draft(key:passwordKey)
        }
        // A new SSID cannot inherit an old network's password, even for display.
        guard draft[nameKey] == nil, savedPassword != nil else { return nil }
        return .saved(key:passwordKey)
    }

    func revealedPassword(_ target:PasswordTarget?, draft:Patch) -> String? {
        guard let target, target == passwordTarget(draft) else { return nil }
        switch target {
        case .saved: return savedPassword
        case .draft: return draft[passwordKey]
        }
    }

    func editName(_ value:String, in draft:inout Patch) {
        let unchanged = savedName?.utf8.elementsEqual(value.utf8) == true
        draft[nameKey] = value.isEmpty || (unchanged && draft[passwordKey] == nil) ? nil : value
    }

    func editPassword(_ value:String, in draft:inout Patch) {
        // A deliberate password edit targets only the name visible when the edit starts.
        let name = displayedName(draft)
        draft[passwordKey] = value.isEmpty ? nil : value
        editName(name,in:&draft)
    }

    func reset(_ draft:inout Patch) {
        draft[nameKey] = nil
        draft[passwordKey] = nil
    }
}

enum QuickSetup: String, CaseIterable {
    case trial, order, shift, offline
    var title: String {
        switch self {
        case .trial: return tr("preset.local")
        case .order: return tr("quick.order")
        case .shift: return tr("quick.shift")
        case .offline: return tr("quick.offline")
        }
    }
    var values: Patch {
        let minutes: String, files: String
        switch self {
        case .trial: return localPreset
        case .order: (minutes,files) = ("1","1")
        case .shift: (minutes,files) = ("2","2")
        case .offline: (minutes,files) = ("10","0")
        }
        return ["DIVIDE":minutes,"TYPE":"0","SAMPLE_RATE":"1","RECORDING_TRANSFER":files]
    }
    func applying(to draft:Patch) -> Patch { draft.merging(values) { _, value in value } }
}

/// A–F keep a stable meaning across trials. The numbers are firmware
/// settings. Actual gain and noise reduction depend on the microphone.
enum MicTrial: String, CaseIterable {
    case reference = "A", gain2 = "B", gain4 = "C", rawNoise = "D", noise2 = "E", agc1 = "F"

    static let fields = ["GAIN", "DENOISE", "AGC"]
    var values: Patch {
        // Always set the full triple, including when moving e.g. from C to F.
        var p = ["GAIN":"3", "DENOISE":"1", "AGC":"0"]
        switch self {
        case .reference: break
        case .gain2: p["GAIN"] = "2"
        case .gain4: p["GAIN"] = "4"
        case .rawNoise: p["DENOISE"] = "0"
        case .noise2: p["DENOISE"] = "2"
        case .agc1: p["AGC"] = "1"
        }
        return p
    }
    var name:String {
        switch self {
        case .reference: return tr("mic.baseline")
        case .gain2, .gain4: return tr("mic.gain",values["GAIN"]!)
        case .rawNoise, .noise2: return tr("mic.noise",values["DENOISE"]!)
        case .agc1: return "AGC 1"
        }
    }
    var title:String { rawValue + " · " + name }
    var numbers:String { Self.fields.compactMap { values[$0] }.joined(separator:" / ") }
    func applying(to draft:Patch) -> Patch { draft.merging(values) { _,value in value } }
    func matches(_ settings:Patch) -> Bool { values.allSatisfy { settings[$0.key] == $0.value } }
    static func shared(_ devices:[Patch]) -> MicTrial? {
        guard !devices.isEmpty else { return nil }
        return allCases.first { item in devices.allSatisfy(item.matches) }
    }
    static func supported(_ devices:[Patch]) -> Bool {
        devices.allSatisfy { config in fields.allSatisfy { config[$0] != nil } }
    }
    static func consistentRecording(_ devices:[Patch], draft:Patch) -> Bool {
        devices.allSatisfy { device in
            QuickSetup.order.values.allSatisfy { (draft[$0.key] ?? device[$0.key]) == $0.value }
        }
    }
}

/// A mixed selection has no single address to reveal, copy or edit in place.
/// Keep the device byte sequence for comparison and copying, including escapes.
struct UploadAddress {
    let saved:String
    let mixed:Bool

    init(_ values:[String]) {
        let first = values.first ?? ""
        mixed = values.dropFirst().contains { !$0.utf8.elementsEqual(first.utf8) }
        saved = mixed ? "" : first
    }

    func current(_ replacement:String) -> String {
        replacement.isEmpty ? saved : replacement
    }

    func draftValue(_ input:String) -> String {
        input.utf8.elementsEqual(saved.utf8) ? "" : input
    }
}

func maskedEndpoint(_ v:String) -> String {
    guard let u = URLComponents(string:v), let scheme = u.scheme,
          ["http","https"].contains(scheme.lowercased()), let host = u.host, !host.isEmpty else {
        return tr("value.set")
    }
    let port = u.port.map { ":\($0)" } ?? ""
    let suffix = u.path.isEmpty && u.query == nil && u.fragment == nil ? "" : "/••••"
    return "\(scheme)://\(host)\(port)\(suffix)"
}

func fieldName(_ key: String) -> String {
    if let p = parameterMap[key] { return p.title }
    if key == "URL" { return tr("field.url") }
    return "Wi-Fi \(key.suffix(1)) " + (key.hasPrefix("SSID") ? tr("field.ssid") : tr("field.password"))
}

func present(_ key: String, _ raw: String?) -> String {
    guard let v = raw else { return tr("value.missing") }
    if let p = parameterMap[key] { return p.display(v) }
    if v.isEmpty { return tr("value.unset") }
    if key == "URL" { return maskedEndpoint(v) }
    if key.hasPrefix("SSID") { return v }
    return "••••••"
}

func validatePatch(_ changes: Patch) throws {
    guard !changes.isEmpty else { throw Issue(tr("error.empty")) }
    for (k,v) in changes {
        guard !v.unicodeScalars.contains(where: { CharacterSet.controlCharacters.union(.newlines).contains($0) }) else {
            throw Issue(tr("error.control"))
        }
        if let f = parameterMap[k] {
            guard let n = Int(v), String(n) == v, f.range.contains(n) else {
                throw Issue(tr("error.range", f.title, f.range.lowerBound, f.range.upperBound))
            }
        } else if k == "URL" {
            guard v.utf8.count <= 512, !v.contains(" "), let u = URLComponents(string:v),
                  ["http","https"].contains(u.scheme?.lowercased() ?? ""), let host = u.host?.lowercased(),
                  !host.isEmpty, !["localhost","0.0.0.0","::1","::","[::1]","[::]"].contains(host),
                  !host.hasPrefix("127."), u.user == nil, u.password == nil, u.fragment == nil,
                  (1...65535).contains(u.port ?? 80), u.url != nil
            else { throw Issue(tr("error.url")) }
        } else if !networks.contains(k) {
            throw Issue(tr("error.unsupported"))
        }
    }
    for i in 1...3 {
        let s = changes["SSID\(i)"], p = changes["PASSWORD\(i)"]
        if s == nil && p == nil { continue }
        guard let name = s, let pass = p, !name.trimmingCharacters(in:.whitespaces).isEmpty,
              name.utf8.count <= 32, (8...63).contains(pass.utf8.count) else {
            throw Issue(tr("error.wifi", i))
        }
    }
}

// Use the original rows as the source of truth. Keep unedited fields, order,
// numeric hints, UTF-8 BOM and line endings byte-for-byte on compatible disks.
struct Settings {
    let contents: Data
    let values: Patch
    private let rows: [String]
    private let newline: String
    private let bom: Data
    private let indices: [String:Int]
    private let suffixes: Patch

    init(_ data: Data) throws {
        let marker = Data([0xef, 0xbb, 0xbf])
        bom = data.starts(with: marker) ? marker : Data()
        guard (10...65536).contains(data.count),
              let text = String(data:data.dropFirst(bom.count),encoding:.utf8),
              !text.contains("\0") else { throw Issue(tr("error.encoding")) }
        contents = data
        let sep = text.contains("\r\n") ? "\r\n" : "\n"
        newline = sep
        let lines = text.components(separatedBy:sep)
        guard !lines.contains(where: { $0.contains("\r") || $0.contains("\n") }) else {
            throw Issue(tr("error.newline"))
        }
        rows = lines
        var map = Patch(), locations = [String:Int](), tails = Patch()
        for (i, row) in lines.enumerated() {
            guard let colon = row.firstIndex(of:":") else { continue }
            let key = String(row[..<colon])
            guard keyOrder.contains(key) else { continue }
            guard locations[key] == nil else { throw Issue(tr("error.duplicate", key)) }
            locations[key] = i
            var value = String(row[row.index(after:colon)...])
            if let f = parameterMap[key] {
                if let start = value.firstIndex(of:"(") {
                    tails[key] = String(value[start...])
                    value = String(value[..<start])
                }
                guard let n = Int(value), f.range.contains(n) else { throw Issue(tr("error.format", f.title)) }
            }
            map[key] = value
        }
        for key in ["SSID1","PASSWORD1","URL","DIVIDE","TYPE","SAMPLE_RATE","RECORDING_TRANSFER"] {
            guard map[key] != nil else { throw Issue(tr("error.required", key)) }
        }
        guard tails["DIVIDE"] == "(1-999)", tails["RECORDING_TRANSFER"] == "(0-60)",
              tails["SAMPLE_RATE"] == "(0:8000 1:16000)",
              ["(0:WAV PCM 1:WAV ADPCM 2:MP3 3:OPS)", "(0:WAV PCM 1:WAV ADPCM 2:MP3)"].contains(tails["TYPE"] ?? "")
        else { throw Issue(tr("error.schema")) }
        values = map
        indices = locations
        suffixes = tails
    }

    func modified(_ patch: Patch) throws -> Data {
        try validatePatch(patch)
        var lines = rows
        for (key, value) in patch {
            guard let i = indices[key] else { throw Issue(tr("error.noField", fieldName(key))) }
            if key == "TYPE" && value == "3" && !(suffixes[key]?.contains("3:OPS") ?? false) {
                throw Issue(tr("error.ops"))
            }
            lines[i] = key + ":" + value + (suffixes[key] ?? "")
        }
        let data = bom + Data(lines.joined(separator:newline).utf8)
        guard try Settings(data).values == values.merging(patch, uniquingKeysWith:{ _, b in b }) else {
            throw Issue(tr("error.verify"))
        }
        return data
    }
}

struct Difference: Identifiable {
    let id: String
    let title: String
    let before: String
    let after: String
    init(_ key: String, _ old: String?, _ new: String?) {
        id = key
        title = fieldName(key)
        before = present(key,old)
        let value = present(key,new)
        after = (old != new && (value == before || key.hasPrefix("PASSWORD"))) ? tr("value.hidden") : value
    }
}
