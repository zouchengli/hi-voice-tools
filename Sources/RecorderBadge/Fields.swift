import SwiftUI
import AppKit

struct Recording: View {
    @ObservedObject var d:Desk
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Text(tr("column.setting")).frame(maxWidth:.infinity,alignment:.leading)
                Text(tr("column.current")).frame(width:146,alignment:.leading)
                Text(tr("column.new")).frame(width:222,alignment:.leading)
            }.font(.callout).foregroundStyle(.secondary).padding(.horizontal,18).frame(height:36)
                .background(.secondary.opacity(0.05))
            ForEach(parameters) { p in
                Divider()
                HStack {
                    HStack(spacing:9) {
                        Circle().fill(d.draft[p.id] == nil ? Color.clear : teal).frame(width:6,height:6)
                        Text(p.title).fontWeight(.medium)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    Text(d.current(p.id)).foregroundStyle(.secondary).frame(width:146,alignment:.leading)
                    HStack {
                        if p.choices.isEmpty {
                            TextField(tr("value.keep"),text:d.input(p.id)).frame(width:74)
                                .textFieldStyle(.roundedBorder)
                            Text(rangeHint(p)).font(.callout).foregroundStyle(.secondary)
                        } else {
                            Picker("",selection:d.input(p.id)) {
                                Text(tr("value.keep")).tag("")
                                ForEach(Array(p.range),id:\.self) { value in
                                    Text(p.display(String(value))).tag(String(value))
                                }
                            }.labelsHidden().accessibilityLabel(p.title)
                        }
                        Spacer(minLength:0)
                        Button { d.input(p.id).wrappedValue = "" } label: {
                            Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary)
                        }.buttonStyle(.plain).opacity(d.draft[p.id] == nil ? 0 : 1).help(tr("action.resetField"))
                    }.frame(width:222,alignment:.leading)
                }.frame(height:48).padding(.horizontal,18)
            }
        }.clipShape(RoundedRectangle(cornerRadius:12)).surface()
        Label(tr("upload.hint"),systemImage:"info.circle")
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
    }
    func rangeHint(_ p:Parameter) -> String {
        "\(p.range.lowerBound)–\(p.range.upperBound)" + (p.id == "RECORDING_TRANSFER" ? tr("unit.files") : p.unit)
    }
}

// Allow clearing an existing name while typing. Leaving it empty keeps the
// original value and must not create an empty SET.txt field.
private final class NameEditor: ObservableObject {
    @Published var cleared = false
}

/// Only store scroll geometry, never a secret or a substring of it.
private final class ValueViewport:ObservableObject {
    @Published var content = CGRect.zero
}

struct InlineValue:View {
    let value:String
    let hint:String
    var isURL = false
    var edit:(() -> Void)? = nil
    @StateObject private var viewport = ValueViewport()

    var body:some View {
        let label = Text(verbatim:value).font(.body.monospaced()).lineLimit(1).fixedSize().privacySensitive()
            .help(hint)
        ViewThatFits(in:.horizontal) {
            label.frame(maxWidth:.infinity,alignment:.leading)
                .contentShape(Rectangle()).onTapGesture { edit?() }
            GeometryReader { box in
                let width = max(1,box.size.width - 40)
                ScrollViewReader { proxy in
                    HStack(spacing:0) {
                        ScrollView(.horizontal,showsIndicators:false) {
                            label
                                .background {
                                    GeometryReader { line in
                                        Color.clear.onChange(of:line.frame(in:.named("value-viewport")),initial:true) { _,rect in
                                            viewport.content = rect
                                        }
                                    }
                                }
                                .id("value-line")
                        }
                        .frame(width:width)
                        .coordinateSpace(name:"value-viewport")
                        .contentShape(Rectangle()).onTapGesture { edit?() }
                        pageButton(forward:false,width:width,proxy:proxy)
                        pageButton(forward:true,width:width,proxy:proxy)
                    }
                }
            }
        }
    }

