import SwiftUI
import AppKit

// Reveal one value at a time. Visibility never enters a draft, backup or preference.
@MainActor private final class DisclosureState:ObservableObject {
    @Published var visible = false
    @Published var copied = false
    func hide() { visible = false; copied = false }
}

struct PrivateValue: View {
    let title:String
    let value:String
    let masked:String
    @StateObject private var state = DisclosureState()
    var body:some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Text(title).font(.callout.weight(.medium)).foregroundStyle(.secondary)
                Spacer()
                if !value.isEmpty {
                    Button {
                        if state.visible { state.hide() } else { state.visible = true }
                    } label: {
                        Label(state.visible ? tr("detail.hide") : tr("detail.show"),
                              systemImage:state.visible ? "eye.slash" : "eye")
                    }.buttonStyle(.borderless)
                    if state.visible {
                        Button {
                            let board = NSPasteboard.general
                            board.clearContents()
                            state.copied = board.setString(value,forType:.string)
                        } label: {
                            Label(state.copied ? tr("detail.copied") : tr("detail.copy"),
                                  systemImage:state.copied ? "checkmark" : "doc.on.doc")
                        }.buttonStyle(.borderless)
                    }
                }
            }
            Text(verbatim:state.visible ? value : masked)
                .font(.system(.body,design:.monospaced)).textSelection(.enabled)
                .fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:.leading)
        }
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didResignActiveNotification)) { _ in state.hide() }
        .onChange(of:value) { _,_ in state.hide() }
        .onDisappear { state.hide() }
        .task(id:state.visible) {
            guard state.visible else { return }
            do { try await Task.sleep(for:.seconds(30)); state.hide() } catch {}
        }
    }
}

struct EndpointCheck: View {
    let badge:Badge
    let proposed:String?
    var body:some View {
        let current = badge.config.values["URL"] ?? ""
        VStack(alignment:.leading,spacing:10) {
            AddressReview(title:badge.label + " · " + tr("detail.current"),value:current)
            if let input = proposed, !input.isEmpty {
                let exact = current.utf8.elementsEqual(input.utf8)
                Label(exact ? tr("detail.same") : tr("detail.different"),
                      systemImage:exact ? "checkmark.circle" : "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(exact ? Color.secondary : Color.orange)
            }
        }
    }
}

struct DeviceDetails: View {
    @ObservedObject var d:Desk
    let badge:Badge
    @StateObject private var confirmation = DisclosureState()
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Label(tr("detail.title"),systemImage:"person.text.rectangle").font(.title2.bold())
                Spacer()
                Text(badge.label).badgeChip(teal)
            }
            VStack(alignment:.leading,spacing:12) {
                PrivateValue(title:tr("detail.serial"),value:badge.serial,masked:badge.maskedSerial)
                Text(tr("detail.identity")).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal:false,vertical:true)
                Divider()
                LabeledContent(tr("disk.name"),value:badge.volumeName)
                LabeledContent(tr("disk.suggest"),value:badge.suggestedVolume).font(.body.monospaced())
                Text(tr("disk.explain")).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal:false,vertical:true)
                if badge.volumeName != badge.suggestedVolume {
                    Button(tr("disk.rename")) { confirmation.visible = true }
                        .disabled(badge.readOnly || d.needsRefresh)
                } else {
                    Label(tr("disk.done",badge.suggestedVolume),systemImage:"checkmark.circle")
                }
            }.padding(16).surface()
            HStack {
                if d.needsRefresh { Text(tr("error.rescan")).foregroundStyle(.orange) }
                Spacer()
                Button(tr("action.ok")) { d.panel = nil }.keyboardShortcut(.cancelAction)
            }
        }.padding(24).frame(width:500)
        .alert(tr("disk.rename"),isPresented:$confirmation.visible) {
            Button(tr("action.cancel"),role:.cancel) {}
            Button(tr("disk.rename")) { d.rename(badge) }
        } message: {
            Text(tr("disk.confirm",badge.label,badge.volumeName,badge.suggestedVolume))
        }
    }
}

