<div align="center">

# Cashflow

**克制、纯本地、纯 Swift 打造的 macOS 顶栏 24 小时薪资计算器与只读长桥持仓看板**

<p>
  <a href="./README.md">English</a> · <a href="./README.zh-CN.md">简体中文</a>
</p>

<p>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-111111?style=flat-square&logo=apple&logoColor=white" />
  <img alt="Swift 6.0" src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" />
  <img alt="Native AppKit + SwiftUI" src="https://img.shields.io/badge/UI-原生%20AppKit%20%2B%20SwiftUI-1A73E8?style=flat-square" />
  <img alt="Zero Telemetry" src="https://img.shields.io/badge/遥测上报-零上传-137333?style=flat-square" />
  <img alt="MIT License" src="https://img.shields.io/badge/License-MIT-5F6368?style=flat-square" />
  <a href="https://github.com/xbkab1229/cashflow/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/xbkab1229/cashflow/actions/workflows/ci.yml/badge.svg" /></a>
</p>

<br />

<table>
  <tr>
    <td align="center" width="25%">
      <img src="./docs/assets/salary-extras-zh-light.png" width="210" alt="带发薪日、小目标和今日合计的薪资面板" /><br />
      <sub><b>薪资 · 发薪日与小目标</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="./docs/assets/salary-en-dark.png" width="210" alt="薪资面板深色英文" /><br />
      <sub><b>薪资 · 深色英文</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="./docs/assets/holdings-zh-light.png" width="210" alt="长桥实时持仓" /><br />
      <sub><b>实时持仓</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="./docs/assets/holding-kline-zh.png" width="210" alt="专业交互K线" /><br />
      <sub><b>交互 K 线</b></sub>
    </td>
  </tr>
</table>

</div>

---

## 为什么做 Cashflow？

市面上很多顶栏小工具要么是动辄几百 MB 内存的 Electron 套壳，要么界面杂乱、术语堆砌，甚至要求用户交出账号密码或 API Key。**Cashflow** 选择一条更安静、更克制的路线：

| 设计原则 | 具体实现 |
| :--- | :--- |
| **纯原生 Swift** | 基于 AppKit `NSStatusItem` + 固定尺寸不透明 `NSPanel`（`372pt`），秒开、零穿透、无晃动。 |
| **纯本地、零上报** | 无埋点、无崩溃 SDK、无后端服务、无云同步。配置仅在 `UserDefaults`，登录令牌仅存 macOS Keychain。 |
| **可审计的只读边界** | 请求发出前经过硬编码 7 工具白名单校验，代码层拦截一切下单、资金、转账与自选操作。 |
| **说人话的双语文案** | 完整 **简体中文 / English** 支持，去掉多余金融与协议黑话，打开就能看懂。 |

---

## 核心功能

### 1. 24 小时实时薪资计算
- **四维度自由切换** — 一键在 **`今日 / 本月 / 今年 / 总计`** 间切换；「总计」支持叠加已有存款与起始时间，直观看到自己累计有多少。
- **Google Finance 风格数字排版** — 整数大字 + 轻量小数层级、等宽表格数字防抖动、原生 `.numericText()` 滚动动画、点击金额一键复制。
- **20 家内置公司图标 + 本地导入** — 输入中英文公司名自动匹配图标（字节、阿里、腾讯、美团、京东、拼多多、华为、小米、百度、网易、B站、小红书、Google、Apple、Microsoft、Meta、Amazon、NVIDIA、OpenAI、Tesla），也支持导入本地图片。**不预置薪资模板**，你填什么算什么。
- **一键隐藏金额** — 按 `P`（`⌘⇧P`）或点右上角眼睛图标，立即隐藏顶栏与面板内全部金额。
- **可选发薪日倒计时** — 在设置里选每月几号发工资。薪资页会安静地显示「离发工资还有 N 天」或「今天发工资」。工资仍按 24 小时累计，睡觉也在涨。
- **小目标** — 最多三个带名字的金额，对应今日或本月收入。进度留在薪资页。达成时顶栏文字会短暂变一下，不申请通知权限，也不播放声音。

### 2. 长桥实时持仓（可选）
- **浏览器一键登录** — 纯 Swift 实现 OAuth 2.1 + PKCE S256 + RFC 7591 动态注册与本机 `127.0.0.1` 回环回调，无需手动填 Key 或改 JSON；支持 **国际版（`.com`）** 与 **大陆版（`.cn`）**。
- **只看你真正买的股票** — 自动按市值降序展示真实持仓与多币种汇总（持仓市值、持仓盈亏、今日盈亏），不再堆砌无意义的关注列表。
- **今日工资 + 今日盈亏** — 持仓加载完成后，若工资和持仓是同一种货币，薪资页会给出今日合计，并把今日盈亏写成大约几天的工资。币种不同就分开写，不编造汇率。
- **按需智能轮询** — 复用 HTTP 长连接会话，每次刷新仅发 1 个轻量 `quote` 请求：
  - **展开持仓页 + 交易时段**：每 `3s` 自动刷新，价格变动带短暂绿/红微闪烁。
  - **展开持仓页 + 休市时段**：自动降频到 `20s`。
  - **收起面板或切回薪资页**：**0 网络请求**。

