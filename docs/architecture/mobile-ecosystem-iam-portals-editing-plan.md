# XWorkmate Mobile 开源生态架构与落地规划规范（直连 `dsh-xworkmate-account` 版）

> **状态**：规划定稿（Wave 0 待三方签字锁定）  
> **核对日期**：2027-01-02  
> **基线仓库**：`shipyard-products/Xworkmate-mobile`（`main` HEAD `7b86a72`，`version: 1.2.6+11`）  
> **关键架构决策**：**不再依赖 `dsh-mobile-plugin`（`/api/mobile/v1/*`）**，直接复用 **`dsh-xworkmate-account` + `dsh-cloud-handoff` + 受管 Bridge `/acp/rpc`（`xworkmate.sync.*`）+ `accounts.svc.plus` `/api/v1/sessions`** 实现跨桌面、云端与手机的任务会话共享。  
> **配套工单**：[Wave 0–4 可执行工单清单](../tasks/mobile-ecosystem-wave-tickets.md) · [手机端任务白皮书](../xworkmate-mobile-whitepaper.md) · [最小任务清单](../xworkmate-mobile-minimum-tasks.md)

---

## 1. 生态定位与开源解决方案全景

`Xworkmate-mobile` 是 **XWorkTech 开源解决方案生态中的移动端枢纽**——承担统一身份与扫码认证器、云端/私有自托管双栖工作台、跨产品深链路由以及随身轻编辑驾驶舱四重职责。桌面端（`xworkmate-app`）与云端（`xworkmate-cloud.svc.plus`）均运行 **`dsh-xworkmate-account`**，手机端直接接入同一套账号、租户上下文与任务会话同步总线，**零额外移动宿主插件、零独立配对令牌**。

### 1.1 核心生态服务矩阵

| 层级 | 对外域名 | 仓库 / 服务归属 | 角色定位 | 与 Mobile 的联动关系 |
| --- | --- | --- | --- | --- |
| 生态产品 1 | `https://xconnect.svc.plus` | XConnect 跨网络接入生态 | 跨网络/安全网络连接与客户端生态 | 统一扫码登录（`M07`）；统一 IAM 身份 |
| 生态产品 2 | `https://xworkmate.svc.plus` | `ai-workspace-lab/xworkmate-app`（Desktop + `dsh-xworkmate-account`） | AI Workspace 桌面与移动协同工作台 | **同账号自动共享任务会话**；`xworkmate://handoff` 深链续接 |
| 生态产品 3 | `https://xconnect-zero.svc.plus` | `ai-workspace-xstream/XConnect-One`（XConnect-Zero） | 零信任私网 Overlay 入网与端到端加密隧道 | 可选扫码入网（`xconnect://join/...`）；用于私网可达性 |
| 生态产品 4 | `https://xworkmate-cloud.svc.plus` | `ai-workspace-lab/xworkmate-remote-desktop`（别名 `xworkmate-remote-desktop.svc.plus`）+ `dsh-xworkmate-account` | 云端托管工作区 / 远程桌面 / DSH Cloud | Host Hub 聚合云端设备（`/api/account/devices`）；Portal Hand-off；扫码登录（`M07`） |
| 统一 IAM & 任务控制面 | `https://accounts.svc.plus` | `shipyard-kit/accounts` | 统一身份 / OAuth2 / OIDC Provider / MFA / Overlay v1 / Task Sessions v1 | 系统浏览器 SSO、账密+MFA、跨端扫码授权事务、`/api/v1/sessions` 持久任务会话、Portal Hand-off |
| 统一控制台 | `https://console.svc.plus` | `portal`（Next.js BFF，代理 `accounts.svc.plus`） | 租户 / 成员 / 节点 / 设备吊销 / 审计与计费控制台 | One-Time Hand-off 免二次输密访问；扫码登录（`M07`） |
| 开源门户 | `https://xworktech.com` | `portal` | 开源主站、文档、模板/Skill 目录、隐私合规与支持 | 零凭据公开浏览器；深链导入模板/Skill 预览确认 |
| 受管 Bridge & 同步总线 | `https://xworkmate-bridge.svc.plus/acp/rpc` | `ai-workspace-lab/xworkmate-bridge` | 统一 JSON-RPC 2.0 入口（`xworkmate.sync.*` + `session.*`） | 使用安全存储中的 `BRIDGE_AUTH_TOKEN` 读写共享会话与触发执行 |

### 1.2 显式下线与移除边界（无双轨兼容残留）

- **不依赖并移除 `dsh-mobile-plugin`（`/api/mobile/v1/*`）**：移动端不再要求桌面或云宿主额外安装 `dsh-mobile-plugin`，彻底消除 `x-dsh-proto: 2` 不兼容、逐主机手工配对 Bearer Token 及第三方中继（`wnluo.com`）暴露面。
- **`xworkspace-console` 已归档下线**：不再纳入目标架构、门户入口或新接口契约，移动端统一联动 `console.svc.plus`（由 `portal` 服务提供）。
- **OpenClaw 彻底退役**：`openclaw.svc.plus`、`openclaw-multi-session-plugins`、`~/.openclaw/` 严禁重入架构、路由或兼容垫片。

### 1.3 总体拓扑图

