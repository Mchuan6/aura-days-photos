# 奥拉时光 Aura Days & Photos

iOS 27 风格 Hyper-Glass（超透水晶玻璃）倒数日 + 智能相册 App。
**白底 #FFFFFF / 雾面 #FAFAFC**，iOS 17+ 原生 SwiftUI，零第三方依赖。

> 视觉方向：白底、克制、优雅。所有次要功能收进右上角 `...` 菜单，页面上不留冗余按钮。
> 上一版你否定的“太丑 / 单相册”问题已按你的要求改了：白底 + 倒数日 + 相册，两个功能都是玻璃效果。

## 三个页面（按需求文档 1:1 实现）

| 页面 | 内容 |
|---|---|
| **首页 · 奥拉倒数日** | 标题 + API 状态点（● GPT & DeepSeek 已连接）/ `+` / `...`；胶囊玻璃搜索框；置顶 Hero 大卡：自定义背景图（PhotosPicker 长按/点“自定义背景”换图）、巨大 3D 水晶数字 `14天`、逐秒计时胶囊 `08 时 : 32 分 : 15 秒`、目标日期、紫色渐变玻璃进度条“最后 14 天”；倒数列表：毕业 45 天 / 妈妈生日 8 天 / 在一起 1000 天已过 128 天 / 考研 92 天，带微型叠放照片 |
| **详情页 · 离别倒数** | 返回 / 标题 / 分享 / `...`；同款 Hero；**AI 时光私语卡片**：需求文档原版伤感文案，底部只留“换一篇文案”+“倾诉此刻心情… ⚡重新生成”；**扑克牌扇形相册**：4 张牌（离别车票 T-45 / 最后的合影 T-20 / 塞纳河雨夜 T-14 / 整理行囊 T-10）+ 右侧 `+32张` 卡堆，横向滑拨最上层牌沉到底部；里程碑时间轴 T-90 / T-30 / T-14（进行中）/ T-0 |
| **相册页 · 智能流光相册** | `● DeepSeek & GPT-4o 语义索引`；语音/自然语言搜索框；AI 智能聚类（塞纳河黄昏 / 街角咖啡 / 雨后巴黎 / 车站送别，非对称流光卡片，不是 iOS 九宫格）；标签 `#离别倒计时 #时光记忆 #巴黎电影感`；底部 AI 修图条 + “智能消除 / 生成式扩图”芯片 |
| **底部 Dock** | 悬浮玻璃胶囊：倒数日 / 智能相册 / AI 修图 / 我的 |

## AI 接入（`AIService.swift`）

| 模型 | 用途 | 接口 |
|---|---|---|
| **DeepSeek-R1** `deepseek-reasoner` | 伤感文案生成、照片语义聚类 | `https://api.deepseek.com/v1/chat/completions`，解析 `reasoning_content` 之外的最终 `content` |
| **GPT-4o Vision** `gpt-4o` | AI 修图（传图 + 自然语言指令）、倒数海报文案 | `https://api.openai.com/v1/chat/completions`，`image_url` 传 base64 图 |

- Key 在 App 内填：任一页右上角 `...` → **API 设置**，或“我的”→ API 设置。
- **Key 只进系统钥匙串（`KeychainStore`），不进代码、不进 UserDefaults、不进日志。** 没填 Key 也能用：文案走本地示例兜底，修图会提示先填 Key。
- 文案优先 DeepSeek-R1，失败自动换 GPT-4o，再失败用本地示例，绝不卡住。

## 项目结构

