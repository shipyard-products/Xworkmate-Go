# XWorkmate Mobile 开源生态架构与落地规划规范

> **状态**：规划定稿（Wave 0 待三方签字锁定）  
> **核对日期**：2027-01-02  
> **基线仓库**：`shipyard-products/Xworkmate-mobile`（`main` HEAD `7b86a72`，`version: 1.2.6+11`）  
> **配套工单**：[Wave 0–4 可执行工单清单](../tasks/mobile-ecosystem-wave-tickets.md) · [手机端任务白皮书](../xworkmate-mobile-whitepaper.md) · [最小任务清单](../xworkmate-mobile-minimum-tasks.md)

---

## 1. 生态定位与开源解决方案全景

`Xworkmate-mobile` 不是孤立的“远程遥控器”，而是 **XWorkTech 开源解决方案生态中的移动端枢纽**——承担统一身份与扫码认证器、云端/私有自托管双栖工作台、跨产品深链路由以及随身轻编辑驾驶舱四重职责。

### 1.1 核心生态服务矩阵

| 层级 | 对外域名 | 仓库 / 服务归属 | 角色定位 | 与 Mobile 的联动关系 |
| --- | --- | --- | --- | --- |
| 生态产品 1 | `https://xconnect.svc.plus` | XConnect 跨网络接入生态 | 跨网络/安全网络连接与客户端生态 | 统一扫码登录（`M07`）；统一 IAM 身份 |
| 生态产品 2 | `https://xworkmate.svc.plus` | `ai-workspace-lab/xworkmate-app`（Desktop + DSH） | AI Workspace 桌面与移动协同工作台 | 扫码配对（`M09`）；远程会话/审批/轻编辑（`M01`–`M03`, `M10`） |
| 生态产品 3 | `https://xconnect-zero.svc.plus` | `ai-workspace-xstream/XConnect-One`（XConnect-Zero） | 零信任私网 Overlay 入网与端到端加密隧道 | 扫描 `xconnect://join/...` 入网邀请（`M08`/`M09`）；承载 DSH 私有直连 |
| 生态产品 4 | `https://xworkmate-cloud.svc.plus` | `ai-workspace-lab/xworkmate-remote-desktop`（别名 `xworkmate-remote-desktop.svc.plus`） | 云端托管工作区 / 远程桌面 / DSH Cloud | Host Hub 聚合云端设备（`/api/account/devices`）；Portal Hand-off；扫码登录（`M07`） |
| 统一 IAM | `https://accounts.svc.plus` | `shipyard-kit/accounts` | 统一身份 / OAuth2 / OIDC Provider / MFA / Overlay v1 控制面 | 系统浏览器 SSO、账密+MFA、跨端扫码授权事务、Portal Hand-off |
| 统一控制台 | `https://console.svc.plus` | `portal`（Next.js BFF，代理 `accounts.svc.plus`） | 租户 / 成员 / 节点 / 设备吊销 / 审计与计费控制台 | One-Time Hand-off 免二次输密访问；扫码登录（`M07`） |
| 开源门户 | `https://xworktech.com` | `portal` | 开源主站、文档、模板/Skill 目录、隐私合规与支持 | 零凭据公开浏览器；深链导入模板/Skill 预览确认 |
| 受管 Bridge | `https://xworkmate-bridge.svc.plus/acp/rpc` | `ai-workspace-lab/xworkmate-bridge` | 统一 JSON-RPC 执行入口（云受管路径） | 使用安全存储中的 `BRIDGE_AUTH_TOKEN` 访问 |

### 1.2 显式下线与禁用边界（无向后兼容残留）

- **`xworkspace-console` 已归档下线**：不再纳入目标架构、门户入口或新接口契约，移动端统一联动 `console.svc.plus`（由 `portal` 服务提供）。
- **OpenClaw 彻底退役**：`openclaw.svc.plus`、`openclaw-multi-session-plugins`、`~/.openclaw/` 严禁重入架构、路由或兼容垫片。
- **第三方 Relay 禁用**：`dsh-mobile-plugin` 的第三方中继（`wnluo.com`）与 npm 自动更新必须保持关闭；所有手机 ↔ 私有 DSH 主机流量仅经 XConnect-Zero / XConnect-One 严格 HTTPS/WSS 隧道直连。

### 1.3 总体拓扑图