### 3. 专业级交互看线
点击任意持仓股票即可在面板内查看详情走势：
- **5 档周期**：`分时` · `5日` · `日K` · `周K` · `月K`。
- **真实 OHLC 蜡烛图**：带 `MA5 / MA10` 均线、底部成交量柱以及独立右侧价格轴列，蜡烛与价格标签互不遮挡。
- **分时 3 级兜底**：常规盘中分时 → 全时段（盘前/盘后/夜盘）→ `5m` K 线实时转折线并计算 **VWAP 均价线**；失败时展示真实原因与 **重试** 按钮，不再误报。
- **持仓成本线**：成本价处于当前可视区间时，自动标注蓝色虚线与「成本」标签。
- **鼠标悬停十字准星**：划动即可实时查看对应时间点、开高低收、均价与成交量，顶部高度锁定不跳动。

### 4. 为 macOS 日常体验打磨
- **10 种常用币种**：`CNY`、`USD`、`HKD`、`EUR`、`JPY`、`GBP`、`SGD`、`TWD`、`AUD`、`CAD`。
- **紧凑原生顶栏**：点击顶栏任意位置打开/收起面板；在面板或「设置 → 显示」里直接切换 `今日 / 本月 / 今年 / 总计 / 仅图标`。
- **支持开机自启**（`SMAppService`）。

---

## 安全与隐私说明

Cashflow 在 [`MCPReadOnlyPolicy`](./Sources/CashflowCore/MCPReadOnlyPolicy.swift) 中于传输层之前执行最小权限校验：

| 状态 | 接口范围 |
| :--- | :--- |
| ✅ **仅放行（7 个）** | `stock_positions`、`quote`、`calc_indexes`、`static_info`、`market_status`、`intraday`、`candlesticks` |
| 🚫 **代码层硬拦截** | `account_balance`、`submit_order`、`cancel_order`、`replace_order`、`watchlist`、`bank_cards`、`deposits`、`withdrawals`、`transfer`、`fund_positions`、`ipo`、`margin`、`dca`、`grid` 及白名单外一切接口 |

| 本地数据 | 存储位置 |
| :--- | :--- |
| 应用偏好设置 | `UserDefaults`（`dev.cashflow.app`） |
| 自定义导入图标 | `~/Library/Application Support/Cashflow/custom-logo.png` |
| 长桥登录令牌 | macOS Keychain（`dev.cashflow.app.mcp-oauth`） |

---

## 架构与 AI-Friendly 工程组织

```mermaid
flowchart LR
  Bar["NSStatusItem"] --> Panel["KeyablePanel (372pt)"]
  Panel --> Views["SwiftUI 视图 + ProStockChartView"]
  Views --> Store["CashflowStore (@MainActor)"]
  Store --> Core["CashflowCore (纯 Swift)"]
  Core --> Policy["MCPReadOnlyPolicy (7 工具白名单)"]
  Policy --> LB["长桥 MCP (HTTPS + OAuth 2.1)"]
```

