# 平台回收验收

这些命令只操作测试程序自己新建的随机命名文本。建议在隔离的测试会话执行。程序核对原路径消失、回收结果和还原后的内容，成功后清理测试文本。

在 Windows 中执行：

```powershell
dotnet run --project tests/platform-acceptance/windows/Acceptance.csproj
```

在 macOS 中执行：

```sh
mkdir -p .build
xcrun swiftc -module-cache-path "$PWD/.build/module-cache" Sources/App/TrashTarget.swift tests/platform-acceptance/macos/main.swift -o .build/check-macos-recycle
.build/check-macos-recycle
```

Windows 使用应用的 Shell 回收逻辑，并从系统回收站调用恢复命令。macOS 使用应用的文件身份检查和系统废纸篓 API，通过返回的结果路径还原文件。两项测试均独立于文件管理器菜单和图形确认窗口。

运行 `tests/platform-acceptance/macos/cancel.sh` 可验证真实确认窗的取消按钮。脚本在独立测试包中把临时文件选择交给应用的服务处理器，触发确认窗，点击取消后逐字核对原文件。它不注册系统服务或 Finder 扩展。

Windows 回收验收程序也会先在独立的临时目录验证安装文件复制、真实 Windows Shell 快捷方式及卸载清理，不修改当前用户的实际「发送到」目录。
