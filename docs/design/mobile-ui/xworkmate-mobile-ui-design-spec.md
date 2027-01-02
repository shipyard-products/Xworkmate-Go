# XWorkmate-mobile 极简 UI 设计规范（去卡通 · 延续 XConnect 设计语言）

> 交互骨架参考社区 4-Tab 移动工作台布局，**彻底去除二次元立绘、装饰性轨道圆点与无关 C 端杂项工具**；**色彩、表面层级、状态语义、圆角与按钮语言严格延续 XConnect APP 手机端**（单一真源：`xconnect-app/lib/utils/app_theme.dart` / `xworktech.com` 统一调色板）。
>
> **架构对齐**：已与 [`mobile-ecosystem-iam-portals-editing-plan.md`](../../architecture/mobile-ecosystem-iam-portals-editing-plan.md) 及 [`mobile-ecosystem-wave-tickets.md`](../../tasks/mobile-ecosystem-wave-tickets.md) 对齐——**不依赖 `dsh-mobile-plugin`（`/api/mobile/v1/*`）**，直接复用 **`dsh-xworkmate-account` + `dsh-cloud-handoff` + 受管 Bridge `/acp/rpc`（`xworkmate.sync.*`）+ `accounts.svc.plus` `/api/v1/sessions`**；`xconnect://join/...` 仅作可选私网可达性入网。

---

## 1. 视觉取舍对照（参考图布局 × XConnect 设计 DNA）

| 维度 | 参考图原状 | XWorkmate-mobile 最终决策（对齐 XConnect） |
| :--- | :--- | :--- |
| **画布与卡片** | 浅冷灰蓝底色 + 大圆角白卡 + 较明显阴影 | **延续 XConnect 克制平面**：浅灰蓝底 `#F8F9FA`（深色 `#141920`），纯白卡片 `#FFFFFF`（深色 `#232A36`）+ `1px solid #E3E7EE`（深色 `#414E62`），仅极轻阴影 `0 1px 3px rgba(15, 23, 42, 0.04)` |
| **圆角体系（`AppRadius`）** | 混用 20–24px 大圆角 | **严格收敛为 3 档**：`sm = 8px`（内嵌槽、代码片段、图标底框）、`card = 16px`（卡片、弹窗、输入框、抽屉卡片）、`pill = 999px`（主 CTA 胶囊按钮、状态标签、筛选 Chip） |
| **品牌主色与主按钮** | 高饱和亮蓝按钮 + 橙点 | **复用 XConnect 主蓝**：Light `#0058BD`（悬停 `#004A9E`、`brandMuted #E8F0FB`、`brandBorder #D7E4F7`）；Dark `#3E658E` 填充 + `#A1C0E8` 高亮文字，全胶囊 `999px` 主按钮 |
| **状态语义色** | 荧光绿 + 亮橙 | **完全对齐 XConnect 语义体系**（零荧光色）：<br>• **已连接 / 正向**：同蓝系 `#236CA7` / `#DFEFFC` / `#164A76`（Dark `#8AC9F5` / `#18364F` / `#BCE3FF`）<br>• **待审批 / Needs You**：暖琥珀 `#A3580B` / `#FDF4E7` / 描边 `#F6DEBA` / `#6E3905`（Dark `#E5A344` / `#2E2416` / `#4A381E` / `#F6DEBA`）<br>• **拒绝 / 危险 / 错误**：砖红 `#C23B38` / `#FDEBEA` / `#7D1F1C`（Dark `#F28B89`） |
| **终端 / Diff 深色块** | 默认黑灰块 | **复用 XConnect 控制台色**：Light `#1B202A` / Dark `#0B1017`，正文 `#E1E6EF`，警告 `#E5A344`，错误 `#F28B89` |
| **角色插画 / 背景装饰** | 蓝发卡通立绘、头像、右上角同心圆轨道 | **全部移除**：统一 `1.75px` 线性几何图标与克制状态圆点，零二次元元素 |
| **工具箱与抽屉内容** | 记账、计算器、日历、「营地」 | **重构为工程核心**：`扫码授权与配对`（统一 IAM/MFA + 可选 XConnect 私网）+ `待办审批` + `轻编辑与 Diff` + `AgentTeams 场景模板`；抽屉去掉「营地」 |