仓库采用 **AI-Friendly 单一规范架构**：根目录 [`AGENTS.md`](./AGENTS.md) 作为唯一权威指南，[`CLAUDE.md`](./CLAUDE.md) 与 [`GEMINI.md`](./GEMINI.md) 只做轻量指针引导；`.agents/skills/` 内置了 7 个 Cashflow 项目技能与来自 [`poteto/plugins`（`pstack`）](https://github.com/poteto/plugins/tree/main/pstack) 的 33 个通用工程技能（MIT 协议，作者 `@poteto`），`.gemini/skills`、`.claude/skills`、`.codex/skills` 均以相对软链接指向它。

同时集成了与 `pstack`（`poteto-mode`、`autonomous-run`、`show-me-your-work`、`reflect`、`unslop`）深度串联的 **找活 → 开发 → 自验证 → 复盘** 自主工作流：有序任务队列（`.agents/backlog/todos.md`）、带反膨胀约束的自主功能发现（`cashflow-discover-features`）、项目经验与决策记忆（`.agents/brain/`）、按功能组织的验证地图（`.agents/skills/cashflow-verify/references/features/`），以及支持离屏交互 UI 冒烟检查的统一验证脚本（`./scripts/verify-cashflow.sh --doctor|--quick|--ui-smoke|--full`）。

```text
Cashflow/
├── AGENTS.md                        # AI 编程助手统一规范入口
├── CLAUDE.md / GEMINI.md            # 轻量引导，指向 AGENTS.md 与 skills
├── .agents/
│   ├── backlog/todos.md             # 有序 P0–P2 自主任务队列
│   ├── brain/                       # 经验教训、架构决策与索引
│   └── skills/                      # 项目与通用工程技能单一来源
├── .gemini/skills -> ../.agents/skills
├── .claude/skills -> ../.agents/skills
├── .codex/skills  -> ../.agents/skills
├── Package.swift                    # Swift 6.0 工程（macOS 14+）
├── Sources/
│   ├── CashflowCore/                # 纯 Swift 核心库（完整单测）
│   │   ├── Models.swift
│   │   ├── EarningsCalculator.swift
│   │   ├── PaydayCalculator.swift
│   │   ├── EarningsGoal.swift
│   │   ├── CombinedDayChange.swift
│   │   ├── CompanyLogoLibrary.swift
│   │   ├── L10n.swift
│   │   ├── MarketModels.swift       # 行情、持仓、图表与交易时段
│   │   ├── MCPOAuth.swift           # OAuth 2.1 + PKCE + 回环回调
│   │   ├── MCPReadOnlyPolicy.swift  # 7 工具只读白名单
│   │   ├── MCPClientError.swift
│   │   ├── LongbridgeResponseParser.swift
│   │   └── MCPClient.swift          # HTTP/stdio 会话复用
│   └── Cashflow/                    # macOS 顶栏应用
│       ├── CashflowApp.swift
│       ├── StatusBarController.swift
│       ├── CashflowStore.swift
│       ├── UISmokeRunner.swift      # 离屏交互式 UI 冒烟检查
│       ├── PopoverContentView.swift # 面板组装入口
│       ├── PopoverChromeViews.swift
│       ├── SalaryPanelViews.swift
│       ├── HoldingsPanelViews.swift
│       ├── LogoPickerSheet.swift
│       ├── SettingsPanelViews.swift
│       ├── ProStockChartView.swift
│       ├── CompanyLogoView.swift
│       ├── GoogleTheme.swift
│       └── Resources/Logos/         # 20 家公司 128×128 规范化图标
├── Tests/
│   ├── CashflowCoreTests/           # CashflowCore 单元测试
│   └── CashflowTests/               # CashflowStore 单元测试
├── scripts/
│   ├── build-app.sh                 # 打包与 ad-hoc 签名
│   └── verify-cashflow.sh           # 自检、格式、单测、构建、预览与 UI 冒烟检查
└── docs/assets/                     # 2x Retina 预览截图
```

---

## 下载安装

可以直接从 [GitHub Releases](https://github.com/xbkab1229/cashflow/releases) 下载做好的应用，不必自己编译，也不需要安装 Xcode。

<p>
  <img src="./docs/assets/download-first-open.png" width="520" alt="未公证安装包的第一次打开步骤" />
</p>

1. 打开最新的 Release 页面，下载 `Cashflow-<version>-macos.zip`。
2. 若要核对文件，再下载同名的 `Cashflow-<version>-macos.zip.sha256`，用 `shasum -a 256 Cashflow-<version>-macos.zip` 对比。
3. 双击 zip 解压，应看到 `Cashflow.app`。
4. 把 `Cashflow.app` 拖到「应用程序」。
5. 先不要直接双击打开。这个安装包是临时签名、没有经过 Apple 公证，因为项目没有购买 Apple 开发者账号。macOS 会拦住第一次普通打开。
6. 右键点击 `Cashflow.app`（或按住 Control 再点），选择「打开」，在弹出的对话框里再点一次「打开」。
7. 如果仍然打不开，到「系统设置 → 隐私与安全性」，找到 Cashflow 的提示，选择「仍要打开」，再确认一次。
8. 第一次允许之后，Cashflow 会留在顶栏。以后就可以正常点击打开。

发布包是通用应用，Apple 芯片和 Intel Mac 都能用，系统需要 macOS 14 或更新版本。

也可以按下面的步骤从源码构建。

---

## 快速开始

**环境要求：** macOS 14.0+ · Xcode / Swift 6.0+

```bash
git clone https://github.com/xbkab1229/cashflow.git
cd cashflow

# 1. 运行单元测试
swift test

# 2. Release 构建并签名 Cashflow.app
chmod +x scripts/build-app.sh
./scripts/build-app.sh

# 3. 启动到系统顶栏
open build/Cashflow.app
```

> 也可以直接用 Xcode 打开 `Package.swift`，选择 `Cashflow` Scheme 运行调试。

---

## 快捷键

面板展开时可用：

| 快捷键 | 功能 |
| :--- | :--- |
| `P` / `⌘⇧P` | 隐藏 / 显示全部金额 |
| `⌘,` | 打开 / 关闭设置 |
| `1` / `2` | 切换「薪资 / 持仓」 |
| `[` / `]` | 持仓详情内切换图表周期（`分时 / 5日 / 日K / 周K / 月K`） |
| `R` | 刷新持仓行情 |
| `Esc` | 返回上一层或收起面板 |
| 点击主金额 | 复制当前金额到剪贴板 |
| 右键顶栏图标 | 快捷菜单（打开面板、隐藏金额、设置、退出） |

---

## 免责声明与协议

内置公司图标仅用于本机顶栏个人视觉识别，相关商标权利归各自公司所有。持仓与行情数据来自用户自行授权的长桥账户，本工具不构成任何投资建议。

基于 [MIT License](./LICENSE) 开源。
