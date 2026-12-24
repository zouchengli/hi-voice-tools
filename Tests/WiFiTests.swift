import Foundation

func testWiFiFields() throws {
    let settings = try Settings(Data(Practice.sample.utf8))
    let original = settings.values
    let single = WiFiSlot(1,configurations:[original])
    let other = original.merging(["SSID1":"Other Shop"]) { _,new in new }
    var draft:Patch = ["DIVIDE":"2"]
    try test(single.displayedName(draft) == "DemoGuest" && single.hasPassword, "已保存的网络名直接作为输入框值")
    try test(draft.count == 1 && !draft.keys.contains(where:networks.contains),"展示 Wi-Fi 不带入凭据或增加草稿")
    try test(WiFiSlot(2,configurations:[original]).displayedName(draft).isEmpty &&
             WiFiSlot(3,configurations:[original]).status == tr("value.unset"), "其余空网络保持未设置")
    try test(WiFiSlot(1,configurations:[]).displayedName(draft).isEmpty &&
             WiFiSlot(3,configurations:[[:]]).status == tr("value.missing"),"未选设备与不支持此字段分别呈现")
    let matching = WiFiSlot(1,configurations:[original,original])
    let mixed = WiFiSlot(1,configurations:[original,other])
    try test(matching.displayedName(draft) == "DemoGuest" && !matching.mixed,"相同名称可批量核对")
    try test(mixed.mixed && mixed.displayedName(draft).isEmpty && !mixed.hasPassword,"名称不同不借用首台设备的名称")
    try test(WiFiSlot(1,configurations:[original,["SSID1":""]]).mixed &&
             WiFiSlot(1,configurations:[original,[:]]).mixed,"已配置、未配置或缺失不能误报为同名")
    try test(WiFiSlot(1,configurations:[["SSID1":"é"],["SSID1":"e\u{301}"]]).mixed,"按 UTF-8 字节区分网络")
    single.editName("DemoGuest",in:&draft)
    try test(draft == ["DIVIDE":"2"],"改回原名称不会产生无效变更")
    single.editName("New_网络",in:&draft)
    try test(single.nameBeforeEdit(draft) == "DemoGuest", "更换网络后保留原名称用于对照")
    try test(single.displayedName(draft) == "New_网络" && draft["PASSWORD1"] == nil, "改名不复用已存密码")
    try rejected("换网时必须提供新密码") { try validatePatch(draft) }
    single.editPassword("example-000",in:&draft)
    let next = try Settings(settings.modified(draft))
    try test(next.values["SSID1"] == "New_网络" && next.values["PASSWORD1"] == "example-000" &&
             next.values["URL"] == original["URL"] && next.values["SSID2"] == original["SSID2"],"只修改选定组与原有草稿")
    let diff = Difference("SSID1",original["SSID1"],next.values["SSID1"])
    let secret = Difference("PASSWORD1",original["PASSWORD1"],next.values["PASSWORD1"])
    try test(diff.before == "DemoGuest" && diff.after == "New_网络" && !secret.before.contains("demo-only") &&
             !secret.after.contains("example-000"), "核对新旧 SSID，密码保持隐藏")
    single.reset(&draft)
    try test(single.displayedName(draft) == "DemoGuest" && draft == ["DIVIDE":"2"],"单组撤销恢复显示，保留其他草稿")
    single.editPassword("example-111",in:&draft)
    try test(single.nameBeforeEdit(draft) == nil && matching.nameBeforeEdit(draft) == nil,
             "单选或批量只改密码不另起一行显示相同网络名")
    let updated = try Settings(settings.modified(draft))
    try test(updated.values["SSID1"] == original["SSID1"] && updated.values["PASSWORD1"] == "example-111",
             "只换密码时使用界面显示的名称")
    single.editPassword("",in:&draft)
    try test(draft == ["DIVIDE":"2"], "撤回密码不残留自动配对的网络名")
    single.editName("Different",in:&draft)
    single.editName("",in:&draft)
    try test(draft == ["DIVIDE":"2"] && single.displayedName(draft) == "DemoGuest",
             "清空名称保留设备原值")
    mixed.editPassword("example-222",in:&draft)
    try test(draft["SSID1"] == nil && single.displayedName(draft).isEmpty,"切换选择不把未配对的新密码绑定到别台设备")
    try rejected("多选混合名称时不能仅覆盖密码") { try validatePatch(draft) }
    mixed.editName("Group",in:&draft)
    try test(mixed.nameBeforeEdit(draft) == tr("value.mixed"), "多台异名改成同名时显示原有差异")
    try test(try Settings(settings.modified(draft)).values["SSID1"] == "Group","多选明确输入同一名称后可生成预览")
    mixed.reset(&draft)
    let spare = WiFiSlot(2,configurations:[original])
    spare.editName("Other Shop",in:&draft)
    spare.editPassword("example-333",in:&draft)
    try test(spare.nameBeforeEdit(draft) == nil, "新建网络不另外显示空的旧值")
    let updatedSpare = try Settings(settings.modified(draft))
    try test(updatedSpare.values["SSID2"] == "Other Shop" && updatedSpare.values["SSID1"] == original["SSID1"] &&
             updatedSpare.values["PASSWORD1"] == original["PASSWORD1"],"编辑空组不影响第一组")
}

