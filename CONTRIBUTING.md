# Contributing

感谢你帮助资产脉搏变得更好。欢迎提交 bug、交互建议、文档改进和代码贡献。

## 开始之前

1. 搜索现有 Issues，避免重复。
2. 新功能先创建 Issue，说明用户场景、期望行为和平台。
3. 不要在 Issue、截图、日志或测试数据中提交真实财务信息。

## 本地验证

macOS：

```bash
swift build
swiftc Sources/AssetPulse/Models.swift Scripts/SelfTest/main.swift -o .build/AssetPulseSelfTest
.build/AssetPulseSelfTest
```

Windows：

```bash
cd Apps/Windows
pnpm install --frozen-lockfile
pnpm test
pnpm build
```

## Pull Request

- 保持修改范围清晰，避免夹带无关重构。
- 涉及财务计算时必须添加测试。
- 涉及界面时请同时检查 1020×680 和 1440×900。
- PR 描述中说明行为变化、验证方式和截图。
