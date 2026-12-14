import Foundation

/// Apps whose copies are never stored (decision 030). Editable in Settings (M4).
enum ExclusionList {
    static let defaultsKey = "excludedBundleIDs"

    static let defaultBundleIDs: [String] = [
        "com.1password.1password",      // 1Password 8
        "com.agilebits.onepassword7",   // 1Password 7
        "com.bitwarden.desktop",        // Bitwarden
        "com.apple.keychainaccess",     // Keychain Access
        "com.apple.Passwords",          // Passwords.app
    ]

    static func current(_ defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: defaultsKey) ?? defaultBundleIDs)
    }
}
