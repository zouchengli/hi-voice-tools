import Foundation
import CryptoKit
import Darwin

private let fm = FileManager.default
private let maxSize = 65536
private func metadata(_ url: URL) throws -> stat {
    var s = stat()
    guard lstat(url.path, &s) == 0 else { throw Issue(tr("error.access")) }
    return s
}

private func readRegular(_ url: URL, limit: Int = maxSize) throws -> Data {
    let fd = Darwin.open(url.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
    guard fd >= 0 else { throw Issue(tr("error.read", url.lastPathComponent)) }
    defer { Darwin.close(fd) }
    var st = stat()
    guard fstat(fd, &st) == 0, st.st_mode & S_IFMT == S_IFREG, st.st_nlink == 1,
          st.st_size > 0, st.st_size <= limit else { throw Issue(tr("error.unsafe")) }
    var bytes = [UInt8](repeating:0, count:Int(st.st_size))
    let count = bytes.withUnsafeMutableBytes { Darwin.read(fd, $0.baseAddress!, $0.count) }
    guard count == bytes.count else { throw Issue(tr("error.shortRead")) }
    return Data(bytes)
}

struct Badge: Identifiable {
    let root: URL
    let identity: String
    let serial: String
    let volumeName: String
    let freeBytes: Int64?
    let volumeID: dev_t
    let config: Settings
    let capacity: Int64
    let readOnly: Bool
    let demo: Bool
    var id: String { root.path + "|" + identity + "|" + String(volumeID) }
    var tag: String { String(identity.prefix(6)).uppercased() }
    // Fits an 11-byte FAT label. Only the full SN digest is used for matching.
    var suggestedVolume: String { "HV-" + identity.prefix(8).uppercased() }
    var maskedSerial: String { serial.count > 4 ? "••••" + String(serial.suffix(4)) : "••••" }
    var label: String { (demo ? tr("demo.badge") : tr("device.badge")) + tag }
    var configURL: URL { root.appendingPathComponent("SET.txt") }
}

struct Scan {
    var badges = [Badge]()
    var warnings = [String]()
}

struct Change: Identifiable {
    let badge: Badge
    let updated: Data
    let restore: Bool
    let differences: [Difference]
    var id: String { badge.id }
    var changed: Bool { badge.config.contents != updated }
    init(_ badge: Badge, patch:Patch? = nil, backup:Data? = nil) throws {
        guard !badge.readOnly else { throw Issue(tr("error.readOnly", badge.label)) }
        self.badge = badge
        restore = backup != nil
        if let data = backup { updated = data }
        else { updated = try badge.config.modified(patch ?? [:]) }
        let before = badge.config.values, after = try Settings(updated).values
        differences = keyOrder.compactMap { k in
            let original = before[k].map { Data($0.utf8) }
            let replacement = after[k].map { Data($0.utf8) }
            return original != replacement ? Difference(k, before[k], after[k]) : nil
        }
    }
}

// Backups and optional saved profiles use authenticated encryption and a
// per-user local key. Data never leaves this Mac. No device identifiers in names.
struct LocalVault {
    let root: URL
    static var standard: LocalVault {
        let base = fm.urls(for:.applicationSupportDirectory, in:.userDomainMask)[0]
        // Keep the prototype's encrypted backups readable in place.
        let legacy = base.appendingPathComponent("BadgeDesk")
        let current = base.appendingPathComponent("HiVoiceTools")
        if !fm.fileExists(atPath:current.path),
           fm.fileExists(atPath:legacy.appendingPathComponent("local.key").path) {
            return LocalVault(root:legacy)
        }
        return LocalVault(root:current)
    }
    private func folder(_ url: URL) throws {
        try fm.createDirectory(at:url,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        let st = try metadata(url)
        guard st.st_mode & S_IFMT == S_IFDIR, st.st_uid == getuid(), st.st_mode & 0o077 == 0 else {
            throw Issue(tr("error.permissions"))
        }
    }
    private func writeNew(_ bytes: Data, _ path: URL) throws {
        let fd = Darwin.open(path.path, O_CREAT | O_WRONLY | O_EXCL | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { throw Issue(tr("error.store")) }
        defer { Darwin.close(fd) }
        let written = bytes.withUnsafeBytes { Darwin.write(fd,$0.baseAddress!, $0.count) }
        guard written == bytes.count, fsync(fd) == 0 else {
            unlink(path.path)
            throw Issue(tr("error.space"))
        }
    }
    private func key(create: Bool) throws -> SymmetricKey {
        let file = root.appendingPathComponent("local.key")
        if create {
            try folder(root)
            if !fm.fileExists(atPath:file.path) {
                let existing = try fm.contentsOfDirectory(atPath:root.path)
                guard !existing.contains(where: { $0.hasSuffix(".vault") || $0.hasSuffix(".profile") }) else {
                    throw Issue(tr("error.missingKey"))
                }
                let k = SymmetricKey(size:.bits256)
                try writeNew(k.withUnsafeBytes { Data($0) },file)
            }
        }
        let data = try readRegular(file,limit:32)
        guard data.count == 32 else { throw Issue(tr("error.partialKey")) }
        return SymmetricKey(data:data)
    }
    private func seal(_ data: Data, as url:URL) throws {
        let k = try key(create:true)
        let box = try AES.GCM.seal(data,using:k,authenticating:Data(url.lastPathComponent.utf8))
        guard let encrypted = box.combined else { throw Issue(tr("error.seal")) }
        try writeNew(encrypted,url)
        guard try open(url) == data else { throw Issue(tr("error.sealCheck")) }
    }
    private func open(_ url:URL) throws -> Data {
        guard url.deletingLastPathComponent().standardizedFileURL.path == root.standardizedFileURL.path else {
            throw Issue(tr("error.vault"))
        }
        do {
            let box = try AES.GCM.SealedBox(combined:readRegular(url,limit:maxSize+4096))
            return try AES.GCM.open(box,using:key(create:false),authenticating:Data(url.lastPathComponent.utf8))
        } catch { throw Issue(tr("error.decrypt")) }
    }
    private func list(_ ext:String) -> [URL] {
        let items = (try? fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)) ?? []
        return items.filter { $0.pathExtension == ext }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
    func backups(_ device:Badge) -> [URL] {
        list("vault").filter { $0.lastPathComponent.hasPrefix(device.identity + "-") }
    }
    func backup(_ device:Badge) throws {
        let stamp = Int64(Date().timeIntervalSince1970*1000)
        let url = root.appendingPathComponent("\(device.identity)-\(stamp)-\(UUID().uuidString).vault")
        try seal(device.config.contents,as:url)
    }
    func recovery(_ url:URL, for badge:Badge) throws -> Change {
        guard backups(badge).contains(url) else { throw Issue(tr("error.wrongBadge")) }
        return try Change(badge,backup:open(url))
    }
    func saveProfile(_ name:String, changes:Patch) throws {
        try validatePatch(changes)
        guard (1...36).contains(name.count), !name.contains("\n") else { throw Issue(tr("error.nameLength")) }
        let profile = Profile(name:name,changes:changes)
        try seal(JSONEncoder().encode(profile), as:root.appendingPathComponent(profile.id.uuidString+".profile"))
    }
    func profiles() throws -> [Profile] {
        try list("profile").map { url in
            let p = try JSONDecoder().decode(Profile.self,from:open(url))
            try validatePatch(p.changes)
            guard p.id.uuidString == url.deletingPathExtension().lastPathComponent else { throw Issue(tr("error.preset")) }
            return p
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    func delete(_ profile:Profile) throws {
        try fm.removeItem(at:root.appendingPathComponent(profile.id.uuidString+".profile"))
    }
}

struct Profile: Codable, Identifiable {
    var id = UUID()
    let name: String
    let changes: Patch
}

struct DiskStore {
    let demoBase: URL?
    let vault: LocalVault
    init(demoBase:URL? = nil, vault: LocalVault = .standard) {
        self.demoBase = demoBase
        self.vault = vault
    }
    var base: URL { demoBase ?? URL(fileURLWithPath:"/Volumes",isDirectory:true) }

    func scan() -> Scan {
        var result = Scan()
        do {
            let roots = try fm.contentsOfDirectory(at:base,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)
            for url in roots.sorted(by:{ $0.path.localizedStandardCompare($1.path) == .orderedAscending }) {
                do {
                    guard let st = try? metadata(url), st.st_mode & S_IFMT == S_IFDIR else { continue }
                    if demoBase == nil {
                        guard let props = try? url.resourceValues(forKeys:[.volumeIsLocalKey,.volumeIsInternalKey]),
                              props.volumeIsLocal == true, props.volumeIsInternal == false else { continue }
                    }
                    guard fm.fileExists(atPath:url.appendingPathComponent("SET.txt").path) else { continue }
                    result.badges.append(try device(url))
                } catch { result.warnings.append("\(url.lastPathComponent) · \(error.localizedDescription)") }
            }
        } catch { result.warnings.append(tr("error.volumes")) }
        let dup = Set(Dictionary(grouping:result.badges,by: \.identity).filter { $0.value.count>1 }.keys)
        if !dup.isEmpty {
            result.warnings.append(tr("error.duplicateID"))
            result.badges.removeAll { dup.contains($0.identity) }
        }
        return result
    }

    func device(_ url:URL) throws -> Badge {
        let rootStat = try metadata(url)
        guard url.deletingLastPathComponent().standardizedFileURL.path == base.standardizedFileURL.path,
              rootStat.st_mode & S_IFMT == S_IFDIR else { throw Issue(tr("error.path")) }
        let values = try url.resourceValues(forKeys:[.volumeIsReadOnlyKey,.volumeIsInternalKey,
                                                   .volumeIsLocalKey,.volumeTotalCapacityKey,.volumeNameKey,
                                                   .volumeAvailableCapacityKey])
        if demoBase == nil {
            let parent = try metadata(base)
            guard rootStat.st_dev != parent.st_dev, values.volumeIsInternal == false,
                  values.volumeIsLocal == true else { throw Issue(tr("error.external")) }
        }
        let record = try metadata(url.appendingPathComponent("RECORD"))
        guard record.st_mode & S_IFMT == S_IFDIR else { throw Issue(tr("error.record")) }
        let snData = try readRegular(url.appendingPathComponent("SN.txt"),limit:256)
        guard let sn = String(data:snData,encoding:.utf8)?.trimmingCharacters(in:.whitespacesAndNewlines), !sn.isEmpty else {
            throw Issue(tr("error.serial"))
        }
        let file = url.appendingPathComponent("SET.txt")
        let config = try Settings(readRegular(file))
        return Badge(root:url,identity:digest(Data(sn.utf8)),serial:sn,
                     volumeName:demoBase == nil ? values.volumeName ?? url.lastPathComponent : url.lastPathComponent,
                     freeBytes:demoBase != nil ? 7_100_000_000 : values.volumeAvailableCapacity.map(Int64.init),
                     volumeID:rootStat.st_dev,config:config,
                     capacity:demoBase != nil ? 8_000_000_000 : Int64(values.volumeTotalCapacity ?? 0),
                     readOnly:values.volumeIsReadOnly == true || !fm.isWritableFile(atPath:file.path),
                     demo:demoBase != nil)
    }

    func checked(_ expected:Badge) throws -> Badge {
        let current = try device(expected.root)
        guard current.id == expected.id, current.demo == expected.demo else { throw Issue(tr("error.replaced")) }
        guard current.config.contents == expected.config.contents else { throw Issue(tr("error.modified")) }
        return current
    }
    func backup(_ expected:Badge) throws {
        try vault.backup(checked(expected))
    }

    func renameVolume(_ expected:Badge) throws {
        let live = scan().badges
        guard live.contains(where: { $0.id == expected.id }) else { throw Issue(tr("error.rescan")) }
        let badge = try checked(expected)
        let label = badge.suggestedVolume
        let target = base.appendingPathComponent(label, isDirectory:true)
        guard !badge.readOnly, badge.volumeName == expected.volumeName, badge.volumeName != label,
              !fm.fileExists(atPath:target.path),
              !live.contains(where: { $0.id != badge.id && $0.suggestedVolume == label })
        else { throw Issue(tr("disk.unavailable")) }
        if demoBase != nil {
            try fm.moveItem(at:badge.root,to:target)
        } else {
            // Only the checked mount point. Never rename a directory under /Volumes.
            var root = badge.root
            var values = URLResourceValues()
            values.volumeName = label
            do { try root.setResourceValues(values) }
            catch { throw Issue(tr("disk.unavailable")) }
        }
        guard scan().badges.contains(where:{ $0.identity == badge.identity && $0.volumeName == label })
        else { throw Issue(tr("disk.verify")) }
    }

    func apply(_ plan:Change) throws {
        guard plan.changed else { return }
        let badge = try checked(plan.badge)
        guard !badge.readOnly else { throw Issue(tr("error.nowReadOnly")) }
        try vault.backup(badge)
        _ = try checked(badge)
        // Pin the directory while writing to avoid following a remounted path.
        let root = Darwin.open(badge.root.path,O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
        guard root >= 0 else { throw Issue(tr("error.directory")) }
        defer { Darwin.close(root) }
        var st = stat()
        guard fstat(root,&st)==0, st.st_dev == badge.volumeID else { throw Issue(tr("error.removed")) }
        let temp = "BD" + UUID().uuidString.prefix(6) + ".TMP"
        let fd = openat(root,temp,O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW,0o600)
        guard fd >= 0 else { throw Issue(tr("error.temp")) }
        defer { unlinkat(root,temp,0) }
        let size = plan.updated.withUnsafeBytes { Darwin.write(fd,$0.baseAddress!,$0.count) }
        let synced = fsync(fd) == 0
        let closed = Darwin.close(fd) == 0
        guard size == plan.updated.count, synced, closed,
              try readRegular(badge.root.appendingPathComponent(temp)) == plan.updated else {
            throw Issue(tr("error.tempCheck"))
        }
        _ = try checked(badge)
        guard renameat(root,temp,root,"SET.txt")==0 else { throw Issue(tr("error.write")) }
        guard let check = try? device(badge.root), check.id == badge.id, check.config.contents == plan.updated else {
            throw Issue(tr("error.verifyWrite"))
        }
    }
}
