//
//  OllamaClient.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import Foundation

/// Talks to Ollama running on this Mac. Nothing leaves it.
nonisolated struct OllamaClient: Sendable {
    struct Message: Codable, Sendable, Equatable {
        let role: String
        let content: String
    }

    var baseURL = URL(string: "http://127.0.0.1:11434")!

    /// Chat models installed in Ollama (embedding models are left out).
    func models() async throws -> [String] {
        struct Tags: Decodable {
            struct Model: Decodable { let name: String }
            let models: [Model]
        }
        var request = URLRequest(url: baseURL.appending(path: "api/tags"))
        request.timeoutInterval = 3
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(Tags.self, from: data).models
            .map(\.name)
            .filter { !$0.contains("embed") }
            .sorted()
    }

    /// Tokens the model reads at once: your documents, the job description and
    /// the conversation so far. Ollama's default (often 4,096) would cut them
    /// off. Warm-up and answers must use the same size to share the cache.
    static let contextSize = 16_384

    /// Loads the model and reads the prompt ahead of time, so the first real
    /// answer starts quickly. Ollama keeps what it read for the next request.
    func warmUp(model: String, messages: [Message]) async {
        struct Options: Encodable {
            let num_predict = 1
            let num_ctx = OllamaClient.contextSize
        }
        struct Body: Encodable {
            let model: String
            let messages: [Message]
            let stream = false
            let think = false
            let options = Options()
        }
        var request = URLRequest(url: baseURL.appending(path: "api/chat"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 120
        request.httpBody = try? JSONEncoder().encode(Body(model: model, messages: messages))
        _ = try? await URLSession.shared.data(for: request)
    }

    /// Streams the reply piece by piece. Thinking is turned off because it's
    /// slow; models that don't accept that setting are asked again without it.
    func chat(model: String, messages: [Message], temperature: Double = 0.2) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    do {
                        try await stream(model: model, messages: messages, temperature: temperature,
                                         think: false, into: continuation)
                    } catch OllamaError.thinkingNotSupported {
                        try await stream(model: model, messages: messages, temperature: temperature,
                                         think: nil, into: continuation)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func stream(
        model: String, messages: [Message], temperature: Double, think: Bool?,
        into continuation: AsyncThrowingStream<String, any Error>.Continuation
    ) async throws {
        struct Options: Encodable {
            let temperature: Double
            let num_ctx = OllamaClient.contextSize
        }
        struct Body: Encodable {
            let model: String
            let messages: [Message]
            let stream = true
            let think: Bool?
            let options: Options
        }
        struct Chunk: Decodable {
            struct Content: Decodable { let content: String? }
            let message: Content?
            let done: Bool?
            let error: String?
        }

        var request = URLRequest(url: baseURL.appending(path: "api/chat"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 120 // the first answer also loads the model
        request.httpBody = try JSONEncoder().encode(
            Body(model: model, messages: messages, think: think, options: Options(temperature: temperature)))

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 200
        if status != 200 {
            var body = ""
            for try await line in bytes.lines { body += line }
            if status == 400, think != nil, body.contains("think") { throw OllamaError.thinkingNotSupported }
            if status == 404 { throw OllamaError.message("Ollama doesn't have the model \u{201C}\(model)\u{201D}. Pick another one in Prestream.") }
            throw OllamaError.message("Ollama answered with an error (\(status)).")
        }
        for try await line in bytes.lines where !line.isEmpty {
            let chunk = try JSONDecoder().decode(Chunk.self, from: Data(line.utf8))
            if let error = chunk.error { throw OllamaError.message(error) }
            if let piece = chunk.message?.content, !piece.isEmpty { continuation.yield(piece) }
            if chunk.done == true { break }
        }
    }
}

nonisolated enum OllamaError: LocalizedError {
    case thinkingNotSupported
    case message(String)

    var errorDescription: String? {
        switch self {
        case .thinkingNotSupported: "This model can't turn off thinking."
        case .message(let text): text
        }
    }
}
