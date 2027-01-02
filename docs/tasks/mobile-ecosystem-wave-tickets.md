# XWorkmate Mobile 开源生态联动 · Wave 0–4 可执行工单清单

> **基线提交**：`shipyard-products/Xworkmate-mobile` `7b86a72`（`version: 1.2.6+11`）  
> **配套架构规范**：[mobile-ecosystem-iam-portals-editing-plan.md](../architecture/mobile-ecosystem-iam-portals-editing-plan.md)  
> **工作树隔离原则**：主仓库 `/Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile` 正执行 TestFlight 打包，**禁止直接修改主工作树**。所有工单均须从干净基线创建独立 `git worktree`。

---

## 总览与依赖拓扑

```mermaid
flowchart LR
    PR0["Wave 0 · PR-0\n契约与样本锁定"] --> PR1["Wave 1 · PR-1\nEcosystemProfile + IAM + 账号隔离"]
    PR0 --> PR2["Wave 1 · PR-2\n统一扫码路由 (M07/M09)"]
    PR1 --> PR2
    PR1 --> PR3["Wave 2A · PR-3\n三大门户 Hub + Cloud 聚合"]
    PR1 --> PR4["Wave 2B · PR-4 (原生PR)\nUniversal Link OAuth + FaceID"]
    PR2 --> PR4
    PR1 --> PR5["Wave 3A · PR-5\n统一会话 + P0 核心编辑"]
    PR2 --> PR5
    PR5 --> PR6["Wave 3B · PR-6\nP1 Diff批注 + 模板 + 轻编辑"]
    PR6 --> PR7["Wave 4 · PR-7+\nP2 PTY / Forge / 蜂群 / 语音"]
```

| 工单 | 分支 | 原生/Pod 变更 | 映射到白皮书 | 关键前置 Gap |
| --- | --- | --- | --- | --- |
| PR-0 | `docs/mobile-contracts-m00-m04-m08` | 否 | `M00`, `M04`, `M06`, `M08`, `C00` | 无（产出锁定结论） |
| PR-1 | `feat/mobile-iam-ecosystem-scope` | 否 | `M05`（状态与隔离半段） | PR-0 |
| PR-2 | `feat/mobile-qr-router-m07-m09` | 否 | `M07`, `M09` | PR-1, `Gap-A2`, `Gap-X1` |
| PR-3 | `feat/mobile-ecosystem-portal-hub` | 否 | 生态三入口联动 | PR-1（Hand-off 依赖 `Gap-A3`/`Gap-C2`/`Gap-P3`，未就绪前走降级） |
| PR-4 | `feat/mobile-native-oauth-faceid` | **是**（TestFlight 后单次集中合并） | `M05`（回调闭环）+ FaceID | PR-1, PR-2, `Gap-A1`, `Gap-P2` |
| PR-5 | `feat/mobile-unified-session-p0-editing` | 否 | `M01`–`M03`, `M10`, `M11` | PR-1, PR-2, `Gap-D1` |
| PR-6 | `feat/mobile-p1-diff-templates-light-edit` | 否 | P1 核心编辑 | PR-5（可选 `/file/write` 依赖 `Gap-D2`） |
| PR-7+ | `feat/mobile-p2-pty-forge-hive-voice` | 视语音权限而定 | `H01`–`H05`, P2 | PR-6 |

---

## Wave 0 · PR-0：后端契约与脱敏样本锁定

