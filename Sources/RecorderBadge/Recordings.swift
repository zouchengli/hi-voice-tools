import Foundation
import Darwin

struct RecordingFile: Identifiable {
    let name: String
    let time: Date
    let fromName: Bool
    let bytes: Int64
    let inode: ino_t
    let modified: timespec
    var id: String { name }
    static let formats: Set<String> = ["wav","mp3","m4a","aac","aif","aiff","opus","ops"]
    private static let clock = try! NSRegularExpression(pattern: #"^[0-9]{4}-(20[0-9]{12})\.[A-Za-z0-9]+$"#)
    static func formatter(_ pattern:String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = Calendar(identifier:.gregorian)
        f.timeZone = .current
        f.dateFormat = pattern
        f.isLenient = false
        return f
    }
    static func start(_ name:String, using f:DateFormatter) -> Date? {
        let s = name as NSString
        guard let match = clock.firstMatch(in:name,range:NSRange(location:0,length:s.length)) else { return nil }
        let stamp = s.substring(with:match.range(at:1))
        guard let date = f.date(from:stamp), f.string(from:date) == stamp else { return nil }
        return date
    }
    enum Order: String, CaseIterable {
        case time, size, name
        var title:String {
            switch self {
            case .time: return tr("files.time")
            case .size: return tr("files.size")
            case .name: return tr("files.name")
            }
        }
        func sorted(_ files:[RecordingFile], descending:Bool) -> [RecordingFile] {
            files.sorted { left,right in
                if self == .time && left.time != right.time { return descending ? left.time > right.time : left.time < right.time }
                if self == .size && left.bytes != right.bytes { return descending ? left.bytes > right.bytes : left.bytes < right.bytes }
                return left.name.localizedStandardCompare(right.name) == (descending ? .orderedDescending : .orderedAscending)
            }
        }
    }
}

extension DiskStore {
    // Read via directory descriptors so a replaced RECORD folder cannot redirect playback.
    private func withRecord<T>(_ device:Badge, body:(Int32) throws -> T) throws -> T {
        let badge = try checked(device)
        let root = Darwin.open(badge.root.path,O_RDONLY | O_NOFOLLOW | O_DIRECTORY | O_CLOEXEC)
        guard root >= 0 else { throw Issue(tr("error.removed")) }
        defer { Darwin.close(root) }
        let folder = openat(root,"RECORD",O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard folder >= 0 else { throw Issue(tr("error.record")) }
        defer { Darwin.close(folder) }
        var st = stat()
        guard fstat(folder,&st)==0, st.st_dev == device.volumeID else { throw Issue(tr("error.replaced")) }
        return try body(folder)
    }

    func recordings(_ device:Badge) throws -> [RecordingFile] {
        try withRecord(device) { fd in
            let copy = dup(fd)
            guard copy >= 0 else { throw Issue(tr("error.record")) }
            guard let dir = fdopendir(copy) else { Darwin.close(copy); throw Issue(tr("error.record")) }
            defer { closedir(dir) }
            let f = RecordingFile.formatter("yyyyMMddHHmmss")
            var items = [RecordingFile]()
            while true {
                if Task.isCancelled { throw CancellationError() }
                errno = 0
                guard let raw = readdir(dir) else {
                    if errno != 0 { throw Issue(tr("error.removed")) }
                    break
                }
                let name = withUnsafeBytes(of:raw.pointee.d_name) { String(decoding:$0.prefix(while:{$0 != 0}),as:UTF8.self) }
                guard !name.hasPrefix("."), RecordingFile.formats.contains((name as NSString).pathExtension.lowercased()) else { continue }
                var st = stat()
                guard fstatat(fd,name,&st,AT_SYMLINK_NOFOLLOW) == 0,
                      st.st_dev == device.volumeID, st.st_mode & S_IFMT == S_IFREG, st.st_nlink == 1 else { continue }
                let date = RecordingFile.start(name,using:f)
                let fallback = Date(timeIntervalSince1970:TimeInterval(st.st_mtimespec.tv_sec))
                items.append(RecordingFile(name:name,time:date ?? fallback,fromName:date != nil,
                                           bytes:st.st_size,inode:st.st_ino,modified:st.st_mtimespec))
            }
            return items
        }
    }

    func audio(_ item:RecordingFile, on device:Badge) throws -> Data {
        try withRecord(device) { dir in
            guard !item.name.contains("/"), !item.name.hasPrefix("."), !item.name.utf8.contains(0),
                  RecordingFile.formats.contains((item.name as NSString).pathExtension.lowercased())
            else { throw Issue(tr("error.unsafe")) }
            let fd = openat(dir,item.name,O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
            guard fd >= 0 else { throw Issue(tr("files.changed")) }
            defer { Darwin.close(fd) }
            func valid() -> Bool {
                var st = stat()
                return fstat(fd,&st) == 0 && st.st_dev == device.volumeID && st.st_ino == item.inode &&
                    st.st_mode & S_IFMT == S_IFREG && st.st_nlink == 1 && st.st_size == item.bytes &&
                    st.st_mtimespec.tv_sec == item.modified.tv_sec && st.st_mtimespec.tv_nsec == item.modified.tv_nsec
            }
            guard valid() else { throw Issue(tr("files.changed")) }
            guard item.bytes > 0 else { throw Issue(tr("files.unsupported")) }
            guard item.bytes <= 96 * 1024 * 1024 else { throw Issue(tr("files.tooLarge")) }
            let handle = FileHandle(fileDescriptor:fd,closeOnDealloc:false)
            var data = Data()
            while data.count < item.bytes {
                try Task.checkCancellation()
                guard let chunk = try handle.read(upToCount:min(262144,Int(item.bytes)-data.count)), !chunk.isEmpty
                else { throw Issue(tr("error.shortRead")) }
                data.append(chunk)
            }
            guard valid() else { throw Issue(tr("files.changed")) }
            return try BadgeWave.playable(data)
        }
    }
}
