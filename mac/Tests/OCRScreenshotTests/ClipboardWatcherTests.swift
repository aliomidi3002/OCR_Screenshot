import AppKit
import XCTest
@testable import OCRScreenshot

/// Uses a clipboard of its own, so running the tests leaves yours alone.
final class ClipboardWatcherTests: XCTestCase {
    private let clipboard = NSPasteboard.withUniqueName()
    private let picture = Data([1, 2, 3])
    private var found: [Int] = []
    private lazy var watcher = ClipboardWatcher(clipboard) { [unowned self] _, count in found.append(count) }

    override func setUp() { _ = watcher }
    override func tearDown() { clipboard.releaseGlobally() }

    private func wait() { RunLoop.main.run(until: Date() + 0.6) }
    private func copy(_ types: [NSPasteboard.PasteboardType]) {
        let item = NSPasteboardItem()
        types.forEach { item.setData(picture, forType: $0) }
        clipboard.clearContents()
        clipboard.writeObjects([item])
    }

    func testScreenshotIsNoticedAndKept() {
        copy([.png]); wait()
        XCTAssertEqual(found.count, 1)
        XCTAssertTrue(watcher.isStill(found[0]))
        XCTAssertEqual(clipboard.data(forType: .png), picture)
        watcher.put { $0.setString("hello", forType: .string) }; wait()
        XCTAssertEqual(clipboard.string(forType: .string), "hello")
        XCTAssertNil(clipboard.data(forType: .png))
        XCTAssertEqual(found.count, 1)
    }

    func testNewerCopyIsNoticed() {
        copy([.tiff]); wait()
        clipboard.clearContents(); clipboard.setString("mine", forType: .string)
        XCTAssertFalse(watcher.isStill(found[0]))
    }

    func testOtherCopiesAreIgnored() {
        for types: [NSPasteboard.PasteboardType] in [[.string], [.png, .html], [.tiff, .URL], [.png, .fileURL]] { copy(types); wait() }
        XCTAssertEqual(found, [])
    }

    func testPictureCopiedAgainIsNotRead() {
        let png = Data([0x89, 0x50, 0x4E, 0x47, 1])
        watcher.putPicture(png); wait()
        XCTAssertEqual(clipboard.data(forType: .png), png)
        watcher.putPicture(picture); wait()
        XCTAssertEqual(clipboard.data(forType: .tiff), picture)
        XCTAssertEqual(found, [])
    }
}
