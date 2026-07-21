# 资产脉搏 1.1.0

这次更新让资产预测真正变成一张可以探索的财务地图，也让总览右上角的信息更直接地服务于当月决策。

## 下载选择

- **macOS 14+**：下载 `AssetPulse-macOS-1.1.0.dmg`，支持 Apple 芯片与 Intel Mac。
- **Windows 10/11**：下载 `AssetPulse-Setup-1.1.0-x64.exe`。
- **Windows 免安装**：下载 `AssetPulse-Portable-1.1.0-x64.exe`。

## 新功能

- **自由浏览预测**：拖动时间轴查看后续月份，使用滚轮、触控板或图表按钮放大和缩小。
- **最长 30 年视野**：可从一个月的细节一路缩放到长期资产趋势。
- **月底资产预估**：用月底预计净资产替代单纯的月份进度百分比。
- **更有价值的分解**：同时展示距月底天数、剩余计划净流入、本月单笔净额和本月预计净流入。
- **局部趋势更清楚**：纵轴会随当前可见区间重新计算，放大后不再像一条平线。

## 质量与兼容性

- macOS 与 Windows 均增加 360 个月预测回归测试。
- macOS 使用原生 Swift Charts 滚动交互。
- Windows 使用 Chart.js 缩放与平移能力，支持按钮、滚轮和拖动。
- 财务数据格式未改变，升级后会继续读取原有本地台账。

## 安全提示

当前安装包未购买商业代码签名证书，因此 Windows SmartScreen 或 macOS Gatekeeper 可能在首次打开时显示提示。请仅从本项目 Releases 下载，并使用 `SHA256.txt` 核对文件完整性。

---

## English

Asset Pulse 1.1 adds a draggable, zoomable cash-flow forecast covering one month to 30 years. The former month-progress panel is now a decision-focused month-end net worth estimate with remaining planned cash flow and monthly totals. Existing local finance data remains fully compatible.
