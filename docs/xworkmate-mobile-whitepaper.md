# XWorkmate 手机端任务白皮书

2026-12-27 · 研发规划稿

## 1. 目标与交付范围

手机端的核心是**接管远程主机上的 Agent 会话**。用户在电脑上开始任务，离开电脑后可以在手机上看实时进度、补充指令、回答问题、处理审批和停止任务。手机切网、锁屏或被系统结束进程后，再打开时继续查看原会话。

手机端同时承担 **XWorkmate 账号登录与跨设备登录授权**。保留 Flutter 界面及「本机 / 远程主机」入口，由 XWorkmate 自己的 DSH distro 执行任务。本机 DSH 宿主属于可选能力，独立排期。

| 优先级 | 交付 | 最小用户结果 |
| --- | --- | --- |
| P0 | 流式会话与断线恢复 | 打开主机现有会话、看到实时输出，切网或重开 App 后接回同一会话 |
| P0 | 运行中交互 | 同一个会话内答疑、批准或拒绝、补充指令、停止，看到主机回执 |
| P0 | 手机单点登录 | iOS 与 Android 通过 Accounts 登录，回到 App 后恢复同一账号状态 |
| P0 | 手机扫码授权登录 | 已登录的手机授权一个桌面或网页登录请求，发起端取得自己的会话 |
| P0 | 扫码添加远程主机 | 手机扫描主机邀请，兑换并验证权限，主机出现在列表并可打开真实会话 |
| P1 | 蜂群协作 | 手机看真实房间、成员和任务板，在同一位置处理多个成员的待办 |
| P2 | 蜂群分工与独立作答 | 先做单主机的两种模式，跨主机席位在单主机闭环通过后独立验证 |
| 可选 | 手机本机 DSH 宿主 | 断开桌面主机后仍可在手机内执行一个受限的 DSH 会话 |

## 2. 现状与技术归属

