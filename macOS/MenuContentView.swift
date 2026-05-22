import SwiftUI

struct MenuContentView: View {
    @ObservedObject var server: HostServer

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "rectangle.grid.3x2.fill")
                Text("iMacro Host").font(.headline)
                Spacer()
            }

            Divider()

            statusRow(
                label: server.isRunning ? "서버 실행 중" : "서버 정지",
                ok: server.isRunning,
                detail: server.isRunning ? "Bonjour: \(Service.type)" : nil
            )

            statusRow(
                label: server.accessibilityTrusted ? "손쉬운 사용 허용됨" : "손쉬운 사용 권한 필요",
                ok: server.accessibilityTrusted,
                detail: server.accessibilityTrusted ? nil : "단축키 주입에 필요합니다"
            )

            HStack {
                Image(systemName: "iphone")
                Text("연결된 기기: \(server.clientCount)")
                Spacer()
            }
            .font(.callout)

            HStack {
                Image(systemName: "bolt.fill")
                Text("마지막 명령: \(server.lastCommand)")
                    .lineLimit(1)
                Spacer()
            }
            .font(.callout)
            .foregroundStyle(.secondary)

            Divider()

            if !server.accessibilityTrusted {
                Button {
                    server.requestAccessibility()
                } label: {
                    Label("손쉬운 사용 권한 요청", systemImage: "lock.open")
                }
            }

            HStack {
                Button(server.isRunning ? "서버 정지" : "서버 시작") {
                    server.isRunning ? server.stop() : server.start()
                }
                Spacer()
                Button("종료") { NSApplication.shared.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 280)
        .onAppear {
            server.refreshAccessibility()
            if !server.isRunning { server.start() }
        }
    }

    @ViewBuilder
    private func statusRow(label: String, ok: Bool, detail: String?) -> some View {
        HStack(alignment: .top) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(ok ? .green : .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.callout)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
    }
}