```mermaid
flowchart TB
    subgraph OpenSourceEco["XWorkTech 开源解决方案生态 (官方云 / 企业自托管同构)"]
        P1["xworktech.com\n开源门户 · 文档 · 模板/Skill 目录"]
        P2["xworkmate-cloud.svc.plus\nXworkmate Cloud + dsh-xworkmate-account"]
        P3["console.svc.plus\nSVC+ 统一控制台 (portal BFF)"]
        XC["xconnect.svc.plus\nXConnect 接入生态"]
        XZ["xconnect-zero.svc.plus\nXConnect-Zero / XConnect-One Overlay"]
        IAM["accounts.svc.plus\n统一 IAM · MFA · /api/v1/sessions · Overlay v1"]
        BR["xworkmate-bridge.svc.plus/acp/rpc\n统一同步与执行总线 (xworkmate.sync.* + session.*)"]
    end

    subgraph Mobile["Xworkmate-mobile (Flutter 单代码库)"]
        Eco["EcosystemProfile 生态配置引擎\n(官方预设 / 自托管 .well-known)"]
        Auth["MobileAuthController\n(SSO + MFA + Profile Sync + TenantSessionContext)"]
        Bio["MobileBiometricGuard\n(iOS FaceID / Android Biometric + 重装锚点)"]
        Router["MobileQrAndDeepLinkRouter\n(复用 mobile_host_qr_scanner.dart)"]
        Portal["MobilePortalHub\n(One-Time Hand-off + 隔离 WebView / 系统浏览器)"]
        Work["Unified MobileSessionWorkspace\n(Composer/附件/Needs You/Diff批注/模板/轻编辑)"]
        Store["FlutterShellSecureStore\n(iOS first_unlock_this_device / Android Keystore)"]
    end

    subgraph DesktopPlane["用户侧桌面端"]
        Desktop["xworkmate.svc.plus / xworkmate-app\ndsh-xworkmate-account + dsh-cloud-handoff"]
    end

    Eco --> Auth
    Auth <--> Store
    Bio --> Store
    Auth <-->|"HTTPS + Bearer session_token"| IAM
    Router -->|"M06/M07 扫码授权登录"| IAM
    Router -->|"xworkmate://handoff 会话续接"| Work
    Router -->|"可选: xconnect://join 入网"| XZ
    Router -->|"模板/Skill 预览导入"| P1
    Portal -->|"One-Time Hand-off Code"| P2
    Portal -->|"One-Time Hand-off Code"| P3
    Portal -->|"零凭据公开浏览"| P1
    Work -->|"Bearer BRIDGE_AUTH_TOKEN: xworkmate.sync.* + session.*"| BR
    Work -->|"Bearer session_token: /api/v1/sessions/*"| IAM
    Desktop <-->|"xworkmate.sync.* + session.*"| BR
    Desktop <-->|"账号与任务会话"| IAM
    P2 <-->|"xworkmate.sync.* + cloud-handoff"| BR
    P2 -.->|"扫码登录 (M07)"| IAM
    P3 -.->|"扫码登录 (M07)"| IAM
    XC -.->|"统一 IAM / 扫码登录 (M07)"| IAM
```

---

## 2. `Xworkmate-mobile` 代码基线审计（`7b86a72`, `1.2.6+11`）

经逐文件只读审计 `lib/mobile/`、`lib/shell/`、`ios/`、`android/` 与 `pubspec.yaml`，当前基线存在以下 7 项已证实的缺口或待清理耦合：

| # | 文件位置 | 当前现状 | 缺口 / 风险与处置 |
| --- | --- | --- | --- |
| 1 | `lib/mobile/mobile_account_button.dart` | 已实现 PKCE S256 + `state` 校验；调用 `/api/auth/oauth/mobile/{google,github,apple}`、`/api/auth/token/exchange`、`GET/DELETE /api/auth/session` | 1) 使用本地 `HttpServer.bind(InternetAddress.loopbackIPv4, 0)` 接收回调（L137），iOS 切后台易挂起断连（违背 RFC 8252 §8.3）；<br>2) 登录态 `_name` 仅存局部 Widget 状态，无全局 `MobileAuthController`；<br>3) 缺账密登录、TOTP MFA、`/api/auth/xworkmate/profile/sync` 及 `TenantSessionContext` |
| 2 | `lib/mobile/mobile_host_qr_scanner.dart`、`lib/mobile/mobile_host_sheets.dart` | 封装 `mobile_scanner` 单码去重、`<= 8192` 长度限制 | 扫码页仅挂在添加主机弹窗内；`mobile_host_sheets.dart`（L194–L222）遇到 `xconnect://join` 直接报错拒绝；未接入 `M06`/`M07` 跨端扫码授权与 `xworkmate://handoff` 会话续接 |
| 3 | `lib/mobile/mobile_host_catalog.dart` | 严格 `https://` 校验、按 `hostId` 分键存 token、日志脱敏 | **安全缺口**：`catalogStorageKey`（L258）与 `activeHostStorageKey`（L259）是全局键而非 `(profileId, accountId)` 隔离；`signOutAndDisconnect()`（L429）未清理 `_hosts`、`_sessions`、`_needsYou` 及 WebView Cookie |
| 4 | `lib/shell/native_bridge.dart`、`ios/Runner/Info.plist`、`android/app/src/main/AndroidManifest.xml` | `FlutterShellSecureStore`（L59–L74）使用默认 `FlutterSecureStorage()`；iOS 已声明相机/局域网/相册描述且 `ITSAppUsesNonExemptEncryption=false` | 未显式配置 iOS `KeychainAccessibility.first_unlock_this_device`（禁 iCloud Keychain 同步）与重装锚点 UUID 清理；缺 `NSFaceIDUsageDescription`、`ios/Runner/Runner.entitlements`（Associated Domains）、Android `android:allowBackup="false"` 与 App Links |
| 5 | `lib/mobile/mobile_remote_session.dart`、`lib/mobile/mobile_host_probe.dart`、`lib/mobile/mobile_session_canvas.dart`、`lib/mobile/mobile_workspace_shell.dart` | 现有真实连接强耦合 `dsh-mobile-plugin` 的 `/api/mobile/v1/*`；`MobileSessionCanvas` 为硬编码 mock；首页 `Needs You`（L173–L185）为本地假状态 | **必须移除并重构（不留双轨兼容）**：在 PR-5 中删除 `mobile_remote_session.dart` 与 `mobile_host_probe.dart`，消除 `x-dsh-proto: 2` 报错路径，统一替换为基于 `dsh-xworkmate-account` 契约的 `MobileBridgeSyncClient` + `MobileTaskSessionClient` + `MobileSessionWorkspace` |
| 6 | `lib/shell/embedded_web_pane.dart` | 域名白名单校验雏形（当前仅允许 `beakro`/`slack`） | 无移动端 Portal Hub，未打通 `xworkmate-cloud.svc.plus`、`console.svc.plus`、`xworktech.com` 与 One-Time Hand-off |
| 7 | 主仓库工作树状态 | 存在未提交的 TestFlight 打包变更：`ios/Podfile.lock`、`ios/Runner.xcodeproj/project.pbxproj` | 必须使用独立 `git worktree` 开发，且所有原生依赖/Entitlements 变更集中收敛至 Wave 2B（PR-4） |

