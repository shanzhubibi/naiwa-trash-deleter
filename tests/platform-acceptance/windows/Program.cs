using System.Runtime.InteropServices;
internal static class Test
{
    [STAThread]
    static void Main()
    {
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
}
