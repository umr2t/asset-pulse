<div align="center">
  <img src="Apps/Windows/assets/icon.png" width="112" alt="Asset Pulse icon">
  <h1>资产脉搏 · Asset Pulse</h1>
  <p><strong>让每一秒的现金流，都在你的资产负债表里发生。</strong></p>
  <p>Watch your money move, one second at a time.</p>

  <p>
    <img alt="macOS" src="https://img.shields.io/badge/macOS-14%2B-17202A?logo=apple&logoColor=white">
    <img alt="Windows" src="https://img.shields.io/badge/Windows-10%2F11-286EC5?logo=windows&logoColor=white">
    <img alt="Local first" src="https://img.shields.io/badge/data-local--only-159B69">
    <img alt="License" src="https://img.shields.io/badge/license-MIT-CE8D17">
  </p>

  <p>
    <a href="https://github.com/umr2t/asset-pulse/releases/latest"><strong>下载最新版本</strong></a>
    ·
    <a href="#核心体验">功能</a>
    ·
    <a href="#隐私">隐私</a>
    ·
    <a href="#english">English</a>
  </p>
</div>

| macOS | Windows |
| --- | --- |
| ![Asset Pulse on macOS](docs/images/macos-dashboard.png) | ![Asset Pulse on Windows](docs/images/windows-dashboard.png) |

## 它解决什么

传统记账工具告诉你“过去花了什么”，资产脉搏更关心“此刻的财务状态正在如何变化”。输入月度收入、月度支出和当前存款后，它会把现金流均匀折算到每一秒，持续更新实时净资产；临时奖金、购物、退款等单笔流水也可以随时追加。

**无需注册、无需联网、没有广告、没有财务数据上传。**

## 下载

前往 [Releases](https://github.com/umr2t/asset-pulse/releases/latest) 下载适合你的版本：

| 平台 | 推荐文件 | 支持范围 |
| --- | --- | --- |
| macOS | `AssetPulse-macOS-1.1.0.dmg` | macOS 14+，Apple 芯片与 Intel Mac |
| Windows | `AssetPulse-Setup-1.1.0-x64.exe` | Windows 10/11 64 位安装版 |
| Windows 免安装 | `AssetPulse-Portable-1.1.0-x64.exe` | 下载后直接运行 |

> 当前公开安装包尚未购买商业代码签名证书。Windows SmartScreen 或 macOS Gatekeeper 可能在首次打开时显示提示，请仅从本仓库 Releases 下载并核对发布页校验值。

## 核心体验

- **实时净资产**：余额显示 4 位小数，每秒持续变化。
- **秒级现金流**：收入、支出和净变化精确到 6 位小数。
- **资产与负债**：总存款可输入负数，负债状态一眼可见。
- **月度计划**：统一管理月收入、月支出、当前余额和货币。
- **单笔流水**：记录分类、金额、时间与备注，余额同步结算。
- **清晰台账**：支持搜索、收入/支出筛选、批量选择和删除。
- **月底资产预估**：直接查看月底预计净资产、剩余计划净流入和本月预计净流入。
- **交互趋势预测**：拖动时间轴、滚轮或触控板缩放，在未来 30 年内查看任意时间范围。
- **离线持续结算**：关闭应用后再次打开，期间的连续现金流不会丢失。
- **多币种**：支持 CNY、USD、HKD、EUR、JPY、GBP。

## 隐私

资产脉搏采用 local-first 设计：

- 不创建账户，不连接云端，不集成统计或广告 SDK。
- macOS 数据保存在 `~/Library/Application Support/AssetPulse/finance.json`。
- Windows 数据保存在当前用户的 AppData 应用目录。
- 保存前会保留一份本地备份，安装包不包含开发者或其他用户的财务数据。

## 技术实现

| 客户端 | 技术 | 持久化 |
| --- | --- | --- |
| macOS | SwiftUI + Swift Charts | 原子写入 JSON |
| Windows | Electron + Chart.js + Lucide | 隔离 IPC + JSON 备份 |

财务引擎使用“余额锚点 + 按当月实际秒数折算的连续现金流”。跨越不同长度的月份时会分段计算，而不是假设每个月固定 30 天。

## 从源码构建

### macOS

```bash
swift build
Scripts/build_release.sh
```

### Windows

```powershell
cd Apps/Windows
pnpm install --frozen-lockfile
pnpm test
pnpm dist:win
```

推送 `v*` 标签后，[GitHub Actions](.github/workflows/release.yml) 会在真实的 macOS 与 Windows runner 上构建并创建 Release。

## 路线图

- 可选的加密备份与导入/导出
- 多账户与资产类别
- 月度历史快照和更丰富的统计
- Windows ARM64
- 主题与更多语言

欢迎提交 Issue、功能建议和 Pull Request。开始前请阅读 [贡献指南](CONTRIBUTING.md) 与 [安全策略](SECURITY.md)。

## English

Asset Pulse is a private, real-time personal balance sheet for macOS and Windows. Enter your monthly income, monthly expenses, and current balance; the app distributes recurring cash flow across every second and keeps your live net worth moving. One-off income and expenses go into a searchable ledger and immediately affect the balance.

**No account. No cloud. No tracking.** Your financial data stays in a local JSON file on your computer.

Highlights include four-decimal live net worth, six-decimal per-second rates, debt-aware balances, month-end net worth estimates, a clear transaction ledger, draggable and zoomable forecasts up to 30 years, multiple currencies, and offline accrual across app restarts.

Download the latest macOS or Windows package from [Releases](https://github.com/umr2t/asset-pulse/releases/latest).

## License

[MIT](LICENSE). This project is a personal finance visualization tool and does not provide financial advice.
