import Foundation
import os
import AppKit

// Response structure that can contain both text and image
struct ChatResponse {
    let text: String
    let imageData: Data?

    init(text: String, imageData: Data? = nil) {
        self.text = text
        self.imageData = imageData
    }
}

class ChatService {
    private let logger = Logger(subsystem: "com.bharatkumar.sleekVoice", category: "ChatService")

    // Check if model is a Gemini image generation model
    private func isGeminiImageModel(_ modelId: String) -> Bool {
        return modelId.contains("image") || modelId == "gemini-3-pro-image-preview"
    }

    func sendMessage(messages: [ChatMessage], provider: AIProvider, modelId: String) async throws -> ChatResponse {
        let apiKey = getAPIKey(for: provider)
        guard !apiKey.isEmpty else {
            throw ChatError.missingAPIKey
        }

        // Use native Gemini API for image generation models
        if provider == .gemini && isGeminiImageModel(modelId) {
            return try await sendGeminiImageRequest(messages: messages, modelId: modelId, apiKey: apiKey)
        }

        let endpoint = URL(string: provider.baseURL)!
        let requestBody = createRequestBody(messages: messages, provider: provider, modelId: modelId)

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Set authorization header based on provider
        if provider == .anthropic {
            request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        } else {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ChatError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            logger.error("API request failed with status code: \(httpResponse.statusCode)")
            if let errorBody = String(data: data, encoding: .utf8) {
                logger.error("Error response: \(errorBody)")
            }
            throw ChatError.apiError(statusCode: httpResponse.statusCode)
        }

        let text = try parseResponse(data: data, provider: provider, modelId: modelId)
        return ChatResponse(text: text)
    }

    // MARK: - Gemini Image Generation
    private func sendGeminiImageRequest(messages: [ChatMessage], modelId: String, apiKey: String) async throws -> ChatResponse {
        // Get the last user message as the prompt
        guard let lastUserMessage = messages.last(where: { $0.role == .user }) else {
            throw ChatError.invalidResponse
        }

        let endpoint = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(modelId):generateContent?key=\(apiKey)")!

        // Build the request body for Gemini native API
        let requestBody: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": lastUserMessage.content]
                    ]
                ]
            ],
            "generationConfig": [
                "responseModalities": ["TEXT", "IMAGE"]
            ]
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ChatError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            logger.error("Gemini Image API request failed with status code: \(httpResponse.statusCode)")
            if let errorBody = String(data: data, encoding: .utf8) {
                logger.error("Error response: \(errorBody)")
            }
            throw ChatError.apiError(statusCode: httpResponse.statusCode)
        }

        return try parseGeminiImageResponse(data: data)
    }

    private func parseGeminiImageResponse(data: Data) throws -> ChatResponse {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let firstCandidate = candidates.first,
              let content = firstCandidate["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            throw ChatError.invalidResponse
        }

        var responseText = ""
        var generatedImageData: Data?

        for part in parts {
            // Handle text parts
            if let text = part["text"] as? String {
                responseText += text
            }

            // Handle image parts (inlineData)
            if let inlineData = part["inlineData"] as? [String: Any],
               let base64Data = inlineData["data"] as? String {

                // Decode base64 image
                if let imageData = Data(base64Encoded: base64Data) {
                    generatedImageData = imageData

                    // Save image to Downloads folder
                    let fileName = "gemini_image_\(Date().timeIntervalSince1970).png"
                    let downloadsURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
                    let fileURL = downloadsURL.appendingPathComponent(fileName)

                    do {
                        try imageData.write(to: fileURL)
                        logger.info("Saved generated image to: \(fileURL.path)")

                        // Copy image to clipboard
                        if let image = NSImage(data: imageData) {
                            let pasteboard = NSPasteboard.general
                            pasteboard.clearContents()
                            pasteboard.writeObjects([image])
                        }

                        // Add save info to response text
                        if responseText.isEmpty {
                            responseText = "Image saved to Downloads folder"
                        }
                    } catch {
                        logger.error("Failed to save image: \(error.localizedDescription)")
                    }
                }
            }
        }

        if responseText.isEmpty && generatedImageData == nil {
            responseText = "Response received but no content found."
        }

        return ChatResponse(text: responseText, imageData: generatedImageData)
    }
    
    private func getAPIKey(for provider: AIProvider) -> String {
        let key: String
        switch provider {
        case .openAI:
            key = "OpenAIAPIKey"
        case .anthropic:
            key = "AnthropicAPIKey"
        case .groq:
            key = "GroqAPIKey"
        case .gemini:
            key = "GeminiAPIKey"
        case .cerebras:
            key = "CerebrasAPIKey"
        case .mistral:
            key = "MistralAPIKey"
        case .openRouter:
            key = "OpenRouterAPIKey"
        default:
            return ""
        }
        return UserDefaults.standard.string(forKey: key) ?? ""
    }
    
    private func createRequestBody(messages: [ChatMessage], provider: AIProvider, modelId: String) -> [String: Any] {
        let messageArray = messages.map { message in
            return [
                "role": message.role.rawValue,
                "content": message.content
            ]
        }
        
        let body: [String: Any] = [
            "model": modelId,
            "messages": messageArray,
            "temperature": 0.7,
            "max_tokens": 4096
        ]
        
        return body
    }
    
    private func parseResponse(data: Data, provider: AIProvider, modelId: String = "") throws -> String {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ChatError.invalidResponse
        }
        
        // Anthropic format
        if provider == .anthropic {
            if let content = json["content"] as? [[String: Any]],
               let firstContent = content.first,
               let text = firstContent["text"] as? String {
                return text
            }
        }
        
        // OpenAI/Groq/Cerebras/etc format
        if let choices = json["choices"] as? [[String: Any]],
           let firstChoice = choices.first,
           let message = firstChoice["message"] as? [String: Any],
           let content = message["content"] as? String {
            return content
        }
        
        throw ChatError.invalidResponse
    }
}

enum ChatError: LocalizedError {
    case missingAPIKey
    case invalidResponse
    case apiError(statusCode: Int)
    
    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "API key is missing. Please configure your API key in AI Models settings."
        case .invalidResponse:
            return "Invalid response from AI service."
        case .apiError(let code):
            return "API request failed with status code \(code)."
        }
    }
}
