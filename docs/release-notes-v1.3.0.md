# 资产脉搏 1.3.0

第一次打开资产脉搏，不再面对一张不知道从哪里开始的空白表格。这次更新加入了完整的交互教程，也修正了“剩余预计净变化”容易造成误解的问题。

## 第一次打开，就能看懂完整功能

- 首次启动自动进入 8 步教程，并加载一份贴近真实生活的示例资产数据。
- 教程依次高亮实时净资产、未来 30 天展望、月度设置、即时记账、预约入账、现金流预测、台账和教程入口。
- 示例中包含月度收入与支出、投资收益、每周咖啡规律、周期房租、通勤、旅行预算和未来奖金，可以直接看到这些信息如何共同影响预测。
- 每一步都有清楚的“上一步”“下一步”和进度提示。
- 教程结束后，首次用户会回到完全干净的账本；已有用户重看教程后，会原样回到自己的数据。
- 顶部新增“教程”入口，之后随时可以重新查看。

## 教程数据不会碰到真实账本

教程运行在独立的临时快照中，不会写入本地财务文件，也不会同步到 macOS 桌面小组件。即使在教程中退出应用，用户原来的账本仍保持不变。

## 修复 30 天预测指标

- 将右上角的“剩余预计净变化”改为“未来 30 天预计净变化”。
- 原指标以本月底为固定终点，月度净流入为正时会随着剩余时间减少而每秒下降，容易造成财务状况变差的错觉。
- 新指标采用始终向前滚动的 30 天窗口，不会因为月底临近而机械缩小。
- 计算继续完整包含月度收入与支出、历史台账规律、预约入账和投资年化收益。

## 下载选择

- **macOS 14+**：下载 `AssetPulse-macOS-1.3.0.dmg`，支持 Apple 芯片与 Intel Mac。
- **Windows 10/11**：下载 `AssetPulse-Setup-1.3.0-x64.exe`。
- **Windows 免安装**：下载 `AssetPulse-Portable-1.3.0-x64.exe`。

## 安全提示

当前安装包未购买商业代码签名证书，因此 Windows SmartScreen 或 macOS Gatekeeper 可能在首次打开时显示提示。请仅从本项目 Releases 下载，并使用 `SHA256.txt` 核对文件完整性。

---

## English summary

Asset Pulse 1.3 adds an eight-step first-run walkthrough backed by a realistic but fully isolated example snapshot. The tutorial never writes to the user's ledger or macOS widget data, restores the original snapshot when it ends, and can be replayed at any time. This release also replaces the shrinking month-end remainder with a rolling 30-day projected net change.