---

## 3. 官方生态 + 开源自托管双模引擎（`EcosystemProfile`）

作为可私有化部署的开源解决方案，App 严禁写死官方域名，统一通过不可变 `EcosystemProfile` 抽象支持官方云与自托管集群同构：

```dart
@immutable
class EcosystemProfile {
  const EcosystemProfile({
    required this.id,
    required this.displayName,
    required this.accountsOrigin,
    required this.cloudOrigin,
    required this.consoleOrigin,
    required this.portalOrigin,
    required this.xconnectOrigin,
    required this.xconnectZeroOrigin,
    required this.managedBridgeOrigin,
    this.isOfficial = false,
  });

  final String id;                  // 'official' 或自托管 clusterId 指纹
  final String displayName;         // 'XWorkTech Official' / 'Acme Self-Hosted'
  final Uri accountsOrigin;         // https://accounts.svc.plus
  final Uri cloudOrigin;            // https://xworkmate-cloud.svc.plus
  final Uri consoleOrigin;          // https://console.svc.plus
  final Uri portalOrigin;           // https://xworktech.com
  final Uri xconnectOrigin;         // https://xconnect.svc.plus
  final Uri xconnectZeroOrigin;     // https://xconnect-zero.svc.plus
  final Uri managedBridgeOrigin;    // https://xworkmate-bridge.svc.plus
  final bool isOfficial;

  static final EcosystemProfile official = EcosystemProfile(
    id: 'official',
    displayName: 'XWorkTech Official',
    accountsOrigin: Uri.https('accounts.svc.plus'),
    cloudOrigin: Uri.https('xworkmate-cloud.svc.plus'),
    consoleOrigin: Uri.https('console.svc.plus'),
    portalOrigin: Uri.https('xworktech.com'),
    xconnectOrigin: Uri.https('xconnect.svc.plus'),
    xconnectZeroOrigin: Uri.https('xconnect-zero.svc.plus'),
    managedBridgeOrigin: Uri.https('xworkmate-bridge.svc.plus'),
    isOfficial: true,
  );
}
```

### 3.1 自托管发现契约（`.well-known/xworkmate-ecosystem.json`）

```json
{
  "schemaVersion": 1,
  "clusterId": "acme-prod-01",
  "displayName": "Acme XWorkmate",
  "origins": {
    "accounts": "https://accounts.acme.internal",
    "cloud": "https://cloud.acme.internal",
    "console": "https://console.acme.internal",
    "portal": "https://docs.acme.internal",
    "xconnect": "https://xconnect.acme.internal",
    "xconnectZero": "https://zero.acme.internal",
    "bridge": "https://bridge.acme.internal"
  },
  "oauth": {
    "mobileClientId": "xworkmate-mobile",
    "supportedProviders": ["oidc", "google", "github", "apple", "password"]
  },
  "capabilities": {
    "qrAuth": true,
    "portalHandoff": true,
    "mfaMethods": ["totp", "recovery_code", "webauthn"]
  }
}
```

**Fail-Closed 安全护栏**：
1. 全部 `origins.*` 必须为严格 `https://`（非空 host、无 `userInfo`、无 query/fragment，禁明文 IP 降级）。
2. 导入自托管清单时须展示全部 7 个域名并经用户明确确认，严禁静默切换。
3. 所有持久化键按 `(profileId, accountId)` 双键分桶。
4. 官方 `official` Profile 下，受管 Bridge 运行时端点固定为 `https://xworkmate-bridge.svc.plus/acp/rpc`；`BRIDGE_SERVER_URL` 仅作只读元数据，绝不驱动运行时路由（与 `dsh-xworkmate-account` 规范一致）。

---

## 4. 模块一：App 登录与统一扫码中枢（对齐 M04–M09）

### 4.1 账号模块重构（无 `part` 闭环）

- `lib/mobile/auth/mobile_auth_models.dart`：`MobileAuthSession`、`MfaChallenge`、1:1 对齐 `dsh-xworkmate-account/src/types.ts` 的 `TenantSessionContext` 与 `AccountBridgeSyncState`（仅存非敏感元数据与布尔存在标记，**绝不含 token**）。
- `lib/mobile/auth/mobile_account_client.dart`：统一承载 OAuth、账密、TOTP MFA、`/api/auth/session`、`/api/auth/xworkmate/profile/sync`、`/api/auth/xworkmate/profile`、QR Auth Tx、Portal Hand-off 请求。
- `lib/mobile/auth/mobile_auth_controller.dart`：全局 `ChangeNotifier`，挂载于 `XWorkmateShellApp` / `MobileWorkspaceShell`。
- `lib/mobile/mobile_account_button.dart`：瘦身为轻量触发按钮，点击打开账号中心 BottomSheet。

