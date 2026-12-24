import AppKit

extension UploadAddress {
    /// Only an explicit copy action calls this. Never copy the rendered mask.
    func copyFullAddress(_ replacement:String, to board:NSPasteboard) -> Bool {
        let value = current(replacement)
        guard !value.isEmpty else { return false }
        board.clearContents()
        return board.setString(value,forType:.string)
    }
}
