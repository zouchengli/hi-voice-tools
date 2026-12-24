import Foundation
import AppKit

@MainActor func testUploadAddress() throws {
    let saved = "https://demo.invalid:8443/a%2Fb/upload?key=sample%2Bvalue&file=x+y&x=1&x=2"
    let next = "https://demo.invalid:8443/a%2Fb/upload?key=another%2Bvalue&file=x+y&x=1&x=2"
    let item = UploadAddress([saved])
    let common = UploadAddress([saved,saved])
    let mixed = UploadAddress([saved,next])
    try test(item.current("") == saved && common.current("") == saved && !common.mixed,
             "单台和多台同址都直接使用完整保存值")
    try test(item.draftValue(saved).isEmpty && item.draftValue("").isEmpty &&
             item.current(item.draftValue("")) == saved,"查看、还原、留空均不生成地址草稿")
    try test(item.draftValue(next) == next && item.current(next) == next &&
             maskedEndpoint(saved) == maskedEndpoint(next),"同主机不同参数按原值区分")
    try test(mixed.mixed && mixed.saved.isEmpty && mixed.current("").isEmpty &&
             mixed.draftValue(saved) == saved,"选中不同地址时不默认选取第一台")
    try test(UploadAddress(["",saved]).mixed && UploadAddress([]).current("").isEmpty,
             "混有未配置设备和未选择设备不误报共同地址")
    try test(UploadAddress(["https://demo.invalid/é","https://demo.invalid/e\u{301}"]).mixed,
             "按 UTF-8 字节区分原始 URL")
    let config = try Settings(Data(Practice.sample.utf8))
    let changed = try Settings(config.modified(["URL":next]))
    try test(changed.values == config.values.merging(["URL":next]) { _,b in b } &&
             changed.values["URL"]?.utf8.elementsEqual(next.utf8) == true,"写入预览只改地址并保留转义序列")
    try rejected("地址拦截嵌入凭据") {
        try validatePatch(["URL":"https://example:demo@demo.invalid/record"])
    }
    try rejected("地址仍限制 512 字节") {
        try validatePatch(["URL":"https://demo.invalid/" + String(repeating:"a",count:512)])
    }
    let desk = Desk()
    desk.draft = ["GAIN":"4"]
    let first = desk.addressInput()
    first.wrappedValue = next
    try test(desk.draft == ["GAIN":"4","URL":next], "编辑地址不改变其他设置")
    desk.undoAddress()
    first.wrappedValue = saved
    try test(desk.draft == ["GAIN":"4"],"撤销地址保留其他草稿，旧输入框不能回写")
    let reverting = desk.addressInput()
    desk.setDraft(["URL":saved],name:"Demo")
    reverting.wrappedValue = next
    try test(desk.draft == ["URL":saved],"载入模板后不会带回旧的地址输入")
    let changedSelection = desk.addressInput()
    desk.selected = ["simulated-badge"]
    changedSelection.wrappedValue = next
    try test(desk.draft == ["URL":saved],"切换设备后旧编辑器失效")
    let clearing = desk.addressInput()
    desk.clear()
    clearing.wrappedValue = next
    try test(desk.draft.isEmpty,"清空草稿后不会重新写入过期的地址")

    // A private macOS pasteboard needs a desktop session. The ordinary suite
    // works in headless build environments and never accesses any clipboard.
    guard CommandLine.arguments.contains("--clipboard") else { return }
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    func matches(_ expected:String) -> Bool {
        board.string(forType:.string)?.utf8.elementsEqual(expected.utf8) == true
    }
    try test(item.copyFullAddress("",to:board) && matches(saved),
             "独立剪贴板复制原始地址，保留端口、路径、转义及重复参数")
    try test(!mixed.copyFullAddress("",to:board) && !UploadAddress([""]).copyFullAddress("",to:board) &&
             matches(saved),"无确定地址时不覆盖剪贴板")
    try test(item.copyFullAddress(next,to:board) && matches(next) &&
             mixed.copyFullAddress(next,to:board) && matches(next),"单台和多台有新值时复制完整待写地址")
    let long = "https://demo.invalid/key/" + String(repeating:"1234567890",count:45) + "?end=1"
    try test(item.copyFullAddress(long,to:board) && matches(long),"长地址不受框内分页或遮挡影响")
}
