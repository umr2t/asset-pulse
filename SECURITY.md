# Security Policy

## Supported versions

安全修复会优先发布到最新版本。

## Reporting a vulnerability

请不要在公开 Issue 中披露可利用的安全漏洞，也不要附带真实财务数据、凭据或本地数据文件。请通过 GitHub Security Advisory 的 **Report a vulnerability** 私下报告，并提供：

- 受影响版本与平台
- 可复现步骤
- 影响范围
- 建议修复方式（可选）

## Data model

资产脉搏默认不联网，数据只写入本地用户目录。当前 JSON 文件未加密，因此操作系统账户安全、磁盘加密和备份策略仍由用户负责。