### 4.2 双认证通道

1. **系统浏览器 OAuth2 + PKCE S256（主通道，RFC 8252 合规）**：
   - 在 `accounts.svc.plus` 登记独立客户端 `client_id=xworkmate-mobile`（不与 `plus.svc.xconnect.auth://` 混用）。
   - 使用 iOS `ASWebAuthenticationSession` / Android Chrome Custom Tabs + Universal Link / App Link 精确回调（`https://<accountsOrigin>/app/xworkmate/oauth/callback`），或独立 scheme `plus.svc.xworkmate.auth://oauth/callback` 兜底；切换完成后移除本地 `127.0.0.1:0` 环回监听。
   - 可选复用已有 `POST /api/auth/oauth/{apple,google}/native`。
2. **账密 + TOTP MFA 通道（IAM 与 Apple 审核号专用）**：
   - `POST /api/auth/login` → 若返回 `mfaRequired: true`（含 `mfa_ticket`/`mfaToken`）→ 6 位 TOTP 验证页 `POST /api/auth/mfa/verify`。

> **核心体验简化**：只要用户在手机上登录与桌面端/云端相同的 `accounts.svc.plus` 账号，**自动同步全部共享任务会话，无需再逐台电脑扫码粘贴设备 Bearer Token**。

### 4.3 统一扫码与深链路由（`MobileQrAndDeepLinkRouter`）

**复用** `scanMobileQrCode()`（`lib/mobile/mobile_host_qr_scanner.dart`），扫码入口提升至首页 AppBar。

| 路由类别 | 格式示例 | 信任校验与前置条件 | 目标交互与协议动作 |
| --- | --- | --- | --- |
| **A. 跨端扫码授权登录**（`M06`/`M07`） | `https://<accountsOrigin>/qr/auth?tx=<opaque>` 或 `xworkmate://auth/qr?tx=<opaque>&iss=<host>` | 仅允许当前活跃 `accountsOrigin`；未登录时仅在**内存**暂存 `txId`，完成 SSO 后恢复同一确认页 | 展示目标应用名（Cloud / Console / XWorkTech / XConnect / Desktop）、Origin、设备摘要、**4–6 位视觉匹配码（RFC 8628 §5.4）**、倒计时；确认触发 FaceID；`pollSecret` 仅留发起端 |
| **B. 会话 Handoff 深链续接** | `xworkmate://handoff?sessionId=<id>&source=desktop\|cloud`（对齐 `dsh-cloud-handoff/src/types.ts` 的 `DEFAULT_DESKTOP_APP_SCHEME`） | 必须已登录且属于当前 `(profileId, accountId)`；严禁在 URL 携带 Token | 直接拉起 `MobileSessionWorkspace` 并经 `xworkmate.sync.session.pull` 或 `/api/v1/sessions/:id` 拉取最新事件续接对话 |
| **C. 可选：XConnect-Zero 入网邀请**（`M08`/`M09`） | `xconnect://join/xjt_<32B-base64url>?controller=https%3A%2F%2F<host>`（对齐 `XConnect-One/overlay/invite/parser.go`） | `allowInsecureLocalhost=false`、无 userinfo/fragment、controller 严格 `https://`、令牌为 `xjt_` + 32B Base64URL | 展示控制器域名与有效期；确认后走 `POST /api/overlay/v1/join-tokens/exchange` 加入私网 Overlay（仅用于可选私网节点直连） |
| **D. 开源生态清单 / 模板 Skill 深链** | `xworkmate://ecosystem?manifest=https://.../.well-known/xworkmate-ecosystem.json`、`https://<portalOrigin>/app/import?kind=skill&id=...` | 严格 `https://`；`import` 类校验白名单 Origin | 清单须显式确认 7 域名；模板/Skill 弹出**只读审阅页**，用户手选后才预填或创建共享会话（绝不静默执行） |
| **E. 其他 / 异常码** | 非 HTTPS、含 `user:pass@`、超长（>8192）、含 `wnluo.com` | Fail-Closed | 直接拒绝并脱敏记录诊断日志，零网络请求 |

---

## 5. 模块二：统一 IAM / MFA、账号隔离与 iOS FaceID 安全边界

### 5.1 统一 IAM 状态机

```mermaid
stateDiagram-v2
    [*] --> SignedOut: 冷启动无凭据 / 重装锚点缺失触发清理
    SignedOut --> Authenticating: OAuth2 / 原生 Apple-Google / 账密登录
    Authenticating --> MfaRequired: Accounts 返回 mfaRequired=true
    MfaRequired --> SyncingProfile: TOTP 验证通过 (aal2)
    Authenticating --> SyncingProfile: 无需 MFA (如只读审核号)
    SyncingProfile --> Authenticated: /session + /xworkmate/profile/sync 成功
    SyncingProfile --> AuthenticatedDegraded: Session 有效但 Bridge Sync 失败(禁发 /acp/rpc)
    Authenticated --> StepUpMfa: 扫码授权 / 吊销设备 / 高危审批
    StepUpMfa --> Authenticated: Step-up 验证通过
    Authenticated --> SessionExpired: 任意接口返回 401
    SessionExpired --> SignedOut: 清理当前态并引导重登
    Authenticated --> SignedOut: 用户主动登出 / 切换 Profile 或账号
```

### 5.2 对齐 `dsh-xworkmate-account` 的 `TenantSessionContext` 字段

与 `dsh-distro/packages/dsh-xworkmate-account/src/types.ts` 保持 1:1 字段对齐（绝不包含 raw master key、PG 密码、session token 或 `BRIDGE_AUTH_TOKEN`）：

