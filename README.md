<div align="center">
  <img src="Apps/Windows/assets/icon.png" width="112" alt="资产脉搏图标">
  <h1>资产脉搏 · Asset Pulse</h1>
  <p><strong>看见今天每一秒的变化，也提前看见一年后的重要决定。</strong></p>
  <p>一款本地优先、无需注册的实时个人资产负债表，支持 macOS 与 Windows。</p>

  <p>
    <img alt="macOS" src="https://img.shields.io/badge/macOS-14%2B-17202A?logo=apple&logoColor=white">
    <img alt="Windows" src="https://img.shields.io/badge/Windows-10%2F11-286EC5?logo=windows&logoColor=white">
    <img alt="Local first" src="https://img.shields.io/badge/财务数据-只存本机-159B69">
    <img alt="License" src="https://img.shields.io/badge/license-MIT-CE8D17">
  </p>

  <p>
    <a href="https://github.com/umr2t/asset-pulse/releases/latest"><strong>下载最新版本</strong></a>
    ·
    <a href="#为什么值得试试">为什么值得试</a>
    ·
    <a href="#预测是怎样算出来的">预测口径</a>
    ·
    <a href="#english">English</a>
  </p>
</div>

| macOS | Windows |
| --- | --- |
| ![资产脉搏 macOS 资产总览](docs/images/macos-dashboard.png) | ![资产脉搏 Windows 资产总览](docs/images/windows-dashboard.png) |

## 不只是回顾过去

大多数记账工具擅长回答“钱花到哪里去了”。但做决定时，你往往更想知道：

- 我的净资产此刻是多少，每秒正在增加还是减少？
- 按现在的收入、支出和投资收益，半年后会到哪里？
- 一年后买房支出 100 万，现在的现金流能不能接住？

资产脉搏把这些问题放在同一张资产负债表里。分别输入月度收入、月度支出、当前总存款和总负债，净资产会按“总存款 − 总负债”清楚呈现，并按真实月份时长持续结算；普通记账自动使用当前时间并立即校正预测起点；未来的大额收支和周期账单则可以提前预约，在预测中看见、到期后自动入账。

**无需账户，无需联网，没有广告，也不会上传你的财务数据。**

## 下载

