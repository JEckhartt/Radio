import Foundation

extension String {
    /// Kleine letters, zonder accenten.
    var folded: String {
        folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    var words: [String] {
        folded.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// Alleen letters en cijfers, om namen te vergelijken.
    var squashed: String { words.joined() }

    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
