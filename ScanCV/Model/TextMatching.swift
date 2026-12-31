import Foundation

extension String {
    /// Folds case, accents, Arabic letter variants and punctuation, so the same name written two ways compares equal.
    var matchKey: String {
        var result = ""
        for scalar in foldedForSearch.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) || scalar == "+" || scalar == "#" {
                result.unicodeScalars.append(scalar)
            } else if !result.isEmpty, !result.hasSuffix(" ") {
                result.append(" ")
            }
        }
        return result.trimmingCharacters(in: .whitespaces)
    }

    var foldedForSearch: String {
        var result = ""
        let folded = folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en"))
        for scalar in folded.unicodeScalars {
            switch scalar.value {
            case 0x640, 0x64B...0x65F, 0x670, 0x200B...0x200F, 0x202A...0x202E, 0x2066...0x2069, 0xFEFF: continue
            case 0x622, 0x623, 0x625, 0x671: result.append("ا")
            case 0x649: result.append("ي")
            case 0x629: result.append("ه")
            case 0x660...0x669: result.unicodeScalars.append(Unicode.Scalar(scalar.value - 0x660 + 0x30)!)
            case 0x6F0...0x6F9: result.unicodeScalars.append(Unicode.Scalar(scalar.value - 0x6F0 + 0x30)!)
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    var containsArabic: Bool { unicodeScalars.contains(where: \.isArabicLetter) }

    var isMostlyArabic: Bool {
        var arabic = 0, other = 0
        for scalar in unicodeScalars where scalar.properties.isAlphabetic {
            if scalar.isArabicLetter {
                arabic += 1
            } else {
                other += 1
            }
        }
        return arabic > other
    }
}

extension Unicode.Scalar {
    var isArabicLetter: Bool {
        properties.isAlphabetic && ((0x600...0x6FF).contains(value) || (0x750...0x77F).contains(value) || (0xFB50...0xFEFC).contains(value))
    }
}