| 字段 | 类型 | 用途 |
| --- | --- | --- |
| `tenantId` | `String?` | 租户隔离边界（缺省回退 `userId`） |
| `userId` | `String?` | 不可变账号 ID（`sub`），驱动存储分桶 |
| `role` | `'admin' \| 'operator' \| 'tenant'` | 角色门控真源 |
| `roles` | `List<String>` | 完整角色集合 |
| `isAdminOrOperator` | `bool` | 运维/管理功能展示门控 |
| `bridgeServerUrl` | `Uri?` | **仅作同步元数据**，不覆写官方 `managedBridgeOrigin` |
| `llmGatewayUrl` | `Uri?` | 可选网关元数据 |
| `backupPrefix` | `String?` | 备份命名空间前缀 |
| `memoryNamespace` | `String?` | 共享记忆命名空间（`SyncMemoryPayload.namespace`） |
| `mcpAllowlistVersion` | `String?` | MCP 工具白名单版本 |

### 5.3 存储命名空间与保护级别（凭据面显著收敛）

移除 `dsh-mobile-plugin` 后，主链路仅需托管 **`session_token` + `bridge_token`**（无需逐主机粘贴第三方 Bearer Token）：

| 存储介质 | 键名规范 | 内容 | 安全边界 |
| --- | --- | --- | --- |
| `FlutterSecureStorage`（Keychain / Keystore） | `xworkmate.mobile.iam.active_profile_id` | 当前激活生态 Profile ID | 设备级安全存储 |
| `FlutterSecureStorage` | `xworkmate.mobile.iam.active_account_id` | 当前激活不可变 `userId` | 设备级安全存储 |
| `FlutterSecureStorage` | `xworkmate.mobile.p.<profileId>.acct.<accountId>.session_token` | Accounts Bearer Session Token | 敏感 Secret，仅内存使用 |
| `FlutterSecureStorage` | `xworkmate.mobile.p.<profileId>.acct.<accountId>.bridge_token` | `BRIDGE_AUTH_TOKEN` | 敏感 Secret，仅 `/acp/rpc` 使用 |
| `FlutterSecureStorage` | `xworkmate.mobile.p.<profileId>.acct.<accountId>.overlay_device_token` | 可选 XConnect-Zero 入网设备凭据 | 仅私网 Overlay 启用时存在 |
| `FlutterSecureStorage` | `xworkmate.mobile.p.<profileId>.acct.<accountId>.host_catalog.v1` | 可选云/私网节点元数据（绝不含 token） | 防未授权篡改 |
| 本地非敏感配置（`SharedPreferences`） | `xworkmate.mobile.install_anchor_uuid` | **重装检测锚点 UUID**（卸载即消失） | 启动缺失 → `secureStore.deleteAll()` |
| 本地非敏感配置 | `xworkmate.mobile.p.<profileId>.acct.<accountId>.cursors.v1` | `sessionId -> { lastSeq, revision }` 恢复游标 | 非敏感可恢复状态 |
| 本地非敏感配置 | `xworkmate.mobile.p.<profileId>.acct.<accountId>.drafts.v1` | 会话草稿文本（禁存凭据） | 非敏感可恢复状态 |

### 5.4 五步原子登出与切号清理（`signOutAndCleanup`）

1. **断流防串**：递增 `_sessionGeneration`，取消所有活跃轮询/流式订阅并丢弃迟到响应。
2. **尽力服务端注销**：调用 `DELETE https://<accountsOrigin>/api/auth/session`（即使断网仍继续本地销毁）。
3. **精准全量擦除**：删除当前 `(profileId, accountId)` 命名空间下全部 Secret、游标与草稿缓存。
4. **清除 WebView 残留**：`WebViewCookieManager().clearCookies()` 并清理 Portal WebView Storage。
5. **归零内存状态**：清空 `_sessions`、`_needsYou`、`_openedSession`、`_approvals`、`_questions`、`_drafts`，并调用 `supervisor.disconnectMobile()`。

### 5.5 iOS FaceID / 生物识别与原生安全边界

- **明确边界**：FaceID / TouchID / Android Biometric（`local_auth`）仅作**本机在场门禁（Local Presence Gate）**，**绝不替代服务端 `aal2` MFA 校验**。
- **保护场景**：应用锁（可选，默认关；退后台超 5 分钟触发）；高敏动作本地确认（默认开：扫码授权登录 `M07`、私网入网确认、高危审批与删除）。
- **后台隐私遮罩**：监听 `AppLifecycleState.inactive/paused` 覆盖隐私毛玻璃层。
- **安全存储加固**：iOS `IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)`（禁 iCloud Keychain 同步）；Android `AndroidOptions(encryptedSharedPreferences: true)` + `android:allowBackup="false"`。
- **最小原生权限增量（集中于 Wave 2B · PR-4）**：iOS 仅增 `NSFaceIDUsageDescription` 与 Associated Domains（`Runner.entitlements`）；Android 仅增 `android:allowBackup="false"` 与 App Links `intent-filter`。

---

## 6. 模块三：生态三大核心入口与跨产品联动闭环

