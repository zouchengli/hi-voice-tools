import SwiftUI
import AVFAudio

@MainActor private final class AudioLibrary:ObservableObject {
    @Published var files = [RecordingFile]()
    @Published var order = RecordingFile.Order.time
    @Published var descending = true
    @Published var query = ""
    @Published var problem:String?
    @Published var scanning = false
    @Published var loading = false
    @Published var selected:String?
    @Published var progress:Double = 0
    @Published var duration:Double = 0
    @Published var playing = false
    private var player:AVAudioPlayer?
    private var task:Task<Void,Never>?
    private var tick:Task<Void,Never>?
    private let display = RecordingFile.formatter("yyyy-MM-dd HH:mm:ss")
    func date(_ f:RecordingFile) -> String { display.string(from:f.time) }
    var matches:[RecordingFile] {
        let needle = query.trimmingCharacters(in:.whitespacesAndNewlines)
        if needle.isEmpty { return files }
        return files.filter { $0.name.localizedCaseInsensitiveContains(needle) || date($0).contains(needle) }
    }
    func sort() { files = order.sorted(files,descending:descending) }
    func reset() {
        task?.cancel()
        task = nil
        stop()
        files = []; scanning = false; problem = nil
    }
    func load(_ badge:Badge, reader:DiskStore) {
        reset()
        scanning = true
        task = Task {
            let io = Task.detached(priority:.userInitiated) { try reader.recordings(badge) }
            let result = await withTaskCancellationHandler(operation:{ await io.result },onCancel:{ io.cancel() })
            guard !Task.isCancelled else { return }
            scanning = false
            switch result {
            case let .success(items): files = items; sort()
            case let .failure(error): problem = error.localizedDescription
            }
        }
    }
    func stop() {
        tick?.cancel(); tick = nil
        player?.stop(); player = nil
        loading = false; playing = false; selected = nil; progress = 0; duration = 0
    }
    func choose(_ item:RecordingFile, badge:Badge, reader:DiskStore) {
        if selected == item.name && player != nil { toggle(); return }
        task?.cancel()
        stop()
        selected = item.name; loading = true; problem = nil
        task = Task {
            let io = Task.detached(priority:.userInitiated) { try reader.audio(item,on:badge) }
            let result = await withTaskCancellationHandler(operation:{ await io.result },onCancel:{ io.cancel() })
            guard !Task.isCancelled else { return }
            loading = false
            do {
                let audio = try AVAudioPlayer(data:try result.get())
                guard audio.duration.isFinite, audio.duration > 0, audio.prepareToPlay() else {
                    throw Issue(tr("files.unsupported"))
                }
                player = audio; duration = audio.duration; toggle()
            } catch {
                stop()
                problem = (error as? Issue)?.message ?? tr("files.unsupported")
            }
        }
    }
    func toggle() {
        guard let audio = player else { return }
        tick?.cancel()
        if audio.isPlaying {
            audio.pause()
            progress = audio.currentTime
            playing = false
            return
        }
        if progress >= duration { seek(0) }
        guard audio.play() else { stop(); problem = tr("files.unsupported"); return }
        playing = true
        tick = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for:.milliseconds(200)) } catch { return }
                guard let self, let current = self.player else { return }
                if !current.isPlaying { self.playing = false; self.progress = self.duration; return }
                self.progress = current.currentTime
            }
        }
    }
    func seek(_ seconds:Double) {
        progress = max(0,min(duration,seconds))
        player?.currentTime = progress
    }
    func cancelPlayback() { task?.cancel(); stop() }
}

struct RecordingLibrary:View {
    @ObservedObject var d:Desk
    var body:some View {
        if d.needsRefresh || d.working {
            VStack { if d.working { ProgressView() } else { Button(tr("disk.changed")) { d.refresh() } } }
                .frame(maxWidth:.infinity,maxHeight:.infinity)
        } else if d.chosen.count == 1, let badge = d.chosen.first {
            LibraryPane(badge:badge,reader:d.store).id(badge.id)
        } else {
            ContentUnavailableView(tr("files.select"),systemImage:"externaldrive",
                description:Text(tr("files.one")))
        }
    }
}

