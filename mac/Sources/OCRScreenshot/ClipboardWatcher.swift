import AppKit

/// Notices when a screenshot lands on the clipboard (⌃⇧⌘4). The user takes it with macOS itself, so this app never
/// looks at the screen and needs no permission for it.
final class ClipboardWatcher {
    private let clipboard: NSPasteboard
    private let found: (Data, Int) -> Void
    private var seen: Int
    private var timer: Timer?

    init(_ clipboard: NSPasteboard = .general, found: @escaping (Data, Int) -> Void) {
        self.clipboard = clipboard
        self.found = found
        seen = clipboard.changeCount
        let timer = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in self?.check() }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common) // also while a menu is open
        self.timer = timer
    }

    private func check() {
        guard clipboard.changeCount != seen else { return }
        seen = clipboard.changeCount
        if let picture = screenshot() { found(picture, seen) }
    }

    /// A screenshot is only a picture. Pictures copied from a web page or a document come with a link, text or a file,
    /// and are left alone.
    private func screenshot() -> Data? {
        guard let items = clipboard.pasteboardItems, items.count == 1, let item = items.first else { return nil }
        let other: [NSPasteboard.PasteboardType] = [.string, .html, .rtf, .rtfd, .URL, .fileURL, .pdf]
        guard !item.types.contains(where: other.contains) else { return nil }
        return [.png, .tiff].lazy.compactMap { item.data(forType: $0) }.first
    }

    /// Nothing else was copied since.
    func isStill(_ count: Int) -> Bool { clipboard.changeCount == count }

    func putPicture(_ picture: Data) {
        let isPNG = picture.starts(with: [0x89, 0x50, 0x4E, 0x47])
        put { $0.setData(picture, forType: isPNG ? .png : .tiff) }
    }

    /// Puts something on the clipboard without taking it for a new screenshot.
    func put(_ write: (NSPasteboard) -> Void) {
        clipboard.clearContents()
        write(clipboard)
        seen = clipboard.changeCount
    }
}