```mermaid
flowchart TB
    subgraph OpenSourceEco["XWorkTech 开源解决方案生态 (官方云 / 企业自托管同构)"]
        P1["xworktech.com\n开源门户 · 文档 · 模板/Skill 目录"]
        P2["xworkmate-cloud.svc.plus\nXworkmate Cloud · 云工作区/远程桌面"]
        P3["console.svc.plus\nSVC+ 统一控制台 (portal BFF)"]
        XC["xconnect.svc.plus\nXConnect 接入生态"]
        XZ["xconnect-zero.svc.plus\nXConnect-Zero / XConnect-One Overlay"]
        IAM["accounts.svc.plus\n统一 IAM · OAuth2/OIDC · MFA · Overlay v1"]
        BR["xworkmate-bridge.svc.plus\n统一 /acp/rpc 执行入口"]
    end

    subgraph Mobile["Xworkmate-mobile (Flutter 单代码库)"]
        Eco["EcosystemProfile 生态配置引擎\n(官方预设 / 自托管 .well-known)"]
        Auth["MobileAuthController\n(SSO + MFA + Profile Sync + 账号隔离)"]
        Bio["MobileBiometricGuard\n(iOS FaceID / Android Biometric + 重装锚点)"]
        Router["MobileQrAndDeepLinkRouter\n(复用 mobile_host_qr_scanner.dart)"]
        Portal["MobilePortalHub\n(One-Time Hand-off + 隔离 WebView / 系统浏览器)"]
        Work["Unified MobileSessionWorkspace\n(Composer/附件/Needs You/Diff批注/模板/轻编辑)"]
        Store["FlutterShellSecureStore\n(iOS first_unlock_this_device / Android Keystore)"]
    end

    subgraph Edge["用户侧桌面与私有主机"]
        Desktop["xworkmate.svc.plus / xworkmate-app\nDSH Host + dsh-mobile-plugin (/api/mobile/v1/*)"]
    end

    Eco --> Auth
    Auth <--> Store
    Bio --> Store
    Auth <-->|"HTTPS + Bearer Session Token"| IAM
    Router -->|"M06/M07 扫码授权登录"| IAM
    Router -->|"M08/M09 入网邀请"| XZ
    Router -->|"M09 主机配对与探测"| Desktop
    Router -->|"模板/Skill 预览导入"| P1
    Portal -->|"One-Time Hand-off Code"| P2
    Portal -->|"One-Time Hand-off Code"| P3
    Portal -->|"零凭据公开浏览"| P1
    Auth -->|"Sync BRIDGE_AUTH_TOKEN"| BR
    Work -->|"云受管会话 / PTY"| BR
    Work -->|"严格 HTTPS 私有会话/轻编辑"| XZ --> Desktop
    P2 -.->|"扫码登录 (M07)"| IAM
    P3 -.->|"扫码登录 (M07)"| IAM
    XC -.->|"统一 IAM / 扫码登录 (M07)"| IAM
```

---

## 2. `Xworkmate-mobile` 代码基线审计（`7b86a72`, `1.2.6+11`）

经逐文件只读审计 `lib/mobile/`、`lib/shell/`、`ios/`、`android/` 与 `pubspec.yaml`，当前基线存在以下 7 项已证实的缺口或风险：

