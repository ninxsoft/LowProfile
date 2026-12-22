//
//  String+Extension.swift
//  Low Profile
//
//  Created by Nindi Gill on 8/8/20.
//

import Foundation
import RegexBuilder

extension String {
    /// The GitHub repository URL.
    static let repositoryURL: String = "https://github.com/ninxsoft/LowProfile"
    /// The GitHub repository payloads URL.
    static let payloadsURL: String = "https://raw.githubusercontent.com/ninxsoft/LowProfile/main/Low%20Profile/Payloads.yaml"
    /// The Apple Device Management documentation URL prefix.
    static let documentationPrefix: String = "https://developer.apple.com/documentation/devicemanagement/"
    /// The default Syntax Highlighting theme.
    static let syntaxHighlightingThemeDefault: String = "color-brewer"

    /// Compares the left hand side string with the right hand regular expresson string.
    ///
    /// - Parameters:
    ///   - lhs: The string to be compared.
    ///   - rhs: The regular expression to compare against.
    ///
    /// - Returns: `true` if the `lhs` string matches the `rhs` regular expression string.
    static func ~= (lhs: String, rhs: String) -> Bool {
        lhs.range(of: rhs, options: .regularExpression) != nil
    }

    /// Removes the property list header (if found) within the string.
    ///
    /// - Returns: The input string with no property list header (if found).
    func strippingPropertyListWrapper() -> String {
        let xml: String = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>"
        let doctype: String = "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">"
        let plist: String = "<plist version=\"1.0\">"

        return replacingOccurrences(of: xml, with: "")
            .replacingOccurrences(of: doctype, with: "")
            .replacingOccurrences(of: plist, with: "")
            .replacingOccurrences(of: "</plist>", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Replaces all unicode characters found within the string.
    ///
    /// - Returns: The input string with all unicode characters removed.
    func replacingUnicode() -> String {
        let regex: Regex = Regex {
            "\\U"
            Capture {
                One(.hexDigit)
                One(.hexDigit)
                One(.hexDigit)
                One(.hexDigit)
            }
        }

        let matches: [Regex<Regex<Regex<(Substring, Regex<Substring>.RegexOutput)>.RegexOutput>.RegexOutput>.Match] = matches(of: regex)
        var string: String = self

        for match in matches {
            guard
                let hexadecimal: Int = Int(String(match.output.1), radix: 16),
                let scalar: UnicodeScalar = UnicodeScalar(hexadecimal) else {
                continue
            }

            string = string.replacingOccurrences(of: match.output.0, with: String(scalar))
        }

        return string
    }

    /// Escapes line breaks within quoted values, so that multi-line values are not parsed line by line.
    ///
    /// - Returns: The input string with line breaks within quotes escaped.
    private func escapingQuotedLineBreaks() -> String {
        replacing(/"(?:[^"\\]|\\.)*"/) { match in
            match.output
                .replacingOccurrences(of: "\r", with: "\\r")
                .replacingOccurrences(of: "\n", with: "\\n")
        }
    }

    // swiftlint:disable function_body_length

    /// Converts and returns a JSON-formatted string.
    ///
    /// - Returns: A JSON-formatted string.
    func toJSONString() -> String? {
        guard !isEmpty else {
            return "{}"
        }

        let identifier: String = UUID().uuidString
        var string: String = self
        if contains("-----BEGIN PUBLIC KEY-----"), contains("-----END PUBLIC KEY-----") {
            string = string.replacingOccurrences(of: "\r", with: "")
        }

        string = string.escapingQuotedLineBreaks()

        string = string.replacingOccurrences(of: "(\n", with: "[\n")
        string = string.replacingOccurrences(of: ");\n", with: "],\n")
        string = string.replacingOccurrences(of: "};\n", with: "},\n")
        string = string.replacingOccurrences(of: ";\n", with: ",\n")

        string.enumerateLines { line, _ in
            var components: [String] = line.lowercased().contains("authorization: basic") ? [line] : line.components(separatedBy: "=")

            if components.count > 1 {
                components.insert(identifier, at: 1)
            }

            components = components.joined().components(separatedBy: identifier)

            if components.count > 1 {
                components.insert(identifier, at: 1)
            }

            for (index, component) in components.enumerated() {
                if index == 0, component ~= "^ *[a-zA-Z0-9]+ $", !(component ~= "^ *\\d+$") {
                    let firstIndex: String.Index = component.firstIndex { $0 != " " } ?? component.startIndex
                    let lastIndex: String.Index = component.lastIndex { $0 != " " } ?? component.endIndex
                    let range: Range<String.Index> = firstIndex ..< component.index(after: lastIndex)
                    components[index] = "\(component[component.startIndex ..< firstIndex])\"\(component[range])\"\(component[component.index(after: lastIndex) ..< component.endIndex])"
                } else if index == components.count - 1, component.contains(where: { $0 != "," }), !(component ~= "^ *(\\d+|\\{|\\}|\\[|\\]),?$"), !(component ~= "^ *\".*\",?$") {
                    let firstIndex: String.Index = component.firstIndex { $0 != " " } ?? component.startIndex
                    let lastIndex: String.Index = component.lastIndex { $0 != "," } ?? component.endIndex
                    let range: Range<String.Index> = firstIndex ..< component.index(after: lastIndex)
                    components[index] = "\(component[component.startIndex ..< firstIndex])\"\(component[range])\"\(component[component.index(after: lastIndex) ..< component.endIndex])"
                }
            }

            string = string.replacingOccurrences(of: line, with: components.joined())
        }

        string = string.replacingOccurrences(of: identifier, with: ":").replacing(/\: ""[^,]/, with: ": \"").replacing(/"?(\s""""\\n"""")+/, with: "\\n\\n").replacingUnicode()

        guard let data: Data = string.data(using: .utf8) else {
            return nil
        }

        do {
            guard let dictionary: [String: Any] = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else {
                return nil
            }

            let data: Data = try JSONSerialization.data(withJSONObject: dictionary, options: .prettyPrinted)
            let string: String = .init(decoding: data, as: UTF8.self)
            return string
        } catch {
            print(error.localizedDescription)
            return nil
        }
    }

    // swiftlint:enable function_body_length
}
