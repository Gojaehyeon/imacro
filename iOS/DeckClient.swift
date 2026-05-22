import Foundation
import Network

/// Discovers iMacro hosts via Bonjour and maintains a TCP connection to the
/// chosen Mac, sending deck actions as newline-delimited JSON.
@MainActor
final class DeckClient: ObservableObject {

    enum State: Equatable {
        case idle
        case browsing
        case connecting(String)
        case connected(String)
        case failed(String)

        var label: String {
            switch self {
            case .idle:                 return "대기 중"
            case .browsing:             return "맥 찾는 중…"
            case .connecting(let n):    return "\(n) 연결 중…"
            case .connected(let n):     return n
            case .failed(let m):        return "연결 실패: \(m)"
            }
        }
        var isConnected: Bool { if case .connected = self { return true }; return false }
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var hosts: [NWBrowser.Result] = []
    @Published private(set) var lastAck: String?
    @Published private(set) var apps: [AppInfo] = []
    @Published private(set) var iconCache: [String: Data] = [:]

    private var browser: NWBrowser?
    private var connection: NWConnection?
    private var autoConnect = true
    private var pendingIcons = Set<String>()

    // MARK: - Discovery

    func start() {
        guard browser == nil else { return }
        state = .browsing

        let params = NWParameters()
        params.includePeerToPeer = true
        let browser = NWBrowser(for: .bonjour(type: Service.type, domain: nil), using: params)

        browser.browseResultsChangedHandler = { [weak self] results, _ in
            Task { @MainActor in
                guard let self else { return }
                self.hosts = Array(results).sorted { "\($0.endpoint)" < "\($1.endpoint)" }
                if self.autoConnect, !self.state.isConnected, let first = self.hosts.first {
                    self.connect(to: first)
                }
            }
        }
        browser.start(queue: .main)
        self.browser = browser
    }

    // MARK: - Connection

    func connect(to result: NWBrowser.Result) {
        connection?.cancel()
        autoConnect = true
        let name = displayName(for: result)
        state = .connecting(name)

        let conn = NWConnection(to: result.endpoint, using: .tcp)
        conn.stateUpdateHandler = { [weak self] st in
            Task { @MainActor in
                guard let self else { return }
                switch st {
                case .ready:
                    self.state = .connected(name)
                    self.receive(buffer: Data())
                case .waiting(let err), .failed(let err):
                    self.state = .failed(err.localizedDescription)
                case .cancelled:
                    if self.state.isConnected { self.state = .browsing }
                default:
                    break
                }
            }
        }
        conn.start(queue: .main)
        connection = conn
    }

    func disconnect() {
        autoConnect = false
        connection?.cancel()
        connection = nil
        state = .browsing
    }

    // MARK: - Sending

    func send(_ action: DeckAction) {
        sendMessage(.run(action))
    }

    /// Ask the Mac for its list of installed apps (names + bundle ids).
    func requestApps() {
        guard apps.isEmpty else { return }
        sendMessage(.listApps)
    }

    /// Ask the Mac for an app's real icon, unless already cached or in flight.
    func requestIcon(_ bundleID: String) {
        guard iconCache[bundleID] == nil, !pendingIcons.contains(bundleID) else { return }
        pendingIcons.insert(bundleID)
        sendMessage(.requestIcon(bundleID: bundleID))
    }

    func icon(forBundleID bundleID: String) -> Data? {
        iconCache[bundleID]
    }

    private func sendMessage(_ message: ClientMessage) {
        guard let conn = connection, state.isConnected,
              let data = try? Wire.encode(message) else { return }
        conn.send(content: data, completion: .contentProcessed { _ in })
    }

    // MARK: - Receiving

    private func receive(buffer: Data) {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            Task { @MainActor in
                guard let self else { return }
                var buf = buffer
                if let data, !data.isEmpty { buf.append(data) }
                for line in Wire.drainLines(from: &buf) {
                    if let msg = try? JSONDecoder().decode(ServerMessage.self, from: line) {
                        self.handle(msg)
                    }
                }
                if isComplete || error != nil { return }
                self.receive(buffer: buf)
            }
        }
    }

    private func handle(_ message: ServerMessage) {
        switch message {
        case .hello(let host, _):       state = .connected(host)
        case .ack(_, let detail):       lastAck = detail
        case .pong:                     break
        case .apps(let list):           apps = list
        case .icon(let bundleID, let base64):
            pendingIcons.remove(bundleID)
            if let data = Data(base64Encoded: base64) { iconCache[bundleID] = data }
        }
    }

    func displayName(for result: NWBrowser.Result) -> String {
        if case let .service(name, _, _, _) = result.endpoint { return name }
        return "\(result.endpoint)"
    }
}
