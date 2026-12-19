import SwiftUI

/// Each case represents an available tool. Keep device-specific work in RecorderBadge.
enum VoiceTool: String, Identifiable, CaseIterable {
    case recorderBadge
    var id: String { rawValue }
    var name: String {
        switch self { case .recorderBadge: return tr("tool.badge") }
    }
    var description: String {
        switch self { case .recorderBadge: return tr("tool.badgeDescription") }
    }
    var symbol: String {
        switch self { case .recorderBadge: return "person.text.rectangle" }
    }
}

struct LanguageMenu: View {
    @AppStorage("uiLanguage") private var language = "system"
    var body: some View {
        HStack {
            Image(systemName:"globe")
            Picker(tr("language.label"), selection:$language) {
                Text(tr("language.system")).tag("system")
                ForEach(Languages.codes, id:\.self) { code in
                    Text(verbatim:Languages.names[code] ?? code).tag(code)
                }
            }.labelsHidden().accessibilityLabel(tr("language.label"))
        }
    }
}

struct Toolbox: View {
    @ObservedObject var desk: Desk
    @State private var selected: VoiceTool?
    @Environment(\.locale) private var locale

    var body: some View {
        Group {
            switch selected {
            case .none: library.id(locale.identifier)
            case .recorderBadge:
                BadgeWorkspace(d:desk) { selected = nil }
                    .onAppear { desk.start() }
                    .navigationTitle("Hi Voice Tools  ·  " + VoiceTool.recorderBadge.name)
            }
        }
    }

    private var library: some View {
        VStack(alignment:.leading,spacing:24) {
            HStack {
                Image(systemName:"waveform").font(.system(size:32,weight:.medium)).foregroundStyle(teal)
                Text("Hi Voice Tools").font(.system(size:30,weight:.bold))
                Spacer()
                LanguageMenu().frame(width:192)
            }
            Text(tr("tools.title")).font(.title2.bold())
            ForEach(VoiceTool.allCases) { tool in
                HStack(alignment:.top,spacing:20) {
                    Image(systemName:tool.symbol).font(.system(size:32, weight:.medium))
                        .foregroundStyle(teal).frame(width:68,height:68)
                        .background(teal.opacity(0.1),in:RoundedRectangle(cornerRadius:15))
                    VStack(alignment:.leading,spacing:12) {
                        Text(tool.name).font(.title2.bold())
                        Text(tool.description).font(.body).foregroundStyle(.secondary)
                            .fixedSize(horizontal:false,vertical:true)
                        HStack(spacing:12) {
                            Button(tr("tools.open")) { selected = tool }
                                .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                            if tool == .recorderBadge && !desk.demo && desk.draft.isEmpty {
                                Button(tr("demo.enter")) {
                                    desk.toggleDemo()
                                    selected = tool
                                }
                            } else if desk.demo {
                                Text(tr("demo.active")).badgeChip(.orange)
                            }
                        }.controlSize(.large)
                    }
                    Spacer(minLength:0)
                }.padding(25).surface()
            }
            Label(tr("tools.local"),systemImage:"lock.shield").foregroundStyle(.secondary)
        }.frame(maxWidth:760).padding(36)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(canvas)
            .navigationTitle("Hi Voice Tools")
    }
}