func testWiFiPasswordReview() throws {
    let config = try Settings(Data(Practice.sample.utf8))
    let saved = config.values
    let slot = WiFiSlot(1,configurations:[saved])
    let original:Patch = ["GAIN":"4"]
    var draft = original
    let reveal = slot.passwordTarget(draft)
    try test(reveal == .saved(key:"PASSWORD1") && slot.revealedPassword(nil,draft:draft) == nil,
             "有保存值才提供查看入口，默认不显示密码")
    try test(slot.revealedPassword(reveal,draft:draft) == "demo-only-123" && draft == original,
             "点眼睛只读核对模拟工牌保存值，不加入草稿")
    let updated = try Settings(config.modified(draft))
    try test(updated.values["PASSWORD1"] == saved["PASSWORD1"] && updated.values["SSID1"] == saved["SSID1"],
             "查看后只改录音参数不影响网络")
    let variants:[Patch] = [[:],["SSID1":"Cafe"],["PASSWORD1":"orphan"],["SSID1":"Cafe","PASSWORD1":""]]
    try test(variants.allSatisfy { WiFiSlot(1,configurations:[$0]).passwordTarget(draft) == nil } &&
             WiFiSlot(1,configurations:[]).passwordTarget(draft) == nil, "空组、缺少字段或未选设备不显示已存密码")
    let distinct = saved.merging(["PASSWORD1":"different-demo-password"]) { _,new in new }
    let batch = WiFiSlot(1,configurations:[saved,distinct])
    try test(batch.passwordTarget(draft) == nil && batch.revealedPassword(reveal,draft:draft) == nil &&
             WiFiSlot(1,configurations:[saved,saved]).passwordTarget(draft) == nil,
             "多选同名工牌不取任一台的已存密码")
    let secondary = WiFiSlot(2,configurations:[["SSID2":"Office","PASSWORD2":"demo-only-456"]])
    try test(secondary.revealedPassword(reveal,draft:draft) == nil &&
             secondary.revealedPassword(secondary.passwordTarget(draft),draft:draft) == "demo-only-456",
             "展开另一组不会带出第一组密码")
    slot.editName("New Coffee Shop",in:&draft)
    try test(slot.passwordTarget(draft) == nil && slot.revealedPassword(reveal,draft:draft) == nil,
             "改名后不在新网络下展示旧密码")
    let input = "draft-{0}-%@:" + String(repeating:"x",count:50)
    slot.editPassword(input,in:&draft)
    let replacement = slot.passwordTarget(draft)
    try test(replacement == .draft(key:"PASSWORD1") && slot.revealedPassword(reveal,draft:draft) == nil &&
             slot.revealedPassword(nil,draft:draft) == nil && slot.revealedPassword(replacement,draft:draft) == input,
             "新密码需单独点开，长密码和特殊字符原样显示")
    try test(batch.revealedPassword(replacement,draft:draft) == input &&
             secondary.revealedPassword(replacement,draft:draft) == nil, "批量输入只查看当前组的新密码")
    try test(!present("PASSWORD1",input).contains(input) &&
             !Difference("PASSWORD1",saved["PASSWORD1"],input).after.contains(input), "点开后变更预览仍隐藏密码")
    slot.reset(&draft)
    try test(draft == original && slot.revealedPassword(replacement,draft:draft) == nil &&
             slot.passwordTarget(draft) == reveal, "撤销新密码不会自动展开已存密码")
    let empty = WiFiSlot(3,configurations:[saved])
    empty.editPassword("Demo-Only-Typed",in:&draft)
    try test(empty.revealedPassword(empty.passwordTarget(draft),draft:draft) == "Demo-Only-Typed" &&
             slot.revealedPassword(empty.passwordTarget(draft),draft:draft) == nil, "空组可核对刚输入的密码")
}