struct QuickChoices:View {
    @ObservedObject var d:Desk
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Label(tr("quick.title"),systemImage:"slider.horizontal.3").font(.headline)
                Spacer()
                Text(tr("quick.about")).font(.callout).foregroundStyle(.secondary)
            }
            LazyVGrid(columns:[GridItem(.adaptive(minimum:145),spacing:8)],spacing:8) {
                ForEach(QuickSetup.allCases,id:\.self) { item in
                    let patch = item.values
                    let active = patch.allSatisfy { d.draft[$0.key] == $0.value }
                    Button {
                        d.setDraft(item.applying(to:d.draft),name:item.title)
                    } label:{
                        VStack(alignment:.leading,spacing:5) {
                            HStack(spacing:4) {
                                Text(item.title).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                                Spacer(minLength:0)
                                if active { Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.accentColor) }
                            }
                            Text(present("DIVIDE",patch["DIVIDE"]) + " · " + present("RECORDING_TRANSFER",patch["RECORDING_TRANSFER"]))
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.76)
                        }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
                        .background(active ? teal.opacity(0.13) : card,in:RoundedRectangle(cornerRadius:9))
                        .overlay(RoundedRectangle(cornerRadius:9).stroke(active ? teal : .secondary.opacity(0.18)))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            MicChoices(d:d).padding(.top,4)
        }
    }
}

private struct MicChoices:View {
    @ObservedObject var d:Desk
    var body:some View {
        let configs = d.chosen.map { $0.config.values }
        let supported = MicTrial.supported(configs)
        let saved = MicTrial.shared(configs)
        let editing = MicTrial.fields.contains { d.draft[$0] != nil }
        let pending = MicTrial.allCases.first { $0.matches(d.draft) }
        let ready = MicTrial.consistentRecording(configs,draft:d.draft)
        VStack(alignment:.leading,spacing:8) {
            HStack(spacing:8) {
                Label(tr("mic.title"),systemImage:"mic").font(.headline)
                if let saved { Text(tr("mic.saved",saved.rawValue)).badgeChip(teal) }
                if editing {
                    Button {
                        d.draft = d.draft.filter { !MicTrial.fields.contains($0.key) }
                        d.note = ""
                    } label: { Image(systemName:"arrow.uturn.backward") }
                        .buttonStyle(.borderless).help(tr("mic.reset")).accessibilityLabel(tr("mic.reset"))
                }
                Spacer()
                Text(tr("mic.order")).font(.callout).foregroundStyle(.secondary)
            }
            LazyVGrid(columns:[GridItem(.adaptive(minimum:100),spacing:7)],spacing:7) {
                ForEach(MicTrial.allCases,id:\.self) { item in
                    let active = pending == item
                    Button {
                        d.setDraft(item.applying(to:d.draft),name:item.title)
                    } label: {
                        VStack(alignment:.leading,spacing:5) {
                            HStack(spacing:2) {
                                Text(item.title).font(.system(size:12,weight:.semibold))
                                    .lineLimit(1).minimumScaleFactor(0.78)
                                Spacer(minLength:0)
                                if active { Image(systemName:"checkmark.circle.fill").font(.caption).foregroundStyle(teal) }
                            }
                            Text(item.numbers).font(.system(size:12,design:.monospaced))
                                .foregroundStyle(active ? teal : Color.secondary)
                        }.padding(9).frame(maxWidth:.infinity,alignment:.leading)
                        .background(active ? teal.opacity(0.12) : card,in:RoundedRectangle(cornerRadius:9))
                        .overlay(RoundedRectangle(cornerRadius:9).stroke(active ? teal : .secondary.opacity(0.18)))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    .accessibilityLabel(item.title + " · " + tr("mic.order") + " " + item.numbers)
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .disabled(!supported)
                }
            }
            let guidance = !supported ? tr("mic.missing") : (!ready ? tr("mic.setup") : tr("mic.hint"))
            Label(guidance,systemImage:supported && ready ? "info.circle" : "exclamationmark.triangle")
                .font(.callout).foregroundStyle(supported && ready ? Color.secondary : Color.primary)
                .fixedSize(horizontal:false,vertical:true)
        }
    }
}
