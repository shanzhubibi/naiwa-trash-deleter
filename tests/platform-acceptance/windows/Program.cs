using System.IO;
using System.Runtime.InteropServices;
internal static class Test
{
    [STAThread]
    static void Main()
    {
        CheckInstaller();
        string name = "Naiwa-acceptance-" + Guid.NewGuid().ToString("N") + ".txt";
        string path = Path.Combine(Path.GetTempPath(), name);
        File.WriteAllText(path, name);
        RecycleBin.Move(path);
        if (File.Exists(path)) throw new IOException("The fixture remains at its original path.");
        dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application")!)!;
        dynamic trash = shell.NameSpace(10);
        foreach (dynamic item in trash.Items())
        {
            if (!((string)item.Name).StartsWith(Path.GetFileNameWithoutExtension(name), StringComparison.Ordinal)) continue;
            Console.WriteLine("Windows Shell Recycle Bin contains the unique test fixture.");
            item.InvokeVerb("undelete");
            for (int i = 0; i < 75 && !File.Exists(path); i++) Thread.Sleep(200);
            if (File.ReadAllText(path) != name) throw new IOException("Restored fixture failed integrity verification.");
            File.Delete(path);
            Console.WriteLine("Windows Shell restored the fixture with matching contents.");
            return;
        }
        throw new IOException("The fixture was not found in the Windows Shell Recycle Bin.");
    }
    private static void CheckInstaller()
    {
        string root = Directory.CreateTempSubdirectory("Naiwa-install-").FullName;
        try
        {
            string source = Path.Combine(root, "source");
            string install = Path.Combine(root, "target");
            string link = Path.Combine(root, "喂给奶蛙.lnk");
            Directory.CreateDirectory(source);
            string file = Path.Combine(source, "Naiwa.exe");
            File.WriteAllText(file, "fixture");
            LocalInstall.Apply(source, install, link, false);
            if (File.ReadAllText(Path.Combine(install, "Naiwa.exe")) != "fixture") throw new IOException("Install copy mismatch.");
            dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell")!)!;
            dynamic shortcut = shell.CreateShortcut(link);
            try
            {
                if (!File.Exists(link) || (string)shortcut.TargetPath != Path.Combine(install, "Naiwa.exe"))
                    throw new IOException("Shortcut target mismatch.");
            }
            finally { Marshal.ReleaseComObject(shortcut); Marshal.ReleaseComObject(shell); }
            LocalInstall.Apply(source, install, link, true);
            if (Directory.Exists(install) || File.Exists(link)) throw new IOException("Uninstall left files.");
            Console.WriteLine("Windows installer registration and uninstall passed with isolated paths.");
        }
        finally { Directory.Delete(root, recursive: true); }
    }

}
