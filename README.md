# 奥拉时光 · Aura 5.0

原生 SwiftUI 的日子与照片收藏 App。最低 **iOS 17**，**Xcode 16.4**，无第三方运行依赖，Bundle ID 保持 `com.chuan.auradays`。

## 5.0 升级

- 邮箱验证码登录/注册共用流程，包含重发倒计时、错误/过期提示、会话恢复和退出。未接服务器时明确显示本机体验模式，配置 HTTPS 地址后使用真实接口。
- 每个账号独立保存本机资料。首次登录迁移旧版访客收藏，支持迁移中断恢复；退出后资料保留。
- 时光室提供今日心情与手记、随机回忆、1080 × 1440 图片明信片导出，以及定时开启的本机时光胶囊。胶囊附件在从普通相册删除后仍会保留，直到胶囊本身也被删除。
- 保留白底圆角布局、全屏曲面日子详情、展开相片、玻璃导航、触感和减少动态效果支持。光影工坊移至时光室右上角入口。
- 保留真实照片导入、滤镜、关联日子、搜索、提醒和日子 JSON 备份。
- 已从 GitHub 拉取 6 个开发 skill 到 .agents/skills，保留来源、版本和许可证。

服务器接入见 [邮箱验证码协议](docs/AUTH-SERVER.md)。技能来源见 [GitHub skills](docs/GITHUB-SKILLS.md)。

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

1. 校验工程与资源，并运行核心回归测试。
2. 构建 iOS 模拟器 App，启动并上传原生首页与详情截图 `native-simulator-preview`。
3. 构建 Release 真机 App，上传 `AuraDaysPhotos-5.0-unsigned`，包含未签名 IPA。
4. 上传构建日志，便于定位问题。

未签名 IPA 需自行签名安装。当前交付不包含签名证书，也没有替你上传 App Store。

## 数据与权限

旧版 `aura.events.v1` 和 `aura.photos.v2` 数据会迁入 5.0 的本机资料库，原始记录保留。图片放在 App Documents。照片经选择器授权后导入缩放至最长边 4096 px 的本机 JPEG 副本，保留方向，**不是原始分辨率、EXIF 或 Live Photo 备份**。滚动缩略图按需解码，调色不覆盖原片。

JSON 备份仅包含日子元数据，**不包含照片文件、文案或 API Key**。导入按 ID 合并，保留已有日子，清除外部封面引用、置顶标记并关闭导入项提醒，需重新编辑开启。卸载 App 会删除 App 的本机照片与日子，重要照片请另行导出。

AI 为可选功能。只有主动生成文案，或确认提交照片建议时才调用对应服务；可能产生服务费用。联网文案会发送事件名称、日期、备注、照片数量和输入心情；照片建议会发送所选照片与输入文字。API 响应正文不写入错误提示或日志。

每年纪念日的 2 月 29 日在非闰年显示为 3 月 1 日。通知使用当前计算后的月日创建重复提醒，并在 App 再次进入前台时更新；跨闰年且长期不打开 App 时，这类特殊提醒日期可能需重新打开 App 校正。通知还受系统权限、专注模式、通知数量限制影响。

## 验证范围

此次工作环境为 Linux。**已实际执行**：35 项 Swift 核心测试、Swift 编译器全部源文件语法解析、工程资源一致性检查、OpenStep 工程格式解析、plist / JSON / YAML / scheme 校验、diff 检查。

**尚未执行**：iOS SDK 类型检查、Mac 构建、模拟器交互与真机验收、真实密钥的联网调用。已提供 Mac CI 的设备和模拟器编译流程；原生截图流程取决于运行环境。此处只记录本机实际完成的检查。

详见 [验收清单](docs/ACCEPTANCE.md) 和 [本次验证记录](docs/VALIDATION.md)。

## 时光胶囊与昵称

胶囊以设备时间决定 App 内可打开的时刻，内容保存在本机资料库，不作为密码保险箱或服务器可信时间锁。昵称保存在该账号的本机资料中。卸载 App 会删除本机收藏、心情和胶囊，请自行保留重要内容的副本。
