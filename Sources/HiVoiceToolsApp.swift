import SwiftUI
import AppKit

class Agent: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    func applicationDidFinishLaunching(_ notification:Notification) {
        NSApp.activate(ignoringOtherApps:true)
    }
}
@main struct HiVoiceToolsApp: App {
    @NSApplicationDelegateAdaptor(Agent.self) var agent
    @StateObject private var desk = Desk()
    @AppStorage("uiLanguage") private var language = "system"
    var body: some Scene {
        Window("Hi Voice Tools",id:"toolbox") {
            Toolbox(desk:desk)
                .environment(\.locale, Locale(identifier: Languages.current))
                .onChange(of: language) { _, _ in
                    desk.note = ""
                    desk.refreshIfStarted()
                }
                .frame(minWidth:1000,minHeight:725)
                .tint(teal)
                .onReceive(NotificationCenter.default.publisher(for:NSApplication.willTerminateNotification)) { _ in
                    desk.practice?.close()
                }
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didMountNotification)) { _ in desk.onDiskChange() }
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didUnmountNotification)) { _ in desk.onDiskChange() }
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didRenameVolumeNotification)) { _ in desk.onDiskChange() }
        }.defaultSize(width:1100,height:780).windowResizability(.contentMinSize)
    }
}
