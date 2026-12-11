import Foundation
import SwiftUI

enum ConnectionsTransportFilter: String, CaseIterable, Identifiable {
    case all
    case tcp
    case udp
    case other

    var id: String {
        rawValue
    }

    var titleKey: String {
        switch self {
        case .all:
            "ui.network.filter.transport.all"
        case .tcp:
            "ui.network.filter.transport.tcp"
        case .udp:
            "ui.network.filter.transport.udp"
        case .other:
            "ui.network.filter.transport.other"
        }
    }

    var compactTitleKey: String {
        switch self {
        case .all:
            "ui.network.filter.transport.all.short"
        case .tcp:
            "ui.network.filter.transport.tcp.short"
        case .udp:
            "ui.network.filter.transport.udp.short"
        case .other:
            "ui.network.filter.transport.other.short"
        }
    }

    func matches(_ network: String?) -> Bool {
        let normalized = network.trimmedOrEmpty.lowercased()

        switch self {
        case .all:
            return true
        case .tcp:
            return normalized == "tcp"
        case .udp:
            return normalized == "udp"
        case .other:
            return !normalized.isEmpty && normalized != "tcp" && normalized != "udp"
        }
    }
}

enum ConnectionsSortOption: String, CaseIterable, Identifiable {
    case `default`
    case newest
    case oldest
    case uploadDesc
    case downloadDesc
    case totalDesc

    var id: String {
        rawValue
    }

    var titleKey: String {
        switch self {
        case .default:
            "ui.network.sort.default"
        case .newest:
            "ui.network.sort.newest"
        case .oldest:
            "ui.network.sort.oldest"
        case .uploadDesc:
            "ui.network.sort.upload_desc"
        case .downloadDesc:
            "ui.network.sort.download_desc"
        case .totalDesc:
            "ui.network.sort.total_desc"
        }
    }

    var compactTitleKey: String {
        switch self {
        case .default:
            "ui.network.sort.default.short"
        case .newest:
            "ui.network.sort.newest.short"
        case .oldest:
            "ui.network.sort.oldest.short"
        case .uploadDesc:
            "ui.network.sort.upload_desc.short"
        case .downloadDesc:
            "ui.network.sort.download_desc.short"
        case .totalDesc:
            "ui.network.sort.total_desc.short"
        }
    }
}

enum ConnectionListSection { case active, closed }

struct ConnectionListRow: Identifiable, Equatable {
    let id: String
    let connection: ConnectionSummary
    let closedAt: Date?

    init(active: ConnectionSummary) {
        self.id = active.id
        self.connection = active
        self.closedAt = nil
    }

    init(closed: ClosedConnectionRecord) {
        self.id = closed.id.uuidString
        self.connection = closed.summary
        self.closedAt = closed.closedAt
    }

    var timestamp: TimeInterval? { self.closedAt?.timeIntervalSince1970 ?? self.connection.startTimestamp }
}

@MainActor
final class ConnectionsViewModel: ObservableObject {
    @Published var filterText: String = ""
    @Published var transportFilter: ConnectionsTransportFilter = .all
    @Published var sortOption: ConnectionsSortOption = .default
    @Published var hoveredConnectionID: String?
    @Published private(set) var isPaused: Bool = false
    static let activeDisplayLimit = 120
    @Published var section: ConnectionListSection = .active
    @Published private(set) var visibleRows: [ConnectionListRow] = []
    @Published private(set) var filteredActiveIDs: [String] = []
    var visibleConnections: [ConnectionSummary] { self.visibleRows.map(\.connection) }
    private var pausedConnections: [ConnectionSummary]?

    init() {}

    var hasActiveFilters: Bool {
        !self.filterText.trimmed.isEmpty || self.transportFilter != .all
    }

    var pausedTotalCount: Int? {
        self.isPaused ? self.pausedConnections?.count : nil
    }

