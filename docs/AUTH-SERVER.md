# 5.0 邮箱验证码服务器接口

App 通过「我的 → 连接我的服务器」保存 API 根地址，也可以在 Info.plist 的 AuraAPIBaseURL 设置默认地址。例如 https://api.example.com/v1。根地址需使用 HTTPS。

未设置地址时，登录页明确显示「本机体验模式」，演示码会显示在页面内。设置地址后只调用对应服务器，网络或验证码错误不会切换为演示登录。首次成功验证邮箱时，由服务器自动创建用户，登录和注册共用一条流程。

所有请求使用 POST 和 application/json。下列路径相对于配置的 API 根地址，时间使用 RFC 3339，兼容带毫秒和不带毫秒的 UTC 字符串。

## 请求验证码

`POST /auth/code/request`

```json
{"email":"user@example.com"}
```

成功返回 200。

```json
{
  "challengeId":"opaque-request-id",
  "expiresAt":"2026-12-11T15:05:00Z",
  "resendAfterSeconds":60
}
```

服务器负责发送邮件、限制发送频率和每日额度。验证码建议有效 5 分钟、单次使用、最多验证 5 次，生成时绑定邮箱和 challengeId，并在服务端安全保存验证码摘要。响应中不要返回验证码。不要通过不同响应暴露邮箱是否已经注册。

## 验证并登录或注册

`POST /auth/code/verify`

```json
{"email":"user@example.com","challengeId":"opaque-request-id","code":"123456"}
```

成功返回 200，未注册邮箱在这一步创建用户。

```json
{
  "user":{
    "id":"server-user-id",
    "email":"user@example.com",
    "displayName":"时光旅人",
    "createdAt":"2026-12-11T15:00:00.000Z"
  },
  "accessToken":"opaque-access-token",
  "refreshToken":"opaque-refresh-token",
  "expiresAt":"2026-12-11T15:15:00Z"
}
```

用户 ID 必须稳定。客户端会拒绝空 token、过期会话和与请求邮箱不一致的用户信息。服务器应在成功验证时原子消费验证码。

## 刷新会话

`POST /auth/refresh`

```json
{"refreshToken":"opaque-refresh-token"}
```

返回与登录相同的完整会话结构。建议使用短期 access token 和轮换 refresh token，服务器负责验证有效期、设备状态和撤销状态。

## 退出登录

`POST /auth/logout`

```json
{"refreshToken":"opaque-refresh-token"}
```

成功返回 200 或 204。服务器撤销该 refresh token 及其后续刷新能力。客户端先清理本机钥匙串会话；服务器未确认时会提示用户。

## 错误与客户端行为

| HTTP 状态 | App 行为 |
|---|---|
| 401 / 403 | 提示验证码或会话无效 |
| 410 | 提示验证码过期 |
| 429 | 提示限流，保留用户输入 |
| 其他非 2xx | 提示服务错误，不展示响应正文 |
| 重定向 | 认证请求不跟随重定向 |

会话保存在系统钥匙串，绑定到对应服务器。换服务器前需退出登录。短暂离线时，已有账号可继续浏览本机收藏，页面会显示离线状态；这不会产生新的服务器登录凭证。收到服务器拒绝后需重新验证邮箱。

5.0 的照片、日子、心情和胶囊仍保存在本机。每个账号有独立资料记录，首次登录会将原有访客收藏迁入该账号。之后创建的访客内容保留在访客资料中。相片文件只在所有资料和胶囊都不再引用时清理。

此文档定义客户端的接入契约。本次交付包含客户端与模拟 HTTP 测试，实际邮件发送和生产服务器部署由后续服务端实现。

各本机账号的 DeepSeek / OpenAI 密钥也分别存入钥匙串。旧版已有的 AI 密钥保留在访客配置中，登录后的账号需要单独配置，以免不同账号相互使用 API 额度。