private struct LibraryPane:View {
    let badge:Badge
    let reader:DiskStore
    @StateObject private var library = AudioLibrary()
    var body:some View {
        let visible = library.matches
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(badge.label).font(.headline)
                Text(tr("files.summary",visible.count,library.files.count,
                        ByteCountFormatter.string(fromByteCount:visible.reduce(Int64(0)) { $0 + $1.bytes },countStyle:.file)))
                    .font(.callout).foregroundStyle(.secondary)
                Spacer()
                TextField(tr("files.filter"),text:$library.query).textFieldStyle(.roundedBorder).frame(width:195)
                Button { library.load(badge,reader:reader) } label:{ Image(systemName:"arrow.clockwise") }
                    .help(tr("device.refresh"))
            }
            if let message = library.problem {
                Label(message,systemImage:"exclamationmark.triangle").foregroundStyle(.orange)
                    .fixedSize(horizontal:false,vertical:true)
            }
            VStack(spacing:0) {
                HStack(spacing:12) {
                    Color.clear.frame(width:26,height:1)
                    sortButton(.name).frame(maxWidth:.infinity,alignment:.leading)
                    sortButton(.time).frame(width:182,alignment:.leading)
                    sortButton(.size).frame(width:92,alignment:.trailing)
                }.padding(.horizontal,14).frame(height:37).background(.secondary.opacity(0.06))
                Divider()
                if library.scanning {
                    ProgressView().frame(maxWidth:.infinity,maxHeight:.infinity)
                } else if visible.isEmpty {
                    ContentUnavailableView(library.files.isEmpty ? tr("files.empty") : tr("files.none"),
                                           systemImage:"waveform")
                } else {
                    ScrollView {
                        LazyVStack(spacing:0) {
                            ForEach(visible) { file in
                                row(file)
                                Divider().padding(.leading,54)
                            }
                        }
                    }.id(library.order.rawValue + String(library.descending) + library.query)
                }
            }.clipShape(RoundedRectangle(cornerRadius:12)).surface()
            if let name = library.selected {
                HStack(spacing:12) {
                    if library.loading { ProgressView().controlSize(.small) }
                    else {
                        Button { library.toggle() } label:{
                            Image(systemName:library.playing ? "pause.fill" : "play.fill").frame(width:18)
                        }.help(library.playing ? tr("files.pause") : tr("files.play"))
                    }
                    VStack(alignment:.leading,spacing:4) {
                        Text(verbatim:name).lineLimit(1).truncationMode(.middle).font(.callout.weight(.medium))
                        if library.duration > 0 {
                            HStack {
                                Text(clock(library.progress))
                                Slider(value:Binding(get:{library.progress},set:{library.seek($0)}),
                                       in:0...max(library.duration,0.01)).accessibilityLabel(tr("files.seek"))
                                Text(clock(library.duration))
                            }.font(.caption.monospacedDigit())
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    Button { library.cancelPlayback() } label:{ Image(systemName:"stop.fill") }
                        .help(tr("files.stop"))
                }.padding(12).surface()
            }
            Text(tr("files.explain")).font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal:false,vertical:true)
        }.onAppear { library.load(badge,reader:reader) }
         .onDisappear { library.reset() }
    }
    private func clock(_ t:Double) -> String { String(format:"%02d:%02d",Int(t)/60,Int(t)%60) }
    private func sortButton(_ column:RecordingFile.Order) -> some View {
        let active = library.order == column
        return Button {
            library.descending = active ? !library.descending : column != .name
            library.order = column
            library.sort()
        } label:{
            HStack(spacing:5) {
                Text(column.title)
                Image(systemName:active ? (library.descending ? "chevron.down" : "chevron.up") : "chevron.up.chevron.down")
                    .font(.caption2)
            }.foregroundStyle(active ? teal : .secondary)
        }.buttonStyle(.plain).font(.callout.weight(.medium))
    }
    private func row(_ file:RecordingFile) -> some View {
        let current = library.selected == file.name
        let pause = current && library.playing
        return Button {
            library.choose(file,badge:badge,reader:reader)
        } label:{
            HStack(spacing:12) {
                Image(systemName:pause ? "pause.circle.fill" : "play.circle")
                    .font(.title2).foregroundStyle(teal).frame(width:26)
                Text(verbatim:file.name).lineLimit(1).truncationMode(.middle).frame(maxWidth:.infinity,alignment:.leading)
                Text(library.date(file) + (file.fromName ? "" : " *")).monospacedDigit()
                    .frame(width:182,alignment:.leading).foregroundStyle(.secondary)
                Text(ByteCountFormatter.string(fromByteCount:file.bytes,countStyle:.file))
                    .frame(width:92,alignment:.trailing).foregroundStyle(.secondary)
            }.font(.callout).padding(.horizontal,14).frame(height:42)
                .background(current ? teal.opacity(0.10) : .clear).contentShape(Rectangle())
        }.buttonStyle(.plain).help((pause ? tr("files.pause") : tr("files.play")) + " · " + file.name)
    }
}