---

## 2. Design Tokens（对齐 `xconnect-app/lib/utils/app_theme.dart`）

### 2.1 色彩令牌（Light / Dark）

| Token | Light Mode | Dark Mode | 用途 |
| :--- | :--- | :--- | :--- |
| `brand` / `ink` | `#0058BD` | `#A1C0E8`（按钮填充 `#3E658E`） | 主 CTA 胶囊按钮、选中 Tab、链接、图标强调 |
| `brandHover` / `inkPressed` | `#004A9E` | `#496F98` | 主按钮按压 / 悬停态 |
| `brandMuted` | `#E8F0FB` | `#2A3C53` | 图标底框、选中态淡底 |
| `brandBorder` | `#D7E4F7` | `#4A6381` | 强调边框 |
| `brandVivid` | `#5B8DEF` | `#5B8DEF` | 仅作装饰强调（不用于白底正文） |
| `surface`（页面画布） | `#F8F9FA` | `#141920` | 整体背景底色 |
| `surfaceSunken`（凹陷槽） | `#F2F5F8` | `#2C3544` | 搜索框、命令摘要条、输入底槽 |
| `cardBackground` | `#FFFFFF` | `#232A36` | 所有卡片、抽屉面板、底部栏 |
| `cardBorder` / `outlineVariant` | `#E3E7EE` | `#414E62` | 1px 细描边分隔 |
| `onSurface` | `#141920` | `#E1E6EF` | 主标题与正文 |
| `mutedText` | `#525C6E` | `#BAC4D3` | 副标题、摘要、未选中 Tab |
| `subtleText` | `#616C80` | `#B1BCCB` | 时间戳、辅助说明 |
| `outline` | `#8896A8` | `#8896A8` | 次要边框 / 未连接圆点 |
| `success` / `Muted` / `Fg` | `#236CA7` / `#DFEFFC` / `#164A76` | `#8AC9F5` / `#18364F` / `#BCE3FF` | 已连接、MFA 已保护、在线状态 |
| `warning` / `Muted` / `Border` / `Fg` | `#A3580B` / `#FDF4E7` / `#F6DEBA` / `#6E3905` | `#E5A344` / `#2E2416` / `#4A381E` / `#F6DEBA` | Needs You 待审批横幅、重连提示 |
| `error` / `Muted` / `Fg` | `#C23B38` / `#FDEBEA` / `#7D1F1C` | `#F28B89` / `#3A1F21` / `#F8B4B2` | 拒绝审批、撤销会话、危险操作 |
| `consoleBg` / `consoleText` | `#1B202A` / `#E1E6EF` | `#0B1017` / `#E1E6EF` | 只读终端、Git Diff 审阅块 |

### 2.2 圆角、阴影与动效

```text
AppRadius（严格 3 档，与 XConnect 完全一致）
- sm:   8px   （内嵌槽、代码/命令摘要、小图标底框）
- card: 16px  （主卡片、弹窗、输入框、抽屉内容卡）
- pill: 999px （主 CTA 按钮、状态标签、筛选 Chip）

Elevation & Layout
- pagePaddingX: 16px
- sectionGap:   12px–14px
- topBarHeight: 52px
- cardShadow:   0 1px 3px rgba(15, 23, 42, 0.04)  // 平面为主，描边清晰

AppMotion
- instant: 120ms / quick: 180ms / standard: 220ms / emphasis: 320ms
```

---

## 3. 六屏核心信息架构

