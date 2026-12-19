import SwiftUI
import AppKit
import TunnelCore

@MainActor struct SettingsView: View {
    @ObservedObject var store: TunnelStore
    @Environment(\.openWindow) private var openWindow
    @State private var draft = Profile()
    @State private var api = ""
    @State private var token = ""
    @State private var apiStored = false
    @State private var tokenStored = false
    @State private var status = ""
    @State private var deleteConfirmation = false
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    heading("General")
                    SettingsCard {
                        SettingRow(title: "Launch at login", subtitle: "Start TunnelBar when you sign in.") {
                            Toggle("Launch at login", isOn: Binding(get: { store.loginStatus == .enabled || store.loginStatus == .requiresApproval }, set: store.setLogin)).labelsHidden().toggleStyle(.switch)
                        }
                        Divider()
                        SettingRow(title: "Connect on app launch", subtitle: "Connect the selected tunnel when TunnelBar opens.") {
                            Toggle("Connect on app launch", isOn: $draft.autoConnect).labelsHidden().toggleStyle(.switch)
                        }
                        Divider()
                        SettingRow(title: "Auto reconnect", subtitle: "Retry when the connection drops (at most five times).") {
                            Toggle("Auto reconnect", isOn: $draft.reconnect).labelsHidden().toggleStyle(.switch)
                        }
                    }
                    heading("Tunnel")
                    SettingsCard {
                        SettingRow(title: "Selected tunnel", subtitle: draft.name) {
                            HStack {
                                Picker("Profile", selection: Binding(get: { Optional(draft.id) }, set: { id in
                                    if let p = store.profiles.first(where: { $0.id == id }) { load(p) }
                                })) {
                                    ForEach(store.profiles) { p in Text(p.name).tag(Optional(p.id)) }
                                    if !store.profiles.contains(where: { $0.id == draft.id }) { Text("New profile").tag(Optional(draft.id)) }
                                }.labelsHidden().frame(maxWidth: 160)
                                Button { load(Profile()) } label: { Image(systemName: "plus") }.help("New profile").accessibilityLabel("New profile")
                                Button { deleteConfirmation = true } label: { Image(systemName: "minus") }
                                    .disabled(store.active?.id == draft.id || !store.profiles.contains(where: { $0.id == draft.id })).help("Delete profile").accessibilityLabel("Delete profile")
                            }
                        }
                        Divider()
                        SettingRow(title: "Name") { TextField("Name", text: $draft.name).labelsHidden().multilineTextAlignment(.trailing).frame(width: 220) }
                        Divider()
                        SettingRow(title: "Tunnel ID") { TextField("tunnel_…", text: $draft.tunnelID).labelsHidden().multilineTextAlignment(.trailing).frame(width: 220) }
                        Divider()
                        SettingRow(title: "Official client", subtitle: draft.useBundledClient ? "Bundled tunnel-client v\(BundledClient.version), verified by SHA-256 before launch." : "External executable you chose.") {
                            Toggle("Use bundled client", isOn: $draft.useBundledClient).labelsHidden().toggleStyle(.switch)
                        }
                        if !draft.useBundledClient {
                            Divider()
                            SettingRow(title: "Client executable") {
                                HStack { TextField("/path/to/tunnel-client", text: $draft.binary).labelsHidden().frame(width: 200); Button("Choose…", action: chooseBinary).glassButton() }
                            }
                        }
                        Divider()
                        SettingRow(title: "MCP target", subtitle: draft.mode == .stub ? "Built-in stateless test server." : nil) {
                            Picker("MCP target", selection: $draft.mode) {
                                Text("Embedded test").tag(Profile.Mode.stub)
                                Text("HTTP server").tag(Profile.Mode.http)
                            }.labelsHidden().frame(width: 160)
                        }
                        if draft.mode == .http {
                            Divider()
                            SettingRow(title: "Endpoint") { TextField("https://…/mcp", text: $draft.endpoint).labelsHidden().multilineTextAlignment(.trailing).frame(width: 240) }
                            Divider()
                            SettingRow(title: "Cloudflare companion") {
                                Picker("Cloudflare companion", selection: $draft.cloudflare) {
                                    Text("Off").tag(Profile.Cloudflare.off)
                                    Text("Static token").tag(Profile.Cloudflare.token)
                                    Text("Managed").tag(Profile.Cloudflare.managed)
                                }.labelsHidden().frame(width: 140)
                            }
                        }
                    }
                    heading("Secrets · Keychain")
                    SettingsCard {
                        SettingRow(title: "Runtime API key", subtitle: "Tunnels Read + Use only. Stored in Keychain, never in arguments.") {
                            HStack {
                                SecureField(apiStored ? "Saved — enter to replace" : "Runtime API key", text: $api).labelsHidden().frame(width: 190)
                                if apiStored { Button("Remove") { removeSecret("api") }.glassButton() }
                            }
                        }
                        if draft.cloudflare == .token {
                            Divider()
                            SettingRow(title: "Cloudflare token") {
                                HStack {
                                    SecureField(tokenStored ? "Saved — enter to replace" : "Cloudflare token", text: $token).labelsHidden().frame(width: 190)
                                    if tokenStored { Button("Remove") { removeSecret("cloudflare") }.glassButton() }
                                }
                            }
                        }
                    }
                    heading("Diagnostics")
                    SettingsCard {
                        SettingRow(title: "Activity logs", subtitle: "Inspect connection and runtime events.") {
                            Button("View Logs…") { openWindow(id: "logs"); NSApp.activate(ignoringOtherApps: true) }.glassButton()
                        }
                        Divider()
                        SettingRow(title: "Sensitive content", subtitle: "MCP payloads are omitted from display.") {
                            Text("Hidden").foregroundStyle(.green)
                        }
                    }
                    heading("Traffic metrics (optional)")
                    SettingsCard {
                        SettingRow(title: "Upload byte counter") { TextField("series", text: $draft.uploadCounter).labelsHidden().frame(width: 240) }
                        Divider()
                        SettingRow(title: "Download byte counter") { TextField("series", text: $draft.downloadCounter).labelsHidden().frame(width: 240) }
                        let choices = store.counters.filter { $0.lowercased().contains("byte") }
                        if !choices.isEmpty {
                            Divider()
                            SettingRow(title: "Observed counters") {
                                HStack {
                                    Menu("Upload") { ForEach(choices, id: \.self) { s in Button(s) { draft.uploadCounter = s } } }
                                    Menu("Download") { ForEach(choices, id: \.self) { s in Button(s) { draft.downloadCounter = s } } }
                                }.fixedSize()
                            }
                        }
                    }
                    Text("Use exact Prometheus byte-counter series, including labels, and confirm their direction in the client documentation. Unavailable data stays blank.")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(22)
            }
            Divider()
            HStack {
                Text(status.isEmpty ? (store.message.isEmpty ? "TunnelBar 0.1" : store.message) : status).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                Spacer()
                Button("Save", action: save).keyboardShortcut(.defaultAction).glassButton(prominent: true)
            }.padding(.horizontal, 22).padding(.vertical, 12)
        }.frame(width: 580, height: 720)
        .onAppear { if let p = store.selected { load(p) } }
        .confirmationDialog("Delete this profile and its saved secrets?", isPresented: $deleteConfirmation) {
            Button("Delete", role: .destructive) {
                do { try store.remove(draft.id); load(store.selected ?? Profile()) }
                catch { status = error.localizedDescription }
            }
        }
    }
    private func heading(_ s: String) -> some View { Text(s).font(.headline).padding(.top, 10).padding(.bottom, 2) }
    private func load(_ p: Profile) {
        draft = p; api = ""; token = ""; status = ""
        do {
            apiStored = try store.keychain.read(p.id, "api") != nil
            tokenStored = try store.keychain.read(p.id, "cloudflare") != nil
        } catch { apiStored = false; tokenStored = false; status = error.localizedDescription }
    }
    private func save() {
        do {
            try draft.validate()
            if !api.isEmpty { try store.keychain.save(api, id: draft.id, kind: "api"); api = ""; apiStored = true }
            if !token.isEmpty { try store.keychain.save(token, id: draft.id, kind: "cloudflare"); token = ""; tokenStored = true }
            try store.save(draft)
            status = store.active?.id == draft.id ? "Saved. Disconnect and connect again to apply changes." : "Saved."
        } catch { status = error.localizedDescription }
    }
    private func removeSecret(_ kind: String) {
        do {
            try store.keychain.remove(draft.id, kind)
            if kind == "api" { apiStored = false; api = "" } else { tokenStored = false; token = "" }
            status = "Secret removed."
        } catch { status = error.localizedDescription }
    }
    private func chooseBinary() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true; panel.canChooseDirectories = false; panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { draft.binary = url.path }
    }
}
