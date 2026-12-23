// Draws the app icon: swift scripts/icon.swift <folder.iconset>
import AppKit
let folder = CommandLine.arguments[1]
try! FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let s = CGFloat(points * scale)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(s), pixelsHigh: Int(s), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let tile = NSRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8)
        NSGradient(starting: NSColor(red: 0.22, green: 0.55, blue: 0.99, alpha: 1), ending: NSColor(red: 0.04, green: 0.32, blue: 0.82, alpha: 1))!
            .draw(in: NSBezierPath(roundedRect: tile, xRadius: s * 0.18, yRadius: s * 0.18), angle: -90)
        NSColor.white.setStroke()
        let lines = NSBezierPath()
        lines.lineWidth = s * 0.045
        lines.lineCapStyle = .round
        lines.lineJoinStyle = .round
        let low = s * 0.27, high = s * 0.73, arm = s * 0.11
        for (x, dx) in [(low, arm), (high, -arm)] { // the four corners of a selection
            for (y, dy) in [(low, arm), (high, -arm)] {
                lines.move(to: NSPoint(x: x + dx, y: y))
                lines.line(to: NSPoint(x: x, y: y))
                lines.line(to: NSPoint(x: x, y: y + dy))
            }
        }
        for (y, end) in [(0.59, 0.62), (0.5, 0.62), (0.41, 0.53)] { // three lines of text
            lines.move(to: NSPoint(x: s * 0.38, y: s * y))
            lines.line(to: NSPoint(x: s * end, y: s * y))
        }
        lines.stroke()
        NSGraphicsContext.current!.flushGraphics()
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(folder)/icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"))
    }
}
