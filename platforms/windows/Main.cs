using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Microsoft.Win32.SafeHandles;


internal static class Program
{
    [STAThread]
    private static void Main(string[] args)
    {
        if (args is ["--install"] or ["--uninstall"])
        {
            try
            {
                LocalInstall.Run(args[0] == "--uninstall");
            }
            catch (Exception error)
            {
                MessageBox.Show(error.Message, "奶蛙删除器", MessageBoxButton.OK, MessageBoxImage.Error);
                Environment.ExitCode = 1;
            }
            return;
        }
        bool smoke = args is ["--smoke-preview"];
        if (smoke) args = [];
        using var instance = new Mutex(true, "Local\\NaiwaTrashDeleter", out bool first);
        if (!first) { if (smoke) Environment.ExitCode = 2; return; }
        var app = new Application();
        if (smoke) Environment.ExitCode = 1;
        app.Run(new Scene(args, smoke));
    }
}

internal sealed class Scene : Window
{
    private readonly Image frame = new() { Height = 280 };
    private readonly TextBlock targetIcon = new()
    {
        Text = "📄", FontSize = 36, HorizontalAlignment = HorizontalAlignment.Right,
        VerticalAlignment = VerticalAlignment.Center, Margin = new(0, 0, 75, 32)
    };
    private readonly Image prop = new()
    {
        Width = 56, Height = 56, HorizontalAlignment = HorizontalAlignment.Center,
        VerticalAlignment = VerticalAlignment.Bottom, Opacity = 0
    };
    private readonly TextBlock status = new() { Text = "确定是这个吗？" };
    private readonly Button confirm = new() { Content = "确定", IsEnabled = false, Padding = new(20, 4, 20, 4) };
    private readonly DispatcherTimer timer = new() { Interval = TimeSpan.FromMilliseconds(16) };
    private readonly Dictionary<string, MediaPlayer> sounds = new();
    private static readonly Dictionary<string, (int Frame, string Name)[]> Cues = new()
    {
        ["walk"] = [(5, "stepA"), (26, "stepB")],
        ["look"] = [(11, "stepB")],
        ["laugh"] = [(0, "laugh")],
        ["eat"] = [(41, "gulp"), (69, "burp")],
        ["squat"] = [(29, "strain"), (41, "release"), (50, "pop")],
        ["depart"] = [(4, "stepA"), (24, "stepB"), (39, "bin")]
    };
    private readonly Dictionary<string, FileIdentity> selection = new(StringComparer.OrdinalIgnoreCase);
    private readonly string assets = Path.Combine(AppContext.BaseDirectory, "Assets");