| # | 文件位置 | 当前现状 | 缺口 / 风险 |
| --- | --- | --- | --- |
| 1 | `lib/mobile/mobile_account_button.dart` | 已实现 PKCE S256 + `state` 校验；调用 `/api/auth/oauth/mobile/{google,github,apple}`、`/api/auth/token/exchange`、`GET/DELETE /api/auth/session` | 1) 使用本地 `HttpServer.bind(InternetAddress.loopbackIPv4, 0)` 接收回调（L137），iOS 切后台易被挂起断连，违背 RFC 8252 §8.3；<br>2) 登录态 `_name` 仅存 Widget 局部状态，无全局 `MobileAuthController`；<br>3) 缺账密登录（Apple 审核号/企业 IAM）、MFA 挑战与 `/api/auth/xworkmate/profile/sync` |
| 2 | `lib/mobile/mobile_host_qr_scanner.dart`、`lib/mobile/mobile_host_sheets.dart` | 封装 `mobile_scanner` 单码去重、`<= 8192` 长度限制 | 扫码页仅挂在添加主机弹窗内；`mobile_host_sheets.dart`（L194–L222）遇到 `xconnect://join` 直接报错拒绝；未接入 `M06`/`M07` 跨端扫码授权与 `M08`/`M09` 入网兑换 |
| 3 | `lib/mobile/mobile_host_catalog.dart` | 严格 `https://` 校验（禁 `userInfo`/query/fragment）、按 `hostId` 分键存储 token、日志脱敏 | **安全缺口**：`catalogStorageKey`（L258）与 `activeHostStorageKey`（L259）是全局键而非 `(profileId, accountId)` 隔离；`signOutAndDisconnect()`（L429）仅删除 token，未清理 `_hosts`、`_sessions`、`_needsYou` 及 WebView Cookie（不满足 `M05` 换号零残留） |
| 4 | `lib/shell/native_bridge.dart`、`ios/Runner/Info.plist`、`android/app/src/main/AndroidManifest.xml` | `FlutterShellSecureStore`（L59–L74）使用默认 `FlutterSecureStorage()`；iOS 已声明相机/局域网/相册描述且 `ITSAppUsesNonExemptEncryption=false` | 未显式配置 iOS `KeychainAccessibility.first_unlock_this_device`（禁 iCloud Keychain 同步）与重装锚点 UUID 清理；缺 `NSFaceIDUsageDescription`、`ios/Runner/Runner.entitlements`（Associated Domains）、Android `android:allowBackup="false"` 与 App Links |
| 5 | `lib/mobile/mobile_remote_session.dart`、`lib/mobile/mobile_session_canvas.dart`、`lib/mobile/mobile_workspace_shell.dart` | `MobileRemoteSession` 已接通 `/sessions`、`/session/messages`、`/session/stream`、`/session/new`、`/session/send`、`/session/stop`、`/approval/respond`、`/question/respond` | 1) **双轨视图分裂**：真实主机进简陋 `MobileRemoteSession`，仅断连/mock 进含 Diff/终端的 `MobileSessionCanvas`（`mobile_workspace_shell.dart` L265–L280）；<br>2) `MobileSessionCanvas` 的 Diff 与终端为硬编码假数据（L82–L98）；<br>3) 首页 `Needs You` 的 `_resolveNeedsYou`（L173–L185）仅为本地假状态；<br>4) `_cursor` 未持久化，杀进程后无法续传；<br>5) 遇 `x-dsh-proto: 2`（`mobile_remote_session.dart` L91）直接退出报错 |
| 6 | `lib/shell/embedded_web_pane.dart` | 域名白名单校验雏形（当前仅允许 `beakro`/`slack`） | 无移动端 Portal Hub，未打通 `xworkmate-cloud.svc.plus`、`console.svc.plus`、`xworktech.com` 与 One-Time Hand-off |
| 7 | 主仓库工作树状态 | 存在未提交的 TestFlight 打包变更：`ios/Podfile.lock`、`ios/Runner.xcodeproj/project.pbxproj` | 必须使用独立 `git worktree` 开发，且所有原生依赖/Entitlements 变更须集中收敛到 Wave 2B（PR-4），避免打断 TestFlight 主线 |

---

## 3. 官方生态 + 开源自托管双模引擎（`EcosystemProfile`）

作为一套可由社区和企业私有化部署的开源解决方案，App **严禁把官方域名写死为唯一运行时真源**，应通过不可变 `EcosystemProfile` 抽象实现官方云与自托管集群同构。

### 3.1 Dart 模型定义（建议落位 `lib/mobile/ecosystem/ecosystem_profile.dart`）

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

### 3.2 自托管发现契约（`.well-known/xworkmate-ecosystem.json`）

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

### 3.3 Fail-Closed 安全护栏

1. **全量严格 HTTPS**：所有 `origins.*` 必须通过 `validateMobileHostEndpoint` 同等级校验（仅 `https://`、非空 host、无 `userInfo`、无 query/fragment，禁明文 IP 降级）。
2. **显式用户确认**：导入自托管生态配置时必须列出解析出的全部 7 个域名并经用户手动确认，绝不静默切换。
3. **双键存储隔离**：全部持久化键统一按 `(profileId, accountId)` 分桶，官方账号与企业自托管账号彻底隔离。
4. **官方 Bridge 不变量**：当 `profile.isOfficial == true` 时，受管 Bridge 运行时端点固定为 `https://xworkmate-bridge.svc.plus/acp/rpc`；`BRIDGE_SERVER_URL` 仅作只读元数据，绝不驱动运行时路由。

---

## 4. 模块一：App 登录与统一扫码中枢（对齐 M04–M09）

### 4.1 账号模块重构（无 `part` 闭环）

复用并拆分 [mobile_account_button.dart](../../lib/mobile/mobile_account_button.dart)：
- `lib/mobile/auth/mobile_auth_models.dart`：`MobileAuthSession`、`MfaChallenge`、`AccountBridgeSyncState`（仅存 `bridgeServerUrl` 元数据与 `bridgeTokenConfigured` 布尔标记，**绝不含 token**）。
- `lib/mobile/auth/mobile_account_client.dart`：统一承载 OAuth、账密、MFA、Profile Sync、QR Auth Tx、Portal Hand-off 请求，绑定注入的 `EcosystemProfile.accountsOrigin`。
- `lib/mobile/auth/mobile_auth_controller.dart`：全局 `ChangeNotifier`，挂载于 `XWorkmateShellApp` / `MobileWorkspaceShell`。
- `lib/mobile/mobile_account_button.dart`：保留为轻量 UI 入口，点击打开账号中心 BottomSheet（当前账号/生态 Profile 展示、MFA/FaceID 设置、三大入口、扫码授权、登出）。