| 入口 | 定位 | 移动端接入形态 | 鉴权 / 会话打通方式 | 隔离约束 |
| --- | --- | --- | --- | --- |
| `https://xworkmate-cloud.svc.plus/` | XWorkmate Cloud（云工作区 / 远程桌面 / `dsh-xworkmate-account`） | 1) **原生 Cloud 节点聚合**（`/api/account/devices`）；<br>2) **隔离 Portal WebView**（云实例/桌面管理） | API 直携 `session_token`；Web 侧走 **One-Time Portal Hand-off Code** 换取 `HttpOnly` Cookie（未上线前降级系统浏览器 SSO） | Portal WebView **严禁注入 `XWorkmateNativeBridge`** |
| `https://console.svc.plus/` | SVC+ 统一控制台（`portal` BFF） | 账号中心 → **隔离 Portal WebView**（租户、设备吊销、审计、配额） | **One-Time Portal Hand-off Code**（降级系统浏览器 SSO）；支持电脑出码手机扫码登录（`M07`） | 禁挂 OpenClaw；登出同步清 Cookie |
| `https://xworktech.com/` | XWorkTech 开源主站、文档、模板/Skill 目录、合规支持 | `LaunchMode.inAppBrowserView`（`SFSafariViewController` / Chrome Custom Tabs） | **零鉴权、零凭据** | 严禁附带 Token / 内部 Header / Cookie |

```mermaid
sequenceDiagram
    participant App as Xworkmate-mobile
    participant Accounts as accounts.svc.plus
    participant Portal as xworkmate-cloud / console.svc.plus

    App->>Accounts: POST /api/auth/portal/handoff\nBearer session_token\n{ targetOrigin, returnPath }
    Accounts-->>App: 200 OK { handoffCode (30s single-use), exchangeUrl }
    Note over App: 校验 exchangeUrl.origin == targetOrigin 且为 https://
    App->>Portal: 隔离 Portal WebView (无 NativeBridge) 打开 exchangeUrl
    Portal->>Accounts: Server-to-Server 验票并原子作废 handoffCode
    Accounts-->>Portal: 返回用户与租户声明
    Portal-->>App: Set-Cookie (HttpOnly, Secure, SameSite=Lax) + 302 returnPath
```

---

## 7. 模块四：统一任务会话共享总线与 Mobile 核心编辑规划（无 `dsh-mobile-plugin`）

### 7.1 三层已验证的任务会话共享总线

#### Layer 1：`dsh-xworkmate-account` Cloud Sync RPC（主链路，受管 Bridge `POST /acp/rpc`）

复用 `dsh-distro/packages/dsh-xworkmate-account/src/sync-rpc.ts` 与 `xworkmate-bridge/internal/acp/rpc_handler.go`，严格携带 `Authorization: Bearer <BRIDGE_AUTH_TOKEN>`（绝不走 `/acp-server/*` 或 `/gateway/*`）：

- **会话同步 RPC**：
  - `xworkmate.sync.session.list` → `SyncSessionSummary[]`（`sessionId`, `revision`, `updatedAtMs`, `lastSeq`, `title`）
  - `xworkmate.sync.session.pull` → 按 `(sessionId, afterSeq)` 增量拉取；当 `truncated == true` 时自动以 `afterSeq: 0` 全量拉取
  - `xworkmate.sync.session.push` → 提交 `SyncSessionEnvelope` 并携带 `expectedRevision` 做 CAS 乐观锁；遇 `-32009` / HTTP `409` 触发 `pull-and-push` 合并或展示冲突对比
- **工作区、记忆与环境同步 RPC**：
  - `xworkmate.sync.workspace.*`（模型：`SyncWorkspaceManifest`，含文件 `sha256`、`sizeBytes`）
  - `xworkmate.sync.memory.*`（模型：`SyncMemoryPayload`，含 `namespace`、`entries[]` 及 `deleted` tombstone）
  - `xworkmate.env.*` / `xworkmate.vault.*`（仅同步脱敏元信息与引用，绝不回显明文密钥）
- **实时任务执行 RPC（`xworkmate-bridge`）**：
  - `acp.capabilities`、`xworkmate.routing.resolve`、`xworkmate.session.prepare`、`session.start`、`session.message`、`session.cancel`、`session.close`

#### Layer 2：`accounts.svc.plus` 持久任务会话控制面（`api/task_sessions_v1.go`）

携带 `Authorization: Bearer <session_token>`（无需额外 `BRIDGE_AUTH_TOKEN` 即可读/建/发/取消受管任务）：

- `GET /api/v1/namespaces`（自动创建并返回 `personal` 命名空间）
- `GET /api/v1/namespaces/:namespaceID/sessions?limit=&cursor=`
- `POST /api/v1/namespaces/:namespaceID/sessions`
- `GET /api/v1/sessions/:sessionID`（返回 `snapshotVersion`, `lastEventSeq`, `lifecycleState`, `context`, `taskRun`）
- `GET /api/v1/sessions/:sessionID/events?after_seq=<n>&limit=<m>`
- `POST /api/v1/sessions/:sessionID/messages`（幂等 `clientRequestId`，返回 `201 Created` / `200 OK` 并创建/推进 `taskRun`；正文上限 `64 KiB`）
- `POST /api/v1/sessions/:sessionID/runs/:runID/cancel`

#### Layer 3：可选宿主直连路由（经 XConnect-Zero 或 Cloud Web 域）

当未来需要直连某台运行 `dsh-xworkmate-account` + `dsh-cloud-handoff` 的宿主时（须先锁定 `Gap-S2` Bearer 鉴权）：
- 账号与状态：`/plugins/svcplus-account/{state,login,mfa,mfa/cancel,sync,signout}`、`/api/xworkmate/me`
- 会话同步：`/api/xworkmate/sync/{status,sessions,sessions/push,sessions/pull}`
- 云端接力：`/api/cloud-handoff/{status,sessions,handoff,resume-local,pull,relay}`（支持 `HandoffTargetMode: 'cloud-relay' | 'cloud-agent-teams'`）

### 7.2 权限门控映射（基于 `TenantSessionContext` RBAC，非 10 位设备档位）