    internal Scene(string[] paths, bool smoke)
    {
        Title = "奶蛙删除器";
        Width = 570;
        SizeToContent = SizeToContent.Height;
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        var layout = new StackPanel { Margin = new(16) };
        Content = layout;
        var stage = new Grid();
        stage.Children.Add(frame);
        stage.Children.Add(targetIcon);
        stage.Children.Add(prop);
        layout.Children.Add(stage);
        prop.Source = new BitmapImage(new Uri(Path.Combine(assets, "frames", "poop", "000.png")));
        layout.Children.Add(status);
        layout.Children.Add(new TextBox
        {
            Text = paths.Length == 0 ? "动画预览.pdf" : string.Join(Environment.NewLine, paths),
            IsReadOnly = true, TextWrapping = TextWrapping.Wrap, MaxHeight = 90,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto
        });
        var actions = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
        var cancel = new Button { Content = "取消", IsCancel = true, Padding = new(20, 4, 20, 4) };
        actions.Children.Add(cancel);
        actions.Children.Add(confirm);
        layout.Children.Add(actions);
        cancel.Click += (_, _) => Close();
        PreviewKeyDown += (_, e) => { if (e.Key == Key.Escape) Close(); };
        confirm.Click += (_, _) => Execute();
        if (smoke) Closed += (_, _) => Environment.ExitCode = previewCompleted ? 0 : 1;
        Closed += (_, _) => { timer.Stop(); foreach (var sound in sounds.Values) sound.Close(); };
        Loaded += (_, _) =>
        {
            cancel.Focus();
            try
            {
                foreach (string path in paths) selection.TryAdd(path, FileIdentity.Read(path));
                Play([("walk", 40), ("look", 36), ("laugh", 88), ("point", 79)],
                     () =>
                     {
                         confirm.IsEnabled = true;
                         if (smoke) Execute();
                     });
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
            {
                status.Text = "所选项目无法访问或不在本机";
            }
        };
    }

    private bool previewCompleted;

    private void Execute()
    {
        confirm.IsEnabled = false;
        try
        {
            if (selection.Any(entry => FileIdentity.Read(entry.Key) != entry.Value))
                throw new IOException();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
        {
            status.Text = "所选项目已移动或变更";
            return;
        }

        int moved = 0;
        foreach (var entry in selection)
        {
            try
            {
                RecycleBin.Move(entry.Key);
                moved++;
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or OperationCanceledException or COMException) { }
        }
        if (moved != selection.Count)
        {
            status.Text = $"已移入回收站 {moved} 项，{selection.Count - moved} 项失败";
            return;
        }
        status.Text = selection.Count == 0 ? "动画预览" : "已移入回收站";
        Play([("eat", 97), ("squat", 98), ("leaveStart", 12), ("depart", 40)], () =>
        {
            previewCompleted = selection.Count == 0 && frame.Source is not null;
            Close();
        });
    }

    private void Play((string Name, int Count)[] clips, Action done)
    {
        var watch = Stopwatch.StartNew();
        string? previousClip = null;
        int previousIndex = -1;
        var fired = new HashSet<(string, int)>();
        timer.Tick += Tick;
        timer.Start();

        void Tick(object? sender, EventArgs args)
        {
            int index = (int)(watch.Elapsed.TotalSeconds * 30);
            foreach (var clip in clips)
            {
                if (index >= clip.Count) { index -= clip.Count; continue; }
                if (clip.Name == previousClip && index == previousIndex) return;
                if (Cues.TryGetValue(clip.Name, out var cues))
                {
                    foreach (var cue in cues)
                    {
                        if (index < cue.Frame || !fired.Add((clip.Name, cue.Frame))) continue;
                        if (!sounds.TryGetValue(cue.Name, out var sound))
                        {
                            sound = new MediaPlayer();
                            sound.Open(new Uri(Path.Combine(assets, "audio", cue.Name + ".wav")));
                            sounds.Add(cue.Name, sound);
                        }
                        sound.Position = TimeSpan.Zero;
                        sound.Play();
                    }
                }
                UpdateProps(clip.Name, index);
                frame.Source = new BitmapImage(new Uri(Path.Combine(assets, "frames", clip.Name, $"{index:000}.png")));
                previousClip = clip.Name;
                previousIndex = index;
                return;
            }
            timer.Stop();
            timer.Tick -= Tick;
            done();
        }
    }
    private void UpdateProps(string clip, int frameNumber)
    {
        bool eating = clip == "eat";
        double flight = eating ? Math.Clamp((frameNumber - 7) / 34.0, 0, 1) : 0;
        targetIcon.Opacity = clip is "squat" or "leaveStart" or "depart" ? 0 : 1 - flight;
        targetIcon.RenderTransform = new TranslateTransform(-165 * flight, -55 * flight);
        bool departing = clip is "leaveStart" or "depart";
        double travel = clip == "depart" ? Math.Clamp((frameNumber - 6) / 33.0, 0, 1) : 0;
        prop.Opacity = departing ? 1 - travel : clip == "squat" && frameNumber >= 41 ? 1 : 0;
        double drop = clip == "squat" ? -42 * (1 - Math.Clamp((frameNumber - 41) / 9.0, 0, 1)) : 0;
        prop.RenderTransform = new TranslateTransform(200 * travel, drop);
    }

}

internal readonly record struct FileIdentity(uint Volume, ulong Index, ulong Created, uint Attributes)
{
    internal static FileIdentity Read(string path)
    {
        if (!Path.IsPathFullyQualified(path) || Path.GetFullPath(path) != path || path.Length <= 3 ||
            path[1] != ':' || new DriveInfo(path[..3]).DriveType != DriveType.Fixed)
            throw new IOException("Invalid local path");
        using var handle = CreateFile(path, 0, 7, IntPtr.Zero, 3, 0x02200000, IntPtr.Zero);
        if (handle.IsInvalid || !GetFileInformationByHandle(handle, out var info) ||
            (info.Attributes & (uint)FileAttributes.ReparsePoint) != 0)
            throw new IOException("Unable to identify the selected item");
        return new(info.Volume, ((ulong)info.IndexHigh << 32) | info.IndexLow,
            ((ulong)info.CreationHigh << 32) | info.CreationLow, info.Attributes);
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct FileInfo
    {
        internal uint Attributes, CreationLow, CreationHigh, AccessLow, AccessHigh, WriteLow, WriteHigh,
            Volume, SizeHigh, SizeLow, Links, IndexHigh, IndexLow;
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern SafeFileHandle CreateFile(string path, uint access, uint share, IntPtr attributes,
        uint disposition, uint flags, IntPtr template);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetFileInformationByHandle(SafeFileHandle file, out FileInfo info);
}