### 3.1 首页（Home）—— 双态合一
- **统一顶栏（52px）**：左侧 `≡` 抽屉按钮 + 状态圆点（已连接 `#236CA7` / 未连接 `#8896A8` / 待审批 `#A3580B`）+ `XWorkmate`；右侧设备/Cloud 切换图标 + 通知铃铛（有待办显示暖琥珀点 `#A3580B`）。
- **状态 A · 未登录 / 未连接引导态**：
  - 居中白卡（`16px` 圆角 + `1px #E3E7EE`）：`8px` 淡蓝底线性图标 → 「连接统一账号与工作区」→ 副文「登录统一账号自动同步桌面与云端会话，或可选扫码接入 XConnect 私网」→ 全宽 **胶囊主按钮** `登录统一账号`（`#0058BD`，走 `accounts.svc.plus` SSO/MFA）→ 次级 `扫码接入 XConnect 私网` 与 `接入指引`。
  - 下方轻量入口卡：`扫码授权登录其他服务`（`xworkmate-cloud.svc.plus` · `console.svc.plus` · `xworktech.com`）。
- **状态 B · 已连接工作态（类 Grok Bot 极简流）**：
  - **节点状态胶囊卡**：展示来自 `dsh-xworkmate-account` / `/api/account/devices` 的桌面与 `XWorkmate Cloud` 节点，一键切换，蓝系圆点 `#236CA7` + `扫码授权`。
  - **置顶「待你确认 · Needs You」**：采用 XConnect 暖琥珀提示卡语言（`#FDF4E7` 底 + `#F6DEBA` 描边 + `#6E3905` 文字），内联命令槽（`#F2F5F8` / `8px`）+ `拒绝`（砖红描边胶囊）/ `仅本次批准`（`#0058BD` 胶囊）。
  - **进行中任务（最多 3 条）**：读取 `accounts.svc.plus` `/api/v1/sessions` 与 Bridge `/acp/rpc`（`xworkmate.sync.*`）同步进度，点击直达会话详情。
  - **底部单行快捷指令栏**：`16px` 圆角白框 + 胶囊发送按钮。

### 3.2 会话（Sessions & Detail）—— 列表 + 类 Grok Bot 极简详情流
- **列表页**：`#F2F5F8` 凹陷搜索框 + 胶囊筛选条（`全部` / `运行中` / `待审批` / `Cloud`）；空态采用线性图标 + `登录统一账号` 胶囊按钮（无卡通）。
- **会话详情页**：
  - 顶栏：返回 + 会话标题 + 游标同步状态（`#236CA7`）+ `停止` 胶囊。
  - 消息流：用户气泡右对齐 `#0058BD`（Dark `#3E658E`）白字；Agent 回复直接排正文；工具调用自动折叠为单行 `#F2F5F8` 摘要条。
  - 内联审批卡片：暖琥珀 `Needs You` 样式（与首页一致），一键 `仅本次批准` / `拒绝`。
  - 底部栏：轻编辑/Diff 图标按钮 + 追问输入框 + 胶囊发送按钮。

### 3.3 工具箱（Toolbox）—— 1 通栏 + 2 小卡 + 场景卡
- **顶部通栏大卡**：`扫码授权与入网` —— 统一承载 IAM/MFA 扫码登录三端（`xworkmate-cloud.svc.plus`、`console.svc.plus`、`xworktech.com`）与可选 `xconnect://join/...` 私网入网。
- **中部 2 列并排卡**：
  - `待办审批` —— 暖琥珀角标 `#FDF4E7` / `#A3580B`，集中处理高危操作与答疑确认。
  - `轻编辑与 Diff` —— 配置微调、场景参数表单与 Diff 审阅。
- **下部「工作区场景与工具」卡片**：线性几何图标 + `12 套 AgentTeams 场景模板` + `#0058BD` 虚线按钮 `从账号 / Cloud 同步场景`（支持 JSON / YAML / MD 零密钥同步）。

### 3.4 左侧抽屉（Drawer）
- **顶部**：XWorkmate 极简几何标（`#E8F0FB` 底 + `#0058BD` 几何标识）+ `XWorkmate` + 右上角四宫格按钮（直达 `全部功能`，无卡通、无「营地」）。
- **连接与配额卡**：已连接时显示当前账号设备/云端节点、`#236CA7` 在线状态、模型数与 `Vault 零落盘`；未连接时显示引导与胶囊 `登录统一账号`。
- **「常用」分组白卡**（8 项工程高频入口，支持右上角 `编辑`）：`待办审批` / `XWorkmate Cloud` / `文件与 Diff 审阅` / `扫码授权` / `只读终端` / `定时任务` / `模型与配额` / `插件与 MCP`。
- **底部独立按钮**：`设置与安全`。

