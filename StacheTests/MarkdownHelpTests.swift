import Foundation
import Testing
@testable import Stache

/// The markdown help only shows syntax the editor really styles (decision 049).
@MainActor
struct MarkdownHelpTests {
    @Test func everyHintIsStyledAsShown() {
        for hint in MarkdownHelp.hints {
            guard let style = hint.style else { continue }
            let spans = MarkdownStyler.styleLine(hint.syntax, fence: hint.fence)
            #expect(spans.contains { $0.style == style }, "\(hint.syntax) should be styled as \(style)")
        }
    }

    @Test func theEscapeExampleStaysPlain() {
        let hint = MarkdownHelp.hints.first { $0.style == nil }
        #expect(hint != nil)
        let spans = MarkdownStyler.styleLine(hint?.syntax ?? "", fence: .none)
        #expect(!spans.contains { $0.style == .italic })
    }

    @Test func hintsAreUnique() {
        let ids = MarkdownHelp.hints.map(\.id)
        #expect(Set(ids).count == ids.count)
    }
}
