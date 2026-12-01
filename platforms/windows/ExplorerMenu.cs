using Microsoft.Win32;
using System.Runtime.InteropServices;

internal static class ExplorerMenu
{
    private static readonly string[] Paths = [@"*\shell\NaiwaTrashDeleter", @"Directory\shell\NaiwaTrashDeleter"];

    internal static void CheckOwnership(RegistryKey classes, string command)
    {
        foreach (string path in Paths)
        {
            using var entry = classes.OpenSubKey(path);
            using var existing = entry?.OpenSubKey("command");
            if (entry is not null && (string?)existing?.GetValue(null) != command)
                throw new InvalidOperationException("已有同名右键入口，无法确认归属。");
        }
    }

    internal static void Apply(RegistryKey classes, string command, bool uninstall)
    {
        CheckOwnership(classes, command);
        foreach (string path in Paths)
        {
            if (uninstall)
            {
                classes.DeleteSubKeyTree(path, throwOnMissingSubKey: false);
                continue;
            }
            using var entry = classes.CreateSubKey(path);
            entry.SetValue(null, "喂给奶蛙……");
            entry.SetValue("Position", "Top");
            entry.SetValue("MultiSelectModel", "Single");
            using var child = entry.CreateSubKey("command");
            child.SetValue(null, command);
        }
        SHChangeNotify(0x08000000, 0, IntPtr.Zero, IntPtr.Zero);
    }

    [DllImport("shell32.dll")]
    private static extern void SHChangeNotify(uint eventId, uint flags, IntPtr item1, IntPtr item2);
}