```
AuraDaysPhotos/
├── AuraDaysPhotos.xcodeproj/   # 手写 project.pbxproj，可用 xcodebuild 编译
├── AuraDaysPhotos/
│   ├── AuraDaysPhotosApp.swift # App 入口（强制浅色白底）
│   ├── Models.swift            # 倒数日 / 照片 / 聚类 / 里程碑 / 示例数据
│   ├── Theme.swift             # Hyper-Glass 规范：ultraThinMaterial + 0.5px 彩虹描边 + 柔和阴影
│   ├── Store.swift             # 唯一数据源 + Keychain（本地持久化）
│   ├── AIService.swift         # DeepSeek-R1 + GPT-4o Vision（OpenAI 兼容接口）
│   ├── ImageStore.swift        # 自定义背景图存 Documents + Hero 渐变占位
│   ├── ContentView.swift       # 悬浮玻璃 Dock + 我的
│   ├── HomeView.swift          # 页面 1：首页倒数空间（逐秒计时器）
│   ├── EventDetailView.swift   # 页面 2：AI 文案 + 扑克牌扇形相册 + 里程碑
│   ├── AlbumView.swift         # 页面 3：智能聚类相册 + AI 修图条
│   ├── AIEditView.swift        # AI 修图页（选图 / 指令 / 一键生成）
│   ├── AddEventView.swift      # 新建倒数日 + API 设置（玻璃表单）
│   ├── Info.plist
│   └── Assets.xcassets/        # AppIcon + AccentColor（紫）
└── .github/workflows/ios.yml   # 云端 Mac 编译未签名 .ipa（和圣诞树同一套路）
```

Bundle ID：`com.chuan.auradays`，最低 iOS 17.0。

## 示例数据说明（重要）

示例日期按“今天 + N 天”生成，所以无论哪天打开，首页永远是 **14 / 45 / 8 / 92 天**，和需求文档的数字一致。
巴黎示例对应的真实目标日是 **2027-07-15**，正式使用时在 `+ 新建` 里选真实日期即可，代码在 `Models.swift` 的 `SampleData` 里有注释。

照片目前是渐变占位（没捆绑任何网络图片）：Hero 背景点“自定义背景”选真照片；相册聚类正式版接 PhotoKit 真实照片，按“时间河流”错落排布。

## 推送到 GitHub（和圣诞树一样，没有 Mac 也能打包）

```bash
cd AuraDaysPhotos
git init
git add .
git commit -m "Aura Days & Photos v1"
git branch -M main
git remote add origin https://github.com/<用户名>/aura-days-photos.git
git push -u origin main
```

> 注意：和圣诞树那次一样，`.github/workflows/ios.yml` 如果用网页上传，GitHub App 可能无权创建 workflow 文件，需要在网页上手动创建一次（不要嵌套成 `ios.yml/ios.yml`）。
> 另外 AppIcon 的 PNG 是二进制文件，走不了这次的文本推送：本地 `AppIcon.appiconset/Contents.json` 已临时改成空 images（否则云端编译会因缺图报错），图标不影响编译。建仓后在网页上把本地的 `AppIcon-1024.png` 拖进 `AuraDaysPhotos/Assets.xcassets/AppIcon.appiconset/`，再把 Contents.json 改回带 `{"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}` 的那一项即可。
> 推送后打开仓库 → **Actions** → 等 `Build unsigned IPA` 跑完 → 下载 `AuraDaysPhotos-unsigned` → 自签名安装（AltStore / Sideloadly，和圣诞树同一套流程）。

本地有 Mac 时：`open AuraDaysPhotos.xcodeproj`，选真机或模拟器运行。

## 明确不做的（v1）

- 全系统玻璃注入：侧载 App 改不了锁屏/主屏幕/控制中心，那是越狱的地盘，和之前聊过的一样。
- 像素级 AI 重绘出图：v1 的 GPT-4o Vision 通路已通（发图 + 指令 → 返回修图方案），真正的像素重绘建议接 Replicate / fal.ai 的图像模型，接口形状相同，换 baseURL 与 model 即可。
- 语音搜索、本地通知提醒：入口已留好（搜索框 mic 按钮、新建页提醒开关），v1.1 接 Speech / UNUserNotificationCenter。
- 家人共享、多设备同步：需要后端 / CloudKit，留作 v2。

## 验证说明（诚实版）

- 本机是 Linux、没有 Xcode，**没有真正跑过 `xcodebuild`**，无法保证一次编译通过。
- 已做的检查：全部 Swift 文件括号/结构人工核对、文件与 `project.pbxproj` 引用逐一对齐（12 个 Swift 文件）、`Info.plist` / `Assets.xcassets` / `ios.yml` 格式校验、AppIcon PNG 真实生成。
- 首次在 GitHub Actions 上编译如报错，把 Actions 日志贴回来，按报错逐项修。最可能出问题的地方：手写 `project.pbxproj`、`.glassEffect` 未用（刻意只用 `ultraThinMaterial` 保 iOS 18 兼容）、`PhotosPicker` / `ShareSheet` 的 API 细节。
