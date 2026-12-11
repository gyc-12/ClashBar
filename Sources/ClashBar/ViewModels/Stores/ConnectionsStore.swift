import Foundation

@MainActor
final class ConnectionsStore: ObservableObject {
    static let historyLimit = 200
    @Published private(set) var connections: [ConnectionSummary] = []
    @Published private(set) var closedConnections: [ClosedConnectionRecord] = []
    @Published private(set) var sessionID = UUID()
    var connectionsCount: Int { self.connections.count }
    private var hasHistoryBaseline = false
    private(set) var hasLiveSnapshot = false

    func applySnapshot(_ next: [ConnectionSummary], at observedAt: Date = Date()) {
        self.hasLiveSnapshot = true
        defer { self.hasHistoryBaseline = true }
        guard self.connections != next else { return }
        if self.hasHistoryBaseline, !self.connections.isEmpty {
            let liveIDs = Set(next.lazy.map(\.id))
            let disappeared = self.connections.lazy.filter { !liveIDs.contains($0.id) }
                .prefix(Self.historyLimit).map { ClosedConnectionRecord(summary: $0, closedAt: observedAt) }
            let newRecords = Array(disappeared)
            if !newRecords.isEmpty {
                self.closedConnections = newRecords + self.closedConnections.prefix(Self.historyLimit - newRecords.count)
            }
        }
        self.connections = next
    }

    func invalidateStreamSnapshot() { self.hasLiveSnapshot = false }

    func releaseActiveSnapshot() {
        self.invalidateStreamSnapshot()
        self.hasHistoryBaseline = false
        if !self.connections.isEmpty { self.connections = [] }
    }

    func clearHistory() {
        self.hasHistoryBaseline = false
        if !self.closedConnections.isEmpty { self.closedConnections = [] }
    }

    func resetSession() {
        self.releaseActiveSnapshot()
        self.clearHistory()
        self.sessionID = UUID()
    }
}