### 4.2 双认证通道

1. **系统浏览器 OAuth2 + PKCE S256（主通道，RFC 8252 合规）**：
   - 在 `accounts.svc.plus` 登记独立客户端 `client_id=xworkmate-mobile`（与 `plus.svc.xconnect.auth://` 彻底隔离）。
   - 使用 iOS `ASWebAuthenticationSession` / Android Chrome Custom Tabs + **Universal Link / App Link** 精确回调（`https://<accountsOrigin>/app/xworkmate/oauth/callback`），或受控独立 scheme `plus.svc.xworkmate.auth://oauth/callback` 兜底。
   - 切换完成后**移除**本地 `HttpServer.bind(InternetAddress.loopbackIPv4, 0)` 监听。
   - 可选支持原生 Apple / Google 登录直接复用已有 `POST /api/auth/oauth/{apple,google}/native`。
2. **账密 + TOTP MFA 通道（IAM 与 Apple 审核号专用）**：
   - 账号登录 Sheet 内提供折叠式「邮箱/账号密码登录」（`POST /api/auth/login`）。
   - 若返回 `mfaRequired: true`（含 `mfa_ticket`/`mfaToken`），无缝跳转 6 位 TOTP 验证页（`POST /api/auth/mfa/verify`）。

### 4.3 统一扫码与深链路由（`MobileQrAndDeepLinkRouter`）

**复用** `scanMobileQrCode()`（`lib/mobile/mobile_host_qr_scanner.dart`），不新建第二套相机页。扫码入口提升至首页 AppBar，并与添加主机弹窗共用同一路由器。

| 路由类别 | 格式示例 | 信任校验与前置条件 | 目标交互与协议动作 |
| --- | --- | --- | --- |
| **A. 跨端扫码授权登录**（`M06`/`M07`） | `https://<accountsOrigin>/qr/auth?tx=<opaque>` 或 `xworkmate://auth/qr?tx=<opaque>&iss=<host>` | 仅允许当前活跃 `accountsOrigin`；未登录时仅在**内存**暂存 `txId`，完成 SSO 后自动恢复同一未过期确认页 | 支持 Cloud / Console / XWorkTech / XConnect / Desktop；展示目标应用名、来源 Origin、设备/IP 摘要、**4–6 位视觉匹配码（RFC 8628 §5.4）** 与倒计时；确认时触发 FaceID；`txId` 仅用户侧引用，发起端自持 `pollSecret` 单次原子兑现 |
| **B. XConnect-Zero / XConnect-One 设备入网邀请**（`M08`/`M09`） | `xconnect://join/xjt_<32B-base64url>?controller=https%3A%2F%2F<host>`（对齐 `XConnect-One/overlay/invite/parser.go`） | 严格校验 `allowInsecureLocalhost=false`、无 userinfo、无 fragment、controller 为 `https://`、令牌为 `xjt_` + 32 字节标准 Base64URL | 展示发行方、控制器域名、节点标识与过期时间；确认后交 XConnect-One 入网兑换通道（`POST /api/overlay/v1/join-tokens/exchange`）；入网完成后衔接阶段 C 配对 DSH 主机 |
| **C. DSH 主机配对 / 配置码**（`M08`/`M09`） | `xworkmate://pair?endpoint=https://...` 或 Protocol v2 密封票据 | 严格 `https://`、禁 `userInfo`、禁第三方 Relay（`wnluo.com`） | 展示主机名、端点与请求权限档位（`readonly`/`approve`/`full`）；凭据兑换后复用 `probeMobileHost` 校验 `GET /api/mobile/v1/sessions`；按稳定 ID 去重入库 |
| **D. 开源生态清单 / 模板 Skill 深链** | `xworkmate://ecosystem?manifest=https://.../.well-known/xworkmate-ecosystem.json`、`https://<portalOrigin>/app/import?kind=skill&id=...` | 严格 `https://`；`import` 类必须先校验白名单 Origin | 生态清单须展示 7 个域名显式确认；模板/Skill 导入弹出**只读内容审阅弹窗**，用户手选目标主机后才执行创建或预填表单（绝不静默执行） |
| **E. 其他 / 异常码** | 任意 `http://`、非白名单域名、超长载荷、含 `user:pass@` | Fail-Closed | 直接拒绝，展示明确错误类别（格式不支持 / 非受信来源 / 已过期），零网络请求、日志脱敏 |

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
    SyncingProfile --> Authenticated: /api/auth/session + /profile/sync 成功
    SyncingProfile --> AuthenticatedDegraded: Session 有效但 Bridge Sync 失败(显式告警, 禁发 Bridge)
    Authenticated --> StepUpMfa: 扫码授权 / 吊销主机 / 高危审批
    StepUpMfa --> Authenticated: Step-up 验证通过
    Authenticated --> SessionExpired: 任意接口返回 401
    SessionExpired --> SignedOut: 清理当前态并引导重登
    Authenticated --> SignedOut: 用户主动登出 / 切换 Profile 或账号
