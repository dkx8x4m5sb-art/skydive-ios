import Foundation
import SwiftUI

// Runtime-built strings are not automatically localized by SwiftUI. These
// helpers route stored status text and computed view strings through the
// bundle's Localizable.strings table.
func L10n(_ key: String) -> String {
    NSLocalizedString(key, comment: "")
}

func L10nKey(_ key: String) -> LocalizedStringKey {
    LocalizedStringKey(key)
}
