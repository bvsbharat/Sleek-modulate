import Foundation
import os

// MARK: - Memory Result Model
struct MemoryResult: Codable, Identifiable {
    let id: String
    let content: String
    let timestamp: Date
    let relevanceScore: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case content
        case timestamp
        case relevanceScore = "relevance_score"
    }
}

// MARK: - Fastino Error Types
enum FastinoError: LocalizedError {
    case notConfigured
    case invalidAPIKey
    case invalidUserId
    case networkError(Error)
    case apiRequestFailed(statusCode: Int, message: String)
    case invalidResponse
    case encodingError

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Fastino Memory is not configured. Please enter your API key and User ID."
        case .invalidAPIKey:
            return "Invalid API key. Please check your Fastino API key."
        case .invalidUserId:
            return "Invalid User ID. Please check your Fastino User ID."
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .apiRequestFailed(let statusCode, let message):
            return "API request failed (HTTP \(statusCode)): \(message)"
        case .invalidResponse:
            return "Invalid response from Fastino API."
        case .encodingError:
            return "Failed to encode request data."
        }
    }
}

// MARK: - API Request/Response Models
struct FastinoIngestRequest: Codable {
    let source: String
    let documents: [FastinoDocument]
    let userId: String

    enum CodingKeys: String, CodingKey {
        case source
        case documents
        case userId = "user_id"
    }
}

struct FastinoDocument: Codable {
    let docId: String
    let kind: String
    let title: String
    let createdAt: String
    let content: String
    let documentType: String

    enum CodingKeys: String, CodingKey {
        case docId = "doc_id"
        case kind
        case title
        case createdAt = "created_at"
        case content
        case documentType = "document_type"
    }
}

struct FastinoEvent: Codable {
    let eventId: String
    let type: String
    let timestamp: String
    let content: String
    let metadata: [String: String]?

    enum CodingKeys: String, CodingKey {
        case eventId = "event_id"
        case type
        case timestamp
        case content
        case metadata
    }
}

struct FastinoQueryRequest: Codable {
    let question: String
    let useCache: Bool
    let userId: String

    enum CodingKeys: String, CodingKey {
        case question
        case useCache = "use_cache"
        case userId = "user_id"
    }
}

struct FastinoQueryResponse: Codable {
    let results: [FastinoMemoryItem]?
    let memories: [FastinoMemoryItem]?
    let answer: String?
    let context: [FastinoMemoryItem]?

    var items: [FastinoMemoryItem] {
        return results ?? memories ?? context ?? []
    }

    var answerText: String? {
        return answer
    }
}

struct FastinoMemoryItem: Codable {
    let id: String?
    let eventId: String?
    let content: String
    let timestamp: String?
    let relevanceScore: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case eventId = "event_id"
        case content
        case timestamp
        case relevanceScore = "relevance_score"
    }

    func toMemoryResult() -> MemoryResult {
        let itemId = id ?? eventId ?? UUID().uuidString
        let date: Date
        if let ts = timestamp {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            date = formatter.date(from: ts) ?? Date()
        } else {
            date = Date()
        }

        return MemoryResult(
            id: itemId,
            content: content,
            timestamp: date,
            relevanceScore: relevanceScore
        )
    }
}

// MARK: - Fastino Memory Service
@MainActor
class FastinoMemoryService: ObservableObject {
    private let logger = Logger(subsystem: "com.bharatbvs.sleekvoice", category: "FastinoMemoryService")

    private let baseURL = "https://api.fastino.ai"
    private let ingestEndpoint = "/ingest"
    private let queryEndpoint = "/query"

    // UserDefaults keys
    private let apiKeyKey = "FastinoAPIKey"
    private let userIdKey = "FastinoUserId"
    private let autoIngestKey = "FastinoAutoIngestEnabled"
    private let useMemoryContextKey = "FastinoUseMemoryContext"

