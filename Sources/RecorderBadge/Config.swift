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

func fieldName(_ key: String) -> String {
    if let p = parameterMap[key] { return p.title }
    if key == "URL" { return tr("field.url") }
    return "Wi-Fi \(key.suffix(1)) " + (key.hasPrefix("SSID") ? tr("field.ssid") : tr("field.password"))
}

func present(_ key: String, _ raw: String?) -> String {
    guard let v = raw else { return tr("value.missing") }
    if let p = parameterMap[key] { return p.display(v) }
    if v.isEmpty { return tr("value.unset") }
    if key == "URL" { return URLComponents(string:v)?.host ?? tr("value.set") }
    if key.hasPrefix("SSID") { return tr("value.set") }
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