- **关联工单**：`M00`, `M04`, `M06`（协议规约）, `M08`, `C00`
- **前置依赖**：无；需 Accounts / Portal / XConnect-One / DSH Host 四方 Owner 共同确认
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b docs/mobile-contracts-m00-m04-m08 ../Xworkmate-mobile-pr0 7b86a72
  ```
- **原生配置变更**：否
- **精确文件清单**：
  - 新增：`docs/contracts/mobile-m00-sse-samples.md`（正常帧 + `session/resync-required` + `x-dsh-proto: 2` 结论样本）
  - 新增：`docs/contracts/mobile-m04-oauth-client.md`（`xworkmate-mobile` clientId、回调域名归属 `accounts.svc.plus` vs `xworktech.com`、MFA 接口字段样本）
  - 新增：`docs/contracts/mobile-m06-qr-auth-spec.md`（QR 事务状态机、API Schema、并发兑现与 `confirmCode` 规范）
  - 新增：`docs/contracts/mobile-m08-xconnect-invite-spec.md`（`xconnect://join/xjt_...` 与 DSH 主机配对衔接样本、撤销入口）
  - 新增：`docs/compliance/c00-upstream-provenance.md`（`dsh-Go@2fd1604` 行为参考清单与独立实现声明）
- **关键 JSON Schema（`M06` 契约示例，待 `accounts` 实现）**：
  ```json
  {
    "txId": "qtx_opaque_32bytes",
    "qrUrl": "https://accounts.svc.plus/qr/auth?tx=qtx_opaque_32bytes",
    "confirmCode": "482-915",
    "clientName": "XWorkmate Cloud",
    "clientOrigin": "https://xworkmate-cloud.svc.plus",
    "status": "pending",
    "expiresAt": "2027-01-02T14:00:00Z"
  }
  ```
- **测试断言矩阵**：
  - 静态扫描所有新增文档不含真实 Token / 密码 / `xjt_` 真票据 / 内部 IP。
  - 校验 Markdown 链接与 JSON 示例语法合法。
- **验收 Checklist 与回滚点**：
  - [ ] 明确 `Gap-A1`（回调域名归属）、`Gap-A2`（QR 事务排期）、`Gap-A3`（Hand-off 与 `recovery_code`）、`Gap-D1`（SSE v1 vs v2）、`Gap-D2`（`/file/write` 是否开放）。
  - [ ] 四方 Owner 签字；回滚只需关闭或丢弃文档分支。

---

## Wave 1 · PR-1：`EcosystemProfile` + 统一 IAM / MFA + 账号隔离存储

