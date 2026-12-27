import Foundation

/// Un testo da far leggere a qualcuno, nella sua lingua. Si scrive in italiano; le traduzioni stanno in Localizable.xcstrings.
nonisolated func L(_ testo: String.LocalizationValue) -> String { String(localized: testo) }