```

### 5.2 存储命名空间与保护级别

| 存储介质 | 键名规范 | 内容 | 安全边界 |
| --- | --- | --- | --- |
| `FlutterSecureStorage`（Keychain / Keystore） | `xworkmate.mobile.iam.active_profile_id` | 当前激活生态 Profile ID | 设备级安全存储 |
| `FlutterSecureStorage` | `xworkmate.mobile.iam.active_account_id` | 当前激活不可变 `accountId`（`sub`） | 设备级安全存储 |
| `FlutterSecureStorage` | `xworkmate.mobile.p.<profileId>.acct.<accountId>.session_token` | Accounts Bearer Session Token | 敏感 Secret，仅内存使用 |
| `FlutterSecureStorage` | `xworkmate.mobile.p.<profileId>.acct.<accountId>.bridge_token` | `BRIDGE_AUTH_TOKEN` | 敏感 Secret，仅 `/acp/rpc` 使用 |
| `FlutterSecureStorage` | `xworkmate.mobile.p.<profileId>.acct.<accountId>.host_token.<hostId>` | 单个 DSH 主机设备凭据 | 严格按 `(profileId, accountId, hostId)` 隔离，零回退 |
| `FlutterSecureStorage` | `xworkmate.mobile.p.<profileId>.acct.<accountId>.host_catalog.v1` | 已配对主机元数据（**绝不含 token**） | 防未授权篡改 |
| 本地非敏感配置（`SharedPreferences`） | `xworkmate.mobile.install_anchor_uuid` | **重装检测锚点 UUID**（卸载即消失） | 非敏感；启动缺失 → `secureStore.deleteAll()` → 干净未登录态 |
| 本地非敏感配置 | `xworkmate.mobile.p.<profileId>.acct.<accountId>.cursors.v1` | `(hostId, sessionId) -> lastSeq` | 非敏感可恢复状态 |
| 本地非敏感配置 | `xworkmate.mobile.p.<profileId>.acct.<accountId>.drafts.v1` | 会话草稿文本（禁存凭据） | 非敏感可恢复状态 |

### 5.3 五步原子登出与切号清理（`signOutAndCleanup`）

1. **断流防串**：递增 `_hostGeneration`，立刻取消全部活跃 SSE / WebSocket 订阅并丢弃迟到帧。
2. **尽力服务端注销**：调用 `DELETE https://<accountsOrigin>/api/auth/session`（即使断网仍继续执行本地销毁）。
3. **精准全量擦除**：删除当前 `(profileId, accountId)` 命名空间下 `session_token`、`bridge_token`、全部 `host_token.*`、活跃主机指针、游标与草稿缓存。
4. **清除 WebView 残留**：调用 `WebViewCookieManager().clearCookies()` 并清理 Portal / DSH WebView Storage，杜绝前账号 Cookie 串号。
5. **归零内存与连接状态**：清空 `_hosts`、`_sessions`、`_needsYou`、`_openedSession`、`_approvals`、`_questions`、`_drafts`，并调用 `supervisor.disconnectMobile()`。

### 5.4 iOS FaceID / 生物识别与原生安全边界

- **明确边界**：FaceID / TouchID / Android Biometric（`local_auth`）仅作为**本机在场门禁（Local Presence Gate）**，**绝不替代服务端 `aal2` MFA 校验**。
- **保护范围**：
  - 应用锁（用户可选，默认关闭；冷启动或退后台超 5 分钟触发，可回退系统设备密码）。
  - 高敏操作本地确认（默认开启）：跨端扫码授权登录（`M07`）、绑定 `full` 权限设备（`M09`）、触发 PR Merge / 生产审批。