- **关联工单**：`M05`（状态机、MFA、Profile Sync、换号隔离半段）
- **前置依赖**：PR-0（不阻塞原生依赖）
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-iam-ecosystem-scope ../Xworkmate-mobile-pr1 7b86a72
  ```
- **原生配置变更**：否（复用现有 `flutter_secure_storage`、`http`、`crypto`）
- **精确文件清单**：
  - 新增：`lib/mobile/ecosystem/ecosystem_profile.dart`（官方默认 + `.well-known/xworkmate-ecosystem.json` 校验解析器）
  - 新增：`lib/mobile/auth/mobile_auth_models.dart`（`MobileAuthSession`, `MfaChallenge`, `AccountBridgeSyncState`）
  - 新增：`lib/mobile/auth/mobile_account_client.dart`（OAuth, 账密登录, TOTP MFA, `/api/auth/session`, `/api/auth/xworkmate/profile/sync`）
  - 新增：`lib/mobile/auth/mobile_auth_controller.dart`（全局 `ChangeNotifier` + 5 步原子 `signOutAndCleanup` + 重装锚点 UUID 清理）
  - 新增：`lib/mobile/auth/mobile_auth_sheet.dart`（账号中心、账密折叠表单、TOTP 6 位验证页、Profile 切换入口）
  - 修改：`lib/mobile/mobile_account_button.dart`（瘦身为触发 `MobileAuthSheet` 的薄 UI 控件）
  - 修改：`lib/mobile/mobile_host_catalog.dart`（全键升级为 `xworkmate.mobile.p.<profileId>.acct.<accountId>.*`，移除全局键）
  - 修改：`lib/shell/native_bridge.dart`（`FlutterShellSecureStore` 显式配置 iOS `KeychainAccessibility.first_unlock_this_device` 与 Android `encryptedSharedPreferences: true`）
  - 修改：`lib/shell/shell_app.dart`、`lib/mobile/mobile_workspace_shell.dart`（挂载 `MobileAuthController` 并联动清理 `_sessions` / `_needsYou` / WebView Cookie）
- **核心存储键 Schema**：
  - `xworkmate.mobile.iam.active_profile_id`
  - `xworkmate.mobile.iam.active_account_id`
  - `xworkmate.mobile.p.<profileId>.acct.<accountId>.session_token`
  - `xworkmate.mobile.p.<profileId>.acct.<accountId>.bridge_token`
  - `xworkmate.mobile.p.<profileId>.acct.<accountId>.host_token.<hostId>`
  - `xworkmate.mobile.p.<profileId>.acct.<accountId>.host_catalog.v1`
  - `xworkmate.mobile.install_anchor_uuid`（非敏感存储）
- **测试断言矩阵**：
  - Unit：`.well-known` 拒绝非 HTTPS / `userInfo` / 缺字段；官方 Profile 忽略 `BRIDGE_SERVER_URL` 篡改；`BRIDGE_AUTH_TOKEN` 仅写安全存储。
  - Unit：账密登录无 MFA 直通；返回 `mfaRequired: true` → TOTP 通过后建会话；401 自动置 `SessionExpired`。
  - Unit：账号 A → 账号 B 切换后，A 的主机、token、游标、草稿对 B 严格不可见；`signOutAndCleanup` 触发 Cookie 清理回调与 `disconnectMobile()`。
  - Unit：启动缺少 `install_anchor_uuid` 时自动调用 `deleteAll()`。
  - Security：`flutter analyze && flutter test && rg -n "token|password|secret|SharedPreferences" lib test`。
- **验收 Checklist 与回滚点**：
  - [ ] 模拟器完成登录 / MFA / 退出 / 换号零残留验证。
  - [ ] 回滚点：独立 PR，revert 即可恢复旧 `MobileAccountButton` 与全局键逻辑。

---

## Wave 1 · PR-2：统一扫码与深链路由（`M07` / `M09`）

- **关联工单**：`M07`, `M09`
- **前置依赖**：PR-1；真实联调依赖 `Gap-A2`（Accounts QR API）与 `Gap-X1`（XConnect-One 移动兑换链路）
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-qr-router-m07-m09 ../Xworkmate-mobile-pr2 7b86a72
  ```
- **原生配置变更**：否（复用现有 `mobile_scanner`）
- **精确文件清单**：
  - 新增：`lib/mobile/qr/mobile_qr_intent.dart`（纯函数 `parseMobileQrIntent`，支持 Route A/B/C/D/E，严格对齐 `XConnect-One/overlay/invite/parser.go`）
  - 新增：`lib/mobile/qr/mobile_qr_router.dart`（分发器 + 未登录内存暂存 `txId` + SSO 完成自动回流）
  - 新增：`lib/mobile/qr/mobile_qr_auth_confirm_sheet.dart`（目标产品徽标、Origin、4–6 位视觉匹配码、倒计时、同意/拒绝）
  - 新增：`lib/mobile/qr/mobile_ecosystem_confirm_sheet.dart`（自托管 7 域名显式确认弹窗）
  - 修改：`lib/mobile/mobile_host_qr_scanner.dart`（增加手电筒开关、权限拒权引导、返回 `scanMobileQrCode` 保持复用）
  - 修改：`lib/mobile/mobile_host_sheets.dart`（将 `xconnect://join` 路由至 `MobileQrRouter`，不再直接报错）
  - 修改：`lib/mobile/mobile_workspace_shell.dart`（AppBar 增加统一扫码按钮）
- **测试断言矩阵**：
  - Unit：精确校验 `xconnect://join/xjt_<32B-base64url>?controller=https%3A%2F%2F...`（拒绝 `http://`、userinfo、非法长度、额外 query）。
  - Unit：拒绝含 `wnluo.com`、非白名单域名、超长（>8192）及 `http://` 二维码。
  - Unit：未登录扫 `M07` 码 → `txId` 仅驻留内存（验证未写 SecureStore/Prefs）→ 登录成功 → 恢复同一未过期确认页。
  - Widget：同意 / 拒绝 / 过期 / 并发兑现提示 / 重复扫码主机稳定 ID 去重。
  - Widget：相机拒权时展示可恢复引导文案。
