import SwiftUI
import AppKit

/// Keep transient UI state separate from device settings. In particular the
/// redacted address is never assigned to the editable field or clipboard.
private final class AddressFieldState:ObservableObject {
    enum Mode {
        case masked, revealed, replacing, editing
        var isInput:Bool { self == .replacing || self == .editing }
    }
    @Published var mode = Mode.masked {
        didSet {
            // Restart when the user actually enters another character. Timer
            // identity never contains the URL or anything derived from it.
            timeout = mode == .editing || mode == .revealed ? UUID() : nil
        }
    }
    @Published private(set) var timeout:UUID?
    @Published var feedback:UUID?
    @Published var failed = false
    func hide() {
        mode = .masked
        feedback = nil
    }
}

/// Single editable field for the network tab, also used read-only for per-badge
/// comparisons. Secrets are only placed into the editor after an explicit reveal.
struct AddressField:View {
    let title:String
    let address:UploadAddress
    var replacement:Binding<String>? = nil
    var locked = false
    @StateObject private var state = AddressFieldState()
    @FocusState private var focused:Bool

    private var proposed:String { replacement?.wrappedValue ?? "" }
    private var raw:String { address.current(proposed) }
    private var input:Binding<String> {
        Binding(get:{
            state.mode == .editing ? raw : ""
        },set:{ text in
            // Ignore duplicate AppKit commits on focus changes, especially after
            // a switch back to the masked value, a reset, or leaving this page.
            guard let replacement, state.mode.isInput else { return }
            let old = state.mode == .editing ? raw : ""
            guard !old.utf8.elementsEqual(text.utf8) else { return }
            state.mode = text.isEmpty ? .replacing : .editing
            replacement.wrappedValue = address.draftValue(text)
        })
    }

    private func hide() {
        state.hide()
        focused = false
    }
    private func startEditing() {
        guard replacement != nil, !locked else { return }
        state.mode = state.mode == .revealed ? .editing : .replacing
        focused = true
    }

    @ViewBuilder private func icon(_ symbol:String,_ label:String,_ action:@escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:symbol)
                .font(.system(size:13,weight:.medium)).foregroundStyle(teal)
                .frame(width:30,height:24).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title + " · " + label).help(label)
    }

    var body:some View {
        let value = raw
        let editable = replacement != nil
        let visible = state.mode == .revealed || state.mode == .editing
        let showLabel = !state.mode.isInput && (!value.isEmpty || !editable)
        let hint = address.mixed ? tr("url.mixed") : tr("network.urlHint")
        HStack(spacing:2) {
            TextField(hint,text:input)
                .textFieldStyle(.plain).autocorrectionDisabled().privacySensitive()
                .font(.body.monospaced()).focused($focused)
                .accessibilityLabel(title)
                .onChange(of:focused) { _,active in
                    if active && !state.mode.isInput { state.mode = .replacing }
                    if !active && state.mode.isInput { state.mode = .masked }
                }
                .frame(minWidth:0,maxWidth:.infinity)
                .disabled(!editable)
                .opacity(showLabel ? 0 : 1)
                .accessibilityHidden(showLabel)
                .allowsHitTesting(!showLabel)
                .overlay(alignment:.leading) {
                    if showLabel {
                        InlineValue(value:visible ? value : present("URL",value),
                                    hint:editable ? (visible ? tr("url.edit") : tr("url.replace")) : title,
                                    isURL:true,edit:editable ? startEditing : nil)
                    }
                }
                .padding(.leading,7).padding(.vertical,5)
            if !value.isEmpty {
                icon(visible ? "eye.slash" : "eye",visible ? tr("detail.hide") : tr("detail.show")) {
                    state.mode = visible ? .masked : .revealed
                    focused = false
                }
                let feedback = state.feedback != nil
                let symbol = feedback ? (state.failed ? "exclamationmark.triangle" : "checkmark") : "doc.on.doc"
                let label = feedback ? (state.failed ? tr("url.failed") : tr("detail.copied")) : tr("url.copy")
                icon(symbol,label) {
                    state.failed = !address.copyFullAddress(proposed,to:.general)
                    state.feedback = UUID()
                }
            }
        }
        .modifier(InsetFieldStyle(editing:focused))
        .disabled(locked)
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didResignActiveNotification)) { _ in hide() }
        .onReceive(NotificationCenter.default.publisher(for:NSWindow.didResignKeyNotification)) { _ in hide() }
        .onChange(of:locked) { _,_ in hide() }
        .onChange(of:value) { _,_ in
            state.feedback = nil
            if state.mode == .revealed { hide() }
        }
        .onDisappear { hide() }
        .task(id:state.timeout) {
            guard let timeout = state.timeout else { return }
            do { try await Task.sleep(for:.seconds(30)) } catch { return }
            if state.timeout == timeout { hide() }
        }
        .task(id:state.feedback) {
            guard let event = state.feedback else { return }
            do { try await Task.sleep(for:.seconds(2)) } catch { return }
            if state.feedback == event { state.feedback = nil }
        }
    }
}

struct AddressReview:View {
    let title:String
    let value:String
    var body:some View {
        VStack(alignment:.leading,spacing:6) {
            Text(title).font(.callout.weight(.medium)).foregroundStyle(.secondary)
            AddressField(title:title,address:UploadAddress([value]))
        }
    }
}

struct UploadSettings:View {
    @ObservedObject var d:Desk
    var body:some View {
        let selected = d.chosen
        let address = UploadAddress(selected.map { $0.config.values["URL"] ?? "" })
        let proposed = d.draft["URL"]
        let locked = d.working || d.needsRefresh || d.panel != nil
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Label(tr("network.upload"),systemImage:"arrow.up.circle").font(.headline)
                if let proposed {
                    let same = !address.mixed && address.saved.utf8.elementsEqual(proposed.utf8)
                    Text(same ? tr("detail.same") : tr("network.pending")).badgeChip(same ? teal : .orange)
                    Button { d.undoAddress() } label:{ Image(systemName:"arrow.uturn.backward") }
                        .buttonStyle(.borderless).help(tr("url.undo")).accessibilityLabel(tr("url.undo"))
                } else if address.mixed {
                    Text(tr("value.mixed")).badgeChip(.secondary)
                } else if !address.saved.isEmpty {
                    Text(tr("network.saved")).badgeChip(teal)
                }
                Spacer()
                Text(tr("field.autoUpload") + " · " + d.current("RECORDING_TRANSFER"))
                    .font(.callout).lineLimit(1).foregroundStyle(.secondary)
            }
            if selected.isEmpty { Text(tr("files.select")).foregroundStyle(.secondary) }
            AddressField(title:tr("network.upload"),address:address,replacement:d.addressInput(),locked:locked)
                .id(d.addressRevision)
            if address.mixed {
                ForEach(selected) { badge in
                    EndpointCheck(badge:badge,proposed:proposed).disabled(locked)
                }
            }
            Text(tr("url.hint")).font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal:false,vertical:true)
            Text(tr("detail.protect")).font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal:false,vertical:true)
            Divider()
            Text(tr("network.frequency")).font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal:false,vertical:true)
        }.padding(18).surface()
    }
}
