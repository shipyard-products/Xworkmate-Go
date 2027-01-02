# XWorkmate Mobile 开源生态联动 · Wave 0–4 可执行工单清单（直连 `dsh-xworkmate-account` 版）

> **基线提交**：`shipyard-products/Xworkmate-mobile` `7b86a72`（`version: 1.2.6+11`）  
> **架构决策**：不依赖 `dsh-mobile-plugin`（`/api/mobile/v1/*`），直接打通 **`dsh-xworkmate-account` + `dsh-cloud-handoff` + Bridge `/acp/rpc`（`xworkmate.sync.*`）+ `accounts.svc.plus` `/api/v1/sessions`** 实现跨端任务会话共享。  
> **配套架构规范**：[mobile-ecosystem-iam-portals-editing-plan.md](../architecture/mobile-ecosystem-iam-portals-editing-plan.md)  
> **工作树隔离原则**：主仓库 `/Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile` 正执行 TestFlight 打包，**禁止直接修改主工作树**。所有工单均须从干净基线创建独立 `git worktree`。

---

## 总览与依赖拓扑

```mermaid
flowchart LR
    PR0["Wave 0 · PR-0\n账户同步/Bridge/Task v1 契约锁定"] --> PR1["Wave 1 · PR-1\nEcosystemProfile + IAM + TenantSessionContext"]
    PR0 --> PR2["Wave 1 · PR-2\n统一扫码路由 (M07 + handoff + 可选入网)"]
    PR1 --> PR2
    PR1 --> PR3["Wave 2A · PR-3\n三大门户 Hub + Cloud 聚合"]
    PR1 --> PR4["Wave 2B · PR-4 (原生PR)\nUniversal Link OAuth + FaceID"]
    PR2 --> PR4
    PR1 --> PR5["Wave 3A · PR-5\n直连账号同步总线 + P0 编辑 (删旧 /api/mobile/v1)"]
    PR2 --> PR5
    PR5 --> PR6["Wave 3B · PR-6\nP1 Diff批注 + 模板 + 记忆/Env 轻编辑"]
    PR6 --> PR7["Wave 4 · PR-7+\nP2 远程桌面/PTY / AgentTeams / 语音"]
```

| 工单 | 分支 | 原生/Pod 变更 | 核心目标 | 关键前置 Gap |
| --- | --- | --- | --- | --- |
| PR-0 | `docs/mobile-account-sync-contracts` | 否 | 锁定 `dsh-xworkmate-account`、`xworkmate.sync.*`、`/api/v1/sessions` 与扫码/OAuth 契约 | 无（产出锁定结论） |
| PR-1 | `feat/mobile-iam-ecosystem-scope` | 否 | `EcosystemProfile` + `MobileAuthController`（1:1 `TenantSessionContext`）+ 账号隔离与原子清理 | PR-0 |
| PR-2 | `feat/mobile-qr-router-m07-handoff` | 否 | `M07` 跨端扫码授权 + `xworkmate://handoff` 会话续接 + 可选 `xconnect://join` | PR-1, `Gap-A2`（可选 `Gap-X1`） |
| PR-3 | `feat/mobile-ecosystem-portal-hub` | 否 | 三大门户 Hub（Cloud / Console / XWorkTech）+ Cloud 设备聚合 + 模板预览导入 | PR-1（Hand-off 依赖 `Gap-A3`/`Gap-C2`/`Gap-P3`，未就绪先降级） |
| PR-4 | `feat/mobile-native-oauth-faceid` | **是**（TestFlight 后单次集中合并） | 系统浏览器 Universal/App Link 回调（移除环回监听）+ FaceID + 后台隐私遮罩 | PR-1, PR-2, `Gap-A1`, `Gap-P2` |
| PR-5 | `feat/mobile-account-sync-session-p0` | 否 | `MobileBridgeSyncClient` + `MobileTaskSessionClient` + 统一工作台 + **删除** `/api/mobile/v1/*` 旧实现 | PR-1, PR-2, `Gap-A5`, `Gap-B1`, `Gap-S1` |
| PR-6 | `feat/mobile-p1-diff-templates-memory-edit` | 否 | 真实 Diff 批注 + 模板表单（`HandoffAgentTeamContext`）+ 共享记忆/Prompt/Env 轻编辑 | PR-5 |
| PR-7+ | `feat/mobile-p2-desktop-teams-voice` | 视语音权限而定 | 远程桌面 / Bridge PTY、`cloud-agent-teams` 协作、语音转写编辑 | PR-6 |

