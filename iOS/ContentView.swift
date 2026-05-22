import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var client: DeckClient
    @EnvironmentObject private var store: DeckStore

    @State private var editing = false
    @State private var editorTarget: DeckButton?
    @State private var showHostPicker = false

    private let columns = [GridItem(.adaptive(minimum: 108), spacing: 6)]

    var body: some View {
        NavigationStack {
            Group {
                if store.buttons.isEmpty && !editing {
                    emptyState
                } else {
                    grid
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { connectionButton }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(editing ? "완료" : "편집") { editing.toggle() }
                }
            }
        }
        .sheet(item: $editorTarget) { button in
            ButtonEditorView(button: button) { store.update($0) }
        }
        .sheet(isPresented: $showHostPicker) { hostPicker }
        .onAppear {
            client.start()
            requestMissingIcons()
        }
        .onChange(of: client.state) { _, new in
            if new.isConnected { requestMissingIcons() }
        }
        .onChange(of: client.iconCache) { _, _ in embedArrivedIcons() }
    }

    // MARK: - Real app icons

    /// Embedded icon wins; otherwise fall back to the live cache for launch-app buttons.
    private func iconData(for button: DeckButton) -> Data? {
        if let png = button.iconPNG { return png }
        if case .launchApp(let id) = button.action { return client.icon(forBundleID: id) }
        return nil
    }

    /// Ask the Mac for icons of launch-app buttons that don't have one yet.
    private func requestMissingIcons() {
        for button in store.buttons where button.iconPNG == nil {
            if case .launchApp(let id) = button.action { client.requestIcon(id) }
        }
    }

    /// Once an icon arrives, bake it into the button so it persists / works offline.
    private func embedArrivedIcons() {
        for button in store.buttons where button.iconPNG == nil {
            if case .launchApp(let id) = button.action, let data = client.icon(forBundleID: id) {
                var updated = button
                updated.iconPNG = data
                store.update(updated)
            }
        }
    }

    // MARK: - Pieces

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(store.buttons) { button in
                    DeckButtonView(button: button, iconData: iconData(for: button), editing: editing) {
                        if editing {
                            editorTarget = button
                        } else {
                            tap(button)
                        }
                    } onDelete: {
                        store.delete(button)
                    }
                }
                if editing {
                    addTile
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 8)
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("버튼이 비어 있어요", systemImage: "square.grid.2x2")
        } description: {
            Text("플러스를 눌러 버튼을 직접 추가하세요")
        } actions: {
            Button {
                editing = true
                addButton()
            } label: {
                Label("버튼 추가", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private func addButton() {
        let new = DeckButton(title: "새 버튼", systemImage: "star.fill",
                             action: .hotkey(Hotkey(keyCode: VK.space, modifiers: .command)))
        store.add(new)
        editorTarget = new
    }

    private var addTile: some View {
        Button {
            addButton()
        } label: {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6]))
                        .foregroundStyle(.secondary)
                        .overlay(Image(systemName: "plus").font(.title).foregroundStyle(.secondary))
                }
        }
        .buttonStyle(.plain)
    }

    private var connectionButton: some View {
        Button {
            showHostPicker = true
        } label: {
            Image(systemName: client.state.isConnected ? "wifi" : "wifi.slash")
                .foregroundStyle(client.state.isConnected ? .green : .secondary)
        }
    }

    private var hostPicker: some View {
        NavigationStack {
            List {
                Section("발견된 맥") {
                    if client.hosts.isEmpty {
                        Text("같은 Wi-Fi에서 iMacro Host를 실행하세요")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(client.hosts, id: \.hashValue) { host in
                        Button {
                            client.connect(to: host)
                            showHostPicker = false
                        } label: {
                            Label(client.displayName(for: host), systemImage: "desktopcomputer")
                        }
                    }
                }
                if client.state.isConnected {
                    Section {
                        Button("연결 해제", role: .destructive) {
                            client.disconnect()
                            showHostPicker = false
                        }
                    }
                }
            }
            .navigationTitle("맥 선택")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기") { showHostPicker = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func tap(_ button: DeckButton) {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        client.send(button.action)
    }
}

// MARK: - Button tile

struct DeckButtonView: View {
    let button: DeckButton
    let iconData: Data?
    let editing: Bool
    let onTap: () -> Void
    let onDelete: () -> Void

    private var appIcon: UIImage? {
        guard let iconData else { return nil }
        return UIImage(data: iconData)
    }

    var body: some View {
        Button(action: onTap) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { tile }
                .overlay(alignment: .topTrailing) { deleteBadge }
                .contentShape(Rectangle())
        }
        .buttonStyle(DeckPressStyle())
    }

    /// The visible key. For launch-app buttons the real icon *is* the button —
    /// full-bleed, no card, no label — like a home-screen icon.
    @ViewBuilder
    private var tile: some View {
        if let appIcon {
            Image(uiImage: appIcon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .padding(-6)   // overcome the icon's built-in transparent margin
                .shadow(color: .black.opacity(0.22), radius: 4, x: 0, y: 3)
        } else {
            VStack(spacing: 6) {
                Image(systemName: button.systemImage)
                    .font(.system(size: 28, weight: .semibold))
                if !button.title.isEmpty {
                    Text(button.title)
                        .font(.caption)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(hex: button.colorHex).gradient)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(6)
        }
    }

    @ViewBuilder
    private var deleteBadge: some View {
        if editing {
            Button(action: onDelete) {
                Image(systemName: "minus.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .red)
            }
            .offset(x: 6, y: -6)
        }
    }
}

/// A springy press effect so tapping a key feels physical.
struct DeckPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