    func togglePause(currentConnections: [ConnectionSummary]) {
        if self.isPaused {
            self.isPaused = false
            self.pausedConnections = nil
        } else {
            self.isPaused = true
            self.pausedConnections = currentConnections
        }
    }

    func removePausedConnections(ids: Set<String>) {
        guard self.isPaused, var snapshot = self.pausedConnections else { return }
        snapshot.removeAll { ids.contains($0.id) }
        self.pausedConnections = snapshot
    }

    func clearPausedSnapshot() {
        guard self.isPaused else { return }
        self.pausedConnections = []
    }

    func resetFilters() {
        self.filterText = ""
        self.transportFilter = .all
    }

    func updateVisibleConnections(
        from connections: [ConnectionSummary],
        closed: [ClosedConnectionRecord] = [],
        searchText: (ConnectionSummary) -> String)
    {
        let keyword = self.filterText.trimmed
        func matches(_ connection: ConnectionSummary) -> Bool {
            self.transportFilter.matches(connection.metadata?.network)
                && (keyword.isEmpty || searchText(connection).localizedStandardContains(keyword))
        }

        var ids: [String] = []
        let rows: [ConnectionListRow]
        switch self.section {
        case .active:
            let source = self.pausedConnections ?? connections
            let matched = self.hasActiveFilters ? source.filter(matches) : source
            if self.hasActiveFilters {
                if self.isPaused {
                    let activeIDs = Set(connections.lazy.map(\.id))
                    ids = matched.compactMap { activeIDs.contains($0.id) ? $0.id : nil }
                } else {
                    ids = matched.map(\.id)
                }
            }
            if self.sortOption == .default {
                rows = matched.prefix(Self.activeDisplayLimit).map(ConnectionListRow.init(active:))
            } else {
                let sorted = self.sortedConnections(matched.map(ConnectionListRow.init(active:)), sortOption: self.sortOption)
                rows = Array(sorted.prefix(Self.activeDisplayLimit))
            }
        case .closed:
            let matched = self.hasActiveFilters ? closed.filter { matches($0.summary) } : closed
            rows = self.sortedConnections(matched.map(ConnectionListRow.init(closed:)), sortOption: self.sortOption)
        }
        if ids != self.filteredActiveIDs { self.filteredActiveIDs = ids }
        if rows != self.visibleRows { self.visibleRows = rows }
    }

    private func sortedConnections(
        _ source: [ConnectionListRow],
        sortOption: ConnectionsSortOption) -> [ConnectionListRow]
    {
        switch sortOption {
        case .default:
            source
        case .newest:
            self.connectionsSortedByTimestamp(source, descending: true)
        case .oldest:
            self.connectionsSortedByTimestamp(source, descending: false)
        case .uploadDesc:
            self.connectionsSortedByTraffic(source) { $0.upload ?? 0 }
        case .downloadDesc:
            self.connectionsSortedByTraffic(source) { $0.download ?? 0 }
        case .totalDesc:
            self.connectionsSortedByTraffic(source) { ($0.upload ?? 0) + ($0.download ?? 0) }
        }
    }

    private func connectionsSortedByTimestamp(
        _ source: [ConnectionListRow],
        descending: Bool) -> [ConnectionListRow]
    {
        let fallback: TimeInterval = descending ? -1 : .greatestFiniteMagnitude
        return source.sorted { lhs, rhs in
            let left = lhs.timestamp ?? fallback
            let right = rhs.timestamp ?? fallback
            if left != right {
                return descending ? (left > right) : (left < right)
            }
            return lhs.connection.id.localizedStandardCompare(rhs.connection.id) == .orderedAscending
        }
    }

    private func connectionsSortedByTraffic(
        _ source: [ConnectionListRow],
        _ metric: (ConnectionSummary) -> Int64) -> [ConnectionListRow]
    {
        source.sorted { lhs, rhs in
            let left = metric(lhs.connection)
            let right = metric(rhs.connection)
            if left != right {
                return left > right
            }
            return (lhs.timestamp ?? -1) > (rhs.timestamp ?? -1)
        }
    }
}
