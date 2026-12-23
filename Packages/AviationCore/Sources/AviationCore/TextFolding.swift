import Foundation

public enum TextFolding {
    private static let replacements: [Unicode.Scalar: String] = {
        let pairs = """
        àa áa âa ãa äa åa āa ăa ąa çc ćc ĉc ċc čc ďd đd
        èe ée êe ëe ēe ėe ęe ěe ĝg ğg ġg ģg ĥh ħh ìi íi îi ïi ĩi īi įi ıi
        ĵj ķk ĺl ļl ľl łl ńn ņn ňn ñn òo óo ôo õo öo øo ōo őo
        ŕr ŗr řr śs ŝs şs šs ţt ťt ŧt ùu úu ûu üu ũu ūu ŭu ůu űu ųu
        ŵw ýy ŷy ÿy źz żz žz
        """
        var table: [Unicode.Scalar: String] = [:]
        for group in pairs.split(separator: " ") {
            let characters = Array(group)
            guard characters.count == 2, let source = characters[0].unicodeScalars.first else { continue }
            table[source] = String(characters[1])
        }
        table["æ".unicodeScalars.first!] = "ae"
        table["œ".unicodeScalars.first!] = "oe"
        table["ß".unicodeScalars.first!] = "ss"
        table["ð".unicodeScalars.first!] = "d"
        table["þ".unicodeScalars.first!] = "th"
        table["ı".unicodeScalars.first!] = "i"
        return table
    }()

    public static func fold(_ text: String) -> String {
        let lowered = text.lowercased()
        var output = String()
        output.reserveCapacity(lowered.unicodeScalars.count)
        for scalar in lowered.unicodeScalars {
            if let replacement = replacements[scalar] {
                output.append(contentsOf: replacement)
            } else {
                output.unicodeScalars.append(scalar)
            }
        }
        return output
    }

    static func words(in foldedText: String) -> [String] {
        foldedText.split { character in
            !(character.isLetter || character.isNumber)
        }.map(String.init)
    }
}
