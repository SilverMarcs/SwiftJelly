//
//  DataManager.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 27/06/2025.
//

import Foundation
import SwiftUI
import JellyfinAPI

@Observable class DataManager {
    var servers: [Server] = []
    var activeServerID: String?

    @ObservationIgnored static let shared = DataManager()

    @ObservationIgnored private let serversKey = "SavedServers"
    @ObservationIgnored private let activeServerKey = "ActiveServerID"
    @ObservationIgnored private let unreadableServersKey = "SavedServers.unreadable"
    @ObservationIgnored private let migrationKey = "DataManager.iCloudMigrated"
    @ObservationIgnored private let defaults = UserDefaults.standard

    init() {
        loadServers()
        migrateFromICloudIfNeeded()
    }

    var server: Server? {
        servers.first(where: { $0.id == activeServerID })
    }

    func addServer(_ server: Server) {
        servers.append(server)
        saveServers()
    }

    func updateServer(_ server: Server) {
        if let idx = servers.firstIndex(where: { $0.id == server.id }) {
            servers[idx] = server
            saveServers()
        }
    }

    func deleteServer(_ server: Server) {
        servers.removeAll { $0.id == server.id }
        if activeServerID == server.id {
            activeServerID = servers.first?.id
        }
        saveServers()
    }

    func selectServer(_ server: Server) {
        activeServerID = server.id
        saveServers()
    }

    private func loadServers() {
        if let data = defaults.data(forKey: serversKey) {
            // Decode each server on its own so one unreadable entry doesn't drop the whole list.
            let decoded = (try? JSONDecoder().decode([LossyServer].self, from: data))?.compactMap(\.server) ?? []
            let storedCount = (try? JSONSerialization.jsonObject(with: data) as? [Any])?.count
            // The next save replaces the stored list, so keep the original bytes of anything unread.
            if decoded.count != storedCount, defaults.data(forKey: unreadableServersKey) == nil {
                defaults.set(data, forKey: unreadableServersKey)
            }
            self.servers = decoded
        }
        self.activeServerID = defaults.string(forKey: activeServerKey) ?? servers.first?.id
    }

    private func saveServers() {
        JFAPI.discardInactiveContext()
        if let data = try? JSONEncoder().encode(servers) {
            defaults.set(data, forKey: serversKey)
        }
        defaults.set(activeServerID, forKey: activeServerKey)
    }

    /// Servers used to live in iCloud key-value storage; copy them over once. The store answers
    /// through a synchronous call to its daemon, which held up the first frame (indefinitely when
    /// the daemon doesn't answer), so it is read off the main thread and only when a key is missing.
    private func migrateFromICloudIfNeeded() {
        guard !defaults.bool(forKey: migrationKey) else { return }
        guard defaults.data(forKey: serversKey) == nil || defaults.string(forKey: activeServerKey) == nil else {
            defaults.set(true, forKey: migrationKey)
            return
        }
        let serversKey = serversKey
        let activeServerKey = activeServerKey
        Task.detached(priority: .utility) {
            let kvs = NSUbiquitousKeyValueStore.default
            kvs.synchronize()
            let data = kvs.data(forKey: serversKey)
            let active = kvs.string(forKey: activeServerKey)
            await self.finishICloudMigration(serversData: data, activeServerID: active)
        }
    }

    private func finishICloudMigration(serversData: Data?, activeServerID active: String?) {
        if defaults.data(forKey: serversKey) == nil, let serversData {
            defaults.set(serversData, forKey: serversKey)
        }
        if defaults.string(forKey: activeServerKey) == nil, let active {
            defaults.set(active, forKey: activeServerKey)
        }
        defaults.set(true, forKey: migrationKey)
        // Servers added while the store was being read take precedence.
        if servers.isEmpty { loadServers() }
    }
}

/// Decodes to nil instead of failing, so `[LossyServer]` keeps every server that still reads.
private struct LossyServer: Decodable {
    let server: Server?

    init(from decoder: Decoder) throws {
        server = try? Server(from: decoder)
    }
}
