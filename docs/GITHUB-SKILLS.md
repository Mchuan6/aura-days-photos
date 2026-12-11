# 从 GitHub 拉取的开发 Skills

项目的 `.agents/skills` 包含 6 个完整技能目录，保留上游 SKILL.md、参考文件与许可证。精确提交记录在 `.agents/skills/SOURCES.json`。

| Skill | 上游来源 | 本项目使用范围 |
|---|---|---|
| swiftui-expert-skill | https://github.com/AvdLee/SwiftUI-Agent-Skill | SwiftUI 状态、布局、交互与可访问性 |
| swift-concurrency | https://github.com/AvdLee/Swift-Concurrency-Agent-Skill | actor、异步请求和过期响应隔离 |
| swiftui-pro | https://github.com/twostraws/SwiftUI-Agent-Skill | SwiftUI 正确性与代码审查 |
| mobile-ios-design | https://github.com/wshobson/agents | 原生 iOS 界面与导航 |
| interaction-design | https://github.com/wshobson/agents | 回弹反馈、状态转换和减少动态效果 |
| auth-implementation-patterns | https://github.com/wshobson/agents | 邮箱验证码、会话和凭证边界 |

本项目沿用现有 iOS 17 / Swift 5 / Xcode 16.4 构建设置。应用上游建议时需核对项目 SDK，不应直接引入新 SDK 专属 API，也无需为了采用技能改变最低系统版本。技能目录是开发资料，不会打入 App 运行包。
