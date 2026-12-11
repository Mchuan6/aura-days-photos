# 验证记录

日期：2026-12-11。基础版本：`fc523c3`。2.2 更新包含全屏曲面详情、高质量照片资源和三张扇形相片。工作环境：Linux x86_64，Swift 6.0.3，语言模式 Swift 5。最低 iOS 17，Mac CI 指定 Xcode 16.4。

已执行：

| 检查 | 结果 |
|---|---|
| `swift test` | 13 项通过，0 失败 |
| `swiftc -frontend -parse AuraDaysPhotos/*.swift` | 14 个原生 Swift 源文件通过语法解析 |
| `python3 scripts/validate_project.py` | 工程 source membership、ID、资源、图标、Info.plist、scheme 通过 |
| OpenStep 工程解析 | `pbxproj` 解析通过 |
| AppIcon / 详情照片 | 已打开检查，1024 × 1024，不透明 RGB PNG |
| plist / JSON / scheme / workflow YAML | 格式校验通过 |
| `git diff --check` | 通过 |

核心测试覆盖：

- 夏令时的 23 / 25 小时日、跨午夜，按自然日计算。
- 过去日期保留符号，同一天返回 0。
- 每年纪念日包含今天、过期自动跨年、闰日的非闰年映射。
- 普通倒数与正数不自动改写目标日期。
- v1 缺少新字段的数据仍可解码。
- 已保存空数组与首次启动区分，损坏数据不静默替换为示例。
- 正数/过期日显示，文案使用当前事件名称。
- 备份和照片元数据序列化，重复导入去重、保留已有内容、移除外部图片引用与提醒。

尚未执行的验证：

- SwiftUI / UIKit / Core Image / UserNotifications 在 iOS SDK 下的类型检查与运行。
- Mac CI 构建、模拟器首页与详情启动截图、真机 UI 和通知验收。
- DeepSeek / OpenAI 真实请求（未提供密钥）。

语法解析与 Foundation 测试不能替代 iOS 构建。仓库内已提供 Mac 工作流与交互验收清单；交付源码尚未推送，因此此处不把未来 CI 的检查记为已通过。
