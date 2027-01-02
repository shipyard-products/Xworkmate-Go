# Handoff: XWorkmate-mobile UI 设计稿、原型与主题代码 → `93bd04fd`

- **来源会话**：`18bcdf39-834f-4b47-905c-3f52899477f4`
- **目标会话**：`93bd04fd-1bed-4cc6-8578-e89b8418741a`（`Xworkmate-mobile：统一 IAM/MFA、扫码登录、三端打通与核心编辑规划`）
- **交付日期**：2027-01-02
- **仓库与分支**：`shipyard-products/Xworkmate-mobile` · `docs/mobile-ecosystem-architecture-plan`（Worktree：`/Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile-docs-plan`）
- **关联架构**：
  - [`docs/architecture/mobile-ecosystem-iam-portals-editing-plan.md`](../../architecture/mobile-ecosystem-iam-portals-editing-plan.md)（commit `e8aec95`）
  - [`docs/tasks/mobile-ecosystem-wave-tickets.md`](../../tasks/mobile-ecosystem-wave-tickets.md)

---

## 1. 基线与发布上下文

- **macOS (`xworkmate-app`)**：`1.2.11 (16)` 已开启合规 App Sandbox（`macos/Runner/Release.entitlements`），完成企业签名并上传至 App Store Connect；商店页中英文文案与 4 张 `2880×1800` 截图已全部更新（零 `OpenClaw` 残留）。
- **iOS (`Xworkmate-mobile`)**：`1.2.6 (11)` 已使用 `Apple Distribution: XWork Technologies LLC (N3G9T67W78)` + `XWorkmate iOS App Store` 描述文件归档并上传 TestFlight（Processing）。
  - *注意*：`/Users/shenlan/workspaces/ai-workspace-lab/Xworkmate-mobile` 主工作区保留了本次 TestFlight 打包所需的本地 `ios/Podfile.lock` 与 `ios/Runner.xcodeproj/project.pbxproj` 改动，**请勿覆盖或回滚**；后续开发继续使用隔离 worktree。
- **架构契约（已与 `e8aec95` 完全对齐）**：
  - **不再依赖 `dsh-mobile-plugin`（`/api/mobile/v1/*`）**。
  - 统一复用 **`dsh-xworkmate-account` + `dsh-cloud-handoff` + 受管 Bridge `/acp/rpc`（`xworkmate.sync.*`）+ `accounts.svc.plus` `/api/v1/sessions`**。
  - `xconnect://join/...` 仅作可选私网可达性入网，不作为任务会话前提。

---

## 2. 用户已确认的 UI 设计决策

1. **6 屏极简骨架**：保留参考图 4-Tab（`首页` / `会话` / `工具箱` / `我的`）、统一 52px 顶栏、左侧滑出抽屉、2 列胶囊「全部功能」网格。
2. **彻底去卡通**：零二次元立绘、零卡通头像、零右上角轨道圆点、零无关 C 端杂项工具（移除 `记账 / 计算器 / 日历 / 营地`）。
3. **类 Grok Bot 极简流式与审批**：首页已连接态与会话详情页置顶暖琥珀「待你确认 · Needs You」内联审批卡，一键「仅本次批准 / 拒绝」；工具调用折叠为单行摘要条。
4. **延续 XConnect 手机端色彩与设计语言**（真源 `xconnect-app/lib/utils/app_theme.dart` / `xworktech.com` 统一调色板）：
   - 画布与卡片：Light `#F8F9FA` / `#FFFFFF` + `1px #E3E7EE`；Dark `#141920` / `#232A36` + `#414E62`。
   - 主色：Light `#0058BD`（Hover `#004A9E`、`brandMuted #E8F0FB`）；Dark `#3E658E` 填充 + `#A1C0E8` 高亮。
   - 状态语义：正向/已连接同蓝系 `#236CA7` / `#DFEFFC`；`Needs You` 暖琥珀 `#A3580B` / `#FDF4E7` / `#F6DEBA`；拒绝/危险砖红 `#C23B38` / `#FDEBEA`；Diff/控制台 `#1B202A` / `#0B1017`。
   - 圆角严格 3 档：`AppRadius` `8px` / `16px` / `999px`（胶囊主 CTA）。
5. **移动端轻编辑克制边界**：聚焦 Prompt/场景参数表单、YAML/JSON 安全键值微调（零明文密钥）与控制台风格 Diff 审阅批注回传，不做重型手机 IDE。

---

## 3. 已交付文件清单（`docs/design/mobile-ui/`）

| 文件 | 用途 |
| :--- | :--- |
| [`xworkmate-mobile-ui-design-spec.md`](./xworkmate-mobile-ui-design-spec.md) | 完整 UI 设计规范、XConnect Light/Dark 令牌表、6 屏信息架构与 Flutter 文件映射 |
| [`xworkmate-mobile-ui-prototype.html`](./xworkmate-mobile-ui-prototype.html) | 独立可交互 HTML 原型（支持 Light/Dark 与已连接/未连接双态切换、Grok Bot 会话审批、6 位匹配码 MFA、Diff 轻编辑、抽屉、全部功能） |
| [`xworkmate_theme_reference.dart`](./xworkmate_theme_reference.dart) | 纯 `package:flutter/material.dart` 参考主题实现（`XWorkmatePalette`、`XWorkmateRadius`、`XWorkmateMotion`、`XWorkmateColors`、`buildXWorkmateLightTheme`/`DarkTheme`） |
| [`HANDOFF-to-93bd04fd.md`](./HANDOFF-to-93bd04fd.md) | 本交接文档 |

---

## 4. 建议 Wave 1 落地顺序

1. **主题落盘**：将 `docs/design/mobile-ui/xworkmate_theme_reference.dart` 迁入 `lib/theme/xworkmate_theme.dart` 并接入 `MaterialApp`（`theme` / `darkTheme`）。
2. **4-Tab 壳与抽屉重构**：基于 `lib/mobile/mobile_workspace_shell.dart` 实现 `IndexedStack` 4-Tab（`首页 / 会话 / 工具箱 / 我的`）、统一 52px AppBar 与极简左侧 `Drawer` + `全部功能` 2 列网格。
3. **会话与审批绑定**：将 `首页` 置顶 `Needs You`、`会话` 列表与详情流绑定至 `accounts.svc.plus` `/api/v1/sessions` 与受管 Bridge `/acp/rpc`（`xworkmate.sync.*`），按 `docs/tasks/mobile-ecosystem-wave-tickets.md` 推进。
4. **工具箱与统一 IAM 三端**：落地 `工具箱`（扫码授权/MFA + 待办审批 + 轻编辑/Diff + 12 套 AgentTeams 场景同步）与 `我的`（统一 IAM / MFA / Face ID 锁 / 三端状态：`xworkmate-cloud.svc.plus`、`console.svc.plus`、`xworktech.com`）。

---

## 5. 约束与验收门禁

- 严禁在文档、代码或日志中写入任何明文密钥、Token、Cookie、API Key 或私密凭证。
- 禁止重新引入 `dsh-mobile-plugin`（`/api/mobile/v1/*`）或已废弃的 `OpenClaw` 路径与文案。
- 提 PR 前必须运行并通过 `flutter analyze` 与 `flutter test test/mobile`。
- 如需合入 UI 主题改动，请在独立功能 worktree 中执行，保持本设计文档分支整洁。
