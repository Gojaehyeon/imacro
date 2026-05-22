import Foundation
import Network

/// Listens for phone connections over TCP (advertised via Bonjour) and
/// dispatches incoming commands to the ActionExecutor.
final class HostServer: ObservableObject {
    @Published var isRunning = false
    @Published var clientCount = 0
    @Published var lastCommand: String = "—"
    @Published var accessibilityTrusted = false

    private var listener: NWListener?
    private var connections: [ObjectIdentifier: NWConnection] = [:]
    private let executor = ActionExecutor()
    private let queue = DispatchQueue.main

    private static let version = "0.1.0"
    private var hostName: String { Host.current().localizedName ?? "Mac" }

    init() {
        accessibilityTrusted = executor.isTrusted
    }

    // MARK: - Lifecycle

    func start() {
        guard listener == nil else { return }
        do {
            let params = NWParameters.tcp
            params.includePeerToPeer = true
            let listener = try NWListener(using: params)
            listener.service = NWListener.Service(name: hostName, type: Service.type)
            listener.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:  self?.isRunning = true
                case .failed, .cancelled: self?.isRunning = false
                default: break
                }
            }
            listener.newConnectionHandler = { [weak self] conn in self?.accept(conn) }
            listener.start(queue: queue)
            self.listener = listener
        } catch {
            isRunning = false
        }
    }

    func stop() {
        connections.values.forEach { $0.cancel() }
        connections.removeAll()
        clientCount = 0
        listener?.cancel()
        listener = nil
        isRunning = false
    }

    func requestAccessibility() {
        accessibilityTrusted = executor.ensureAccessibility(prompt: true)
    }

    func refreshAccessibility() {
        accessibilityTrusted = executor.isTrusted
    }

    // MARK: - Connections

    private func accept(_ conn: NWConnection) {
        let id = ObjectIdentifier(conn)
        connections[id] = conn
        clientCount = connections.count

        conn.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.send(.hello(host: self?.hostName ?? "Mac", version: HostServer.version), on: conn)
            case .failed, .cancelled:
                self?.remove(conn)
            default:
                break
            }
        }
        receive(on: conn, buffer: Data())
        conn.start(queue: queue)
    }

    private func remove(_ conn: NWConnection) {
        connections.removeValue(forKey: ObjectIdentifier(conn))
        clientCount = connections.count
    }

    private func receive(on conn: NWConnection, buffer: Data) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            var buf = buffer
            if let data, !data.isEmpty { buf.append(data) }
            for line in Wire.drainLines(from: &buf) {
                self.handle(line: line, on: conn)
            }
            if isComplete || error != nil {
                self.remove(conn)
                conn.cancel()
                return
            }
            self.receive(on: conn, buffer: buf)
        }
    }

    private func handle(line: Data, on conn: NWConnection) {
        guard let message = try? JSONDecoder().decode(ClientMessage.self, from: line) else { return }
        switch message {
        case .ping:
            send(.pong, on: conn)
        case .run(let action):
            lastCommand = action.summary
            executor.run(action)
            send(.ack(ok: true, detail: action.summary), on: conn)
        case .listApps:
            send(.apps(AppCatalog.installedApps()), on: conn)
        case .requestIcon(let bundleID):
            if let png = AppCatalog.iconPNGBase64(bundleID: bundleID) {
                send(.icon(bundleID: bundleID, pngBase64: png), on: conn)
            }
        }
    }

    private func send(_ message: ServerMessage, on conn: NWConnection) {
        guard let data = try? Wire.encode(message) else { return }
        conn.send(content: data, completion: .contentProcessed { _ in })
    }
}
