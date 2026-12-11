import Foundation
import UIKit

/// HTTPS text generation and optional OpenAI photo advice.
/// No pixel generation, scene recognition or automatic semantic clustering is claimed.
actor AIService {
    static let shared = AIService()
    private init() {}

    // MARK: - 时光文案（DeepSeek 优先，OpenAI 兜底）

    func generateSentimentalCopy(for event: CountdownEvent, mood: String = "", profile: String) async throws -> String {
        let deepseekKey = KeychainStore.shared.readAPI("deepseek_api_key", profile: profile)
        let openAIKey = KeychainStore.shared.readAPI("openai_api_key", profile: profile)
        let days = event.headlineDays
        let prompt = """
        你是一位克制、诗意的中文散文作者。用户正在记录“\(event.title)”（\(event.subtitle)），
        目标 \(event.targetText)，\(event.statusLabel) \(days) 天，相册里有 \(event.photoCount) 张回忆照片。
        \(mood.isEmpty ? "" : "用户此刻的心情是：「\(mood)」请回应这份心情。")
        请写一段 3–5 句的温柔中文文案，语气契合事件，不要默认离别或悲伤。第一句点出\(event.statusLabel) \(days) 天，第二句写一个具体场景（河、雨、站台、咖啡），
        后面写珍惜当下和记忆。不要鸡汤，不要感叹号堆砌，不要分段标题，直接给正文。
        """
        // 先 DeepSeek-R1（reasoning 强，情感共鸣好），失败再试 GPT-4o。
        if !deepseekKey.isEmpty {
            do {
                return try await chat(
                    baseURL: "https://api.deepseek.com/v1/chat/completions",
                    apiKey: deepseekKey,
                    model: "deepseek-reasoner",
                    system: "你擅长用具体意象写温柔、克制的生活散文。",
                    user: prompt,
                    temperature: 0.9
                )
            } catch {
                try Task.checkCancellation()
                guard !openAIKey.isEmpty else { throw error }
            }
        }
        if !openAIKey.isEmpty {
            return try await chat(
                baseURL: "https://api.openai.com/v1/chat/completions",
                apiKey: openAIKey,
                model: "gpt-4o",
                system: "你擅长用具体意象写温柔、克制的生活散文。",
                user: prompt,
                temperature: 0.9
            )
        }
        throw AIError.noAPIKey
    }

    // MARK: - 照片文字建议（GPT-4o Vision）

    /// Returns text advice; photos are sent only after the view's explicit submit confirmation.
    func photoAdvice(image: UIImage, instruction: String, profile: String) async throws -> String {
        guard let jpeg = image.jpegData(compressionQuality: 0.85) else { throw AIError.badImage }
        let base64 = jpeg.base64EncodedString()
        let key = KeychainStore.shared.readAPI("openai_api_key", profile: profile)
        guard !key.isEmpty else { throw AIError.noAPIKey }
        let body: [String: Any] = [
            "model": "gpt-4o",
            "messages": [[
                "role": "user",
                "content": [
                    ["type": "text", "text": "请分析照片的光线、构图与色彩，给出简洁可操作的建议。你只能返回文字，不要声称已经修改图片。用户要求：\(instruction)"],
                    ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(base64)"]],
                ],
            ]],
            "max_tokens": 800,
        ]
        let data = try await post(url: "https://api.openai.com/v1/chat/completions", apiKey: key, body: body)
        return try parseContent(from: data)
    }

    // MARK: - 通用 chat completions

    private func chat(baseURL: String, apiKey: String, model: String,
                      system: String, user: String, temperature: Double) async throws -> String {
        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user],
            ],
            "temperature": temperature,
        ]
        let data = try await post(url: baseURL, apiKey: apiKey, body: body)
        return try parseContent(from: data)
    }

    private func post(url: String, apiKey: String, body: [String: Any]) async throws -> Data {
        guard let endpoint = URL(string: url) else { throw AIError.badURL }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 60
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw AIError.emptyResponse }
        guard (200...299).contains(http.statusCode) else {
            // Do not surface response bodies, which can contain sensitive request information.
            throw AIError.httpError(http.statusCode)
        }
        return data
    }

    /// DeepSeek 会在 choices[0].message 里同时返回 reasoning_content 与 content，
    /// 只取 content（最终答案），reasoning_content 仅用于调试，不展示、不保存。
    private func parseContent(from data: Data) throws -> String {
        struct Response: Decodable {
            struct Choice: Decodable {
                struct Message: Decodable {
                    var content: String?
                    var reasoning_content: String?
                }
                var message: Message
            }
            var choices: [Choice]
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        guard let text = decoded.choices.first?.message.content?
            .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            throw AIError.emptyResponse
        }
        return text
    }

    enum AIError: LocalizedError {
        case noAPIKey, badURL, badImage, emptyResponse
        case httpError(Int)
        var errorDescription: String? {
            switch self {
            case .noAPIKey: return "未配置 API Key，请在右上角 … → API 设置里填写。"
            case .badURL: return "请求地址无效。"
            case .badImage: return "图片读取失败。"
            case .emptyResponse: return "模型返回为空，请重试。"
            case .httpError(let code):
                switch code {
                case 401, 403: return "密钥无效或没有模型权限，请检查 AI 设置。"
                case 429: return "调用额度不足或请求过于频繁，请稍后重试。"
                default: return "AI 服务暂时不可用（HTTP \(code)），请稍后重试。"
                }
            }
        }
    }
}
