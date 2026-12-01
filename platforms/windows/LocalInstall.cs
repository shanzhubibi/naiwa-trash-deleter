using System.IO;
using System.Windows;
using Microsoft.Win32;
using System.Runtime.InteropServices;

internal static class LocalInstall
{
    internal static void Run(bool uninstall)
    {
        var install = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "Programs", "NaiwaTrashDeleter");
        var shortcutPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.SendTo), "喂给奶蛙.lnk");
        if (uninstall && !Directory.Exists(install))
        {
            MessageBox.Show("当前用户尚未安装奶蛙。");
            return;
        }

        if (MessageBox.Show(uninstall ? "卸载当前用户的奶蛙删除器？" : "为当前用户安装奶蛙删除器？\n\n" + UsageGuide.Instructions,
                "奶蛙删除器", MessageBoxButton.OKCancel) != MessageBoxResult.OK)
            return;

        using var classes = Registry.CurrentUser.CreateSubKey(@"Software\Classes");
        var command = $"\"{Path.Combine(install, "Naiwa.exe")}\" \"%1\"";
        ExplorerMenu.CheckOwnership(classes, command);
        Apply(AppContext.BaseDirectory, install, shortcutPath, uninstall);
        ExplorerMenu.Apply(classes, command, uninstall);
        MessageBox.Show(uninstall ? "已卸载奶蛙删除器。" : "已安装。",
            "奶蛙删除器");
        if (!uninstall) UsageGuide.MarkSeen();
    }

    internal static void Apply(string source, string install, string shortcutPath, bool uninstall)
    {
        const string Owner = "NaiwaTrashDeleter";
        var marker = Path.Combine(install, ".naiwa-install");
        var executable = Path.Combine(install, "Naiwa.exe");
        if (Directory.Exists(install) &&
            (File.GetAttributes(install).HasFlag(FileAttributes.ReparsePoint) ||
             !File.Exists(marker) || File.ReadAllText(marker) != Owner))
            throw new IOException("安装目录已存在且无法确认归属。");

        var shellClass = Type.GetTypeFromProgID("WScript.Shell", throwOnError: true)!;
        dynamic shell = Activator.CreateInstance(shellClass)!;
        dynamic shortcut = shell.CreateShortcut(shortcutPath);
        try
        {
            if (File.Exists(shortcutPath) &&
                !string.Equals((string)shortcut.TargetPath, executable, StringComparison.OrdinalIgnoreCase))
                throw new IOException("已有同名的「发送到」快捷方式。");
            if (uninstall)
            {
                File.Delete(shortcutPath);
                Directory.Delete(install, recursive: true);
            }
            else
            {
                source = Path.TrimEndingDirectorySeparator(Path.GetFullPath(source));
                if (!string.Equals(source, install, StringComparison.OrdinalIgnoreCase))
                {
                    Directory.CreateDirectory(install);
                    File.WriteAllText(marker, Owner);
                    foreach (var path in Directory.EnumerateFiles(source, "*", SearchOption.AllDirectories))
                    {
                        var destination = Path.Combine(install, Path.GetRelativePath(source, path));
                        Directory.CreateDirectory(Path.GetDirectoryName(destination)!);
                        File.Copy(path, destination, overwrite: true);
                    }
                }
                shortcut.TargetPath = executable;
                shortcut.Save();
            }
        }
        finally
        {
            Marshal.ReleaseComObject(shortcut);
            Marshal.ReleaseComObject(shell);
        }
    }
}

internal static class UsageGuide
{
    private const string Settings = @"Software\NaiwaTrashDeleter";
    internal const string Instructions =
        "在文件资源管理器中右键文件或文件夹 →「显示更多选项」→「喂给奶蛙……」。\n" +
        "也可以使用经典菜单里的「发送到」→「喂给奶蛙」。系统自带的删除照常工作。";

    internal static bool HasSeen =>
        Microsoft.Win32.Registry.GetValue(@"HKEY_CURRENT_USER\" + Settings, "HasSeenUsageGuide", 0) is 1;

    internal static void Show(Window owner)
    {
        MessageBox.Show(owner, Instructions, "使用说明", MessageBoxButton.OK);
        MarkSeen();
    }

    internal static void MarkSeen()
    {
        using var key = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(Settings);
        key.SetValue("HasSeenUsageGuide", 1);
    }
}
