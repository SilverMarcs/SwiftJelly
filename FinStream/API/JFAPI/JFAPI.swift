//
//  JFAPI.swift
//  SwiftJelly
//
//  Created by Zabir Raihan on 28/06/2025.
//

import Foundation
import JellyfinAPI
import Get

/// Service class that handles common Jellyfin API operations
enum JFAPI {
    static let dataManager: DataManager = .shared

    static var clientName: String {
        #if os(tvOS)
        return "FinStream tvOS"
        #elseif os(macOS)
        return "FinStream MacOS"
        #else
        return "FinStream iOS"
        #endif
    }

    private static var activeContext: APIContext?

    static func discardInactiveContext() {
        if activeContext?.server != dataManager.server { activeContext = nil }
    }

    static func getClient() throws -> JellyfinClient {
        try getAPIContext().client
    }

    /// Server equality includes the URL, profile, user and credentials.
    static func getAPIContext() throws -> APIContext {
        guard let server = dataManager.server,
              server.isAuthenticated,
              let accessToken = server.accessToken else {
            activeContext = nil
            throw JFAPIError.setupFailed
        }
        if let activeContext, activeContext.server == server { return activeContext }
        let configuration = JellyfinClient.Configuration(
            url: server.url,
            accessToken: accessToken,
            client: clientName,
            deviceName: clientName,
            deviceID: server.id,
            version: "1.0"
        )
        // Reuse connections, not responses containing account-specific progress or favorites.
        let session = URLSessionConfiguration.default
        session.urlCache = nil
        let client = JellyfinClient(configuration: configuration, sessionConfiguration: session)
        let context = APIContext(server: server, client: client)
        activeContext = context
        return context
    }

    final class APIContext {
        let server: Server
        let client: JellyfinClient
        fileprivate var reads = PendingReads()

        init(server: Server, client: JellyfinClient) {
            self.server = server
            self.client = client
        }

        // Existing consumers can finish. New reads must never join a pre-write request.
        func invalidateReads() {
            reads = PendingReads()
        }

        var userID: String {
            server.jellyfinUserID ?? ""
        }
    }

    /// Generic helper to send a request using the current API context
    static func send<T>(_ request: Request<T>, context: APIContext? = nil) async throws -> T where T: Decodable {
        let context = try context ?? getAPIContext()
        if request.method != .get {
            defer { context.invalidateReads() }
            let response = try await context.client.data(for: request)
            return try await TolerantJSONDecoding.decode(response.data)
        }
        let data = try await context.reads.data(for: request, client: context.client)
        try Task.checkCancellation()
        let result: T = try await TolerantJSONDecoding.decode(data)
        try Task.checkCancellation()
        guard context === activeContext else { throw CancellationError() }
        return result
    }
}

/// Share only the transport. Each caller decodes its own response and can cancel independently.
private final class PendingReads {
    private struct Key: Hashable {
        let url: URL
        let query: [URLQueryItem]
        let headers: [String: String]
    }

    private final class Transfer {
        var task: Task<Void, Never>?
        var waiters: [UUID: CheckedContinuation<Data, Error>] = [:]
    }

    private var transfers: [Key: Transfer] = [:]

    func data(for request: Request<some Any>, client: JellyfinClient) async throws -> Data {
        try Task.checkCancellation()
        guard let url = request.url, request.body == nil else {
            return try await client.data(for: request).data
        }
        let key = Key(
            url: url,
            query: request.query?.map { URLQueryItem(name: $0.0, value: $0.1) } ?? [],
            headers: request.headers ?? [:]
        )
        let id = UUID()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if let transfer = transfers[key] {
                    transfer.waiters[id] = continuation
                    return
                }
                let transfer = Transfer()
                transfers[key] = transfer
                transfer.waiters[id] = continuation
                transfer.task = Task {
                    let result: Result<Data, Error>
                    do { result = .success(try await client.data(for: request).data) }
                    catch { result = .failure(error) }
                    guard self.transfers[key] === transfer else { return }
                    self.transfers[key] = nil
                    for waiter in transfer.waiters.values { waiter.resume(with: result) }
                }
            }
        } onCancel: {
            Task { @MainActor in
                guard let transfer = self.transfers[key],
                      let waiter = transfer.waiters.removeValue(forKey: id) else { return }
                waiter.resume(throwing: CancellationError())
                if transfer.waiters.isEmpty {
                    self.transfers[key] = nil
                    transfer.task?.cancel()
                }
            }
        }
    }
}

/// Custom errors for JFAPI
enum JFAPIError: LocalizedError {
    case setupFailed
    case loginFailed
    case itemNotFound
    case quickConnectFailed

    var errorDescription: String? {
        switch self {
        case .setupFailed:
            return "Failed to setup API context - missing server or authentication"
        case .loginFailed:
            return "Login failed - invalid username or password"
        case .itemNotFound:
            return "The requested item could not be found"
        case .quickConnectFailed:
            return "Quick Connect is unavailable on this server"
        }
    }
}