- **验收 Checklist 与回滚点**：
  - [ ] 使用脱敏 Mock 契约覆盖全部 5 条路由分支；待 `Gap-A2` / `Gap-X1` 就绪后在真机完成 `M07` 与 `M09` 验收。
  - [ ] 回滚点：撤除 AppBar 扫码入口即可隔离新增路由。

---

## Wave 2A · PR-3：三大生态入口 Hub 与 Cloud 节点聚合

- **关联工单**：生态联动（`xworkmate-cloud.svc.plus`、`console.svc.plus`、`xworktech.com`）
- **前置依赖**：PR-1（`POST /api/auth/portal/handoff` 依赖 `Gap-A3`/`Gap-C2`/`Gap-P3`，未就绪前自动走系统浏览器 SSO 降级）
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-ecosystem-portal-hub ../Xworkmate-mobile-pr3 7b86a72
  ```
- **原生配置变更**：否（复用现有 `webview_flutter`、`url_launcher`）
- **精确文件清单**：
  - 新增：`lib/mobile/portal/mobile_portal_registry.dart`（按 `EcosystemProfile` 动态生成白名单 Origin 策略表）
  - 新增：`lib/mobile/portal/mobile_portal_webview_page.dart`（**隔离 Portal WebView：零 `XWorkmateNativeBridge` 注入、禁非 HTTPS 导航、支持 One-Time Hand-off 换票**）
  - 新增：`lib/mobile/portal/mobile_cloud_devices_client.dart`（调用 `xworkmate-cloud.svc.plus/api/account/devices` 聚合云端节点至 Host Hub）
  - 新增：`lib/mobile/portal/mobile_template_import_sheet.dart`（`xworktech.com` 模板/Skill 深链只读审阅弹窗，手选目标主机后才执行）
  - 修改：`lib/mobile/auth/mobile_auth_sheet.dart`（增加三大入口卡片：云端工作区 / 统一控制台 / 开源文档与支持）
  - 修改：`lib/mobile/mobile_workspace_shell.dart`（Host Hub 分组展示「云端工作区」与「私有/桌面节点」）
- **测试断言矩阵**：
  - Unit：白名单拒绝非 HTTPS 与跨 Origin 跳转；断言 URL 不含任何 `session_token` / `bridge_token`。
  - Unit：断言 `xworktech.com` 使用 `LaunchMode.inAppBrowserView` 且不携带 Authorization / Cookie。
  - Widget：断言 `MobilePortalWebViewPage` 未注册 `XWorkmateNativeBridge` JS Channel。
  - Widget：模板/Skill 导入必须先经只读审阅页并显式点击确认，拒绝静默写入。
- **验收 Checklist 与回滚点**：
  - [ ] 实测 `xworkmate-cloud.svc.plus/api/account/devices` 在登录态下正确列出云节点，登出态不发请求。
  - [ ] 回滚点：隐藏账号中心三大入口卡片，零影响核心会话链路。

---

## Wave 2B · PR-4：原生认证回调与 FaceID 生物识别（唯一原生 PR）

- **关联工单**：`M05`（系统浏览器 Universal/App Link 闭环）、FaceID / 重装防线加固
- **前置依赖**：PR-1、PR-2、`Gap-A1`（`xworkmate-mobile` clientId）、`Gap-P2`（AASA / `assetlinks.json`）、**当前 iOS TestFlight 打包主线完成**
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-native-oauth-faceid ../Xworkmate-mobile-pr4 7b86a72
  ```
- **原生配置变更**：**是**（集中一次性变更，减少签名与商店审核反复）
  - 依赖新增：`local_auth`、`flutter_web_auth_2`（或平台等价 `ASWebAuthenticationSession` / Custom Tabs 插件）
  - `ios/Runner/Info.plist`：仅新增 `NSFaceIDUsageDescription`
  - `ios/Runner/Runner.entitlements`：新增最小必要 Associated Domains
  - `android/app/src/main/AndroidManifest.xml`：新增 `android:allowBackup="false"` 与 App Links `intent-filter`