    // Published settings
    @Published var isAutoIngestEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isAutoIngestEnabled, forKey: autoIngestKey)
        }
    }

    @Published var useMemoryContext: Bool {
        didSet {
            UserDefaults.standard.set(useMemoryContext, forKey: useMemoryContextKey)
        }
    }

    // Cached memories for display
    @Published var cachedMemories: [MemoryResult] = []
    @Published var isLoading: Bool = false
    @Published var lastError: String?

    // Configuration properties
    var apiKey: String? {
        get { UserDefaults.standard.string(forKey: apiKeyKey) }
        set {
            if let value = newValue, !value.isEmpty {
                UserDefaults.standard.set(value, forKey: apiKeyKey)
            } else {
                UserDefaults.standard.removeObject(forKey: apiKeyKey)
            }
            objectWillChange.send()
        }
    }

    var userId: String? {
        get { UserDefaults.standard.string(forKey: userIdKey) }
        set {
            if let value = newValue, !value.isEmpty {
                UserDefaults.standard.set(value, forKey: userIdKey)
            } else {
                UserDefaults.standard.removeObject(forKey: userIdKey)
            }
            objectWillChange.send()
        }
    }

    var isConfigured: Bool {
        guard let key = apiKey, !key.isEmpty,
              let id = userId, !id.isEmpty else {
            return false
        }
        return true
    }

    // MARK: - Initialization
    init() {
        self.isAutoIngestEnabled = UserDefaults.standard.bool(forKey: autoIngestKey)
        self.useMemoryContext = UserDefaults.standard.bool(forKey: useMemoryContextKey)
    }

    // MARK: - Ingest Transcription
    func ingestTranscription(text: String, transcriptionId: UUID) async throws {
        guard isConfigured else {
            throw FastinoError.notConfigured
        }

        guard let apiKey = apiKey else {
            throw FastinoError.invalidAPIKey
        }

        guard let userId = userId else {
            throw FastinoError.invalidUserId
        }

        // Skip empty text
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            logger.notice("Skipping ingest for empty transcription")
            return
        }

        let timestamp = ISO8601DateFormatter().string(from: Date())

        // Create a document for the transcription
        let document = FastinoDocument(
            docId: transcriptionId.uuidString,
            kind: "transcription",
            title: "Voice Transcription",
            createdAt: timestamp,
            content: text,
            documentType: "transcription"
        )

        let request = FastinoIngestRequest(
            source: "sleekvoice",
            documents: [document],
            userId: userId
        )

        guard let url = URL(string: baseURL + ingestEndpoint) else {
            throw FastinoError.invalidResponse
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        urlRequest.timeoutInterval = 30

        let encoder = JSONEncoder()
        guard let httpBody = try? encoder.encode(request) else {
            throw FastinoError.encodingError
        }
        urlRequest.httpBody = httpBody

        // Debug: Log the request body
        if let jsonString = String(data: httpBody, encoding: .utf8) {
            logger.notice("Fastino ingest request body: \(jsonString, privacy: .public)")
        }

        logger.notice("Ingesting transcription to Fastino: \(transcriptionId.uuidString)")

        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw FastinoError.invalidResponse
            }

            // Debug: Log the response
            let responseString = String(data: data, encoding: .utf8) ?? "No response body"
            logger.notice("Fastino ingest response (HTTP \(httpResponse.statusCode)): \(responseString, privacy: .public)")

            if httpResponse.statusCode == 200 || httpResponse.statusCode == 201 || httpResponse.statusCode == 202 {
                logger.notice("Successfully ingested transcription to Fastino")
            } else if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                throw FastinoError.invalidAPIKey
            } else {
                let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
                throw FastinoError.apiRequestFailed(statusCode: httpResponse.statusCode, message: errorMessage)
            }
        } catch let error as FastinoError {
            logger.error("Fastino ingest error: \(error.localizedDescription, privacy: .public)")
            throw error
        } catch {
            logger.error("Fastino ingest network error: \(error.localizedDescription, privacy: .public)")
            throw FastinoError.networkError(error)
        }
    }

    // MARK: - Query Memory
    func queryMemory(text: String, limit: Int = 5) async throws -> [MemoryResult] {
        guard isConfigured else {
            throw FastinoError.notConfigured
        }

        guard let apiKey = apiKey else {
            throw FastinoError.invalidAPIKey
        }

        guard let userId = userId else {
            throw FastinoError.invalidUserId
        }

        guard let url = URL(string: baseURL + queryEndpoint) else {
            throw FastinoError.invalidResponse
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        urlRequest.timeoutInterval = 30

        let request = FastinoQueryRequest(
            question: text.isEmpty ? "What are my recent transcriptions?" : text,
            useCache: false,
            userId: userId
        )

        let encoder = JSONEncoder()
        guard let httpBody = try? encoder.encode(request) else {
            throw FastinoError.encodingError
        }
        urlRequest.httpBody = httpBody

        // Debug: Log the full request details
        logger.notice("Fastino query URL: \(url.absoluteString, privacy: .public)")
        logger.notice("Fastino query headers: Content-Type=application/json, X-API-Key=\(String(apiKey.prefix(10)))...")
        if let jsonString = String(data: httpBody, encoding: .utf8) {
            logger.notice("Fastino query request body: \(jsonString, privacy: .public)")
        }
        logger.notice("Fastino query timeout: \(urlRequest.timeoutInterval)s")

        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw FastinoError.invalidResponse
            }

            // Debug: Log the response
            let responseString = String(data: data, encoding: .utf8) ?? "No response body"
            logger.notice("Fastino query response (HTTP \(httpResponse.statusCode)): \(responseString, privacy: .public)")

            if httpResponse.statusCode == 200 {
                let decoder = JSONDecoder()
                let queryResponse = try decoder.decode(FastinoQueryResponse.self, from: data)
                var results = queryResponse.items.map { $0.toMemoryResult() }

                // If no memory items but we have an answer, create a synthetic memory result from it
                if results.isEmpty, let answer = queryResponse.answerText, !answer.isEmpty {
                    logger.notice("No memory items but got answer from Fastino: \(answer, privacy: .public)")
                    let syntheticResult = MemoryResult(
                        id: UUID().uuidString,
                        content: answer,
                        timestamp: Date(),
                        relevanceScore: 1.0
                    )
                    results = [syntheticResult]
                }

                logger.notice("Retrieved \(results.count) memories from Fastino")
                return results
            } else if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                throw FastinoError.invalidAPIKey
            } else {
                let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
                throw FastinoError.apiRequestFailed(statusCode: httpResponse.statusCode, message: errorMessage)
            }
        } catch let error as FastinoError {
            throw error
        } catch let error as DecodingError {
            logger.error("Failed to decode Fastino response: \(error.localizedDescription)")
            throw FastinoError.invalidResponse
        } catch {
            throw FastinoError.networkError(error)
        }
    }

    // MARK: - Fetch All Memories (for browser view)
    func fetchMemories(searchText: String = "", limit: Int = 50) async {
        guard isConfigured else {
            await MainActor.run {
                self.cachedMemories = []
                self.lastError = "Not configured"
            }
            return
        }

        await MainActor.run {
            self.isLoading = true
            self.lastError = nil
        }

        do {
            let memories = try await queryMemory(text: searchText, limit: limit)
            await MainActor.run {
                self.cachedMemories = memories
                self.isLoading = false
            }
        } catch {
            logger.error("Failed to fetch memories: \(error.localizedDescription)")
            await MainActor.run {
                self.lastError = error.localizedDescription
                self.isLoading = false
            }
        }
    }

    // MARK: - Test Connection
    func testConnection() async throws -> Bool {
        guard isConfigured else {
            throw FastinoError.notConfigured
        }

        // Try a simple query to verify credentials
        _ = try await queryMemory(text: "test", limit: 1)
        return true
    }

    // MARK: - Clear Configuration
    func clearConfiguration() {
        UserDefaults.standard.removeObject(forKey: apiKeyKey)
        UserDefaults.standard.removeObject(forKey: userIdKey)
        UserDefaults.standard.removeObject(forKey: autoIngestKey)
        UserDefaults.standard.removeObject(forKey: useMemoryContextKey)

        isAutoIngestEnabled = false
        useMemoryContext = false
        cachedMemories = []
        lastError = nil

        objectWillChange.send()

        logger.notice("Fastino configuration cleared")
    }
}
