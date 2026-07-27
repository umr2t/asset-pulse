# Changelog

## 1.6.1 - 2026-07-27

### Changed

- Simplified the live balance panel to one authoritative real-time net-worth value on macOS and Windows.
- Kept savings and liabilities in Financial Settings as snapshot inputs while removing them from the continuously updating dashboard.
- Updated the first tutorial step and both README dashboard screenshots to match the clarified presentation.

### Fixed

- Removed misleading dashboard savings and liability figures that could be interpreted as live account balances after cash flow had changed net worth.
- Removed the duplicate per-second net-change value from the live balance panel; per-second income and expense remain in their dedicated metric cards.

## 1.6.0 - 2026-07-27

### Added

- In-place editing for recorded income and expenses on macOS and Windows.
- Editing for active one-time and recurring schedules, including amount, type, category, note, cadence, weekdays, and next occurrence.
- Pencil actions in both ledgers, plus double-click editing and macOS context-menu actions.
- Regression coverage for recorded corrections, completed schedules, recurring history boundaries, and reversible balances.

### Changed

- Schedule edits now settle all past occurrences and apply the revised plan only from its next occurrence onward.
- Custom imported categories remain available while editing instead of being replaced by a built-in category.

### Fixed

- Completed one-time schedules now reverse their posted amount correctly when edited and later deleted.
- Ledger selection now has a visible row state and enables editing only when exactly one entry is selected.

## 1.5.0 - 2026-07-27

### Added

- Complete JSON backup export and validated restore on both macOS and Windows.
- Cross-platform backup compatibility, including ISO 8601 dates produced by either client.
- Rolling automatic backups that retain the ten most recent saved ledger versions.
- Automatic startup recovery from the newest valid backup when the primary ledger cannot be read.
- Regression coverage for atomic writes, retention limits, damaged backups, and fallback recovery.

### Changed

- Moved data safety actions into the first visible area of Financial Settings.
- Updated Windows persistence to use unique temporary files and the same validated backup pipeline as imports.

### Fixed

- Replaced the stale Windows confirmation “月度数据已更新” with “财务设置已更新”.
- Prevented a malformed import from partially replacing or silently filtering ledger entries.

## 1.4.0 - 2026-07-21

### Added

- Separate total savings and total liabilities fields with an explicit net-worth preview.
- Automatic migration from legacy positive or negative balance snapshots to the new asset-liability schema.
- Regression coverage for high-balance chart scaling, zoom round trips, overdrafts, and reversible ledger deletion.

### Changed

- Renamed “月度设置” to the clearer “财务设置” across macOS, Windows, onboarding, and documentation.
- Applied forecast investment returns to investable savings while keeping liabilities outside the return base.
- Anchored toolbar zoom to the left date so expanding and contracting the range returns to the same period.

### Fixed

- Prevented narrow forecast windows from becoming visually flat after viewing a much larger time range.
- Replaced README screenshots containing cursor or capture-control overlays with clean product captures.

## 1.3.0 - 2026-07-21

### Added

- An eight-step first-run walkthrough with realistic example data and highlighted controls.
- A persistent tutorial entry so the walkthrough can be replayed at any time.
- Complete isolation between tutorial examples, the user's local ledger, and the macOS widget snapshot.

### Fixed

- Replaced the shrinking month-end remainder metric with a rolling 30-day projected net change.
- Kept the forecast window fixed at 30 days while preserving scheduled entries, learned ledger patterns, and investment returns.

## 1.2.0 - 2026-07-21

### Added

- Investment annual return settings for compound forecast growth on positive balances.
- Recurrence fitting for repeated ledger entries across daily, weekly, biweekly, monthly, quarterly, and yearly cadences.
- Forecasts that start from the live balance shaped by recorded ledger entries and recalibrate as real entries arrive.
- Scheduled future income and expenses that stay out of live net worth until their due time.
- A separate scheduling flow with optional daily, multi-weekday weekly, monthly, and yearly recurrence.
- Clear pending status in the ledger and visual event markers on forecast charts.
- Native small and medium macOS WidgetKit desktop widgets.

### Changed

- Adaptively sampled forecast lines and markers for consistent detail at every zoom level.
- Reworked Windows long-range projection into a single forward scan for recurring-schedule performance.
- Added dynamic vertical headroom so forecast endpoints and scheduled events do not touch chart bounds.
- Anchored the subtle forecast fill to the plot bottom and clarified monthly one-off income/expense total labels.
- Month-end estimates now use the complete forecast model rather than recurring cash flow alone.
- Immediate ledger entry now records the current submission time without a date-time field.
- Migrated existing local data automatically to the new forecast schema.

## 1.1.0 - 2026-07-21

### Added

- Draggable and zoomable cash-flow forecasts from one month up to 30 years.
- Zoom in, zoom out, and reset controls on macOS and Windows.
- A month-end net worth estimate with remaining planned cash flow and monthly totals.
- Long-range projection regression tests on both platforms.

### Changed

- Replaced the calendar progress panel with information that supports monthly decisions.
- Rescaled forecast axes around the visible range for clearer local trends.

## 1.0.0 - 2026-07-21

### Added

- Native macOS application with SwiftUI and Swift Charts.
- Windows application with Electron and Chart.js.
- Live net worth, monthly cash flow, and per-second rates.
- One-off income and expense ledger with categories and search.
- Six-month balance forecast and monthly structure chart.
- Local JSON persistence and offline accrual.
- Universal 2 macOS package, Windows installer, and portable executable.
- Automated cross-platform GitHub Releases.
