import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Editable list of apps whose copies are never stored. Saves to the same key `ExclusionList` reads.
struct ExcludedAppsEditor: View {
    @State private var bundleIDs: [String] = Array(ExclusionList.current()).sorted()
    @State private var selection: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            List(selection: $selection) {
                ForEach(bundleIDs, id: \.self) { id in
                    AppRow(bundleID: id).tag(id)
                }
            }
            .frame(height: 150)
            .listStyle(.bordered(alternatesRowBackgrounds: true))

            HStack(spacing: 0) {
                Button { addApps() } label: { Image(systemName: "plus").frame(width: 20, height: 18) }
                    .help("Add an app")
                Button { remove() } label: { Image(systemName: "minus").frame(width: 20, height: 18) }
                    .disabled(selection == nil)
                    .help("Remove the selected app")
                Spacer()
                Button("Restore Defaults") { save(ExclusionList.defaultBundleIDs) }
                    .controlSize(.small)
            }
            .buttonStyle(.borderless)
            .padding(.top, 6)
        }
    }

    private func addApps() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(filePath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.prompt = "Exclude"
        guard panel.runModal() == .OK else { return }
        let added = panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier }
        save(bundleIDs + added)
    }

    private func remove() {
        guard let selection else { return }
        save(bundleIDs.filter { $0 != selection })
        self.selection = nil
    }

    private func save(_ ids: [String]) {
        let unique = Array(Set(ids)).sorted()
        bundleIDs = unique
        UserDefaults.standard.set(unique, forKey: ExclusionList.defaultsKey)
    }
}

private struct AppRow: View {
    let bundleID: String

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        HStack(spacing: 8) {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false)))
                    .resizable()
                    .frame(width: 18, height: 18)
            } else {
                Image(systemName: "app.dashed").frame(width: 18, height: 18)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(url.map { FileManager.default.displayName(atPath: $0.path(percentEncoded: false)) } ?? bundleID)
                if url == nil {
                    Text("Not installed").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}