- **后台隐私遮罩**：监听 `AppLifecycleState.inactive/paused` 覆盖毛玻璃隐私遮罩，防止多任务截屏泄露对话/审批/匹配码。
- **安全存储选项加固（`lib/shell/native_bridge.dart`）**：
  - iOS：`IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)`（严禁进入 iCloud Keychain 同步）。
  - Android：`AndroidOptions(encryptedSharedPreferences: true)` + `android:allowBackup="false"`。
- **最小原生权限增量（集中于 Wave 2B · PR-4）**：
  - iOS `Info.plist`：仅新增 `NSFaceIDUsageDescription`。
  - iOS `Runner.entitlements`：仅新增 Associated Domains（`applinks:accounts.svc.plus`、`applinks:xworktech.com`，按 M04 定稿收敛）。
  - Android `AndroidManifest.xml`：`android:allowBackup="false"` + 对应 App Links `<intent-filter android:autoVerify="true">`。

---

## 6. 模块三：生态三大核心入口与跨产品联动闭环

### 6.1 入口与鉴权策略矩阵

| 入口 | 定位 | 移动端接入形态 | 鉴权 / 会话打通方式 | 隔离约束 |
| --- | --- | --- | --- | --- |
| `https://xworkmate-cloud.svc.plus/` | XWorkmate Cloud（云端工作区 / 远程桌面） | 1) **原生 Host Hub 聚合**（直接调 `/api/account/devices`，已验证支持 `accounts.svc.plus` Bearer Token）；<br>2) **隔离 Portal WebView**（管理云实例/桌面） | API 直携 `session_token`；Web 侧采用 **One-Time Portal Hand-off Code** 换取 `HttpOnly` Cookie（服务端未上线前降级至系统浏览器 SSO） | Portal WebView **严禁注入 `XWorkmateNativeBridge`** |
| `https://console.svc.plus/` | SVC+ 统一控制台（`portal` BFF） | 账号中心 / 更多服务 → **隔离 Portal WebView**（租户、设备吊销、审计、配额） | **One-Time Portal Hand-off Code** 免二次输密（降级至系统浏览器 SSO）；支持电脑 Console 出码手机扫码登录（`M07`） | 禁挂 OpenClaw 旧路径；登出时同步清 Cookie |
| `https://xworktech.com/` | XWorkTech 开源主站、文档、模板/Skill 目录、合规支持 | `LaunchMode.inAppBrowserView`（`SFSafariViewController` / Chrome Custom Tabs） | **零鉴权、零凭据** | 严禁附带 Token / 内部 Header / 共享 Cookie |

### 6.2 免二次输密 One-Time Portal Hand-off 时序（Zero-Token-in-URL）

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

## 7. 模块四：Mobile 核心编辑功能规划（P0 / P1 / P2）

### 7.1 结构前置：消除双轨会话视图分裂

引入纯状态控制器 `MobileSessionController`（管理历史快照、持久化 SSE 游标、`session/resync-required` 重建、`clientMessageId` + `/session/delivery` 对账、审批/答疑队列、权限能力集），将 `MobileRemoteSession` 能力合并入统一的 **`MobileSessionWorkspace`**（复用 `mobile_session_canvas.dart` 布局骨架与 Key 规范），并删除冗余壳层。

### 7.2 权限位映射（唯一真源：`dsh-mobile-plugin/lib/mobile/permissions.js`）

| 权限位 | 档位归属 | 手机端允许的编辑 / 交互面 |
| --- | --- | --- |
| `view` + `files.read` | `readonly` / `approve` / `full` | 读会话、Diff/Git 状态、文件、技能、定时任务、脱敏设置；本地草稿编辑（不可发送） |
| `approve` | `approve` / `full` | 答审批、答提问、操作卡确认（`Needs You` 与会话内卡片） |
| `input` | `full`（或 M03 scoped `input`） | 发送/补充指令、排队编辑、模型切换、会话重命名、停止运行、Diff 批注回传 |
| `dispatch` | `full`（或受控下发） | 新建远程会话、模板派发、派生会话、取消后台任务 |
| `files.write` + `transfer` | `full` | 显式附件分片上传、Skill 编辑（SHA-256 CAS）、工作区轻文件操作、Git Stage/Commit/Push |
| `config` | `full` | 定时任务 CRUD（`expectedUpdatedAt` CAS）、宿主设置微调（`expectedRevision` CAS） |

> 手机端 UI 仅做展示门控；一切写操作与授权裁决恒由宿主执行。

### 7.3 分优先级功能清单与最小交付边界

