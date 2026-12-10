import Foundation
import UIKit

/// DeepSeek-R1 + GPT-4o 接入层（OpenAI 兼容的 /v1/chat/completions）。
/// - DeepSeek-R1：推理与情感生成、图像语义归档。`reasoning_content` 会被解析出来，
///   只取最终文案给用户看，推理过程不展示。
/// - GPT-4o Vision：AI 修图（局部修图 / 生成式扩图 / 电影质感调色）与倒数海报。
/// - 没填 Key 时直接抛错，调用方用本地示例兜底；Key 绝不写进代码、日志和 UserDefaults。
actor AIService {
    static let shared = AIService()
    private init() {}

    private(set) var lastModelUsed = "DeepSeek-R1"

    func modelUsed() -> String { lastModelUsed }

    // MARK: - 1. 伤感文案（DeepSeek-R1 优先，GPT-4o 兜底）

    func generateSentimentalCopy(for event: CountdownEvent, mood: String = "") async throws -> String {
        let days = max(0, event.daysRemaining)
        let prompt = """
        你是一位克制、诗意的中文散文作者。用户正在倒数“\(event.title)”（\(event.subtitle)），
        目标 \(event.targetText)，还剩 \(days) 天，相册里有 \(event.photoCount) 张回忆照片。
        \(mood.isEmpty ? "" : "用户此刻的心情是：「\(mood)」请回应这份心情。")
        请写一段 5 句左右的伤感文案：第一句点出还剩 \(days) 天，第二句写一个具体场景（河、雨、站台、咖啡），
        后面写时间、相片与回不去的日子。不要鸡汤，不要感叹号堆砌，不要分段标题，直接给正文。
        """
        // 先 DeepSeek-R1（reasoning 强，情感共鸣好），失败再试 GPT-4o。
        if !KeychainStore.shared.read("deepseek_api_key").isEmpty {
            lastModelUsed = "DeepSeek-R1"
            return try await chat(
                baseURL: "https://api.deepseek.com/v1/chat/completions",
                apiKey: KeychainStore.shared.read("deepseek_api_key"),
                model: "deepseek-reasoner",
                system: "你擅长用具体意象写克制的伤感散文。",
                user: prompt,
                temperature: 0.9
            )
        }
        if !KeychainStore.shared.read("openai_api_key").isEmpty {
            lastModelUsed = "GPT-4o"
            return try await chat(
                baseURL: "https://api.openai.com/v1/chat/completions",
                apiKey: KeychainStore.shared.read("openai_api_key"),
                model: "gpt-4o",
                system: "你擅长用具体意象写克制的伤感散文。",
                user: prompt,
                temperature: 0.9
            )
        }
        throw AIError.noAPIKey
    }

    // MARK: - 2. AI 修图指令（GPT-4o Vision：传图 + 自然语言指令）

    /// 返回模型给出的修图后图片 URL 或 base64（取决于服务端实现）。
    /// v1 只做“发得出、收得到”的通路：把原图 base64 + 指令发给 GPT-4o，
    /// 拿到返回的描述/图片后由调用方展示；真正的像素级重绘建议接 Replicate / fal.ai 的
    /// 图像模型，接口形状相同，换 baseURL 与 model 即可。
    func retouch(image: UIImage, instruction: String) async throws -> String {
        guard let jpeg = image.jpegData(compressionQuality: 0.85) else { throw AIError.badImage }
        let base64 = jpeg.base64EncodedString()
        let key = KeychainStore.shared.read("openai_api_key")
        guard !key.isEmpty else { throw AIError.noAPIKey }
        lastModelUsed = "GPT-4o Vision"
        let body: [String: Any] = [
            "model": "gpt-4o",
            "messages": [[
                "role": "user",
                "content": [
                    ["type": "text", "text": "请按这条指令描述你会对这张照片做的修图，并给出可执行的修图参数（曝光、色温、裁剪、需要消除的物体、扩图方向）。指令：\(instruction)"],
                    ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(base64)"]],
                ],
            ]],
            "max_tokens": 800,
        ]
        let data = try await post(url: "https://api.openai.com/v1/chat/completions", apiKey: key, body: body)
        return try parseContent(from: data)
    }

    // MARK: - 3. 语义聚类（DeepSeek：把照片描述分进“塞纳河黄昏 / 雨后巴黎…”这类簇）

    func cluster(photoDescriptions: [String]) async throws -> [String] {
        let key = KeychainStore.shared.read("deepseek_api_key")
        guard !key.isEmpty else { throw AIError.noAPIKey }
        lastModelUsed = "DeepSeek-R1"
        return try await chat(
            baseURL: "https://api.deepseek.com/v1/chat/completions",
            apiKey: key,
            model: "deepseek-chat",
            system: "你是照片归档助手，只输出 JSON 数组，例如 [\"塞纳河黄昏\", \"雨后巴黎\"]。",
            user: "把这些照片按场景与情绪聚成 3–5 个簇，只返回簇名 JSON 数组：\n" + photoDescriptions.joined(separator: "\n"),
            temperature: 0.3
        )
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .components(separatedBy: "\n")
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
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw AIError.httpError(String(data: data, encoding: .utf8) ?? "HTTP error")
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
        case httpError(String)
        var errorDescription: String? {
            switch self {
            case .noAPIKey: return "未配置 API Key，请在右上角 … → API 设置里填写。"
            case .badURL: return "请求地址无效。"
            case .badImage: return "图片读取失败。"
            case .emptyResponse: return "模型返回为空，请重试。"
            case .httpError(let s): return "请求失败：\(s.prefix(200))"
            }
        }
    }
}
