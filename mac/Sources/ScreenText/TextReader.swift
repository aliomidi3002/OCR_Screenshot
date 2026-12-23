import CoreGraphics
import Vision

/// Reads the English text in a picture with the reader built into macOS. Works offline; nothing leaves the Mac.
public enum TextReader {
    public static func read(_ image: CGImage) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        // "Correcting" words would change code, links and names.
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image).perform([request])
        let pieces = (request.results ?? []).compactMap { found in
            found.topCandidates(1).first.map { Piece(text: $0.string, box: found.boundingBox) }
        }
        return layOut(pieces)
    }

    /// A run of text and where it is, in fractions of the picture with the origin at the bottom left.
    struct Piece {
        var text: String
        var box: CGRect
    }

    /// Puts pieces that stand next to each other on one line, and lines from top to bottom.
    static func layOut(_ pieces: [Piece]) -> String {
        var lines: [[Piece]] = []
        for piece in pieces.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let line = lines.indices.last, let first = lines[line].first,
               abs(first.box.midY - piece.box.midY) < min(first.box.height, piece.box.height) / 2 {
                lines[line].append(piece)
            } else {
                lines.append([piece])
            }
        }
        return lines
            .map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " ") }
            .joined(separator: "\n")
    }

    /// Joins the lines of a paragraph; empty lines, list items and words split with a hyphen are respected.
    public static func joinLines(_ text: String) -> String {
        var out = ""
        for line in text.split(separator: "\n", omittingEmptySubsequences: false).map({ $0.trimmingCharacters(in: .whitespaces) }) {
            let startsItem = line.range(of: #"^([-•*]|\d+[.)])\s"#, options: .regularExpression) != nil
            if out.isEmpty || out.hasSuffix("\n") { out += line }
            else if line.isEmpty { out += "\n\n" }
            else if startsItem { out += "\n" + line }
            else if out.range(of: #"\p{Ll}-$"#, options: .regularExpression) != nil, line.first?.isLowercase == true { out = out.dropLast() + line }
            else { out += " " + line }
        }
        return out
    }
}