    private func pageButton(forward:Bool,width:CGFloat,proxy:ScrollViewProxy) -> some View {
        let action = isURL ? (forward ? tr("url.next") : tr("url.previous"))
                           : (forward ? tr("network.passwordNext") : tr("network.passwordPrevious"))
        let end = max(0,viewport.content.width - width)
        let current = -viewport.content.minX
        return Button {
            guard end > 0 else { return }
            let step = max(1,width * 0.8)
            let destination = min(end,max(0,current + (forward ? step : -step)))
            proxy.scrollTo("value-line",anchor:UnitPoint(x:destination / end,y:0.5))
        } label: {
            Image(systemName:forward ? "chevron.right" : "chevron.left")
                .font(.system(size:10,weight:.semibold))
                .frame(width:20,height:16).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(action).help(action)
            .disabled(forward ? current >= end - 0.5 : current <= 0.5)
    }
}

struct InsetFieldStyle:ViewModifier {
    let editing:Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content:Content) -> some View {
        let border = RoundedRectangle(cornerRadius:7,style:.continuous)
        content
            .padding(.trailing,2).frame(minWidth:0,maxWidth:.infinity,minHeight:26)
            .background(scheme == .dark ? Color.black.opacity(0.25) : Color(nsColor:.textBackgroundColor),in:border)
            .overlay {
                border.strokeBorder(.primary.opacity(contrast == .increased ? 0.5 : (scheme == .dark ? 0.08 : 0.16)),lineWidth:1)
                    .allowsHitTesting(false)
                if editing {
                    border.inset(by:-1.5).stroke(Color(nsColor:.keyboardFocusIndicatorColor),lineWidth:3)
                        .allowsHitTesting(false)
                }
            }
    }
}

/// Reserve space inside the border so long passwords scroll before the eye.
private struct WiFiPasswordField:View {
    let title:String
    let placeholder:String
    @Binding var text:String
    let canReveal:Bool
    let revealedValue:String?
    let sourceLabel:String
    let toggle:() -> Void
    @FocusState private var editing:Bool

    var body:some View {
        let showing = revealedValue != nil
        let action = showing ? tr("detail.hide") : tr("detail.show")
        HStack(spacing:2) {
            SecureField(placeholder,text:$text)
                .textFieldStyle(.plain).focused($editing)
                .accessibilityLabel(title)
                .frame(minWidth:0,maxWidth:.infinity)
                .opacity(showing ? 0 : 1)
                .accessibilityHidden(showing)
                .allowsHitTesting(!showing)
                // The secure editor determines the size and only ever holds a draft.
                // Show the saved value in the same space without binding it to input.
                .overlay(alignment:.leading) {
                    if let value = revealedValue {
                        InlineValue(value:value,hint:sourceLabel + " · " + tr("network.passwordTimer")) {
                            toggle()
                            editing = true
                        }
                    }
                }
                .padding(.leading,7).padding(.vertical,4)
            if canReveal {
                Button {
                    editing = false
                    toggle()
                } label: {
                    Image(systemName:showing ? "eye.slash" : "eye")
                        .font(.system(size:13,weight:.medium))
                        .foregroundStyle(teal)
                        .frame(width:30,height:24).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title + " · " + action)
                .help(action + " · " + tr("network.passwordTimer"))
            }
        }
        .modifier(InsetFieldStyle(editing:editing))
    }
}

private struct WiFiRow: View {
    @ObservedObject var d:Desk
    let index:Int
    @Binding var revealed:WiFiSlot.PasswordTarget?
    @StateObject private var editor = NameEditor()
    @FocusState private var editingName:Bool