| 角色 / 归属边界 | 允许的移动端操作 | 裁决位置 |
| --- | --- | --- |
| `readonly` 审核账号 | 浏览共享会话、事件历史、工作区清单、脱敏状态；本地草稿编辑（禁提交） | Accounts + Bridge 强制拒绝写操作 |
| `tenant`（普通登录账号） | 管理本人 `personal` 命名空间与所属 `tenantId` 下的共享会话、发起任务、审批/答疑、编辑本人记忆与草稿、取消本人运行 | Accounts `accountID` 校验 + Bridge 租户校验 |
| `operator` / `admin` | 以上全部 + 控制台团队/节点视图、跨租户运维视图（依控制台策略）、`isAdminOrOperator` 扩展面板 | Accounts RBAC + `reverse-sso.ts` 角色守卫 |

### 7.3 分优先级核心编辑能力清单（P0 / P1 / P2）

| 优先级 | 核心模块 | 关键能力 | 协议落点（零 `/api/mobile/v1/*`） | 最小交付边界 |
| --- | --- | --- | --- | --- |
| **P0** | 共享会话与增量同步 | 同账号自动拉取桌面与云端共享会话列表；按 `(sessionId, afterSeq)` 增量追平与游标持久化；`truncated` 自动全量重建；`xworkmate://handoff` 深链直达 | `xworkmate.sync.session.{list,pull}` + `/api/v1/namespaces/:ns/sessions` + `/api/v1/sessions/:id/events` | 断网重开无缝续看同一条会话 |
| **P0** | 增强型指令与草稿编辑器 | 多行展开 Markdown 编辑；`(profileId, accountId, sessionId)` 草稿防抖落盘；稳定 `clientRequestId` 幂等发送；`expectedRevision` CAS 冲突合并（`-32009` / `409`）；运行中取消/停止任务 | `/api/v1/sessions/:id/messages`、`xworkmate.sync.session.push`、`session.{start,message,cancel,close}`、`/runs/:runId/cancel` | 断线不重发、杀进程不丢稿 |
| **P0** | 共享审批与结构化答疑（`Needs You`） | 从共享会话事件流提取待人工审批/提问事件聚合至首页 `Needs You`；支持选项 Chip + 自定义文本作答；决定以带 `expectedRevision` 的新事件回写会话 | `xworkmate.sync.session.push`（CAS）/ `/api/v1/sessions/:id/messages`（依 `Gap-S1` 锁定标准事件类型） | 多端并发以首个有效 revision 为准 |
| **P0** | 显式附件上传 | 仅允许用户主动选图/文件（`file_selector`），发送前预览/删减，关联租户与会话工作区 | `xworkmate.sync.workspace.*` 或受控租户上传通道（绝不隐式扫描本地目录） | 严禁隐式读取本地文件 |
| **P1** | Diff 审阅与行级批注 | 解析共享会话变更事件与 `SyncWorkspaceManifest` Diff 制品；点选 hunk/行号暂存批注 Batch，结构化回传会话指导桌面/云端 Agent 修改 | `xworkmate.sync.session.push` / `session.message` + `xworkmate.sync.workspace.*` | 专注审阅批注，不做手机全量 IDE |
| **P1** | 场景模板与快捷操作 | `xworktech.com` 模板 + `HandoffAgentTeamContext` 参数化表单（10 秒填空派发共享会话）；会话快捷芯片（总结进展 / 列出风险 / 定位报错 / 导出文本） | `/api/v1/namespaces/:ns/sessions` + `xworkmate.sync.session.push` | 模板导入须先只读预览确认 |
| **P1** | 共享记忆 / 提示词 / Env 轻编辑 | 共享记忆 `SyncMemoryPayload`（CAS + tombstone 删除还原）；Prompt/Skill 草稿轻编辑；`xworkmate.env.*` / `xworkmate.vault.*` 键名与配置状态微调（敏感值恒掩码） | `xworkmate.sync.memory.*`、`xworkmate.env.*`、`xworkmate.vault.*` | 零明文回显、冲突绝不静默覆盖 |
| **P2** | 进阶控制面编辑 | 云端远程桌面 / Bridge PTY（`pty.*` `after_seq`）；AgentTeams 云端协作接力（`HandoffTargetMode: 'cloud-agent-teams'`）；语音转写后人工微调 | `xworkmate-remote-desktop` / `/acp/rpc` / `dsh-cloud-handoff` | P0/P1 双端验收稳定后排期 |

---

## 8. Wave 0 服务端现状实测契约缺口表（Code-Verified 2027-01-02）

