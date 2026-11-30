# FamilyWealth

家庭财富终端。这是全新写的 SwiftUI 客户端，代码仓库是 [briskkk/clo-ios](https://github.com/briskkk/clo-ios)。

## 用 Xcode 打开

1. 安装 Xcode 16 或更新版本。工程的部署目标是 iOS 17。
2. 打开 `FamilyWealth.xcodeproj`。
3. 选择 **FamilyWealth** scheme，在 iPhone 模拟器或真机上运行。

签名沿用团队 `UNCC6VY98F`，Bundle ID 是 `com.huayanpei.familywealth`。如果这台 Mac 上没有该团队，在 Signing & Capabilities 里改成你自己的团队后再运行。App Group `group.com.huayanpei.familywealth` 也保留着，用来匹配现有签名配置；这一版没有小组件，也不会把数据写进 App Group。

## 接口

生产 API 基址是 [https://www.huayanpei.com](https://www.huayanpei.com)。

- 登录：`POST /api/auth/login`
- 登出：`POST /api/auth/logout`
- 总览：`GET /api/mobile/summary`

登录成功后，Bearer 令牌只写入本机钥匙串。仓库里没有账号、密码或令牌。未登录、会话失效或请求失败时，界面只显示空状态或错误，不会填入演示持仓或模拟行情。
