import SwiftUI
import AppKit

enum Panel: Int, Identifiable {
    case plan, save, remove, report, identity
    var id:Int { rawValue }
}

struct Outcome: Identifiable {
    let id = UUID()
    let badge: String
    let ok: Bool
    let detail: String
}

@MainActor
final class Desk: ObservableObject {
    @Published var scan = Scan()
    @Published var selected = Set<String>()
    @Published var draft = Patch()
    // Loading a preset or undoing a draft also resets the URL field's reveal
    // state. A retiring editor must not commit its old text into a new draft.
    @Published private(set) var addressRevision = 0
    @Published var practice: Practice?
    @Published var profiles = [Profile]()
    @Published var history = [URL]()
    @Published var warning: String?
    @Published var tab = 0
    @Published var panel: Panel?
    @Published var working = false
    @Published var activity = ""
    @Published var plans = [Change]()
    @Published var report = [Outcome]()
    @Published var operation = ""
    @Published var deleting: Profile?
    @Published var note = ""
    @Published var needsRefresh = false
    @Published var inspecting: Badge?
    private var pendingScan = false
    private var started = false

    var demo: Bool { practice != nil }
    var store: DiskStore { practice?.store ?? DiskStore() }
    var chosen: [Badge] { scan.badges.filter { selected.contains($0.id) } }
    var changes: [Change] { plans.filter(\.changed) }
    var isRestore: Bool { plans.first?.restore ?? false }
    var networkChanges: Bool {
        isRestore || changes.contains { plan in
            plan.differences.contains { networks.contains($0.id) || ($0.id == "RECORDING_TRANSFER" && draft[$0.id] != "0") }
        }
    }

    func start() {
        guard !started else { return }
        started = true
        if !working { refresh() }
    }
    func refreshIfStarted() {
        if started { refresh() }
    }
    func onDiskChange() {
        if started && !demo { needsRefresh = true }
    }
    func refresh(reselect identities:Set<String>? = nil) {
        if working { pendingScan = true; return }
        let current = store
        working = true
        activity = tr("activity.scan")
        needsRefresh = false
        DispatchQueue.global(qos:.userInitiated).async {
            let found = current.scan()
            let presets = Result { try current.vault.profiles() }
            DispatchQueue.main.async {
                self.scan = found
                if let identities {
                    self.selected = Set(found.badges.filter { identities.contains($0.identity) }.map(\.id))
                } else {
                    let previous = self.selected
                    self.selected.formIntersection(found.badges.map(\.id))
                    if found.badges.count == 1 && (self.draft.isEmpty || previous.contains(found.badges[0].id)) {
                        self.selected = [found.badges[0].id]
                    }
                }
                do { self.profiles = try presets.get() }
                catch { self.profiles = []; self.scan.warnings.append(tr("error.profiles")) }
                self.loadHistory()
                self.working = false
                if self.pendingScan { self.pendingScan = false; self.refresh() }
            }
        }
    }