| 优先级 | 核心模块 | 关键能力 | 依赖 `/api/mobile/v1/*` 契约 | 最小交付边界 |
| --- | --- | --- | --- | --- |
| **P0** | 增强指令与草稿编辑器 | 多行展开编辑；`(profileId, accountId, hostId, sessionId)` 草稿持久化；`/` 命令与技能、`@` 文件与会话补全；`clientMessageId` 幂等发送 + `/session/delivery` 对账；排队消息编辑；模型切换、重命名、停止确认 | `/session/{new,send,delivery,stop,rename,models,select-model,model-option,queue/update}`, `/commands`, `/skills`, `/file-references`, `/session-references` | 断线不重发、杀进程不丢稿 |
| **P0** | 显式附件上传 | 用户主动选图/文件（`file_selector`），发送前预览/删减，图片压缩，通用文件分片上传至宿主 `mobile-inbox` 并插入 `@<destPath>` | `/upload/{begin,chunk,finish,abort}` | 严禁隐式读取本地目录 |
| **P0** | 真实审批与结构化答疑 | 接入设备级 `/events/stream` 驱动真实首页 `Needs You`；答疑支持单选/多选 Chip + 自定义文本；审批展示完整命令与状态（待处理/已处理/已过期/无权限） | `/events/stream`, `/approval/respond`, `/question/respond`, `/action-card/act` | 多端并发仅第一个决定生效 |
| **P1** | 真实 Git Diff 审阅与批注 | 替换硬编码 Diff；行级批注暂存 Batch 一次性回传 Agent；受控 Stage/Unstage → AI 起草 Commit Message（可人工改）→ Commit → 无 force Push 二次确认 | `/session/changes`, `/git/{status,diff,overview,stage,unstage,commit-message,commit,push}` | 手机不做全量 IDE，专注审阅与批注 |
| **P1** | 场景模板与快捷操作 | 复用 `agent-presets` + `skills` + 参数化 JSON Schema 表单（SRE 巡检、排障、PR 审阅、文档整理）；会话快捷动作芯片（进展总结、风险清单、报错定位、导出日志） | `/agent-presets`, `/skills`, `/session-log` | 10 秒表单填空派活 |
| **P1** | 受限工作区轻编辑（CAS） | Skill 编辑/回收站还原（SHA-256 `revision` CAS，409 三方冲突对比）；工作区文件浏览/新建/重命名/删除（`allowed-zone` + `realpath`）；定时任务与宿主设置 CAS 微调；可选纯文本 `/file/write`（`expectedSha256` + `<= 256KB`） | `/skill/{list,content,create,save,delete,trash,trash/restore}`, `/directory/listing`, `/file/{read,stat,create,rename,delete}`, `/schedule/{catalog,view,create,update,pause,resume,run}`, `/host-settings{,/mutate}` | 无任意文件写，冲突绝不静默覆盖 |
| **P2** | 进阶控制面编辑 | PTY 终端（`dsh-pty-process-host` + 自定义软键宏，`full` 档）；Forge PR 审阅/合并（FaceID + Step-up MFA）；AgentTeams 蜂群（`H01`–`H05`）；语音转写编辑 | `/acp/rpc` `pty.*`, `/git/forge/*`, `/voice/*` | P0/P1 双端稳定后按需分 PR |

---

## 8. Wave 0 服务端现状实测契约缺口表（Code-Verified 2027-01-02）

