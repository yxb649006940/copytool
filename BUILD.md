# CopyTool 构建与发布

## 环境要求

- macOS 15.7 或更高版本
- 能正常执行 `xcodebuild` 的 Xcode
- 命令行工具已通过 `xcode-select` 指向当前 Xcode

## 构建 Release 应用

```bash
./build_app.sh
```

脚本会执行干净构建、检查应用包是否存在，并验证代码签名。输出位于：

```text
build/Build/Products/Release/copytool.app
```

也可以显式构建指定架构：

```bash
./build_app.sh arm64
./build_app.sh x86_64
```

Intel 版本输出到 `build-intel/Build/Products/Release/copytool.app`。

## 创建 DMG

先构建应用，再创建 DMG：

```bash
./build_app.sh
./create_dmg.sh
```

也可以一次执行完整流程：

```bash
./build_dmg.sh
```

同时发布 ARM 与 Intel 安装包时分别执行：

```bash
./build_dmg.sh arm64
./build_dmg.sh x86_64
```

对应输出为 `copytool-<版本>-arm64.dmg` 和 `copytool-<版本>-intel.dmg`。

DMG 文件名从应用包的 `CFBundleShortVersionString` 自动生成，不再在脚本中重复维护版本号。`make_dmg.sh` 仅作为旧命令的兼容入口。

## 发布前检查

```bash
codesign --verify --deep --strict build/Build/Products/Release/copytool.app
spctl -a -vv --type execute build/Build/Products/Release/copytool.app
```

对外分发前还应使用 Developer ID Application 证书签名，通过 Apple notarization，然后使用 `stapler` 将凭据附加到最终 DMG。

## 常见问题

### Xcode 插件或 CoreSimulator 加载失败

如果 `xcodebuild` 报告系统内容不完整，先关闭 Xcode，然后执行：

```bash
xcodebuild -runFirstLaunch
```

如问题仍然存在，请在 Xcode Settings 中安装缺失的平台组件，或重新安装 Xcode。

### 开机启动无法注册

请先将 `copytool.app` 移到 `/Applications` 后再开启该选项。

## GitHub Actions 自动发布

每次推送到 `main` 会触发 `.github/workflows/release.yml`。工作流运行核心测试，构建并验证 Apple Silicon 和 Intel 两个 DMG，附带 SHA256SUMS。只有两个包都通过校验才会发布。

默认先用 `macos-26`。如果打包作业失败或因未分配到机器被取消，工作流会尝试一次 `macos-26-intel`，重新运行完整测试和双架构打包。手动取消整个工作流不会触发备用构建。发布任务只下载成功作业的安装包，发布失败时不会重复打包。

也可在 Actions → Release CopyTool → Run workflow 选择 `main`，勾选直接使用 Intel 构建机。手动运行成功后同样会创建 Release。

发布标签格式为 `v<应用版本>-build.<运行编号>.<尝试次数>`，指向触发构建的提交。重新运行会保留此前的发布。仅当前 main 的构建会请求标为 Latest。发布任务使用 GitHub 自带的 GITHUB_TOKEN，需要仓库允许 Actions 写入 contents。默认使用临时签名，未配置 Developer ID 和公证。