---

## Wave 0 · PR-0：账户同步总线、Task Sessions v1 与 IAM 契约锁定

- **关联工单**：`M04`, `M06`（协议规约）, `C00` + **`dsh-xworkmate-account` / Bridge 契约锁**（替代旧 `M00` `/api/mobile/v1` SSE 样本）
- **前置依赖**：无；需 Accounts / Bridge / `dsh-xworkmate-account` / Portal 四方 Owner 签字
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b docs/mobile-account-sync-contracts ../Xworkmate-mobile-pr0 7b86a72
  ```
- **原生配置变更**：否
- **精确文件清单**：
  - 新增：`docs/contracts/mobile-bridge-sync-rpc-contract.md`（锁定 `xworkmate.sync.session.{list,pull,push}`、`xworkmate.sync.workspace.*`、`xworkmate.sync.memory.*`、`xworkmate.env.*`、`xworkmate.vault.*`、`-32009` 冲突与 `truncated` 样本，`Gap-B1`）
  - 新增：`docs/contracts/mobile-task-sessions-v1-contract.md`（锁定 `/api/v1/namespaces`、`/namespaces/:ns/sessions`、`/sessions/:id{,/events,/messages,/runs/:runID/cancel}`、`disableLegacyTaskSessionRoutes` 生产路由归属 `Gap-A5` 及标准事件结构 `Gap-S1`）
  - 新增：`docs/contracts/mobile-m04-oauth-client.md`（`xworkmate-mobile` clientId、回调域名归属 `Gap-A1`、MFA 与 `TenantSessionContext` 样本）
  - 新增：`docs/contracts/mobile-m06-qr-auth-spec.md`（QR 事务状态机、`confirmCode`、`pollSecret` 与并发单次兑现规范 `Gap-A2`）
  - 新增：`docs/compliance/c00-upstream-provenance.md`（`dsh-Go@2fd1604` 行为参考清单与独立实现声明）
- **关键契约示例（`xworkmate.sync.session.push` CAS 请求）**：
  ```json
  {
    "jsonrpc": "2.0",
    "id": "req-001",
    "method": "xworkmate.sync.session.push",
    "params": {
      "sessionId": "sess_demo_01",
      "title": "排查构建异常",
      "expectedRevision": 4,
      "events": [
        {
          "seq": 12,
          "kind": "user.message",
          "payload": { "clientRequestId": "mob-123", "text": "继续检查 CI 日志" }
        }
      ]
    }
  }
  ```
- **测试断言矩阵**：
  - 静态扫描所有新增文档不含真实 Token / 密码 / `xjt_` 真票据 / 内部 IP。
  - 校验 Markdown 链接与 JSON 示例语法合法。
- **验收 Checklist 与回滚点**：
  - [ ] 锁定 `Gap-A1`..`Gap-A5`、`Gap-B1`、`Gap-S1`、`Gap-S2`（默认走 Bridge `/acp/rpc` + Accounts `/api/v1/*`，免直连宿主鉴权改造）。
  - [ ] 四方 Owner 签字；回滚只需关闭文档分支。

---

## Wave 1 · PR-1：`EcosystemProfile` + 统一 IAM / MFA + `TenantSessionContext`

- **关联工单**：`M05`（状态机、MFA、Profile Sync、账号隔离半段）
- **前置依赖**：PR-0
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-iam-ecosystem-scope ../Xworkmate-mobile-pr1 7b86a72
  ```
- **原生配置变更**：否（复用现有 `flutter_secure_storage`、`http`、`crypto`）
- **精确文件清单**：
  - 新增：`lib/mobile/ecosystem/ecosystem_profile.dart`（官方默认 + `.well-known/xworkmate-ecosystem.json` 校验解析）
  - 新增：`lib/mobile/auth/mobile_auth_models.dart`（`MobileAuthSession`, `MfaChallenge`, 1:1 对齐 `dsh-xworkmate-account/src/types.ts` 的 `TenantSessionContext`, `AccountBridgeSyncState`）
  - 新增：`lib/mobile/auth/mobile_account_client.dart`（OAuth, 账密登录, TOTP MFA, `/api/auth/session`, `/api/auth/xworkmate/profile/sync`, `/api/auth/xworkmate/profile`）
  - 新增：`lib/mobile/auth/mobile_auth_controller.dart`（全局 `ChangeNotifier` + 5 步原子 `signOutAndCleanup` + 重装锚点 UUID 清理）
  - 新增：`lib/mobile/auth/mobile_auth_sheet.dart`（账号中心、账密折叠表单、TOTP 6 位验证页、Profile 切换入口）
  - 修改：`lib/mobile/mobile_account_button.dart`（瘦身为触发 `MobileAuthSheet` 的薄 UI 控件）
  - 修改：`lib/mobile/mobile_host_catalog.dart`（全键升级为 `xworkmate.mobile.p.<profileId>.acct.<accountId>.*`，移除全局键）
  - 修改：`lib/shell/native_bridge.dart`（`FlutterShellSecureStore` 显式配置 iOS `KeychainAccessibility.first_unlock_this_device` 与 Android `encryptedSharedPreferences: true`）
  - 修改：`lib/shell/shell_app.dart`、`lib/mobile/mobile_workspace_shell.dart`（挂载 `MobileAuthController` 并联动清理内存状态与 WebView Cookie）
- **测试断言矩阵**：
  - Unit：`.well-known` 拒绝非 HTTPS / `userInfo`；官方 Profile 固定 `managedBridgeOrigin` 不被 `BRIDGE_SERVER_URL` 篡改；`BRIDGE_AUTH_TOKEN` 仅写安全存储。
  - Unit：账密登录无 MFA 直通；返回 `mfaRequired: true` → TOTP 通过后建会话；401 自动进入 `SessionExpired`。
  - Unit：账号 A → B 切换后，A 的凭据、游标、草稿对 B 严格不可见；登出触发 Cookie 清理回调与 `disconnectMobile()`。
  - Unit：缺失 `install_anchor_uuid` 时自动调用 `deleteAll()`。
  - Security：`flutter analyze && flutter test && rg -n "token|password|secret|SharedPreferences" lib test`。
- **验收 Checklist 与回滚点**：
  - [ ] 模拟器完成登录 / MFA / 退出 / 换号零残留验证；回滚只需 revert 本 PR。

---

## Wave 1 · PR-2：统一扫码与深链路由（`M07` + `xworkmate://handoff` + 可选入网）

- **关联工单**：`M07`、`xworkmate://handoff` 会话续接、可选 `M09`（`xconnect://join`）
- **前置依赖**：PR-1；真实联调依赖 `Gap-A2`（Accounts QR API）
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-qr-router-m07-handoff ../Xworkmate-mobile-pr2 7b86a72
  ```
- **原生配置变更**：否（复用现有 `mobile_scanner`）
- **精确文件清单**：
  - 新增：`lib/mobile/qr/mobile_qr_intent.dart`（纯函数 `parseMobileQrIntent`，支持 `M07` QR Auth、`xworkmate://handoff`、可选 `xconnect://join` 对齐 `XConnect-One/overlay/invite/parser.go`、`.well-known` 生态清单、模板导入；**不实现 `dsh-mobile-plugin` Protocol v2 配对**）
  - 新增：`lib/mobile/qr/mobile_qr_router.dart`（统一分发器 + 未登录仅内存暂存 `txId` + SSO 完成自动回流）
  - 新增：`lib/mobile/qr/mobile_qr_auth_confirm_sheet.dart`（目标产品徽标、Origin、4–6 位视觉匹配码、倒计时、同意/拒绝）
  - 新增：`lib/mobile/qr/mobile_ecosystem_confirm_sheet.dart`（自托管 7 域名显式确认弹窗）
  - 修改：`lib/mobile/mobile_host_qr_scanner.dart`（手电筒开关、拒权引导，保持 `scanMobileQrCode` 复用）
  - 修改：`lib/mobile/mobile_workspace_shell.dart`（AppBar 增加统一扫码按钮，接通 `xworkmate://handoff` 跳转回调）
- **测试断言矩阵**：
  - Unit：校验 `xworkmate://handoff?sessionId=...`（拒绝携带 `token` 参数）；校验 `xconnect://join/xjt_<32B-base64url>?controller=https%3A%2F%2F...`；拒绝 `wnluo.com`、非 HTTPS 与超长载荷。
  - Unit：未登录扫 `M07` 码 → `txId` 仅驻留内存 → 登录成功恢复同一未过期确认页。
  - Widget：同意 / 拒绝 / 过期 / 并发兑现提示 / 相机拒权引导。
- **验收 Checklist 与回滚点**：
  - [ ] 覆盖全部分支单测与 Widget 测试；回滚仅需移除 AppBar 扫码入口。

---

## Wave 2A · PR-3：三大生态入口 Hub 与 Cloud 节点聚合

- **关联工单**：生态三入口打通（`xworkmate-cloud.svc.plus`、`console.svc.plus`、`xworktech.com`）
- **前置依赖**：PR-1（Hand-off 依赖 `Gap-A3`/`Gap-C2`/`Gap-P3`，未就绪前自动走系统浏览器 SSO 降级）
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-ecosystem-portal-hub ../Xworkmate-mobile-pr3 7b86a72
  ```
- **原生配置变更**：否（复用现有 `webview_flutter`、`url_launcher`）
- **精确文件清单**：
  - 新增：`lib/mobile/portal/mobile_portal_registry.dart`（按 `EcosystemProfile` 动态生成白名单 Origin 表）
  - 新增：`lib/mobile/portal/mobile_portal_webview_page.dart`（**隔离 Portal WebView：零 `XWorkmateNativeBridge` 注入、禁非 HTTPS、支持 One-Time Hand-off**）
  - 新增：`lib/mobile/portal/mobile_cloud_devices_client.dart`（调用 `xworkmate-cloud.svc.plus/api/account/devices` 聚合云节点）
  - 新增：`lib/mobile/portal/mobile_template_import_sheet.dart`（`xworktech.com` 模板/Skill 深链只读审阅页）
  - 修改：`lib/mobile/auth/mobile_auth_sheet.dart`（增加三大入口卡片）
- **测试断言矩阵**：
  - Unit：拒绝非 HTTPS 与跨 Origin 跳转；断言 URL 不含任何 Token；断言 `xworktech.com` 使用 `LaunchMode.inAppBrowserView` 零 Header。
  - Widget：断言 `MobilePortalWebViewPage` 未注册 `XWorkmateNativeBridge`；模板导入必须用户显式确认。
- **验收 Checklist 与回滚点**：
  - [ ] 实测登录态读取云端设备列表、登出态零请求；回滚只需隐藏入口卡片。

---

## Wave 2B · PR-4：原生认证回调与 FaceID 生物识别（唯一原生 PR）

- **关联工单**：`M05`（系统浏览器 Universal/App Link 闭环）、FaceID / 重装防线加固
- **前置依赖**：PR-1、PR-2、`Gap-A1`、`Gap-P2`、**当前 iOS TestFlight 打包主线完成**
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-native-oauth-faceid ../Xworkmate-mobile-pr4 7b86a72
  ```
- **原生配置变更**：**是**（集中一次性变更）
  - 新增依赖：`local_auth`、`flutter_web_auth_2`（或等价系统认证会话插件）
  - `ios/Runner/Info.plist`：仅增 `NSFaceIDUsageDescription`
  - `ios/Runner/Runner.entitlements`：仅增 Associated Domains
  - `android/app/src/main/AndroidManifest.xml`：仅增 `android:allowBackup="false"` 与 App Links `intent-filter`
- **精确文件清单**：
  - 新增：`lib/mobile/auth/mobile_biometric_guard.dart`
  - 新增：`lib/mobile/auth/mobile_privacy_overlay.dart`
  - 修改：`lib/mobile/auth/mobile_account_client.dart`（移除 `HttpServer.bind(loopbackIPv4, 0)`，切换为 Universal/App Link 回调）
  - 修改：`ios/Runner/Info.plist`、`ios/Runner/Runner.entitlements`、`android/app/src/main/AndroidManifest.xml`、`pubspec.yaml`
- **测试断言矩阵**：
  - Static：`rg -n "loopbackIPv4" lib/` 零命中。
  - Unit：FaceID 不可用/拒绝/降级密码确定性行为，不绕过服务端 `aal2` MFA。
  - Widget：`inactive/paused` 展示隐私遮罩。
- **验收 Checklist 与回滚点**：
  - [ ] iOS + Android 真机验证 SSO 回调/取消/过期、重装自动登出、FaceID 解锁与后台遮罩；回滚须回退 PR 并重新出包。

---

## Wave 3A · PR-5：直连 `dsh-xworkmate-account` 共享会话总线 + P0 核心编辑（清理旧 `/api/mobile/v1`）

- **关联工单**：`M01`–`M03`, `M10`, `M11`（以账号同步总线替代 `dsh-mobile-plugin`）
- **前置依赖**：PR-1、PR-2、`Gap-A5`、`Gap-B1`、`Gap-S1`
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-account-sync-session-p0 ../Xworkmate-mobile-pr5 7b86a72
  ```
- **原生配置变更**：否（复用现有 `file_selector`）
- **精确文件清单**：
  - 新增：`lib/mobile/sync/mobile_bridge_sync_client.dart`（受管 Bridge `/acp/rpc`：`xworkmate.sync.session.{list,pull,push}`、`session.{start,message,cancel,close}`、`xworkmate.session.prepare`；禁止 `/acp-server/*`、`/gateway/*`）
  - 新增：`lib/mobile/sync/mobile_task_session_client.dart`（`accounts.svc.plus`：`/api/v1/namespaces`、`/namespaces/:ns/sessions`、`/sessions/:id{,/events,/messages,/runs/:runID/cancel}`）
  - 新增：`lib/mobile/session/mobile_session_controller.dart`（共享会话列表、`(sessionId, afterSeq)` 增量拉取与游标持久化、`truncated` 全量重建、`clientRequestId` 幂等发送、`expectedRevision` CAS 冲突合并、RBAC 门控）
  - 新增：`lib/mobile/session/mobile_session_workspace.dart`（统一会话工作台）
  - 新增：`lib/mobile/session/mobile_session_composer.dart`（多行 Markdown、防抖草稿持久化、显式附件预览/上传）
  - 新增：`lib/mobile/session/mobile_approval_cards.dart`（基于共享事件的 `Needs You` 审批与结构化单选/多选/自定义答疑卡）
  - **删除**：`lib/mobile/mobile_remote_session.dart`、`lib/mobile/mobile_host_probe.dart`（**彻底移除 `/api/mobile/v1/*` 与 `x-dsh-proto: 2` 耦合，不留双轨兼容**）
  - 修改：`lib/mobile/mobile_workspace_shell.dart`（切换至账号级共享会话列表与真实 `Needs You`，移除本地假 `_resolveNeedsYou`）
- **测试断言矩阵**：
  - Static：`rg -n "/api/mobile/v1|x-dsh-proto" lib/` 零命中。
  - Unit：`xworkmate.sync.session.pull` 遇 `truncated: true` 自动 `afterSeq: 0` 重拉；`push` 遇 `-32009` / `409` 触发 `pull-and-push` 合并或冲突回调；拒绝 `/acp-server/*` 与 `/gateway/*` 路径。
  - Unit：`POST /api/v1/sessions/:id/messages` 复用稳定 `clientRequestId` 不重发；`readonly` 禁写；换账号后旧响应按 generation 丢弃。
  - Widget + Golden：更新 `test/mobile/goldens/`（须经 UI 评审确认）；所有交互控件使用 `Key` 定位器。
- **验收 Checklist 与回滚点**：
  - [ ] iOS + Android 真机验证：桌面 `xworkmate-app`（`dsh-xworkmate-account`）发起任务 → 手机同账号打开并实时追平 → 断网重连不丢不重 → 手机追加指令/取消/审批 → 桌面端可见完整同一会话。

---

## Wave 3B · PR-6：P1 真实 Diff 批注 + 场景模板 + 共享记忆/Env 轻编辑

- **关联工单**：P1 移动端核心编辑闭环（无 `dsh-mobile-plugin` 依赖）
- **前置依赖**：PR-5
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-p1-diff-templates-memory-edit ../Xworkmate-mobile-pr6 7b86a72
  ```
- **原生配置变更**：否
- **精确文件清单**：
  - 新增：`lib/mobile/editing/mobile_diff_review_drawer.dart`（解析共享会话 Diff 制品与 `SyncWorkspaceManifest` + 行级批注 Batch 回传会话）
  - 新增：`lib/mobile/editing/mobile_scenario_templates.dart`（参数化模板表单、`HandoffAgentTeamContext` 派发、会话快捷动作芯片）
  - 新增：`lib/mobile/editing/mobile_memory_env_editor_page.dart`（`xworkmate.sync.memory.*` CAS 编辑与 tombstone 还原；Prompt/Skill 草稿轻编辑；`xworkmate.env.*` / `xworkmate.vault.*` 脱敏配置状态微调）
  - 修改：`lib/mobile/session/mobile_session_workspace.dart`（挂载 Diff 抽屉与快捷动作条）
- **测试断言矩阵**：
  - Unit：`SyncMemoryPayload` CAS 冲突不静默覆盖；tombstone 标记与还原正确；Env/Vault 视图恒掩码敏感值。
  - Widget：行级批注 Batch 组装与清空；模板必填校验与 `HandoffAgentTeamContext` 序列化。
- **验收 Checklist 与回滚点**：
  - [ ] 实测手机批注回传共享会话后桌面端 Agent 收到完整批注上下文。
  - [ ] 实测双端同时编辑同一记忆条目触发 CAS 冲突提示。

---

## Wave 4 · PR-7+：P2 进阶控制面编辑（按能力拆分独立 PR）

| 子 PR | 分支 | 范围 | 依赖 / 权限要求 |
| --- | --- | --- | --- |
| PR-7a | `feat/mobile-p2-cloud-desktop-pty` | 接入 `xworkmate-remote-desktop` / Bridge PTY（`pty.*` `after_seq` 补流）+ 自定义软键宏 | `admin`/`operator` 或本人云实例 |
| PR-7b | `feat/mobile-p2-agent-teams-handoff` | 接入 `dsh-cloud-handoff` `HandoffTargetMode: 'cloud-agent-teams'`（对齐 `H01`–`H05`） | 依赖 `AgentTeams` owner 实测样本 |
| PR-7c | `feat/mobile-p2-voice-edit` | 语音口述转写后人工微调发送 | 需新增 iOS 麦克风权限，独立原生审阅 |
