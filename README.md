# 奥拉时光 · Aura 2.2

原生 SwiftUI 的日子与照片收藏 App。最低 **iOS 17**，**Xcode 16.4**，无第三方运行依赖，Bundle ID 保持 `com.chuan.auradays`。

## 这次升级

2.2 按参考图重写日子详情。详情全屏展示，上方是铺满宽度的照片、浮动玻璃返回/分享按钮和衬线倒数数字。下方是带曲面顶边的白色手记，关联照片用三张展开的白边相片呈现，支持点击原图、轻拨翻换和导入。计时、时间线与 AI 私语放在手记右侧更多菜单。默认海边封面与示例相片已经随包提供，导入自己的照片后显示真实内容。


- **日子**：白底日程列表、圆角海岸列车封面、大字倒数、四类筛选、搜索、排序、置顶；新建与编辑共用表单，支持倒数日、正数日与每年纪念日。
- **Q 弹交互**：按压缩放回弹、Dock 选中胶囊流动、图标弹跳、分层入场、数字过渡、照片卡组拖动与轻触反馈。遵守系统“减少动态效果”“减少透明度”；触感可关闭。
- **回忆**：系统照片选择器每次最多导入 20 张，单张大图翻页与联动缩略图、命名、收藏、关联日子、名称搜索、按导入时间排序、按关联日子筛选、分享、删除本机副本。删除日子保留照片。
- **光影工坊**：Core Image 原片 / 柔光 / 落日 / 胶片 / 黑白，浓度调节、原片对比、另存到回忆；通过系统分享面板导出照片。无需 Key 或网络。
- **AI**：DeepSeek 文案失败后尝试 OpenAI，再失败使用符合当前日子的本地文案。OpenAI 照片建议在发送前确认，返回文字建议。密钥只存钥匙串，状态表示“已配置”。
- **提醒**：真正接入系统本地通知，编辑/删除同步更新；支持自选时间，每年纪念日按年重复。用户关闭权限时提示，不假装已连通。
- **我的**：统一白底外观、触感设置、JSON 日子备份导入导出；真实日子与照片数量，所有入口都有实际动作。
- **基础修复**：保留 v1 日子数据；清空日子后不再恢复示例；搜索包含置顶日子；正数日使用开始日期；过期日不再永远显示 0；文案按事件分别保存；缩图解码、128 MB 图片缓存、后台调色与 JPEG 编码；补齐真实 AppIcon。

首次安装提供 5 个日子示例，日期立即保存，随后会随时间自然变化。首页日程旁的筛选菜单中选择「移除示例日子」 可删除它们，编辑过的示例会变成正式日子。空相册可浏览标明「示例相册」的 5 张内置图。导入个人照片后切换为个人相册；内置图不计入照片数量。

## 本地运行

用 Mac 打开 `AuraDaysPhotos.xcodeproj`，选择 `AuraDaysPhotos` Scheme 和 iOS 17+ 模拟器运行。真机运行时在 Signing & Capabilities 选择自己的开发团队。

```bash
python3 scripts/validate_project.py
swift test
xcodebuild -project AuraDaysPhotos.xcodeproj \
  -scheme AuraDaysPhotos -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build-simulator CODE_SIGNING_ALLOWED=NO build
```

`Package.swift` 仅用于 Foundation 核心测试；App 仍由 Xcode 项目构建，不要把 Swift Package 当成 iOS App 打开。

## GitHub Actions 打包

`.github/workflows/ios.yml` 在 main、upgrade/** 分支提交、PR 和手动运行时执行：

1. 校验工程与资源，并运行 13 项核心回归测试。
2. 构建 iOS 模拟器 App，启动并上传原生首页与详情截图 `native-simulator-preview`。
3. 构建 Release 真机 App，上传 `AuraDaysPhotos-2.2-unsigned`，包含未签名 IPA。
4. 上传构建日志，便于定位问题。

未签名 IPA 需自行签名安装。当前交付不包含签名证书，也没有替你上传 App Store。

## 数据与权限

日子沿用 `aura.events.v1`，照片索引用 `aura.photos.v2`，图片放在 App Documents。照片经选择器授权后导入缩放至最长边 4096 px 的本机 JPEG 副本，保留方向，**不是原始分辨率、EXIF 或 Live Photo 备份**。滚动缩略图按需解码，调色不覆盖原片。

JSON 备份仅包含日子元数据，**不包含照片文件、文案或 API Key**。导入按 ID 合并，保留已有日子，清除外部封面引用、置顶标记并关闭导入项提醒，需重新编辑开启。卸载 App 会删除 App 的本机照片与日子，重要照片请另行导出。

AI 为可选功能。只有主动生成文案，或确认提交照片建议时才调用对应服务；可能产生服务费用。联网文案会发送事件名称、日期、备注、照片数量和输入心情；照片建议会发送所选照片与输入文字。API 响应正文不写入错误提示或日志。

每年纪念日的 2 月 29 日在非闰年显示为 3 月 1 日。通知使用当前计算后的月日创建重复提醒，并在 App 再次进入前台时更新；跨闰年且长期不打开 App 时，这类特殊提醒日期可能需重新打开 App 校正。通知还受系统权限、专注模式、通知数量限制影响。

## 验证范围

此次工作环境为 Linux。**已实际执行**：13 项 Swift 核心测试、Swift 编译器全部源文件语法解析、工程资源一致性检查、OpenStep 工程格式解析、plist / JSON / YAML / scheme 校验、diff 检查。

**尚未执行**：iOS SDK 类型检查、Mac 构建、模拟器交互与真机验收、真实密钥的联网调用。已配置 Mac CI 构建与启动截图，但交付时未推送远端，因此没有宣称 CI 已通过，也未生成 IPA。

详见 [验收清单](docs/ACCEPTANCE.md) 和 [本次验证记录](docs/VALIDATION.md)。