| 生态组件 | 已核对仓库与提交 | 已就绪能力（Code-Verified） | 已证实缺口（Gap ID） |
| --- | --- | --- | --- |
| **`accounts.svc.plus`** | `shipyard-kit/accounts`（`fce7dd0`, 2027-01-02） | `POST /api/auth/login`；`POST /api/auth/mfa/verify`（仅 TOTP）；`GET /api/auth/mfa/status`；`POST /api/auth/mfa/totp/{provision,verify}`；`POST /api/auth/mfa/disable`；`/api/auth/mfa/recovery-codes`；`GET /api/auth/oauth/mobile/:provider`（S256）；`POST /api/auth/oauth/{apple,google}/native`；`POST /api/auth/token/{exchange,refresh}`；`GET\|DELETE /api/auth/session`；`GET /api/auth/xworkmate/profile/sync`；OIDC Provider（`/.well-known/openid-configuration`, `/oauth/{authorize,token,userinfo}`）；完整 Overlay v1（`/api/overlay/v1/{join-tokens/exchange,devices/enroll,device/session,gateways,enrollment/signed-config,enrollment/signed-config/:generation/ack,registrations,admin/devices/:deviceID/revoke}`） | **Gap-A1 (M04)**：`api/oauth_enrollment.go:660-670` 在缺省 `redirect_port` 时写死 `plus.svc.xconnect.auth://oauth/callback`，需登记独立 `xworkmate-mobile` 客户端与 Universal Link / `plus.svc.xworkmate.auth://` 回调，且不破坏 XConnect。<br>**Gap-A2 (M06)**：尚无扫码登录事务端点（`/api/auth/qr/tx`、`GET /{txId}`、`POST /{txId}/{approve,reject,redeem}`），须补单次原子兑现 + `confirmCode` + `pollSecret`。<br>**Gap-A3 (MFA/Portal)**：`api/api.go:1906` 的 `verifyMFALogin` 仅接受 `method == "totp"`（缺登录期 `recovery_code` 与 Step-up MFA 端点）；缺 `POST /api/auth/portal/handoff`。<br>**Gap-A4 (开源发现)**：缺 `/.well-known/xworkmate-ecosystem.json` 清单端点。 |
| **`xworkmate-cloud.svc.plus`** | `ai-workspace-lab/xworkmate-remote-desktop`（`0d560d6`） | `/api/auth/{status,me,login,mfa/verify,logout,refresh,oauth/providers}`；`/api/account/devices`；`/app/hosts`；`xc_session` 与 Bearer Token 直接经 `accounts.svc.plus/api/auth/session` 验票；已配置 `DSH_ACCOUNTS_SSO_BASE_URL=https://accounts.svc.plus` | **Gap-C1**：Web 登录页缺 `M06` 二维码登录组件。<br>**Gap-C2**：可选 `/auth/handoff` 消费端点（供隔离 WKWebView 免密进入；未就绪前降级系统浏览器 SSO）。 |
| **`console.svc.plus` & `xworktech.com`** | `portal` / `portal-xworkmate-homepage`（`xworkspace-console` 已归档下线） | Next.js BFF `/api/auth/*` 代理 `accounts.svc.plus`；`/.well-known/oauth-authorization-server`；`/api/auth/mfa/*`；产品文档与合规页 | **Gap-P1**：`/login` 页缺 `M07` 扫码登录 UI。<br>**Gap-P2**：缺 iOS AASA（`/.well-known/apple-app-site-association`）与 Android `/.well-known/assetlinks.json`。<br>**Gap-P3**：`xworktech.com` 模板/Skill 深链元数据与可选 `/api/auth/portal-handoff` 消费端点。 |
| **`xconnect-zero.svc.plus` / `XConnect-One`** | `ai-workspace-xstream/XConnect-One`（`85f3fe7`） | `overlay/invite/parser.go` 规范化 `xconnect://join/xjt_<32B>?controller=https://...`；Accounts `/api/overlay/v1/*` 控制面就绪 | **Gap-X1 (M08/M09)**：Flutter 手机端 Overlay 入网客户端与原生 VPN（`NetworkExtension` / `VpnService`）桥接边界待锁定，明确手机入网后如何发现并配对 DSH 主机端点。 |
| **`dsh-mobile-plugin`** | `xworkmate-app/dsh-distro/packages/dsh-mobile-plugin` | 完整 `/api/mobile/v1/*` P0+P1 路由（会话、SSE、delivery、queue、审批、答疑、命令、技能、引用、分片上传、Git 读写、Skill CAS、文件增删改名、定时任务 CAS、设置 CAS、Forge PR、语音） | **Gap-D1 (M00)**：锁定 `x-dsh-proto: 2` 封装 vs 由 XConnect-One TLS 隧道直接透传。<br>**Gap-D2 (P1 可选)**：如开放工作区纯文本直接编辑，需补带 `expectedSha256` CAS + `<= 256KB` 上限的 `/api/mobile/v1/file/write`。 |

---

## 9. 开源合规与发布安全红线

1. **许可与溯源（`C00` / `C01`）**：会话恢复与蜂群交互仅参考 `dsh-Go`（`2fd1604`）公开行为并独立实现；最终发行物须核对 `LICENSE`、`LICENSE-MITNC-1.0` 及 `THIRD_PARTY_NOTICES`。
2. **零明文密钥 Stop-Ship**：以下任一情况阻断合入/发版——源码/测试/文档提交真实 Token 或密码；日志/截图/报错泄漏 Secret；远程连接静默降级非 HTTPS；新增未证明最小必要的原生权限/Entitlement；变更鉴权或安全存储逻辑却无回归测试。
3. **统一静态与回归门禁**：
   ```bash
   flutter analyze
   flutter test
   rg -n "token|password|secret|api[_-]?key|SharedPreferences" lib test ios android --glob '!**/Pods/**'
   ```
4. **并行安全原则**：在主目录 TestFlight 打包未收口前，一切改造均在基于 `7b86a72` 创建的独立 `git worktree` 中推进。