- **精确文件清单**：
  - 新增：`lib/mobile/auth/mobile_biometric_guard.dart`（FaceID/生物识别在场门禁 + 设备密码回退）
  - 新增：`lib/mobile/auth/mobile_privacy_overlay.dart`（`AppLifecycleState.inactive/paused` 隐私毛玻璃遮罩）
  - 修改：`lib/mobile/auth/mobile_account_client.dart`（移除 `HttpServer.bind(loopbackIPv4, 0)`，切换为 `ASWebAuthenticationSession` / Custom Tabs + Universal/App Link 回调）
  - 修改：`ios/Runner/Info.plist`、`ios/Runner/Runner.entitlements`、`android/app/src/main/AndroidManifest.xml`、`pubspec.yaml`
- **测试断言矩阵**：
  - Unit：旧环回监听符号完全移除（`rg -n "loopbackIPv4" lib/` 零命中）。
  - Unit：FaceID 不可用/拒绝/降级设备密码行为清晰确定，不影响服务端 `aal2` MFA 校验。
  - Widget：App 进入 `inactive/paused` 时渲染隐私遮罩，恢复 `resumed` 且解锁后移除。
- **验收 Checklist 与回滚点**：
  - [ ] iOS + Android 真机验证：SSO 成功、取消、过期回调、重装自动登出、FaceID 解锁与高敏操作确认、后台多任务遮罩。
  - [ ] 核对 `ios/Runner/Runner.entitlements` 仅包含最小必要域；回滚需回退本 PR 并重新出包。

---

## Wave 3A · PR-5：统一会话工作台 + P0 核心编辑

