// The width table of src/core/title-columns.sh: how wide each character of a title is in the font of the macOS menus, where
// the Window menu stacks the titles of all windows. Apple can change that font with any macOS version.
//
// Usage (macOS with the Swift tools):
//   swift scripts/measure-title-widths.swift            prints the table
//   swift scripts/measure-title-widths.swift --check    exit 1 when the table in title-columns.sh no longer fits the font
//   swift scripts/measure-title-widths.swift --write    puts the table into title-columns.sh
//   swift scripts/measure-title-widths.swift --offsets <file>
//       For aligned titles, one per line: the title and then some of its parts from left to right, separated by tabs.
//       Prints for each part where it starts in the menu font and where it ends in the tab font, in points.

import AppKit

let menu = NSFont.menuFont(ofSize: 0), tab = NSFont.systemFont(ofSize: 11)

func line(_ text: String, _ font: NSFont) -> CTLine {
    CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
}
func width(_ text: String) -> Int {
    Int((CTLineGetTypographicBounds(line(text, menu), nil, nil, nil) * 100).rounded())
}
func width(_ codes: [Int]) -> [Int] { codes.map { width(String(Character(UnicodeScalar(UInt32($0))!))) } }

// Everything else counts as an emoji (title-columns.sh). The padding goes from wide to narrow.
let ascii = width(Array(32...126)), latin = width(Array(0xA0...0x17F))
let padding = [0x2003, 0x2002, 0x2004, 0x2005, 0x2006, 0x2009, 0x200A]
var special: [(Int, Int)] = []
for code in [0x2013, 0x2014, 0x2022, 0x2026, 0x2387] { special.append((code, width([code])[0])) }

// The first character of an agent's face carries what the font's kerning changes in the whole face
let faces = ["Ǝ[🟧 🟧]E", "ʕ🟧ᴥ🟧ʔ", "ฅ^🟧ﻌ🟧^ฅ"]
func known(_ code: Int) -> Int? {
    if (32...126).contains(code) { return ascii[code - 32] }
    if (0xA0...0x17F).contains(code) { return latin[code - 0xA0] }
    return special.first { $0.0 == code }?.1
}
for face in faces {
    let codes = face.unicodeScalars.map { Int($0.value) }
    for code in codes.dropFirst() where known(code) == nil && code < 0x1F000 && code != codes[0] {
        special.append((code, width([code])[0]))
    }
    let first = codes[0], times = codes.filter { $0 == first }.count
    let others = codes.filter { $0 != first }.reduce(0) { $0 + (known($1) ?? 1900) }
    special.append((first, (width(face) - others) / times))
}

// The font moves some pairs closer together or apart, up to 2 points ("_1", "7…"). Characters that do so alike share a class,
// class 0 does nothing. Only for what names are made of: the ends of the ASCII table, with … as its last entry.
let paired = Set(" abcdefghijklmnopqrstuvwxyz0123456789-_./…")
let characters = (32...126).map { Character(UnicodeScalar($0)!) } + ["…"], single = characters.map { width(String($0)) }
let kerning = characters.enumerated().map { left in
    characters.enumerated().map { right -> Int in
        guard paired.contains(left.element), paired.contains(right.element) else { return 0 }
        let moved = width(String([left.element, right.element])) - single[left.offset] - single[right.offset]
        return abs(moved) <= 2 ? 0 : moved    // rounding
    }
}
func classes(_ lines: [[Int]]) -> (of: [Int], kinds: [[Int]]) {
    var kinds = [[Int](repeating: 0, count: lines[0].count)]
    let of = lines.map { line -> Int in
        if let same = kinds.firstIndex(where: { zip($0, line).allSatisfy { abs($0 - $1) <= 8 } }) { return same }
        kinds.append(line)
        return kinds.count - 1
    }
    return (of, kinds)
}
let left = classes(kerning), right = classes(characters.indices.map { column in left.kinds.map { $0[column] } })
let pairs = left.kinds.indices.flatMap { row in right.kinds.map { $0[row] } }

func rows(_ name: String, _ values: [Int]) -> String {
    var text = "\(name)=(", length = text.count
    for (index, value) in values.enumerated() {
        let piece = (index == 0 ? "" : " ") + String(value)
        if length + piece.count > 116 { text += "\n   "; length = 3 }
        text += piece; length += piece.count
    }
    return text + ")"
}
let table = [rows("_TAVS_WIDTHS_ASCII", ascii), rows("_TAVS_WIDTHS_LATIN", latin),
             rows("_TAVS_WIDTHS_PADDING", width(padding)),
             rows("_TAVS_KERNING_LEFT", left.of), rows("_TAVS_KERNING_RIGHT", right.of),
             "_TAVS_KERNING_COLUMNS=\(right.kinds.count)", rows("_TAVS_KERNING", pairs),
             "_TAVS_WIDTHS_OTHER=\" " + special.map { "\($0.0):\($0.1)" }.joined(separator: " ") + " \""].joined(separator: "\n")

let arguments = Array(CommandLine.arguments.dropFirst())
let target = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("src/core/title-columns.sh")
let begin = "# >>> widths (scripts/measure-title-widths.swift --write)\n", end = "\n# <<< widths"

func stop(_ text: String) -> Never { FileHandle.standardError.write((text + "\n").data(using: .utf8)!); exit(1) }

switch arguments.first {
case nil:
    print(table)
case "--check", "--write":
    guard var text = try? String(contentsOf: target, encoding: .utf8), let from = text.range(of: begin),
          let to = text.range(of: end, range: from.upperBound..<text.endIndex) else { stop("No width table in \(target.path)") }
    let inner = from.upperBound..<to.lowerBound
    if arguments[0] == "--write" {
        text.replaceSubrange(inner, with: table)
        do { try text.write(to: target, atomically: false, encoding: .utf8) } catch { stop("\(error)") }
        break
    }
    // Rounding may differ by a hundredth of a point; five of them add up to nothing one can see
    let digits = { (text: String) in text.split { !$0.isNumber }.compactMap { Int($0) } }
    let old = digits(String(text[inner])), new = digits(table)
    guard old.count == new.count else { stop("The width table has \(old.count) numbers instead of \(new.count).") }
    let changed = zip(old, new).filter { abs($0 - $1) > 5 }.count
    guard changed == 0, abs(width("🟧") - 1900) <= 5 else {
        stop("The menu font has changed: \(changed) widths differ. Run this script with --write.")
    }
    print("The width table fits the menu font.")
case "--offsets":
    guard arguments.count == 2, let text = try? String(contentsOfFile: arguments[1], encoding: .utf8) else { stop("No file") }
    for row in text.split(separator: "\n") {
        let parts = row.components(separatedBy: "\t"), title = parts[0] as NSString
        let inMenu = line(parts[0], menu), inTab = line(parts[0], tab)
        var from = 0, result: [String] = []
        for part in parts.dropFirst() {
            let place = title.range(of: part, options: .literal, range: NSRange(location: from, length: title.length - from))
            guard !part.isEmpty, place.location != NSNotFound else { result.append("-\t-"); continue }
            from = place.location + place.length
            result.append(String(format: "%.2f\t%.2f", CTLineGetOffsetForStringIndex(inMenu, place.location, nil),
                                 CTLineGetOffsetForStringIndex(inTab, from, nil)))
        }
        print(result.joined(separator: "\t"))
    }
default:
    stop("Usage: measure-title-widths.swift [--check | --write | --offsets <file>]")
}
