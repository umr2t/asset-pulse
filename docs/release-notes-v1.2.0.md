# 资产脉搏 1.2.0

这次更新把现金流预测从“按月延长一条线”，升级成能表达真实生活计划的个人财务时间轴。

## 下载选择

- **macOS 14+**：下载 `AssetPulse-macOS-1.2.0.dmg`，支持 Apple 芯片与 Intel Mac。
- **Windows 10/11**：下载 `AssetPulse-Setup-1.2.0-x64.exe`。
- **Windows 免安装**：下载 `AssetPulse-Portable-1.2.0-x64.exe`。

## 新功能

- **实时记账更直接**：普通“记一笔”不再要求选择日期和时分秒，提交时自动使用当前时间。
- **独立预约入账**：买房、旅行、奖金等未来计划从单独入口创建，会进入台账和预测，到期前不改变实时净资产，到期后自动入账。
- **周期预约**：打开“周期预约”后可选择每天、每周、每月或每年；每周支持多选周一至周日，适合工资、房租、课程、通勤等固定收支。
- **自动识别重复规律**：相似台账会拟合为每天、每周、每两周、每月、每季度或每年的现金流。真实流水再次出现时会自动校准后续预测。
- **更贴近真实台账的预测**：已发生的单笔流水会校正实时余额和预测起点；未来预约账会在指定日期影响曲线。
- **投资收益参数**：在月度设置中填写年化收益率，正资产会按时间复利参与预测；负债不会被当作可投资资产。
- **预约事件标记**：预测图会在未来流水发生日显示清晰标记，并呈现一次性余额跳变。
- **macOS 桌面小组件**：提供小号与中号 WidgetKit 组件，快速查看净资产、现金流速度和下一笔预约账。

## 图表改进

- 小时间范围增加采样细节，长时间范围减少冗余数据点。
- 点位密度随可见范围自动调整，缩放前后都保持清晰。
- Windows 长期预测改为单次顺序扫描，大量周期预约下仍可快速打开和缩放。
- 纵轴增加动态留白，最右侧预测值不再贴住图表上边界。
- 曲线下方的淡色趋势填充始终延伸到绘图区底部，不再悬空或覆盖外框。
- 继续支持拖动、滚轮、触控板和按钮缩放，最长可浏览未来 30 年。
- 本月收支结构与台账汇总改用“本月单笔收入合计 / 支出合计”，统计口径更明确。

## 数据兼容

现有本地数据会自动迁移。新增的年化收益率默认是 `0%`，旧的一次性预约会自动按“单次”保留，已有单笔流水不需要重新录入。

macOS 安装后请至少打开一次主应用，然后在桌面右键进入“编辑小组件”，搜索“资产脉搏”即可添加。受 WidgetKit 系统刷新预算限制，桌面组件按时间线更新，主应用内仍保持每秒实时结算。

## 安全提示

当前安装包未购买商业代码签名证书，因此 Windows SmartScreen 或 macOS Gatekeeper 可能在首次打开时显示提示。请仅从本项目 Releases 下载，并使用 `SHA256.txt` 核对文件完整性。

---

## English summary

Asset Pulse 1.2 adds recurrence fitting for repeated ledger entries, user-defined recurring schedules, and investment-return-aware forecasting. Instant entries always use the current time. Scheduled entries can run once, daily, on multiple selected weekdays, monthly, or yearly; they remain outside live net worth until due and are applied automatically. Forecast sampling and vertical padding adapt to the visible range for a clearer chart at every zoom level.
