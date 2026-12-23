import Foundation

/// TeX ignores ordinary math whitespace. Keep text groups and command boundaries intact.
public enum LatexWhitespace {
    /// Turn a sequence of delimited equations into one math body. Keep unrecognised
    /// or incomplete input untouched so a preview failure never silently drops source.
    public static func mathBody(_ source: String) -> String {
        let source = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard source.count <= 8000 else { return source }
        let input = Array(source)
        var index = 0, rows: [String] = []
        func starts(_ token: String, at offset: Int) -> Bool {
            input.dropFirst(offset).starts(with: Array(token))
        }
        while index < input.count {
            while index < input.count && input[index].isWhitespace { index += 1 }
            guard index < input.count else { break }
            let pairs = [(#"\("#, #"\)"#), (#"\["#, #"\]"#), ("$$", "$$"), ("$", "$")]
            guard let (open, close) = pairs.first(where: { starts($0.0, at: index) }) else { return source }
            index += open.count
            let start = index
            var depth = 0
            while index < input.count {
                if depth == 0 && starts(close, at: index) { break }
                if starts(#"\verb"#, at: index), let end = verbatimEnd(input, after: index + 5) {
                    index = end
                    continue
                }
                if input[index] == "%" {
                    while index < input.count && !input[index].isNewline { index += 1 }
                    continue
                }
                if input[index] == "\\" { index = min(input.count, index + 2); continue }
                if input[index] == "{" { depth += 1 }
                if input[index] == "}" { depth -= 1 }
                guard depth >= 0 else { return source }
                index += 1
            }
            guard index < input.count, depth == 0 else { return source }
            var row = String(input[start..<index])
            guard !row.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return source }
            index += close.count
            // Outside maths only literal annotations and escaped punctuation are understood.
            var annotation = ""
            let escapedPunctuation = "{}$#%&_"
            while index < input.count && !pairs.contains(where: { starts($0.0, at: index) }) {
                if input[index] == "\\" {
                    guard index + 1 < input.count, escapedPunctuation.contains(input[index + 1]) else { return source }
                    index += 1
                }
                annotation.append(input[index])
                index += 1
            }
            annotation = annotation.trimmingCharacters(in: .whitespacesAndNewlines)
            if !annotation.isEmpty {
                var escaped = ""
                for character in annotation {
                    switch character {
                    case "{", "}", "$", "#", "%", "&", "_": escaped += "\\" + String(character)
                    case "~": escaped += #"\textasciitilde{}"#
                    case "^": escaped += #"\textasciicircum{}"#
                    default: escaped.append(character.isNewline ? " " : character)
                    }
                }
                row += #"\quad\text{"# + escaped + "}"
            }
            rows.append(row)
        }
        guard !rows.isEmpty else { return source }
        return rows.count == 1 ? rows[0] : #"\begin{gathered}"# + rows.joined(separator: "\n\\\\\n") + #"\end{gathered}"#
    }
    /// OCR can return a complete Markdown code fence around one equation.
    public static func previewBody(_ source: String) -> String {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = trimmed.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        let fence = "```"
        let languages = [fence, fence + "latex", fence + "tex", fence + "math"]
        if lines.count >= 3, let first = lines.first, let last = lines.last,
           languages.contains(first.trimmingCharacters(in: .whitespaces).lowercased()),
           last.trimmingCharacters(in: .whitespaces) == fence,
           !lines.dropFirst().dropLast().contains(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix(fence) }) {
            return mathBody(lines.dropFirst().dropLast().joined(separator: "\n"))
        }
        return mathBody(source)
    }

    private static func verbatimEnd(_ input: [Character], after command: Int) -> Int? {
        var index = command
        if index < input.count, input[index] == "*" { index += 1 }
        guard index < input.count, !input[index].isWhitespace,
              !(input[index].isASCII && input[index].isLetter) else { return nil }
        let delimiter = input[index]
        index += 1
        while index < input.count && !input[index].isNewline {
            if input[index] == delimiter { return index + 1 }
            index += 1
        }
        return nil
    }

    public static let standardOperators: Set<String> = ["sin", "cos", "tan", "cot", "sec", "csc", "sinh", "cosh", "tanh", "coth", "arcsin", "arccos", "arctan", "log", "ln", "lg", "exp", "lim", "liminf", "limsup", "injlim", "projlim", "sup", "inf", "max", "min", "det", "gcd", "arg", "deg", "dim", "hom", "ker", "Pr"]
    public static func operatorText(_ name: String) -> String {
        ["liminf": "lim inf", "limsup": "lim sup", "injlim": "inj lim", "projlim": "proj lim"][name] ?? name
    }
    public static func compact(_ source: String) -> String {
        let input = Array(source.trimmingCharacters(in: .whitespacesAndNewlines))
        guard input.count <= 100_000 else { return source }
        let textCommands: Set<String> = [
            "text", "textnormal", "textrm", "textsf", "texttt", "textmd", "textbf", "textup", "textit", "textsc", "textsl",
            "emph", "mbox", "hbox", "operatorname", "ce", "pu", "ch", "chemfig"
        ]
        func letter(_ c: Character) -> Bool { c.isASCII && c.isLetter }
        var output = "", i = 0, control = false, textGroup = false, operatorGroup = false
        while i < input.count {
            let c = input[i]
            if c == "%" { // Preserve TeX comments and their terminating newline.
                while i < input.count, input[i] != "\n" { output.append(input[i]); i += 1 }
                if i < input.count { output.append("\n"); i += 1 }; control = false; continue
            }
            if c.isWhitespace {
                while i < input.count, input[i].isWhitespace { i += 1 }
                if control, i < input.count, letter(input[i]) { output.append(" ") }
                continue
            }
            if textGroup, c == "{" {
                let start = i; var depth = 0
                repeat {
                    if input[i] == "\\", i + 1 < input.count { i += 2; continue }
                    if input[i] == "{" { depth += 1 }
                    if input[i] == "}" { depth -= 1 }
                    i += 1
                } while i < input.count && depth > 0
                guard depth == 0 else { return source }
                let body = String(input[(start + 1)..<(i - 1)])
                let name = body.filter { !$0.isWhitespace }
                if operatorGroup, output.hasSuffix("\\operatorname"), standardOperators.contains(name), body.allSatisfy({ $0.isWhitespace || ($0.isASCII && $0.isLetter) }) {
                    output = String(output.dropLast("\\operatorname".count)) + "\\" + name
                    if i < input.count, letter(input[i]) { output.append(" ") }
                    control = true
                } else { output += String(input[start..<i]); control = false }
                textGroup = false; operatorGroup = false; continue
            }
            if textGroup, c == "*" { output.append(c); i += 1; control = false; operatorGroup = false; continue }
            textGroup = false
            if c == "\\", i + 1 < input.count {
                output.append(c); i += 1
                if letter(input[i]) {
                    let start = i
                    while i < input.count, letter(input[i]) { output.append(input[i]); i += 1 }
                    let name = String(input[start..<i])
                    if name == "verb", let end = verbatimEnd(input, after: i) {
                        output += String(input[i..<end])
                        i = end
                        control = false
                    } else {
                        control = true
                        textGroup = textCommands.contains(name)
                        operatorGroup = name == "operatorname"
                    }
                } else { output.append(input[i]); i += 1; control = false }
                continue
            }
            output.append(c); i += 1; control = false
        }
        return output
    }
}
