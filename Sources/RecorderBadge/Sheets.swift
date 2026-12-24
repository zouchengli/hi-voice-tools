import SwiftUI

private final class Approval: ObservableObject {
    @Published var confirmed = false
}

struct Preview: View {
    @ObservedObject var d:Desk
    @StateObject private var approval = Approval()
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                Text(d.isRestore ? tr("restore.all") : tr("preview.title")).font(.title2.bold())
                Spacer()
                Text(d.demo ? tr("preview.demo") : tr("preview.real")).badgeChip(d.demo ? .orange : teal)
            }
            Text(tr("preview.count", d.plans.count, d.changes.count))
            ScrollView {
                VStack(spacing:12) {
                    ForEach(d.plans) { plan in
                        VStack(alignment:.leading,spacing:10) {
                            HStack {
                                Text(plan.badge.label).font(.headline)
                                Text(plan.badge.root.lastPathComponent).font(.callout).foregroundStyle(.secondary)
                                Spacer()
                                if !plan.changed { Text(tr("preview.skip")).badgeChip(.secondary) }
                            }
                            ForEach(plan.differences) { diff in
                                Divider()
                                if diff.id == "URL" {
                                    let updated = (try? Settings(plan.updated).values["URL"]) ?? ""
                                    EndpointCheck(badge:plan.badge,proposed:updated)
                                    AddressReview(title:tr("detail.after"),value:updated)
                                } else {
                                    HStack {
                                        Text(diff.title).frame(width:144,alignment:.leading)
                                        Text(diff.before).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
                                        Image(systemName:"arrow.right").foregroundStyle(.tertiary)
                                        Text(diff.after).foregroundStyle(teal).fontWeight(.medium).frame(maxWidth:.infinity,alignment:.leading)
                                    }.lineLimit(2)
                                }
                            }
                            if d.networkChanges && !plan.differences.contains(where:{$0.id == "URL"}) {
                                Divider()
                                EndpointCheck(badge:plan.badge,proposed:nil)
                            }
                        }.padding(15).surface()
                    }
                }.padding(2)
            }.frame(height:240)
            if d.isRestore {
                Text(tr("restore.warning")).font(.callout)
            }
            if d.networkChanges {
                Label(tr("preview.upload"),systemImage:"exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.orange)
                ForEach(Array(Set(d.changes.map { plan in
                    present("URL",(try? Settings(plan.updated))?.values["URL"])
                })).sorted().prefix(3),id:\.self) { host in
                    Text(tr("preview.host", host)).font(.callout).lineLimit(1)
                }
            }
            Toggle(d.demo ? tr("preview.virtualConfirm") : tr("preview.confirm"),isOn:$approval.confirmed)
            HStack {
                Text(tr("preview.independent")).foregroundStyle(.secondary).font(.caption)
                Spacer()
                Button(tr("action.cancel")) { d.panel = nil }.keyboardShortcut(.cancelAction)
                Button(tr("preview.write", d.changes.count)) { d.execute() }.disabled(!approval.confirmed || d.working)
                    .buttonStyle(.borderedProminent).tint(solidTeal)
            }.controlSize(.large)
        }.padding(24).frame(width:695)
    }
}

struct Report: View {
    @ObservedObject var d:Desk
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Text((d.demo ? tr("demo.prefix") : "") + d.operation).font(.title2.bold())
            if d.working {
                HStack { ProgressView().controlSize(.small); Text(d.activity) }
                Text(tr("device.wait")).foregroundStyle(.secondary)
            } else {
                let failures = d.report.filter { !$0.ok }.count
                Text(tr("report.total", d.report.count, failures))
                ScrollView {
                    VStack(spacing:14) {
                        ForEach(d.report) { r in
                            HStack(alignment:.top) {
                                Image(systemName:r.ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                    .foregroundStyle(r.ok ? teal : Color.orange)
                                Text(r.badge).fontWeight(.medium)
                                Spacer()
                                Text(r.detail).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                            }.padding(12).surface()
                        }
                    }.padding(1)
                }.frame(height:min(260,CGFloat(d.report.count*72+28)))
                Text(d.demo ? tr("report.demo") : tr("report.eject"))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                HStack { Spacer(); Button(tr("action.done")) { d.panel = nil }.buttonStyle(.borderedProminent).controlSize(.large) }
            }
        }.padding(24).frame(width:530)
    }
}

private final class PresetForm: ObservableObject {
    @Published var name = ""
    @Published var include = false
    @Published var issue = ""
}

struct SaveTemplate: View {
    @ObservedObject var d:Desk
    @StateObject private var form = PresetForm()
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Text(d.demo ? tr("preset.demo") : tr("preset.saveLocal")).font(.title2.bold())
            TextField(tr("preset.example"),text:$form.name).textFieldStyle(.roundedBorder).controlSize(.large)
            if d.draft.keys.contains(where:networks.contains) {
                Toggle(tr("preset.include"),isOn:$form.include)
            }
            let count = d.draft.keys.filter { form.include || !networks.contains($0) }.count
            Text(tr("preset.count", count)).font(.callout)
            Text(d.demo ? tr("preset.demoNotice") : tr("preset.privacy"))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            if !form.issue.isEmpty { Text(form.issue).foregroundStyle(.orange).font(.callout) }
            HStack {
                Spacer()
                Button(tr("action.cancel")) { d.panel = nil }.keyboardShortcut(.cancelAction)
                Button(tr("action.save")) {
                    do { try d.saveProfile(form.name,includeNetwork:form.include) }
                    catch { form.issue = error.localizedDescription }
                }.buttonStyle(.borderedProminent).disabled(count == 0 || form.name.isEmpty)
            }.controlSize(.large)
        }.padding(24).frame(width:460)
    }
}

struct RemoveTemplate: View {
    @ObservedObject var d:Desk
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Text(tr("preset.removeQuestion", d.deleting?.name ?? String())).font(.title3.bold())
            Text(tr("preset.removeWarning"))
            HStack { Spacer()
                Button(tr("action.cancel")) { d.panel = nil }.keyboardShortcut(.cancelAction)
                Button(tr("preset.delete"),role:.destructive) { d.removeProfile() }
            }.controlSize(.large)
        }.padding(24).frame(width:420)
    }
}