    func loadHistory() {
        let list = chosen
        history = list.count == 1 ? store.vault.backups(list[0]) : []
    }
    func toggleDemo() {
        guard !working else { return }
        do {
            if let old = practice { practice = nil; old.close() }
            else { practice = try Practice() }
            draft = [:]; selected = []; scan = Scan(); tab = 0
            plans = []; profiles = []; history = []; report = []; note = ""; deleting = nil
            refresh()
        } catch { warning = tr("error.demo") }
    }
    func setDraft(_ values:Patch, name:String) {
        addressRevision += 1
        draft = values
        tab = values.keys.allSatisfy { networks.contains($0) } ? 1 : 0
        note = tr("preset.loaded", name)
    }
    func clear() { addressRevision += 1; draft = [:]; note = "" }
    func undoAddress() {
        addressRevision += 1
        draft["URL"] = nil
        note = ""
    }
    func addressInput() -> Binding<String> {
        let revision = addressRevision
        let selection = selected
        return Binding(get:{ self.draft["URL"] ?? "" },set:{ value in
            guard revision == self.addressRevision, selection == self.selected else { return }
            self.input("URL").wrappedValue = value
        })
    }
    func rename(_ badge:Badge) {
        guard !working, !needsRefresh, inspecting?.id == badge.id else { return }
        let ids = Set(chosen.map(\.identity)), reader = store
        panel = nil
        working = true
        activity = tr("disk.rename")
        DispatchQueue.global(qos:.userInitiated).async {
            let result = Result { try reader.renameVolume(badge) }
            DispatchQueue.main.async {
                self.working = false
                if case let .failure(error) = result { self.warning = error.localizedDescription }
                else { self.note = tr("disk.done",badge.suggestedVolume) }
                self.refresh(reselect:ids)
            }
        }
    }
    func input(_ key:String) -> Binding<String> {
        Binding(get:{ self.draft[key] ?? "" }, set:{ value in
            self.note = ""
            self.draft[key] = value.isEmpty ? nil : value
        })
    }
    func selection(_ badge:Badge) -> Binding<Bool> {
        Binding(get:{ self.selected.contains(badge.id) },set:{ value in
            if value { self.selected.insert(badge.id) }
            else { self.selected.remove(badge.id) }
            self.loadHistory()
        })
    }
    func current(_ key:String) -> String {
        guard !chosen.isEmpty else { return "—" }
        let values = Set(chosen.map { $0.config.values[key] })
        if values.count > 1 { return tr("value.mixed") }
        return present(key,chosen.first?.config.values[key])
    }
    func openPlan(backup:URL? = nil) {
        guard !chosen.isEmpty, !working else { return }
        do {
            if backup == nil { try validatePatch(draft) }
            let reader = store
            let live = reader.scan()
            plans = try chosen.map { item in
                guard live.badges.contains(where:{ $0.id == item.id }) else {
                    throw Issue(tr("error.disconnected", item.label))
                }
                let current = try reader.checked(item)
                if let backup { return try reader.vault.recovery(backup,for:current) }
                return try Change(current,patch:draft)
            }
            guard !changes.isEmpty else {
                plans = []
                throw Issue(tr("error.unchanged"))
            }
            panel = .plan
        } catch { warning = error.localizedDescription }
    }
    func saveProfile(_ name:String, includeNetwork:Bool) throws {
        let n = name.trimmingCharacters(in:.whitespacesAndNewlines)
        let values = draft.filter { includeNetwork || !networks.contains($0.key) }
        guard !profiles.contains(where:{ $0.name == n }) else { throw Issue(tr("error.nameUsed")) }
        try store.vault.saveProfile(n,changes:values)
        profiles = try store.vault.profiles()
        note = tr("preset.saved")
        panel = nil
    }
    func removeProfile() {
        do {
            if let p = deleting { try store.vault.delete(p) }
            profiles = try store.vault.profiles()
        } catch { warning = tr("error.delete") }
        deleting = nil
        panel = nil
    }

    func execute(backupOnly:Bool = false) {
        guard !working, backupOnly || panel == .plan else { return }
        let reader = store
        let queue = backupOnly ? chosen : plans.map(\.badge)
        let changesByID = Dictionary(uniqueKeysWithValues: plans.map { ($0.id,$0) })
        guard !queue.isEmpty else { return }
        operation = backupOnly ? tr("backup.title") : (isRestore ? tr("restore.title") : tr("batch.title"))
        working = true
        report = []
        activity = tr("activity.check", queue.count)
        panel = .report
        DispatchQueue.global(qos:.userInitiated).async {
            var outcomes = [Outcome]()
            let live = reader.scan()
            for (i,item) in queue.enumerated() {
                DispatchQueue.main.async { self.activity = tr("activity.write", i+1, queue.count) }
                do {
                    guard live.badges.contains(where:{ $0.id == item.id }) else {
                        throw Issue(tr("error.rescan"))
                    }
                    let detail: String
                    if backupOnly {
                        try reader.backup(item)
                        detail = tr("result.backup")
                    } else {
                        guard let plan = changesByID[item.id] else { throw Issue(tr("error.stale")) }
                        try reader.apply(plan)
                        detail = plan.changed ? tr("result.success") : tr("result.skip")
                    }
                    outcomes.append(Outcome(badge:item.label,ok:true,detail:detail))
                } catch { outcomes.append(Outcome(badge:item.label,ok:false,detail:error.localizedDescription)) }
            }
            let completed = outcomes
            DispatchQueue.main.async {
                self.report = completed
                if !backupOnly { self.clear() }
                self.plans = []
                self.working = false
                self.refresh()
            }
        }
    }
}

func backupTitle(_ url: URL) -> String {
    let parts = url.lastPathComponent.split(separator:"-")
    guard parts.count > 1, let ms = Double(parts[1]) else { return tr("backup.history") }
    let fmt = DateFormatter()
    fmt.dateFormat = "yyyy-MM-dd  HH:mm:ss"
    return fmt.string(from: Date(timeIntervalSince1970:ms/1000))
}