- **关联工单**：`M01`, `M02`, `M03`, `M10`, `M11`
- **前置依赖**：PR-1、PR-2、`Gap-D1`（SSE v1 vs v2 协议口径）
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-unified-session-p0-editing ../Xworkmate-mobile-pr5 7b86a72
  ```
- **原生配置变更**：否（复用现有 `file_selector`）
- **精确文件清单**：
  - 新增：`lib/mobile/session/mobile_session_controller.dart`（历史快照、持久化游标、`session/resync-required`、`clientMessageId` + `/session/delivery` 对账、审批/答疑队列、权限能力集）
  - 新增：`lib/mobile/session/mobile_session_workspace.dart`（合并 `MobileRemoteSession` 与 `MobileSessionCanvas` 骨架）
  - 新增：`lib/mobile/session/mobile_session_composer.dart`（多行展开 Markdown、防抖草稿持久化、`/` 命令/技能与 `@` 文件/会话补全、排队消息编辑、显式附件选择预览与分片上传）
  - 新增：`lib/mobile/session/mobile_approval_cards.dart`（审批展开详情 + 结构化单选/多选/自定义答疑卡片）
  - 删除：`lib/mobile/mobile_remote_session.dart`（消除双轨分裂，所有调用切至 `MobileSessionWorkspace`）
  - 修改：`lib/mobile/mobile_workspace_shell.dart`（首页 `Needs You` 接入设备级 `/api/mobile/v1/events/stream`，删除本地假 `_resolveNeedsYou`）
- **测试断言矩阵**：
  - Unit：SSE 断线按 `Last-Event-ID: <sessionId>:<seq>` 重连去重；`session/resync-required` 全量重建；切换主机丢弃旧连接迟到帧。
  - Unit：发送超时先查 `/session/delivery`，同一 `clientMessageId` 不重复发送。
  - Unit：`readonly` 禁发/禁审；`approve` 可审禁插话/禁停；附件仅发用户显式选定文件。
  - Widget + Golden：更新 `test/mobile/goldens/`（须经 UI 评审确认）；所有交互控件使用 `Key` 定位器。
- **验收 Checklist 与回滚点**：
  - [ ] iOS + Android 真机完成 `M11` 闭环：「SSO → 主机扫码 → 新建/接管会话 → Wi-Fi/蜂窝切换与杀进程重连 → 并发审批对账 → 停止」。
  - [ ] 脱敏证据固定各仓提交、设备系统、游标与终态。

---

## Wave 3B · PR-6：P1 真实 Diff 批注 + 场景模板 + 受限轻编辑

- **关联工单**：P1 移动端核心编辑闭环
- **前置依赖**：PR-5（如启用普通纯文本文件直写则依赖 `Gap-D2` `/api/mobile/v1/file/write`）
- **Worktree 命令**：
  ```bash
  git -C /Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile worktree add -b feat/mobile-p1-diff-templates-light-edit ../Xworkmate-mobile-pr6 7b86a72
  ```
- **原生配置变更**：否
- **精确文件清单**：
  - 新增：`lib/mobile/editing/mobile_diff_review_drawer.dart`（真实 `/session/changes` 与 `/git/{status,diff,overview}` + 行级批注 Batch 回传 + 受控 Stage/Unstage/AI Commit/无 force Push）
  - 新增：`lib/mobile/editing/mobile_scenario_templates.dart`（Schema 参数表单 + 会话快捷动作芯片 + `/session-log` 导出）
  - 新增：`lib/mobile/editing/mobile_skill_editor_page.dart`（`/skill/*` SHA-256 `revision` CAS + `409` 三方冲突对比 + 回收站还原）
  - 新增：`lib/mobile/editing/mobile_workspace_files_page.dart`（`/directory/listing` + `/file/{read,stat,create,rename,delete}`，若无 `/file/write` 则提供「发指令给 Agent 改写」）
  - 新增：`lib/mobile/editing/mobile_schedule_settings_page.dart`（`/schedule/*` 与 `/host-settings/mutate` CAS 微调，敏感字段恒掩码）
  - 修改：`lib/mobile/session/mobile_session_workspace.dart`（挂载真实 Diff 抽屉与快捷动作条）
- **测试断言矩阵**：
  - Unit：权限矩阵测试（`readonly` / `approve` / `full` 按钮显隐与宿主 `403` 处理）。
  - Unit：Skill `409` 冲突保留 `base` / `current` / `submitted` 三份文本绝不静默覆盖；Schedule `expectedUpdatedAt` 冲突处理；Host Settings 敏感键恒掩码。
  - Widget：行级批注 Batch 组装与清空；模板表单必填校验与结构化 Prompt 拼接；Push 二次确认不含 force 开关。
- **验收 Checklist 与回滚点**：
  - [ ] 实测真实仓库 Diff → 行级批注回传 → AI 起草 Commit → 人工修改提交信息完成提交。
  - [ ] 实测两台设备同时编辑同一 Skill 正确触发 `409` 冲突页。

---

## Wave 4 · PR-7+：P2 进阶控制面编辑（按能力拆分独立 PR）

| 子 PR | 分支 | 范围 | 依赖 / 权限要求 |
| --- | --- | --- | --- |
| PR-7a | `feat/mobile-p2-pty-terminal` | 接入 `dsh-pty-process-host`（`/acp/rpc` `pty.{spawn,input,resize,kill,stream}`，`after_seq` 补流）+ 自定义软键宏 | 仅 `full` 档设备可见 |
| PR-7b | `feat/mobile-p2-forge-pr` | 接入 `/api/mobile/v1/git/forge/*` PR 审阅、checks 重跑与合并 | Merge 强制触发 FaceID + Step-up MFA |
| PR-7c | `feat/mobile-p2-agent-teams` | 对齐 `H01`–`H05`：单主机蜂群视图与集中待办 → 分工做 → 各想各的 → 跨主机验证 | 依赖 `AgentTeams` owner 实测样本 |
| PR-7d | `feat/mobile-p2-voice-edit` | 接入 `/api/mobile/v1/voice/{capabilities,transcribe,stream,lexicon/learn}` 转写后人工微调 | 需新增 iOS 麦克风/语音描述，独立原生审阅 |