前往 [GitHub Releases](https://github.com/umr2t/asset-pulse/releases/latest)，选择适合你的版本：

| 平台 | 推荐文件 | 支持范围 |
| --- | --- | --- |
| macOS | `AssetPulse-macOS-1.6.1.dmg` | macOS 14+，Apple 芯片与 Intel Mac |
| Windows | `AssetPulse-Setup-1.6.1-x64.exe` | Windows 10/11 64 位安装版 |
| Windows 免安装 | `AssetPulse-Portable-1.6.1-x64.exe` | 下载后直接运行 |

> 安装包目前没有商业代码签名证书，Windows SmartScreen 或 macOS Gatekeeper 可能在首次打开时提示风险。请只从本仓库 Releases 下载，并使用发布页中的 `SHA256.txt` 核对文件完整性。

## 为什么值得试试

### 1. 让资产变化变得有感觉

总存款和总负债在财务设置中独立录入，用来建立当前净资产起点；资产总览只呈现持续结算后的实时净资产，避免把初始化拆分误当作实时资产分类。实时净资产保留 4 位小数，收入与支出精确到每秒 6 位小数。它不是为了制造焦虑，而是把抽象的月收入与月支出变成一个能直接感知的财务速度。

### 2. 把真实生活写进预测

预测不再只用“月收入减月支出”画一条直线。资产脉搏会从所有已发生流水共同形成的实时余额出发，识别重复台账中的周期规律，再综合月度计划、未来预约账和你设置的投资年化收益率；收益只作用于可投资存款，负债不会被误当作可投资资产。

例如连续记录两次相隔约 7 天的“咖啡 ¥10”，模型会识别为每周支出，并在后续预测中每周扣除 ¥10。下一周真实记录再次出现时，该笔实际流水会校准余额与规律，预测从新的真实状态继续向后延伸。

### 3. 在花钱之前，先看看未来

点击独立的“预约入账”，就能安排一笔尚未发生的收入或支出。单次预约会显示为“待发生”，不会提前改变当前净资产，但会在预测日期形成明确的余额跳变；时间到达后自动计入实时余额。

打开“周期预约”后，还可以选择每天、每周、每月或每年。每周支持同时选择周一到周日中的多个日期，例如把通勤设置为每周一到周五，把兼职收入设置为每周六。所有期次都会进入实时余额、本月合计和现金流预测。

适合提前放入买房首付、装修、旅行、学费、年终奖或保险年缴，让计划从一句“以后要花”变成可观察的现金流事件。

![预约的大额支出在未来现金流中形成清晰跳变](docs/images/windows-scheduled-forecast.png)

### 4. 填错了，直接改

金额、类型、分类或备注记错时，不必删除后重新录入。在台账中选中一笔流水，点击铅笔按钮即可修改；macOS 与 Windows 也都支持双击。即时流水会保留原发生时间，并立即修正净资产和预测起点。

仍在执行的预约计划可以连同金额、周期、星期和下次时间一起调整。修改只从下一次发生开始，已经发生的房租、咖啡或工资不会被新规则追溯重算；已执行的单次预约也可以修正或删除，余额会同步回滚。

![选中流水后直接编辑，预约计划从下一次发生起更新](docs/images/windows-ledger-edit.png)

### 5. 一张图看近一个月，也看未来 30 年

现金流图支持拖动、滚轮、触控板与按钮缩放。工具栏缩放会固定左侧日期，放大后再缩回仍回到同一段时间；采样点密度随可见范围自动调整，短期保留细节，长期减少噪声。纵轴只根据当前可见波动重新留白，即使资产金额很大，也不会把局部曲线压成一条平线或让末端贴住边界。

### 6. 第一次打开，也不需要猜下一步

首次启动会进入一套 8 步交互教程，用动态示例数据逐项高亮实时净资产、30 天展望、财务设置、即时记账、周期预约、预测图和台账。完成教程后，首次用户会回到干净账本；已有用户重看后会原样回到自己的数据。

教程示例只存在于临时快照中，不写入财务文件，也不会同步到 macOS 桌面小组件。顶部的“教程”按钮始终保留，忘记某个功能时可以随时再看。

![首次启动教程会用独立示例数据逐步高亮核心功能](docs/images/windows-tutorial.png)

### 7. 本地优先，也要留得住

在“财务设置”的数据安全区，可以随时导出一份完整 JSON 账本，并在 macOS 或 Windows 上恢复。备份恢复前会先校验结构、金额、时间和流水字段，不完整或损坏的文件不会部分写入。

应用每次保存前还会自动保留旧账本，只留下最近 10 个版本。如果主账本因意外中断而无法读取，下次启动会从新到旧寻找最近一份有效备份并明确提示恢复结果。数据不必上传云端，也不再只有孤零零的一份。

![财务设置中的数据安全区支持完整备份与恢复](docs/images/windows-data-safety.png)

## 核心能力

| 能力 | 你会得到什么 |
| --- | --- |
| 交互式新手教程 | 首次启动用独立示例数据逐步高亮完整工作流，结束后恢复干净或原有账本，支持随时重看 |
| 实时资产负债表 | 总存款与总负债用于建立快照起点；总览只展示持续结算后的净资产，关闭应用后仍连续计算 |
| 财务设置 | 管理月度收入、月度支出、总存款、总负债、投资年化收益与六种常用货币 |
| 实时与预约流水 | 普通记账自动记录当前时间；预约支持单次、每天、每周多选星期、每月和每年，到期自动入账 |
| 清晰台账 | 搜索、收入/支出筛选、待发生状态、双击编辑、批量选择与删除；预约修改只影响未来期次 |
| 月底资产预估 | 查看月底预计余额、未来 30 天预计净变化、本月待执行预约净额与收益参数 |
| 交互现金流预测 | 任意拖动和缩放，预约事件以独立标记显示，最长覆盖 30 年 |
| macOS 桌面小组件 | 小号/中号组件显示净资产、现金流速度和下一笔预约账 |
| 数据安全 | macOS/Windows 互通的完整 JSON 备份、校验恢复、最近 10 份自动版本与损坏回退 |
| 本地持久化 | JSON 原子写入与唯一临时文件替换，不依赖账户或云服务 |

## macOS 桌面小组件

安装并至少打开一次资产脉搏后，在 macOS 桌面右键选择“编辑小组件”，搜索“资产脉搏”，即可添加小号或中号组件。组件金额使用系统隐私敏感标记，并从主应用的本地共享快照读取数据。

WidgetKit 会根据系统时间线与刷新预算更新组件，不允许普通桌面组件每秒唤醒；因此组件显示最近刷新时刻与“每秒净变化”，主应用内仍保持真正的每秒实时结算。详见 [Apple WidgetKit 文档](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)。

Windows 也有系统组件，但当前第三方组件位于 Widgets Board，并要求应用注册为带包的 Win32 或 PWA Widget Provider。现有 NSIS 安装版与免安装版会继续保持轻量兼容，Windows 系统组件计划在引入 MSIX 发布通道后提供。详见 [Microsoft Windows Widgets 文档](https://learn.microsoft.com/windows/apps/design/widgets/)。

## 预测是怎样算出来的

资产脉搏希望预测“有用且可解释”，因此口径保持透明：

1. 从当前总存款减总负债得到实时净资产。
2. 按每个自然月的实际秒数累计月度收入与支出。
3. 对相同类型、分类和备注的重复流水拟合周期；没有备注时使用相同金额归组。目前支持每天、每周、每两周、每月、每季度和每年，至少需要两笔记录，预测金额取近期中位数。
4. 当新的真实流水符合规律时，它会校准当前余额并成为下一轮预测的时间锚点，不会与同一期预测重复扣算。
5. 对可投资存款按设置的年化收益率进行时间复利，现金流按分段中点近似进入投资余额；负债不参与收益计算。
6. 用户主动创建的单次或周期预约按设定日历逐次发生；每周预约支持多选星期，月末与闰年按自然日处理。

图中曲线下方的淡蓝填充只用于强化趋势，并始终延伸到绘图区底部；它不表示置信区间、风险范围或额外可用金额。

这是一套个人现金流情景预测，不是市场价格预测，也不构成投资建议。把收益率设为 `0%`，就可以只观察收入与支出本身。

## 三步开始

1. 在“财务设置”中填写月度收入、月度支出、当前总存款、总负债和年化收益率。
2. 用“记一笔”按当前时间补充日常流水，或用“预约入账”安排单次及周期收支。
3. 在现金流预测中拖动和缩放，观察不同时间范围与计划事件。

所有修改会立即持久化到本机，无需手动保存。

## 隐私

资产脉搏采用 local-first 设计：

- 不创建账户，不连接云端，不集成统计或广告 SDK。
- macOS 数据保存在 `~/Library/Application Support/AssetPulse/finance.json`。
- Windows 数据保存在当前用户的 AppData 应用目录。
- 每次覆盖主账本前自动保留旧版本，最近 10 份位于同目录的 `Backups` 文件夹。
- 手动导出的 JSON 备份可以在 macOS 与 Windows 之间互相恢复。
- 安装包不包含开发者或其他用户的财务数据。

项目源码公开，你可以检查数据模型、持久化和预测算法，也可以完全离线使用。

## 技术实现

| 客户端 | 技术 | 持久化与图表 |
| --- | --- | --- |
| macOS | SwiftUI | Swift Charts + 原子 JSON + 滚动备份 |
| Windows | Electron | Chart.js + 隔离 IPC + 校验恢复 |

### 从源码构建

```bash
# macOS
swift build
Scripts/build_release.sh
```

```powershell
# Windows
cd Apps/Windows
pnpm install --frozen-lockfile
pnpm test
pnpm dist:win
```

推送 `v*` 标签后，[GitHub Actions](.github/workflows/release.yml) 会在真实的 macOS 与 Windows runner 上构建并发布安装包。欢迎提交 Issue、功能建议和 Pull Request；参与前请阅读 [贡献指南](CONTRIBUTING.md) 与 [安全策略](SECURITY.md)。

## 路线图

- 可选的加密备份
- 多账户与资产类别
- 月度历史快照和更丰富的统计
- Windows ARM64
- Windows MSIX 与 Widgets Board 组件
- 主题与更多语言

## English

**Asset Pulse is a private, real-time personal balance sheet for macOS and Windows.** Savings and liabilities are tracked separately, net worth is always their difference, and the live balance moves every second. It then helps you explore where today's cash-flow habits and tomorrow's major plans may lead.

Unlike a ledger that only looks backward, Asset Pulse starts from the live balance shaped by every recorded transaction and fits repeated entries into daily, weekly, biweekly, monthly, quarterly, or yearly patterns. It then combines those learned patterns with recurring monthly cash flow, an optional investment return rate, and scheduled future transactions. A planned home purchase or annual bonus appears in the forecast today, stays out of live net worth until its due time, and is applied automatically when that time arrives.

The first launch opens an eight-step highlighted walkthrough backed by a realistic, fully isolated example snapshot. Finishing the tutorial restores a clean first-use ledger or the user's existing data, and the walkthrough can be replayed at any time.

The forecast can be dragged and zoomed from one month to 30 years. Toolbar zoom keeps the left date anchored, while sampling density and vertical padding adapt to the visible range so a zoom round trip stays readable instead of flattening local movement. The macOS build also includes small and medium WidgetKit desktop widgets for glanceable net worth, cash-flow speed, and the next scheduled entry.

Complete JSON backups can be exported and restored across macOS and Windows. Before every save, Asset Pulse keeps the previous ledger in a rolling set of ten automatic backups; if the primary file becomes unreadable, startup recovery selects the newest valid version instead of silently opening an empty ledger.

Recorded entries can be edited without losing their original timestamps, while active schedules can be revised from their next occurrence onward without rewriting settled history. Balance and forecast corrections are applied immediately on both platforms.

**No account. No cloud. No tracking.** Financial data stays in a local JSON file on your computer. Download the latest macOS or Windows build from [Releases](https://github.com/umr2t/asset-pulse/releases/latest).

## License

[MIT](LICENSE). Asset Pulse is a personal finance visualization tool and does not provide financial advice.
