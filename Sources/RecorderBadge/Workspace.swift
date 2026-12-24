import SwiftUI
import AppKit

let teal = Color(nsColor:NSColor(name:nil) { appearance in
    appearance.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua
        ? NSColor(srgbRed:0.30,green:0.82,blue:0.75,alpha:1)
        : NSColor(srgbRed:0.01,green:0.43,blue:0.41,alpha:1)
})
let solidTeal = Color(red:0.02,green:0.46,blue:0.43)
let canvas = Color(nsColor:.windowBackgroundColor)
let card = Color(nsColor:.controlBackgroundColor)

extension View {
    func surface() -> some View {
        self.background(card,in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(.primary.opacity(0.09),lineWidth:1))
    }
    func badgeChip(_ c:Color) -> some View {
        self.font(.system(size:11,weight:.medium)).foregroundStyle(c)
            .padding(.horizontal,8).padding(.vertical,4).background(c.opacity(0.12),in:Capsule())
    }
}

struct BadgeWorkspace: View {
    @ObservedObject var d:Desk
    let goBack: () -> Void
    @Environment(\.locale) private var locale
    var body: some View {
        HStack(spacing:0) {
            sidebar.frame(width:280)
            Divider()
            VStack(spacing:0) {
                heading
                if d.tab == 2 {
                    RecordingLibrary(d:d).padding(.horizontal,26).padding(.bottom,18)
                } else {
                    ScrollView {
                        VStack(alignment:.leading,spacing:14) {
                            if d.tab == 0 { QuickChoices(d:d); Recording(d:d) }
                            else { Connection(d:d) }
                        }.padding(.horizontal,26).padding(.bottom,18).padding(.top,2)
                    }
                    Divider()
                    footer
                }
            }.background(canvas)
        }
        .id(locale.identifier)
        .disabled(d.working)
        .sheet(item:$d.panel,onDismiss:{ d.inspecting = nil; if !d.working { d.plans = []; d.deleting = nil } }) { p in
            Group {
                switch p {
                case .plan: Preview(d:d)
                case .save: SaveTemplate(d:d)
                case .remove: RemoveTemplate(d:d)
                case .report: Report(d:d)
                case .identity:
                    if let badge = d.inspecting { DeviceDetails(d:d,badge:badge) }
                }
            }.tint(teal).interactiveDismissDisabled(d.working)
        }
        .alert(tr("app.name"),isPresented: Binding(get:{ d.warning != nil },set:{ if !$0 { d.warning = nil } })) {
            Button(tr("action.ok")) { d.warning = nil }
        } message: { Text(d.warning ?? "") }
    }
    var sidebar: some View {
        VStack(alignment:.leading,spacing:16) {
            Button(action:goBack) {
                Label(tr("tools.title"),systemImage:"chevron.left")
            }.buttonStyle(.link)
            HStack(spacing:11) {
                Image(systemName:"waveform").font(.system(size:22,weight:.semibold))
                    .frame(width:40,height:40).background(solidTeal.gradient,in:RoundedRectangle(cornerRadius:11)).foregroundStyle(.white)
                VStack(alignment:.leading,spacing:3) {
                    Text(tr("tool.badge")).font(.system(size:17,weight:.bold)).lineLimit(1).minimumScaleFactor(0.75)
                    Text(d.demo ? tr("demo.local") : tr("device.subtitle")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { d.refresh() } label: { Image(systemName:"arrow.clockwise") }.help(tr("device.refresh")).keyboardShortcut("r")
            }.padding(.top,8)
            Divider()
            HStack {
                Text(tr("device.count", d.scan.badges.count)).font(.headline)
                Spacer()
                Button(d.selected.count == d.scan.badges.count && !d.selected.isEmpty ? tr("select.none") : tr("select.all")) {
                    d.selected = d.selected.count == d.scan.badges.count ? [] : Set(d.scan.badges.map(\.id))
                    d.loadHistory()
                }.buttonStyle(.link).disabled(d.scan.badges.isEmpty)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    if d.needsRefresh {
                        Button(tr("disk.changed")) { d.refresh() }
                    }
                    if d.scan.badges.isEmpty && !d.working {
                        VStack(spacing:10) {
                            Image(systemName:"externaldrive.badge.questionmark").font(.system(size:28))
                            Text(tr("device.none")).font(.headline)
                            Text(tr("device.connect")).font(.callout).multilineTextAlignment(.center)
                            Button(tr("device.refresh")) { d.refresh() }
                        }.padding(.vertical,20).frame(maxWidth:.infinity).foregroundStyle(.secondary)
                    }
                    ForEach(d.scan.badges) { item in
                        DeviceRow(badge:item,checked:d.selection(item)) {
                            d.inspecting = item
                            d.panel = .identity
                        }
                    }
                    ForEach(Array(d.scan.warnings.enumerated()),id:\.offset) { entry in
                        Text(entry.element).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    }
                }.padding(2)
            }
            VStack(alignment:.leading,spacing:10) {
                Text(tr("backup.title")).font(.headline)
                HStack {
                    Button(tr("backup.now")) { d.execute(backupOnly:true) }.disabled(d.selected.isEmpty)
                    Menu(tr("backup.restore")) {
                        ForEach(d.history,id:\.self) { url in
                            Button(backupTitle(url)) { d.openPlan(backup:url) }
                        }
                    }.disabled(d.history.isEmpty)
                }
                Text(d.chosen.count == 1 ? tr("backup.count", d.history.count) : tr("backup.select"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            VStack(alignment:.leading,spacing:8) {
                Label(d.demo ? tr("demo.active") : tr("demo.offer"),systemImage:"shippingbox")
                    .font(.headline).foregroundStyle(d.demo ? Color.orange : teal)
                Text(d.demo ? tr("demo.exitNotice") : tr("demo.startNotice"))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                Button(d.demo ? tr("demo.exit") : tr("demo.enter")) { d.toggleDemo() }
                    .controlSize(.large)
            }
            LanguageMenu().padding(.bottom,4)
        }.padding(15).background(teal.opacity(0.045))
    }

    var heading: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text(d.tab == 2 ? tr("tab.files") : tr("batch.title")).font(.system(size:20,weight:.bold))
                Text(d.demo ? tr("demo.isolated") : tr("device.selected", d.chosen.count)).badgeChip(d.demo ? .orange : teal)
                Spacer()
                if d.tab == 2 {
                    if !d.draft.isEmpty { Text(tr("draft.count",d.draft.count)).badgeChip(.secondary) }
                } else {
                    Menu {
                        Button(tr("preset.localDetails")) {
                            d.setDraft(QuickSetup.trial.applying(to:d.draft),name:tr("preset.local"))
                        }
                        if !d.profiles.isEmpty {
                            Divider()
                            ForEach(d.profiles) { item in
                                Button(item.name + (item.changes.keys.contains(where: networks.contains) ? tr("preset.networkSuffix") : "")) {
                                    d.setDraft(item.changes,name:item.name)
                                }
                            }
                            Divider()
                            Menu(tr("preset.delete")) {
                                ForEach(d.profiles) { item in
                                    Button(item.name) { d.deleting = item; d.panel = .remove }
                                }
                            }
                        }
                    } label: { Label(tr("preset.load"),systemImage:"square.stack") }.fixedSize()
                    Button(tr("preset.save")) { d.panel = .save }.disabled(d.draft.isEmpty)
                }
            }.controlSize(.large)
            HStack {
                Picker("",selection:$d.tab) {
                    Text(tr("tab.recording")).tag(0)
                    Text(tr("tab.network")).tag(1)
                    Text(tr("tab.files")).tag(2)
                }.labelsHidden().pickerStyle(.segmented).frame(width:400)
                Spacer()
                Text(d.tab == 2 ? tr("files.local") : tr("draft.hint"))
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
            }
        }.padding(.horizontal,26).padding(.top,24).padding(.bottom,16)
    }
    var footer: some View {
        HStack(spacing:12) {
            if d.working {
                ProgressView().controlSize(.small)
                Text(d.activity)
            } else {
                Image(systemName:"slider.horizontal.3").foregroundStyle(teal)
                Text(tr("draft.count", d.draft.count)).fontWeight(.semibold)
                Text(d.note.isEmpty ? tr("draft.previewHint") : d.note).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Button(tr("draft.clear")) { d.clear() }.disabled(d.draft.isEmpty).buttonStyle(.plain)
            Button { d.openPlan() } label: { Label(tr("draft.preview"),systemImage:"list.bullet.rectangle").padding(.horizontal,6) }
                .controlSize(.large).buttonStyle(.borderedProminent).tint(solidTeal)
                .disabled(d.selected.isEmpty || d.draft.isEmpty || d.needsRefresh)
        }.padding(.horizontal,26).padding(.vertical,16).background(.bar)
    }
}

struct DeviceRow: View {
    let badge:Badge
    @Binding var checked:Bool
    let inspect:() -> Void
    var body:some View {
        HStack(spacing:9) {
            Toggle("",isOn:$checked).labelsHidden().toggleStyle(.checkbox).accessibilityLabel(badge.label)
            VStack(alignment:.leading,spacing:5) {
                Text(badge.label).font(.system(size:13,weight:.semibold)).lineLimit(1)
                Text("SN  " + badge.maskedSerial).font(.callout.monospaced()).foregroundStyle(.secondary)
                Text(tr("disk.name") + "  " + badge.volumeName).foregroundStyle(.secondary).font(.callout).lineLimit(1)
                HStack(spacing:4) {
                    Image(systemName:"externaldrive")
                    let total = ByteCountFormatter.string(fromByteCount:badge.capacity,countStyle:.decimal)
                    if let available = badge.freeBytes {
                        Text(tr("disk.free",ByteCountFormatter.string(fromByteCount:available,countStyle:.decimal),total))
                    } else { Text(total) }
                    if badge.readOnly { Text(tr("device.readOnly")).foregroundStyle(.orange) }
                }.foregroundStyle(.secondary).font(.caption)
            }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle()).onTapGesture { checked.toggle() }
            Button(action:inspect) { Image(systemName:"info.circle").font(.title3) }
                .buttonStyle(.borderless).help(tr("detail.title")).accessibilityLabel(tr("detail.title"))
        }.padding(12).background(checked ? teal.opacity(0.09) : card,in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).stroke(checked ? teal.opacity(0.55) : .secondary.opacity(0.18)))
    }
}
