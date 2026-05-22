import SwiftUI

/// Edits a single button: title, icon, color, and its action.
struct ButtonEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var client: DeckClient

    @State private var draft: DeckButton
    @State private var actionKind: ActionKind
    @State private var hotkey: Hotkey
    @State private var bundleID: String
    @State private var urlString: String

    private let onSave: (DeckButton) -> Void

    enum ActionKind: String, CaseIterable, Identifiable {
        case hotkey = "단축키"
        case launchApp = "앱 실행"
        case openURL = "URL 열기"
        var id: String { rawValue }
    }

    init(button: DeckButton, onSave: @escaping (DeckButton) -> Void) {
        _draft = State(initialValue: button)
        self.onSave = onSave
        switch button.action {
        case .hotkey(let hk):
            _actionKind = State(initialValue: .hotkey)
            _hotkey = State(initialValue: hk)
            _bundleID = State(initialValue: "")
            _urlString = State(initialValue: "")
        case .launchApp(let id):
            _actionKind = State(initialValue: .launchApp)
            _hotkey = State(initialValue: Hotkey(keyCode: VK.space, modifiers: .command))
            _bundleID = State(initialValue: id)
            _urlString = State(initialValue: "")
        case .openURL(let url):
            _actionKind = State(initialValue: .openURL)
            _hotkey = State(initialValue: Hotkey(keyCode: VK.space, modifiers: .command))
            _bundleID = State(initialValue: "")
            _urlString = State(initialValue: url)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                appearanceSection
                colorSection
                actionSection
            }
            .navigationTitle("버튼 편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("저장") { save() }.bold()
                }
            }
        }
    }

    // MARK: - Sections

    private var appearanceSection: some View {
        Section("모양") {
            TextField("이름", text: $draft.title)
            HStack {
                Image(systemName: draft.systemImage.isEmpty ? "questionmark" : draft.systemImage)
                    .frame(width: 28)
                    .foregroundStyle(Color(hex: draft.colorHex))
                TextField("SF Symbol 이름 (예: bolt.fill)", text: $draft.systemImage)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
        }
    }

    private var colorSection: some View {
        Section("색상") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                ForEach(DeckPalette.swatches, id: \.self) { hex in
                    Circle()
                        .fill(Color(hex: hex))
                        .frame(height: 32)
                        .overlay {
                            if hex == draft.colorHex {
                                Image(systemName: "checkmark").foregroundStyle(.white).bold()
                            }
                        }
                        .onTapGesture { draft.colorHex = hex }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var actionSection: some View {
        Section("동작") {
            Picker("종류", selection: $actionKind) {
                ForEach(ActionKind.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            switch actionKind {
            case .hotkey:   hotkeyEditor
            case .launchApp: bundleEditor
            case .openURL:  urlEditor
            }
        }
    }

    private var hotkeyEditor: some View {
        Group {
            HStack {
                modifierToggle("⌘", .command)
                modifierToggle("⇧", .shift)
                modifierToggle("⌥", .option)
                modifierToggle("⌃", .control)
            }
            Picker("키", selection: $hotkey.keyCode) {
                ForEach(KeyCatalog.all) { Text($0.label).tag($0.keyCode) }
            }
            HStack {
                Text("미리보기").foregroundStyle(.secondary)
                Spacer()
                Text(hotkey.label).font(.system(.body, design: .rounded)).bold()
            }
        }
    }

    private var bundleEditor: some View {
        Group {
            if client.state.isConnected {
                NavigationLink {
                    AppPickerView(selectedBundleID: $bundleID)
                } label: {
                    HStack {
                        if bundleID.isEmpty {
                            Text("앱 선택")
                        } else {
                            AppIconView(bundleID: bundleID, side: 28)
                            Text(appName(for: bundleID)).foregroundStyle(.primary)
                        }
                        Spacer()
                    }
                }
            } else {
                Text("맥에 연결하면 설치된 앱을 아이콘과 함께 고를 수 있어요")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            TextField("또는 번들 ID 직접 입력 (예: com.apple.Safari)", text: $bundleID)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        }
    }

    private func appName(for bundleID: String) -> String {
        client.apps.first { $0.bundleID == bundleID }?.name ?? bundleID
    }

    private var urlEditor: some View {
        TextField("https:// 또는 앱 스킴", text: $urlString)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .keyboardType(.URL)
    }

    private func modifierToggle(_ label: String, _ mod: KeyModifiers) -> some View {
        let on = hotkey.modifiers.contains(mod)
        return Button {
            if on { hotkey.modifiers.remove(mod) } else { hotkey.modifiers.insert(mod) }
        } label: {
            Text(label)
                .font(.title3)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(on ? Color.accentColor : Color(.tertiarySystemFill))
                .foregroundStyle(on ? .white : .primary)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private func save() {
        switch actionKind {
        case .hotkey:
            draft.action = .hotkey(hotkey)
            draft.iconPNG = nil
        case .openURL:
            draft.action = .openURL(urlString)
            draft.iconPNG = nil
        case .launchApp:
            draft.action = .launchApp(bundleID: bundleID)
            // Bake in the real icon if we already have it; the grid back-fills otherwise.
            draft.iconPNG = client.icon(forBundleID: bundleID)
        }
        onSave(draft)
        dismiss()
    }
}

// MARK: - App picker (real Mac app icons)

/// A searchable list of the Mac's installed apps, each showing its real icon.
struct AppPickerView: View {
    @EnvironmentObject private var client: DeckClient
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedBundleID: String
    @State private var search = ""

    private var filtered: [AppInfo] {
        guard !search.isEmpty else { return client.apps }
        return client.apps.filter {
            $0.name.localizedCaseInsensitiveContains(search) ||
            $0.bundleID.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        List(filtered) { app in
            Button {
                selectedBundleID = app.bundleID
                client.requestIcon(app.bundleID)
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    AppIconView(bundleID: app.bundleID, side: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name).foregroundStyle(.primary)
                        Text(app.bundleID).font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if selectedBundleID == app.bundleID {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "앱 검색")
        .navigationTitle("앱 선택")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if client.apps.isEmpty {
                ContentUnavailableView("앱 목록을 불러오는 중…", systemImage: "desktopcomputer")
            }
        }
        .onAppear { client.requestApps() }
    }
}

/// Shows an app's real icon, lazily requesting it from the Mac the first time.
struct AppIconView: View {
    @EnvironmentObject private var client: DeckClient
    let bundleID: String
    var side: CGFloat = 32

    var body: some View {
        Group {
            if let data = client.icon(forBundleID: bundleID), let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: side * 0.22, style: .continuous)
                    .fill(Color(.tertiarySystemFill))
                    .overlay(ProgressView().scaleEffect(0.5))
            }
        }
        .frame(width: side, height: side)
        .onAppear { client.requestIcon(bundleID) }
    }
}
