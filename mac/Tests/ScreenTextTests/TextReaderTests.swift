import AppKit
import XCTest
@testable import ScreenText

final class TextReaderTests: XCTestCase {
    /// Draws text the way a screenshot would show it.
    private func picture(_ text: String, size: CGFloat = 26, dark: Bool = false, mono: Bool = false, width: Int = 1200, height: Int = 300) -> CGImage {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        (dark ? NSColor(white: 0.1, alpha: 1) : .white).setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: .regular) : .systemFont(ofSize: size)
        NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: dark ? NSColor.white : .black])
            .draw(in: NSRect(x: 20, y: 10, width: width - 40, height: height - 20))
        NSGraphicsContext.restoreGraphicsState()
        return rep.cgImage!
    }

    private func check(_ text: String, size: CGFloat = 26, dark: Bool = false, mono: Bool = false, line: UInt = #line) throws {
        XCTAssertEqual(try TextReader.read(picture(text, size: size, dark: dark, mono: mono)), text, line: line)
    }

    func testPlainText() throws { try check("Take a screenshot and copy the text.\nPrice: $1,249.00 (incl. 15% tax)") }
    func testDarkMode() throws { try check("Dark mode works too.\nSecond line here.", dark: true) }
    func testSmallText() throws { try check("Small print is the hardest part to read.\nIt still has to be right.", size: 13) }
    func testLinksAndCommandsAreNotCorrected() throws { try check("https://example.com/a_b?x=1&y=2\ngit commit --amend\nuser@example.com", mono: true) }
    func testNoText() throws { XCTAssertEqual(try TextReader.read(picture("")), "") }

    func testPiecesOnOneLineStayTogether() {
        func piece(_ t: String, _ x: Double, _ y: Double) -> TextReader.Piece { .init(text: t, box: CGRect(x: x, y: y, width: 0.2, height: 0.05)) }
        XCTAssertEqual(TextReader.layOut([piece("$5", 0.7, 0.805), piece("Milk", 0.1, 0.1), piece("Bread", 0.1, 0.8), piece("$2", 0.7, 0.1)]), "Bread $5\nMilk $2")
    }

    func testJoinLines() {
        XCTAssertEqual(TextReader.joinLines("A long sen-\ntence over\nthree lines.\n\nNext one\n- item a\n- item b\nmore"), "A long sentence over three lines.\n\nNext one\n- item a\n- item b more")
        XCTAssertEqual(TextReader.joinLines("Only one"), "Only one")
    }
}