    var body:some View {
        let slot = WiFiSlot(index,configurations:d.chosen.map { $0.config.values })
        let changed = d.draft[slot.nameKey] != nil || d.draft[slot.passwordKey] != nil
        let savedPassword = slot.hasPassword && !changed
        let target = d.needsRefresh || d.working ? nil : slot.passwordTarget(d.draft)
        let showing = target != nil && revealed == target
        let placeholder = slot.mixed ? tr("network.mixed") : tr("network.newName")
        VStack(alignment:.leading,spacing:5) {
            HStack(spacing:14) {
                VStack(alignment:.leading,spacing:3) {
                    Text("Wi-Fi \(index)").fontWeight(.medium)
                    Text(changed ? tr("network.pending") : slot.status).font(.caption)
                        .foregroundStyle(changed ? teal : Color.secondary)
                }.frame(width:105,alignment:.leading)
                TextField(placeholder,text:Binding(get:{
                    if editingName && editor.cleared && d.draft[slot.nameKey] == nil { return "" }
                    return slot.displayedName(d.draft)
                },set:{ value in
                    editor.cleared = value.isEmpty
                    guard !slot.displayedName(d.draft).utf8.elementsEqual(value.utf8) else { return }
                    d.note = ""
                    slot.editName(value,in:&d.draft)
                }))
                .focused($editingName)
                .onChange(of:editingName) { _,focused in if !focused { editor.cleared = false } }
                .accessibilityLabel(fieldName(slot.nameKey))
                .help(slot.displayedName(d.draft).isEmpty ? placeholder : slot.displayedName(d.draft))
                .autocorrectionDisabled()
                WiFiPasswordField(
                    title:fieldName(slot.passwordKey),
                    placeholder:savedPassword ? tr("network.passwordKept") : tr("network.newPassword"),
                    text:Binding(get:{ d.draft[slot.passwordKey] ?? "" },set:{ value in
                        // macOS commits the field again on blur. A repeated value must
                        // not publish a draft edit and immediately hide the reveal.
                        guard !(d.draft[slot.passwordKey] ?? "").utf8.elementsEqual(value.utf8) else { return }
                        d.note = ""
                        slot.editPassword(value,in:&d.draft)
                    }),
                    canReveal:target != nil,
                    revealedValue:showing ? slot.revealedPassword(revealed,draft:d.draft) : nil,
                    sourceLabel:savedPassword ? tr("network.savedPassword") : tr("network.newPassword")
                ) {
                    revealed = showing ? nil : target
                }
                Button {
                    editor.cleared = false
                    d.note = ""
                    slot.reset(&d.draft)
                } label:{ Image(systemName:"arrow.uturn.backward") }
                    .help(tr("network.undo")).disabled(!changed)
            }
            if let original = slot.nameBeforeEdit(d.draft) {
                Text(tr("network.original",original))
                    .font(.caption).foregroundStyle(.secondary).padding(.leading,119)
            }
        }
    }
}

private final class PasswordReview:ObservableObject {
    @Published var target:WiFiSlot.PasswordTarget?
    func hide() { if target != nil { target = nil } }
}

private struct WiFiNetworks:View {
    @ObservedObject var d:Desk
    @StateObject private var review = PasswordReview()
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Label(tr("network.title"),systemImage:"wifi").font(.headline)
            Text(tr("network.plain"))
                .font(.callout).foregroundStyle(.secondary)
            if d.chosen.count > 1 {
                Label(tr("network.passwordSingle"),systemImage:"info.circle")
                    .font(.callout).foregroundStyle(.secondary)
            }
            ForEach(1...3,id:\.self) { i in
                Divider()
                WiFiRow(d:d,index:i,revealed:$review.target)
            }
        }.textFieldStyle(.roundedBorder).controlSize(.large).padding(18).surface()
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didResignActiveNotification)) { _ in review.hide() }
        .onReceive(NotificationCenter.default.publisher(for:NSWindow.didResignKeyNotification)) { _ in review.hide() }
        .onReceive(d.$draft.dropFirst()) { _ in review.hide() }
        .onChange(of:d.working) { _,_ in review.hide() }
        .onChange(of:d.needsRefresh) { _,_ in review.hide() }
        .onChange(of:d.panel) { _,_ in review.hide() }
        .onDisappear { review.hide() }
        .task(id:review.target) {
            guard let target = review.target else { return }
            do { try await Task.sleep(for:.seconds(30)) } catch { return }
            if review.target == target { review.hide() }
        }
    }
}

struct Connection: View {
    @ObservedObject var d:Desk
    var body:some View {
        WiFiNetworks(d:d).id(d.chosen.map(\.id))
        UploadSettings(d:d).id(d.chosen.map(\.id))
        Label(tr("network.warning"),systemImage:"exclamationmark.triangle")
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
    }
}