| 范围 | 已核对的源码事实 | 规划取舍 |
| --- | --- | --- |
| Flutter 手机端 | 当前快捷发送创建本地会话摘要，主机添加对话框支持粘贴并解析 URI 或 JSON | 复用主机列表、会话画布和 `Needs You`，逐个替换为主机真实数据。 [会话入口](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/lib/mobile/mobile_workspace_shell.dart#L125) · [主机添加界面](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/lib/mobile/mobile_host_sheets.dart#L215) |
| DSH 会话 | 移动插件已有会话接口、两类 SSE、断线补流及 `clientMessageId` 投递回查 | P0 用 Xconnect-one 到 DSH Mobile API 跑通一条链路。 [路由](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/dsh-distro/packages/dsh-mobile-plugin/lib/routes/mobile-api.js#L607) · [会话流](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/dsh-distro/packages/dsh-mobile-plugin/lib/mobile/stream.js#L254) · [投递回查](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/dsh-distro/packages/dsh-mobile-plugin/lib/mobile/session-delivery.js#L30) |
| Bridge | 架构约定 `/acp/rpc` 管理远程执行，Bridge 会话按 `after_seq` 补事件 | 已由 Bridge 管理的会话继续走原路径。先验收一类 DSH 会话，其他 Agent 同样通过其既有执行端接入。 [执行链](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/docs/architecture/chain-map-task-execution.md) · [恢复链](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/docs/architecture/chain-map-session-recovery.md) |
| Accounts | 已有移动 OAuth 和一次性码换票。当前固定移动回调属于 XConnect | 复用 Accounts 提供者、MFA 和会话机制。XWorkmate 增加独立注册的客户端和回调。扫码授权事务须单独验收。 [路由](https://github.com/shipyard-kit/accounts/blob/23fc75f86016a108943ab4577b262cf5f833e153/api/api.go#L590) · [回调](https://github.com/shipyard-kit/accounts/blob/23fc75f86016a108943ab4577b262cf5f833e153/api/oauth_enrollment.go#L660) |
| Xconnect-one | 已核对一次性入网邀请契约和解析逻辑，CLI 入网与 Flutter 主机邀请是不同入口 | 先确认手机 SDK 或原生桥实际可兑换的邀请类型。设备入网完成后，再按主机授权验证会话访问。 [Xconnect-one 入网说明](https://github.com/ai-workspace-xstream/xconnect-one/blob/f8cca175/README.md#L27) · [邀请解析](https://github.com/ai-workspace-xstream/xconnect-one/blob/f8cca175/overlay/invite/parser.go) |
| AgentTeams | XWorkmate 锁定 `@nanmicoder/dsh-agent-teams@0.1.34` 和 Task Board `0.4.26`，移动插件有会话 Team Mode 入口 | 先验证任务、席位、审批和实时更新的可读接口，再决定是否补薄适配。 [distro 清单](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/dsh-distro/distro.manifest.json#L238) · [Team Mode](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/dsh-distro/packages/dsh-mobile-plugin/lib/mobile/session-team.js#L24) |

**归属。** Flutter 管理界面、当前连接和必要的恢复游标。DSH Host 管理原生任务、会话历史与工具执行。Bridge 管理其所属任务。Xconnect-one 管设备连接与入网。Accounts 管账号、登录、移动授权和登录会话。AgentTeams 管协作执行与任务状态。

```mermaid
flowchart LR
  Mobile["Flutter 手机端"] -->|"系统登录与手机授权"| Accounts["Accounts"]
  Desktop["桌面或网页"] -->|"请求扫码登录，取得本站会话"| Accounts
  Mobile -->|"扫码配对与远程连接"| One["Xconnect-one"]
  One -->|"原生 DSH 会话"| Host["DSH Host / Mobile API"]
  One -->|"由 Bridge 管理的会话"| Bridge["XWorkmate Bridge"]
  Host --> Teams["AgentTeams / Task Board"]
```

## 3. 流式会话与断线恢复

**用户路径。** 登录后选择已授权主机，拉取会话列表，点开正在运行的任务。手机展示一个持续更新的会话视图，包括正文、工具状态、等待人工、结果和失败原因。应用退到后台时可以停止订阅。回前台或冷启动时检查原主机状态，并恢复原会话。

- **标识和缓存。** 会话按当前账号、主机、会话 ID 隔离。只持久化恢复必要的绑定与游标。切换账号或主机时取消旧订阅，旧连接迟到的帧不得更新当前界面。已登出或权限被撤销的设备应清除对应凭据和受保护的缓存。
- **两类事件流。** 设备级 `/events/stream` 用于会话列表和活跃状态。会话级 `/session/stream` 用于所选会话。P0 保持一个当前会话订阅。展示历史的第一页后，用宿主提供的游标进入实时流，验证快照与订阅之间产生的事件可以补齐。
- **断线恢复。** DSH 适配用 `Last-Event-ID: <sessionId>:<seq>` 或现有 `lastSeq` 约定。Bridge 适配按其 `after_seq` 契约。只在事件成功应用后保存游标。按协议定义去重，心跳不推进游标，独立的审批或提问帧按动作标识更新。宿主报告 `session/resync-required` 或游标失效时，用主机历史、运行快照与待处理卡片重建，再恢复增量。不要把数字跳跃直接判成丢帧，先核对每个后端的序号范围与事件筛选规则。
- **中断状态。** 短暂断网只影响手机显示连接状态。主机重启、会话删除、授权失效分别处理。主机能恢复则按现有记录附着，无法恢复时显示主机返回的真实状态。缓存结果标明更新时间。

连接状态和任务状态分别显示。连接可以是连接中、实时、重连中或授权失效。任务可以同时是运行中、等待人工、已完成、已停止或失败。重连期间保留最近的主机结果，待恢复后对账。

**验收。** 正常接入、Wi‑Fi ↔ 蜂窝、热恢复、杀 App 后冷启动、历史窗口缺口、重复帧和 host 切换各有回执。两端确认同一会话 ID、同一最终状态、没有重复用户消息。模拟设备断线与主机停止分别验证。

## 4. 运行中交互

| 动作 | 执行契约 | 用户看到的状态 |
| --- | --- | --- |
| 答疑和审批 | 复用 `/question/respond`、`/approval/respond`，绑定主机、会话和请求标识。首期支持题目选项或文本、仅本次批准与拒绝 | 待处理、已提交、已由另一设备处理、已过期。主机回执或终态事件更新卡片 |
| 补充指令 | 复用 `/session/send`。同一条用户指令使用稳定 `clientMessageId`，请求结果不明先查 `/session/delivery`。跟随主机回执展示接受、排队或失败 | 等待确认、已接收、已排队、未确认。超过回查窗口的结果保持未确认，由用户核对后决定是否重发 |
| 停止 | 复用 `/session/stop`，按会话目标提交，区分请求收到和实际停止 | 停止中、已停止、任务已结束、失败。刷新状态后才允许重新提交 |

所有动作由执行端做授权与结果裁决。`approve` 档可答审批和提问。插话、停止使用 `input`，新建会话使用 `dispatch`。若现有发放路径只支持三个固定档位，先补受控的会话操作授权，用最低必要权限覆盖该任务，授予方仍是主机。设备权限、账号登录状态和项目权限分别校验。 [权限与路由对应关系](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/dsh-distro/packages/dsh-mobile-plugin/lib/mobile/permissions.js#L37)

`Needs You` 首期聚合已授权主机当前能验证的待办。房间里的待办复用同一动作入口。多端同时审批，以宿主第一个有效决定为准，后续响应对账现有结果。对可能产生副作用的操作，连接恢复后先对账。P0 不依赖后台常驻或推送送达，推送可以单独接入。

## 5. 手机单点登录、扫码授权与添加主机

三条路径可以共用入口组件。扫码结果按受信发行方、链接类型和用途分流，再显示各自确认页。

### 手机单点登录

Flutter 通过系统浏览器会话打开 Accounts，采用现有移动 OAuth 和一次性换票。为 XWorkmate 登记独立的客户端与精确回调，绑定发起请求与回调，使用已有服务端支持的 PKCE/S256 流程。优先评估已声明的 HTTPS App Link / Universal Link，按实测确定回调形态。登录成功、取消、MFA、回调过期、账号切换、退出和失效都进入确定状态。令牌放平台安全存储。 [原生 App OAuth 规范](https://www.rfc-editor.org/rfc/rfc8252.html#section-8)

### 手机扫码授权登录

以「电脑或网页显示二维码，已登录手机扫描并确认」作为首期产品假设。发起端在 Accounts 创建短时请求，屏幕显示请求所属应用、来源与匹配码。手机通过 Accounts 获取同一请求详情，确认或拒绝。发起端只凭自身绑定的事务凭据等待结果，核验成功后原子兑现一次，并由目标产品建立自己的会话。二维码只承载用户侧验证入口，发起端兑现凭据留在发起端。手机未登录时先完成 SSO，再显示同一未过期请求的确认页。

状态为待确认、已同意、已拒绝、已过期、已兑现。确认、拒绝和兑现由 Accounts 串行裁决，并发请求最多一次成功兑现。授权页展示目标客户端及匹配码。浏览器首发沿用服务端会话与 Cookie 路径。桌面客户端沿用独立的客户端绑定及换票机制。具体接口先清点 Accounts 现有能力，再补最小缺口。采用自有扫码事务时，文档写明其与 RFC 8628 的关系及差异。 [设备授权与二维码参考](https://www.rfc-editor.org/rfc/rfc8628.html#section-3.3.1) · [远程钓鱼防护](https://www.rfc-editor.org/rfc/rfc8628.html#section-5.4)

### 扫码添加远程主机

电脑侧出具受信、限时的一次性邀请。手机识别邀请后，展示发行方、主机身份和申请权限，经用户确认走 Xconnect-one 已支持的兑换或入网流程。主机访问还要经 DSH Host 的设备授权。只有连通、宿主能力探测和一次受保护会话读取都通过，才显示主机可用。失败可看到具体处于邀请、入网、连接还是会话授权阶段。重扫同一有效邀请及兑换结果不明时按实际契约对账，避免主机列表重复。撤销某主机授权时仍保留同一账号下其他授权主机。

Xconnect-one 的 `xconnect://join/...` 是设备入网入口，XWorkmate 现有 `xworkmate://pair?...` 是主机配对解析入口。首个任务须锁定实际能调用的签发、兑换和撤销链路，分别验证有效码、过期、重复兑换及跨主机隔离。 [XWorkmate 配对解析](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/lib/mobile/mobile_host_catalog.dart#L61)

## 6. 借鉴 dsh-Go 蜂群模式

dsh-Go 的差异化是**可观察、可插手的多 Agent 协作**。成员由主机与原会话定位，有房间级任务板和共享进度，也能在集中队列处理跨成员的审批和答疑。它的「分工做」使用任务拆分、依赖与认领，最后有一次整体复核。「各想各的」给每位成员同一任务，成员作答时互不读取答案，完成后才汇总。上游另有跨设备复制、离线追赶与冲突归并。 [dsh-Go 蜂群设计](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/docs/design/agent-hive.md#L119)

| 阶段 | XWorkmate 的第一版 | 确认标准 |
| --- | --- | --- |
| P1 手机蜂群视图 | 先接单台主机的现有 AgentTeams 运行。房间显示成员、手头任务、最近进度和等待人工。点成员打开原会话，审批回到原主机 | 同一房间至少两个真实成员。杀 App 后恢复相同成员和任务。处理一个成员的待办时，另一个成员状态正确保留 |
| P2 分工做 | 用户选已有团队和工作区。主机按依赖派发或认领任务，完成后请求一次整体复核。任务板与现有 AgentTeams 使用同一份权威状态 | 有两个不同子任务和一个依赖。并发认领最多一个生效，重连不重复派活。写任务使用独立工作区或明确文件归属，并按现有流程汇总 |
| P2 各想各的 | 至少两个只读席位并行作答。每个席位只收到原始任务和自身上下文，由汇总步骤读取各席位结果。超时或成员失败时汇总明确展示缺项 | 能核对席位收到的上下文、独立结果与汇总。预算或并发达到上限时停止继续派发 |
| 后续跨主机 | 在既有 Xconnect-one 上查看或邀请可达主机的席位。单房间保留明确的状态归属，席位引用主机与会话 | 断开一个成员主机时状态可见，恢复后附着原会话。跨设备文件仍按现有授权与成果归属处理 |

**数据设计。** 以现有房间或运行 ID、成员原会话、任务 ID 和申请 ID 汇出手机读模型。需要新增的字段由 AgentTeams owner 验证后最小补充。手机展示「谁在做什么、卡在哪、等谁决定」，视觉表达采用 XWorkmate 的任务卡和成员列表。蜂巢图可以在真实数据闭环后独立设计。

**控制面。** 主机记录用户发起、成员选择和人工批准。每个席位的工具、工作区、并发和运行预算与现有策略绑定，房间停止展示各成员的停止结果。跨主机场景需要实证会话归属、权限和失败恢复，再决定是否需要分布式协调。

## 7. 可选手机本机 DSH 宿主

独立验证 XWorkmate 自有 DSH distro 在手机系统沙箱内启动、停止、保存会话并执行一个预置工具。建议先做一台 Android 设备，量化包体、冷启动、峰值内存、恢复和失败清理。iOS 的进程内宿主、签名和商店分发另行评估。该路线独立于远程、扫码和蜂群的上线门槛。 [dsh-Go Android 构建](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/runtime/build-runtime.sh) · [iOS 宿主](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/app/ios/README.md) · [Apple 审核规则](https://developer.apple.com/app-store/review/guidelines/) · [Google Play 分发政策](https://support.google.com/googleplay/android-developer/answer/16559646?hl=en)

## 8. dsh-Go 版权、许可证与声明兼容

**首期采用行为参考和独立实现。** 流式恢复、运行中交互、蜂群的「分工做 / 各想各的」按公开行为整理为需求，由 XWorkmate 用自己的 Flutter 界面、协议和 AgentTeams 实现。文档可注明灵感来源和核对的提交。实现前审查进入变更的代码、测试夹具、文案和素材来源，逐项确认实际使用方式。

| 使用方式 | 权利与声明要求 | 对本方案的影响 |
| --- | --- | --- |
| 参考公开行为、独立实现 | 在设计文档记载 dsh-Go、参考提交和参考范围。界面、图形、代码和测试样本由 XWorkmate 自行制作 | 适用于 P0 会话能力和 P1/P2 蜂群交互。注明参考不代表获得代码再分发或品牌授权。 [dsh-Go 蜂群设计](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/docs/design/agent-hive.md) |
| 复制、移植或打包 dsh-Go 代码 | 仓库主许可证为 AGPL-3.0。评估实际组合范围与适用义务，保留适用版权和许可证声明，按条件标明修改及日期，落实分发对应源码、必要构建脚本及适用的界面声明。若部署的是支持远程交互的修改版，还须评估第 13 条的对应源码提供义务 | 计划采用独立实现。如果后续确实要引入代码，先按文件和组合方式取得许可结论，核验 XWorkmate 的附加条款及目标分发渠道。有兼容问题时，维持独立实现或在取得相应权利人的单独授权后复审。单独进程、HTTP 接口或可选下载都需要按实际组合与分发方式判断。 [AGPL-3.0 第 4–6 条](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/LICENSE#L183-L233) · [第 13 条](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/LICENSE#L540) · [XWorkmate 附加条款](https://github.com/ai-workspace-lab/xworkmate-app/blob/1ffba980/LICENSE-MITNC-1.0) |
| 从独立第三方上游取组件 | 逐文件核对原始上游、版本、SPDX、版权及许可义务。若选择 DeepSeek Harness、PiPilot 或其他独立上游，使用适用许可清晰的原始版本，保留其规定的许可证与版权声明并单独评估修改 | dsh-Go 的第三方声明是来源线索。dsh-Go 对第三方文件所作的改动和组合需另行核对。 [第三方声明](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/THIRD_PARTY_NOTICES.md) |
| 使用品牌、截图和美术 | dsh-Go 的品牌标识、吉祥物、列明的展示素材及其生成资产有单独版权条件 | XWorkmate 使用自有标识、图形和演示截图。确需素材时按适用权利单独评审。 [上游素材声明](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/ASSETS.md) |
| 选用手机本机宿主 | 核对实际随包和按需下载的运行时、补丁链、镜像、原生库及传递依赖，按各组件许可证交付声明和必要源码 | 先评审 Android 原型的最终构建清单。任何 dsh-Go 宿主代码或补丁按其自身条款评估。可选交付件使用与正式包相同的版权核对流程。 [上游运行时构建](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/runtime/build-runtime.sh) · [第三方声明](https://github.com/ccch1mneyyy/dsh-Go/blob/2fd1604/THIRD_PARTY_NOTICES.md) |

**声明落点。** 仅做独立实现时，可在设计文档或致谢中写「会话恢复与蜂群交互参考 [dsh-Go](https://github.com/ccch1mneyyy/dsh-Go/tree/2fd1604)。XWorkmate 按自身协议与界面实现。」实际引入第三方材料时，在来源清单记录组件、原始路径、权利人、版本或提交、修改情况、许可证和发行位置。保留源文件头及该许可要求的 `LICENSE` / `NOTICE`，同步到 App 的许可页或发行物中的可读声明，以及适用的对应源码入口。声明只列实际使用的材料，按原许可保留作者署名和权利范围。

**发布审查。** 由仓库维护者和发布负责人核对实际分发物、传递依赖、按需资源和第三方声明。如使用受 AGPL 约束的材料，需验证对应源码与最终发布版本一致、入口在实际发行渠道可访问、附加条款与发行条件兼容。对未确认许可或权利来源的条目暂停其并入和分发，独立实现部分可以继续。版权来源与发行验收分别由 `C00`、`C01` 记录。

## 9. 安全边界、验收和发布顺序

- **身份边界。** Accounts 会话、扫码事务、Xconnect-one 设备身份、主机操作权限独立核验。敏感值进入平台或服务的既有安全存储。日志和验收材料仅保留脱敏关联 ID、状态、时间和错误类别。邀请码、登录事务凭据和令牌不进入诊断材料。
- **运行和运维身份。** 在服务器实施时应用 `system-db-three-role-security`。管理身份负责安装、迁移和恢复，业务进程由独立非 root 身份运行，审计身份强制只读，只访问授权脱敏状态。Accounts 扫码事务若确需新增存储，由 Accounts owner 在现有数据边界内交付，运行连接仅有必要 DML，DDL 与回退由独立管理角色执行。先验证隔离环境的允许和拒绝证据，再分服务推进。
- **发布顺序。** 先在受控主机上用既有凭据验证会话恢复及至少一项真实运行中动作，随后接 SSO、扫码登录和主机配对，最后做两平台整体验收。P1 蜂群从真实 AgentTeams 读模型开始。按照现有发布和兼容路径逐项启用，回退时保留已有会话、主机授权和审计记录，并验证关停新增扫码入口后待处理事务能够过期或撤销。
- **放行证据。** 标记客户端、Host、Accounts、Xconnect-one 与 Bridge 的实际版本、设备、网络、会话 ID、动作 ID、预期与实际。证明该做的操作确实发生、未经授权的动作被拒绝。首期退出以 iOS 和 Android 真机证据为准。无覆盖、未执行及单测通过均须在记录里按实际状态标注。
- **观测指标。** 记录首次收到正文的时间、网络恢复到会话追平的时间、补流成功及重同步次数、提交到主机回执的时间、扫码事务结果分布。首轮测试建立基线，再按网络与设备条件设目标。重复执行、跨主机串流和扫码二次兑现作为放行阻断项。

本稿核对的主要源码提交为 dsh-Go `2fd1604`、XWorkmate `1ffba980`、Accounts `23fc75f`、Xconnect-one `f8cca17`。现有邀请的手机兑换和授权流程将在 M08 实测。此处的实现与验收项均为规划，真实运行、发布与商店审批分别记录。

[配套最小任务清单](xworkmate-mobile-minimum-tasks.md)