### 3.5 全部功能（All Features）—— 2 列胶囊网格
按 4 组收纳全部能力（`会话与协作` / `主机与云端` / `统一 IAM 与安全` / `设置`），每项为 `16px` 白卡描边按钮搭配 `#0058BD`（Dark `#8AC9F5`）线性小图标点。

### 3.6 我的（Account & Unified IAM）
- **账户头部卡**：用户名/邮箱 + 蓝系标签 `统一 IAM · MFA 已保护`（`#DFEFFC` / `#164A76`）。
- **三端打通状态卡**：统一展示 `xworkmate-cloud.svc.plus`、`console.svc.plus`、`xworktech.com` 的 SSO / Hand-off 授权与连接状态。
- **安全与设备**：`扫码授权与 MFA 确认`、`Face ID 生物识别锁`、`账号设备与 Cloud 节点`、`语言 / 外观（浅色 · 深色）`。
- **退出并清除凭据**：XConnect 砖红系（`#C23B38` / `#FDEBEA`）二级胶囊按钮。

---

## 4. 移动端轻编辑边界

克制定位，不做重型手机 IDE：
- **Prompt 与场景参数**：表单化微调 AgentTeams 场景参数、审批策略、模型选择与指令草稿。
- **配置键值微调**：安全编辑 YAML / JSON 键名引用（绝不回显明文密钥），自动校验格式。
- **Diff 审阅与批注**：使用 XConnect `#1B202A` / `#0B1017` 深色控制台块展示代码变更，添加批注直接回传主会话。

---

## 5. 与 `Xworkmate-mobile` 代码及架构文档的映射

| 设计模块 | 现有 / 规划文件 | 改造要点 |
| :--- | :--- | :--- |
| **主题与设计令牌** | [`xworkmate_theme_reference.dart`](./xworkmate_theme_reference.dart) → `lib/theme/xworkmate_theme.dart` | 直接落盘为 `lib/theme/xworkmate_theme.dart`，完整对齐 `xconnect-app/lib/utils/app_theme.dart`（纯 `package:flutter/material.dart`） |
| 顶栏 + 4 Tab 底部壳 + 抽屉 | `lib/mobile/mobile_workspace_shell.dart` | 升级为 `IndexedStack` 4-Tab + 统一 52px AppBar + `Drawer` |
| 账号设备与云端节点 | `lib/mobile/mobile_host_catalog.dart` / `mobile_host_sheets.dart` | 由 `/api/account/devices` + `dsh-xworkmate-account` 统一聚合，移除逐主机手工 Bearer 配对假设 |
| 会话列表与极简详情流 | `lib/mobile/mobile_session_canvas.dart` / `mobile_remote_session.dart` | 接入 `accounts.svc.plus` `/api/v1/sessions` + Bridge `/acp/rpc`（`xworkmate.sync.*`），折叠工具调用并置顶暖琥珀 `Needs You` 审批卡 |
| 统一扫码路由分发 | `lib/mobile/mobile_host_qr_scanner.dart` | 识别 Accounts 扫码授权码（6 位匹配码确认页）、模板深链与可选 `xconnect://join/...` 私网入网 |
| 账户 / IAM / MFA / 三端会话 | `lib/mobile/mobile_account_button.dart` → 拆为 `mobile_account_tab.dart` + `mobile_iam_service.dart` | 从顶部按钮升级为「我的」Tab，集成 SSO、MFA 确认、Face ID 锁与三端会话/Hand-off 管理 |
| 工具箱 & 全部功能网格 | 新增 `lib/mobile/mobile_toolbox_tab.dart`、`mobile_all_features_page.dart` | 1 通栏大卡 + 2 小卡 + 场景同步，以及 4 组 2 列网格页 |
| 移动端轻编辑与 Diff | 新增 `lib/mobile/mobile_quick_editor_sheet.dart` | 场景参数表单、YAML/JSON 安全微调、控制台风格 Diff 审阅与批注回传 |