| 生态组件 | 已核对仓库与提交 | 已就绪能力（Code-Verified） | 已证实缺口（Gap ID） |
| --- | --- | --- | --- |
| **`accounts.svc.plus`** | `shipyard-kit/accounts`（`fce7dd0`, 2027-01-02） | `POST /api/auth/login`；`POST /api/auth/mfa/verify`（仅 TOTP）；`GET /api/auth/mfa/status`；`POST /api/auth/mfa/totp/{provision,verify}`；`POST /api/auth/mfa/disable`；`/api/auth/mfa/recovery-codes`；`GET /api/auth/oauth/mobile/:provider`（S256）；`POST /api/auth/oauth/{apple,google}/native`；`POST /api/auth/token/{exchange,refresh}`；`GET\|DELETE /api/auth/session`；`GET /api/auth/xworkmate/profile/sync`；OIDC Provider；Overlay v1 全量路由；**Task Sessions v1**（`api/task_sessions_v1.go`：`/api/v1/namespaces`、`/namespaces/:ns/sessions`、`/sessions/:id{,/events,/messages,/runs/:runID/cancel}`） | **Gap-A1 (M04)**：`api/oauth_enrollment.go:660-670` 缺省回调写死 `plus.svc.xconnect.auth://oauth/callback`，需登记独立 `xworkmate-mobile` 客户端与 Universal Link / `plus.svc.xworkmate.auth://`。<br>**Gap-A2 (M06)**：尚无扫码登录事务端点（`/api/auth/qr/tx/*`）。<br>**Gap-A3 (MFA/Portal)**：`verifyMFALogin`（`api.go:1906`）仅接受 `totp`；缺 `POST /api/auth/portal/handoff`。<br>**Gap-A4 (开源发现)**：缺 `/.well-known/xworkmate-ecosystem.json`。<br>**Gap-A5 (Task Session 路由归属)**：`api/api.go:458,829` 存在 `disableLegacyTaskSessionRoutes` 开关，需确认生产环境是由 `accounts` 还是独立 `task-session-orchestrator` 承载 `/api/v1/sessions/*`。 |
| **`dsh-xworkmate-account` + `dsh-cloud-handoff`** | `xworkmate-app/dsh-distro/packages/` | `accounts-client.ts`（登录/MFA/session/profile/sync）；`sync-rpc.ts`（`xworkmate.sync.*`、`xworkmate.env.*`、`xworkmate.vault.*`）；`reverse-sso.ts`（`xc_session`、`/api/xworkmate/me`）；`routes.ts`（`/plugins/svcplus-account/*`、`/api/xworkmate/sync/*`）；`dsh-cloud-handoff`（`/api/cloud-handoff/{status,sessions,handoff,resume-local,pull,relay}`、`xworkmate://handoff`） | **Gap-S1 (实时事件流与标准事件 Schema)**：`xworkmate.sync.session.pull` 与 `/api/v1/sessions/:id/events` 目前均为拉取/游标模式；需在 Wave 0 锁定实时推送方式（Bridge SSE/WS 或 `/api/v1/sessions/:id/events` 长轮询/SSE）以及 `approval.requested` / `question.requested` / `diff.summary` 标准事件结构。<br>**Gap-S2 (移动端直连宿主鉴权)**：`reverse-sso.ts` 目前仅认 Cloud Web 的 `xc_session` Cookie；若手机需经 XConnect-Zero 直连宿主 `/api/xworkmate/sync/*`，需明确是否支持 Bearer `Authorization`（否则手机只走 Bridge `/acp/rpc` + Accounts `/api/v1/*`，无需直连宿主）。 |
| **`xworkmate-bridge`** | `ai-workspace-lab/xworkmate-bridge`（`952731c`） | `/acp/rpc` 统一 JSON-RPC 2.0 入口（`acp.capabilities`、`xworkmate.routing.resolve`、`xworkmate.session.prepare`、`session.{start,message,cancel,close}`） | **Gap-B1 (Sync RPC 生产就绪核对)**：需确认线上 `https://xworkmate-bridge.svc.plus/acp/rpc` 已部署并放行 `xworkmate.sync.session.{list,push,pull}`、`xworkmate.sync.workspace.*`、`xworkmate.sync.memory.*` 及 `-32009` 冲突错误码语义。 |
| **`xworkmate-cloud.svc.plus`** | `ai-workspace-lab/xworkmate-remote-desktop`（`0d560d6`） | `/api/auth/{status,me,login,mfa/verify,logout,refresh,oauth/providers}`；`/api/account/devices`；`/app/hosts`；Bearer / `xc_session` 经 `accounts.svc.plus/api/auth/session` 验票 | **Gap-C1**：Web 登录页缺 `M06` 二维码登录组件。<br>**Gap-C2**：可选 `/auth/handoff` 消费端点（供隔离 WKWebView）。 |
| **`console.svc.plus` & `xworktech.com`** | `portal` / `portal-xworkmate-homepage`（`xworkspace-console` 已归档） | Next.js BFF `/api/auth/*` 代理 `accounts.svc.plus`；`/.well-known/oauth-authorization-server`；`/api/auth/mfa/*`；产品与合规文档 | **Gap-P1**：`/login` 页缺 `M07` 扫码登录 UI。<br>**Gap-P2**：缺 iOS AASA 与 Android `assetlinks.json`。<br>**Gap-P3**：`xworktech.com` 模板/Skill 深链元数据与可选 `/api/auth/portal-handoff` 消费端点。 |
| **`xconnect-zero.svc.plus` / `XConnect-One`** | `ai-workspace-xstream/XConnect-One`（`85f3fe7`） | `overlay/invite/parser.go` 规范化 `xconnect://join/xjt_<32B>?controller=https://...`；Accounts `/api/overlay/v1/*` 就绪 | **Gap-X1 (可选私网入网)**：Flutter 端入网兑换与原生 VPN（`NetworkExtension` / `VpnService`）桥接边界待独立排期；**不再阻塞核心任务会话共享**。 |

---

## 9. 开源合规与发布安全红线

1. **许可与溯源（`C00` / `C01`）**：会话恢复与交互体验仅参考 `dsh-Go`（`2fd1604`）公开行为并独立实现；最终发行物须核对 `LICENSE`、`LICENSE-MITNC-1.0` 及 `THIRD_PARTY_NOTICES`。
2. **零明文密钥 Stop-Ship**：源码/测试/文档严禁真实 Token 或密码；日志/截图/报错严禁泄漏 Secret；远程连接严禁降级非 HTTPS；新增原生权限须证明最小必要；鉴权或安全存储变更必须配回归测试。
3. **统一静态与回归门禁**：
   ```bash
   flutter analyze
   flutter test
   rg -n "token|password|secret|api[_-]?key|SharedPreferences" lib test ios android --glob '!**/Pods/**'
   ```
4. **并行安全原则**：在主目录 TestFlight 打包收口前，一切改造均在基于 `7b86a72` 创建的独立 `git worktree` 中推进。
