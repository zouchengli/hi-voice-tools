import SwiftUI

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

struct Connection: View {
    @ObservedObject var d:Desk
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Label(tr("network.title"),systemImage:"wifi").font(.headline)
            Text(tr("network.plain"))
                .font(.callout).foregroundStyle(.secondary)
            ForEach(1...3,id:\.self) { i in
                Divider()
                HStack(spacing:14) {
                    VStack(alignment:.leading,spacing:3) {
                        Text("Wi-Fi \(i)").fontWeight(.medium)
                        Text(d.current("SSID\(i)")).font(.caption).foregroundStyle(.secondary)
                    }.frame(width:105,alignment:.leading)
                    TextField(tr("network.newName"),text:d.input("SSID\(i)"))
                    SecureField(tr("network.newPassword"),text:d.input("PASSWORD\(i)"))
                    Button {
                        d.draft["SSID\(i)"] = nil; d.draft["PASSWORD\(i)"] = nil
                    } label:{ Image(systemName:"arrow.uturn.backward") }.help(tr("network.undo"))
                        .disabled(d.draft["SSID\(i)"] == nil && d.draft["PASSWORD\(i)"] == nil)
                }
            }
        }.textFieldStyle(.roundedBorder).controlSize(.large).padding(18).surface()
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Label(tr("network.upload"),systemImage:"arrow.up.circle").font(.headline)
                Spacer()
                Text(tr("network.host", d.current("URL"))).font(.callout).lineLimit(1).foregroundStyle(.secondary)
            }
            TextField(tr("network.urlHint"),text:d.input("URL")).textFieldStyle(.roundedBorder).controlSize(.large)
            Text(tr("network.frequency"))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.padding(18).surface()
        Label(tr("network.warning"),systemImage:"exclamationmark.triangle")
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
    }
}
