using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Automation;
using System.Windows.Interop;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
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
        using var instance = new Mutex(true, args.Length == 0 ? "Local\\NaiwaPreview" : "Local\\NaiwaTrashDeleter", out bool first);
        if (!first) { if (smoke) Environment.ExitCode = 2; return; }
        var app = new Application();
        if (smoke) Environment.ExitCode = 1;
        app.Run(new Scene(args, smoke));
    }
}

internal sealed class Scene : Window
{
    private const double Sprite = 250, Stop = 295, Feet = 282, Target = 465, TargetY = 159, BinX = 508, BinY = 270;
    private readonly Image frame = new() { Width = Sprite, Height = Sprite };
    private readonly Image targetIcon = new() { Width = 40, Height = 40, Opacity = 0 };
    private readonly bool liveTarget;
    private readonly bool animateTarget;
    private double targetClearance;
    private double direction = 1;
    private double TargetX => direction > 0 ? Target : 544 - Target;
    private double FrogStop => direction > 0 ? Stop : 544 - Stop;
    private readonly Image prop = new() { Opacity = 0, Stretch = Stretch.Fill };
    private readonly TextBlock bin = new() { Text = "🗑", FontSize = 27, Opacity = 0 };
    private readonly System.Windows.Shapes.Ellipse shadow = new()
    {
        Fill = Brushes.Black, Opacity = 0, IsHitTestVisible = false
    };
    private readonly TextBlock status = new() { Text = "确定是这个吗？" };
    private readonly Border card;
    private readonly Button confirm = new() { Content = "确定", IsEnabled = false, Padding = new(20, 4, 20, 4) };
    private EventHandler? renderTick;
    private readonly Dictionary<string, MediaPlayer> sounds = new();
    private static readonly Dictionary<string, (int Frame, string Name)[]> Cues = new()
    {
        ["walk"] = [(5, "stepA"), (26, "stepB"), (48, "stepA"), (70, "stepB")],
        ["look"] = [(11, "stepB")],
        ["laugh"] = [(0, "laugh")],
        ["eat"] = [(41, "gulp"), (69, "burp")],
        ["squat"] = [(29, "strain"), (41, "release"), (50, "pop")],
        ["depart"] = [(5, "stepA"), (26, "stepB"), (48, "stepA"), (70, "stepB"), (76, "bin")]
    };
    private readonly Dictionary<string, FileIdentity> selection = new(StringComparer.OrdinalIgnoreCase);
    private readonly string assets = Path.Combine(AppContext.BaseDirectory, "Assets");

    internal Scene(string[] paths, bool smoke)
    {
        bool preview = paths.Length == 0;
        ExplorerTarget.Anchor? anchor = paths.Length == 1 ? ExplorerTarget.Find(paths[0]) : null;
        liveTarget = !preview;
        animateTarget = preview || anchor.HasValue;
        targetIcon.Source = ExplorerTarget.Icon(paths.FirstOrDefault());
        if (preview) targetIcon.Opacity = 1;
        Title = "奶蛙删除器";
        Width = 576;
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        ResizeMode = ResizeMode.NoResize;
        SizeToContent = SizeToContent.Height;
        WindowStartupLocation = anchor.HasValue ? WindowStartupLocation.Manual : WindowStartupLocation.CenterScreen;
        var layout = new StackPanel { Margin = new(16) };
        if (paths.Length == 0 && !smoke)
        {
            var help = new Button { Content = "使用说明", HorizontalAlignment = HorizontalAlignment.Right };
            StyleButton(help, false);
            help.Click += (_, _) => UsageGuide.Show(this);
            layout.Children.Add(help);
            ContentRendered += (_, _) =>
            {
                if (!UsageGuide.HasSeen) UsageGuide.Show(this);
            };
        }
        Content = layout;
        var stage = new Canvas { Width = 544, Height = 310 };
        stage.Children.Add(bin);
        stage.Children.Add(targetIcon);
        stage.Children.Add(shadow);
        stage.Children.Add(prop);
        stage.Children.Add(frame);
        Canvas.SetLeft(bin, BinX - 14);
        Canvas.SetTop(bin, BinY - 16);
        layout.Children.Add(stage);
        prop.Source = new BitmapImage(new Uri(Path.Combine(assets, "frames", "poop", "000.png")));
        var choices = new StackPanel();
        card = new Border
        {
            MinWidth = 268, CornerRadius = new(22), Padding = new(17, 14, 17, 14),
            Background = new SolidColorBrush(Color.FromRgb(255, 247, 225)),
            BorderBrush = new SolidColorBrush(Color.FromRgb(229, 201, 133)),
            BorderThickness = new(1), HorizontalAlignment = HorizontalAlignment.Center,
            Child = choices, Visibility = Visibility.Hidden
        };
        layout.Children.Add(card);
        status.FontSize = 18;
        status.FontWeight = FontWeights.SemiBold;
        status.TextAlignment = TextAlignment.Center;
        status.Foreground = new SolidColorBrush(Color.FromRgb(52, 40, 25));
        choices.Children.Add(status);
        if (paths.Length > 1) choices.Children.Add(new TextBox
        {
            Text = string.Join(Environment.NewLine, paths),
            IsReadOnly = true, TextWrapping = TextWrapping.Wrap, MaxHeight = 90,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto
        });
        var actions = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
        var cancel = new Button { Content = "取消", IsCancel = true, Padding = new(20, 4, 20, 4) };
        actions.Children.Add(cancel);
        actions.Children.Add(confirm);
        actions.Margin = new(0, 13, 0, 0);
        choices.Children.Add(actions);
        StyleButton(cancel, false);
        StyleButton(confirm, true);
        targetIcon.ToolTip = paths.Length == 1 ? paths[0] : null;
        cancel.Click += (_, _) => Close();
        PreviewKeyDown += (_, e) => { if (e.Key == Key.Escape) { e.Handled = true; Close(); } };
        confirm.Click += (_, _) => Execute();
        if (smoke) Closed += (_, _) => Environment.ExitCode = previewCompleted ? 0 : 1;
        Closed += (_, _) => { StopPlayback(); foreach (var sound in sounds.Values) sound.Close(); };
        SourceInitialized += (_, _) =>
        {
            if (anchor is not { } target) return;
            var transform = PresentationSource.FromVisual(this).CompositionTarget.TransformFromDevice;
            Point screen = transform.Transform(target.Icon);
            Rect bounds = new(transform.Transform(target.Bounds.TopLeft), transform.Transform(target.Bounds.BottomRight));
            direction = screen.X < SystemParameters.WorkArea.Left + Target + 16 ? -1 : 1;
            double protectedWidth = direction > 0 ? screen.X - bounds.Left : bounds.Right - screen.X;
            targetClearance = Math.Max(0, protectedWidth + 16 - (Target - Stop - Sprite / 2));
            Left = screen.X - (16 + TargetX);
            Top = screen.Y - (16 + TargetY);
        };
        Loaded += (_, _) =>
        {
            cancel.Focus();
            try
            {
                foreach (string path in paths) selection.TryAdd(path, FileIdentity.Read(path));
                if (animateTarget)
                    Play([("walk", 87), ("look", 36), ("laugh", 88), ("point", 79)], ShowConfirmation);
                else
                    ShowConfirmation();

                void ShowConfirmation()
                {
                    card.Visibility = Visibility.Visible;
                    cancel.Focus();
                    confirm.IsEnabled = true;
                    if (smoke) Execute();
                }
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
            {
                status.Text = "所选项目无法访问或不在本机";
                card.Visibility = Visibility.Visible;
            }
        };
    }

    private static void StyleButton(Button button, bool primary)
    {
        button.Width = 103;
        button.Height = 34;
        button.Margin = new(4, 0, 4, 0);
        button.FontSize = 15;
        button.FontWeight = FontWeights.SemiBold;
        button.Background = new SolidColorBrush(primary ? Color.FromRgb(255, 203, 97) : Color.FromRgb(242, 229, 197));
        button.BorderBrush = new SolidColorBrush(primary ? Color.FromRgb(221, 158, 48) : Color.FromRgb(233, 217, 181));
        button.Template = (ControlTemplate)System.Windows.Markup.XamlReader.Parse("""
            <ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
                             xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Button">
              <Border x:Name="surface" CornerRadius="12" Background="{TemplateBinding Background}"
                      BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1">
                <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
              <ControlTemplate.Triggers>
                <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="surface" Property="Opacity" Value=".82"/></Trigger>
                <Trigger Property="IsPressed" Value="True"><Setter TargetName="surface" Property="Opacity" Value=".67"/></Trigger>
                <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="surface" Property="BorderThickness" Value="2"/></Trigger>
                <Trigger Property="IsEnabled" Value="False"><Setter TargetName="surface" Property="Opacity" Value=".5"/></Trigger>
              </ControlTemplate.Triggers>
            </ControlTemplate>
            """);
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
        card.Visibility = Visibility.Hidden;
        Play([("eat", 97), ("squat", 98), ("depart", 87)], () =>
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
        renderTick = Tick;
        CompositionTarget.Rendering += renderTick;
        Tick(null, EventArgs.Empty);

        void Tick(object? sender, EventArgs args)
        {
            double elapsedFrames = watch.Elapsed.TotalSeconds * 30;
            int index = (int)elapsedFrames;
            double fraction = elapsedFrames - index;
            foreach (var clip in clips)
            {
                if (index >= clip.Count) { index -= clip.Count; continue; }
                double time = (index + fraction) / 30;
                UpdateProps(clip.Name, time);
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
                var (folder, number) = clip.Name switch
                {
                    "walk" => ("walk", (1 + index * 80 / 87) % 40),
                    "depart" when index < 12 => ("leaveStart", index),
                    "depart" => ("depart", (index - 12) % 40),
                    _ => (clip.Name, index)
                };
                var bitmap = new BitmapImage();
                bitmap.BeginInit();
                bitmap.UriSource = new Uri(Path.Combine(assets, "frames", folder, $"{number:000}.png"));
                bitmap.DecodePixelWidth = 384;
                bitmap.CacheOption = BitmapCacheOption.OnLoad;
                bitmap.EndInit();
                frame.Source = bitmap;
                previousClip = clip.Name;
                previousIndex = index;
                return;
            }
            StopPlayback();
            done();
        }
    }
    private void StopPlayback()
    {
        if (renderTick is null) return;
        CompositionTarget.Rendering -= renderTick;
        renderTick = null;
    }

    private static double Unit(double value) => Math.Clamp(value, 0, 1);
    private static double Smooth(double value) => value * value * (3 - 2 * value);
    private static void Place(FrameworkElement item, double x, double y)
    {
        Canvas.SetLeft(item, x);
        Canvas.SetTop(item, y);
    }

    private void UpdateProps(string clip, double time)
    {
        double travel = Unit((time - 7.0 / 30) / (2.9 - 7.0 / 30));
        double ramp = Unit(travel / 0.09);
        double approach = Unit(time / (1.2 * 0.62));
        double x = clip switch
        {
            "walk" => 135 + 143 * Unit(time / 2.9),
            "look" => Stop - 17 * (1 - approach) * (1 - approach),
            "depart" => Stop - 160 * travel * ramp * (2 - ramp),
            _ => Stop
        };
        frame.RenderTransformOrigin = new Point(0.5, 0.5);
        frame.RenderTransform = direction > 0 ? Transform.Identity : new ScaleTransform(-1, 1);
        Place(frame, (direction > 0 ? x : 544 - x) - direction * targetClearance - Sprite / 2, Feet - Sprite * 0.915);
        frame.Opacity = clip == "depart" ? Unit((2.9 - time) / 0.55)
            : liveTarget && !animateTarget && clip is "walk" or "look" or "laugh" or "point" ? 0 : 1;
        double flight = Unit((time - 0.24) / (41.0 / 30 - 0.24));
        double p = clip == "eat" ? flight * (0.18 + flight * (2.64 - 1.82 * flight)) : 0;
        targetIcon.Opacity = clip switch
        {
            "eat" when animateTarget => Unit((time - 0.24) / 0.065) * (1 - Unit((p - 0.77) / 0.23)),
            "eat" or "squat" or "depart" => 0,
            _ => liveTarget ? 0 : 1
        };
        double iconScale = 1 - 0.94 * p;
        targetIcon.RenderTransformOrigin = new Point(0.5, 0.5);
        targetIcon.RenderTransform = new ScaleTransform(iconScale, iconScale);
        Place(targetIcon, TargetX + (FrogStop + direction * (Sprite * 0.153 - targetClearance) - TargetX) * p - 20,
            TargetY + (Feet - Sprite * 0.53 - TargetY) * p - Math.Sin(p * Math.PI) * Sprite * 0.073 - 20);

        bool departing = clip == "depart";
        double toBin = departing ? Smooth(Unit((time - 26.0 / 30) / (2.52 - 26.0 / 30))) : 0;
        bool visible = (departing || clip == "squat" && time >= 41.0 / 30) && toBin < 1;
        bin.Opacity = departing ? 1 : 0;
        prop.Opacity = visible ? 1 : 0;
        shadow.Opacity = 0;
        if (!visible) return;
        double drop = Unit((time * 30 - 41) / 9);
        double landed = time - 50.0 / 30;
        double compression = departing ? 0 : 0.18 * Unit(landed / 0.045) * (1 - Smooth(Unit((landed - 0.045) / 0.16)));
        double size = Sprite * 0.40 * (1 - 0.75 * toBin * toBin * toBin);
        double spawnX = FrogStop - direction * (Sprite * 0.031901 + targetClearance), spawnY = Feet - Sprite * 0.010052;
        double px = spawnX + (BinX - spawnX) * toBin, py = spawnY + (BinY - spawnY) * toBin;
        prop.Width = size * (1 + 0.34 * compression);
        prop.Height = size * (1 - compression);
        Place(prop, px - prop.Width / 2, py - prop.Height * 0.885 - (departing ? 0 : Sprite * 0.20 * (1 - drop * drop)));
        shadow.Width = size * 0.52;
        shadow.Height = size * 0.069;
        shadow.Opacity = departing ? 0.26 * (1 - toBin) : 0.12 + 0.16 * drop;
        Place(shadow, px - shadow.Width / 2, py - size * 0.082);
    }

}

internal static class ExplorerTarget
{
    internal readonly record struct Anchor(Point Icon, Rect Bounds);

    internal static Anchor? Find(string path)
    {
        IntPtr foreground = GetForegroundWindow();
        var lookup = Task.Run(() => Find(foreground, path));
        return lookup.Wait(TimeSpan.FromMilliseconds(850)) ? lookup.Result : null;
    }

    private static Anchor? Find(IntPtr foreground, string path)
    {
        string name = Path.GetFileName(Path.TrimEndingDirectorySeparator(path));
        string displayName = Directory.Exists(path) ? name : Path.GetFileNameWithoutExtension(name);
        var selectedName = new AndCondition(
            new OrCondition(new PropertyCondition(AutomationElement.NameProperty, name),
                            new PropertyCondition(AutomationElement.NameProperty, displayName)),
            new OrCondition(new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.ListItem),
                            new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.DataItem)));

        if (foreground != IntPtr.Zero)
        {
            Anchor? match = FindInView(foreground, selectedName, desktop: false);
            if (match is not null) return match;
        }

        // The desktop icon view is hosted by either Progman or a top-level WorkerW.
        IntPtr list = DesktopList(FindWindowEx(IntPtr.Zero, IntPtr.Zero, "Progman", null));
        if (list != IntPtr.Zero)
        {
            Anchor? match = FindInView(list, selectedName, desktop: true);
            if (match is not null) return match;
        }
        IntPtr worker = IntPtr.Zero;
        while ((worker = FindWindowEx(IntPtr.Zero, worker, "WorkerW", null)) != IntPtr.Zero)
        {
            list = DesktopList(worker);
            if (list == IntPtr.Zero) continue;
            Anchor? match = FindInView(list, selectedName, desktop: true);
            if (match is not null) return match;
        }
        return null;
    }

    private static IntPtr DesktopList(IntPtr host)
    {
        if (host == IntPtr.Zero) return IntPtr.Zero;
        IntPtr view = FindWindowEx(host, IntPtr.Zero, "SHELLDLL_DefView", null);
        return view == IntPtr.Zero ? IntPtr.Zero : FindWindowEx(view, IntPtr.Zero, "SysListView32", null);
    }

    private static Anchor? FindInView(IntPtr handle, System.Windows.Automation.Condition condition, bool desktop)
    {
        try
        {
            var root = AutomationElement.FromHandle(handle);
            using var process = Process.GetProcessById(root.Current.ProcessId);
            if (!string.Equals(process.ProcessName, "explorer", StringComparison.OrdinalIgnoreCase)) return null;

            Anchor? match = null;
            foreach (AutomationElement candidate in root.FindAll(TreeScope.Descendants, condition))
            {
                if (!candidate.TryGetCurrentPattern(SelectionItemPattern.Pattern, out var pattern) ||
                    !((SelectionItemPattern)pattern).Current.IsSelected || candidate.Current.IsOffscreen) continue;
                Rect bounds = candidate.Current.BoundingRectangle;
                if (bounds.IsEmpty || bounds.Width < 8 || bounds.Height < 8 ||
                    !double.IsFinite(bounds.X) || !double.IsFinite(bounds.Y)) continue;

                bool row = !desktop && bounds.Width > bounds.Height * 3;
                var image = candidate.FindFirst(TreeScope.Children,
                    new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Image));
                Rect icon = image?.Current.BoundingRectangle ?? Rect.Empty;
                Point center = icon.IsEmpty
                    ? new Point(bounds.Left + (row ? 12 : bounds.Width / 2),
                                bounds.Top + bounds.Height * (row ? 0.5 : 0.42))
                    : new Point(icon.Left + icon.Width / 2, icon.Top + icon.Height / 2);
                // Details views report the entire row, while the name occupies its first column.
                if (row) bounds.Width = Math.Min(bounds.Width, 120);
                if (match is not null) return null;
                match = new Anchor(center, bounds);
            }
            return match;
        }
        catch (Exception error) when (error is ElementNotAvailableException or COMException
            or ArgumentException or InvalidOperationException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    internal static ImageSource? Icon(string? path)
    {
        const uint IconFlag = 0x100;
        const uint UseAttributes = 0x10;
        var result = SHGetFileInfo(path ?? "preview.txt", 0x80, out var info,
            (uint)Marshal.SizeOf<ShellFileInfo>(), IconFlag | (path is null ? UseAttributes : 0));
        if (result == IntPtr.Zero || info.Icon == IntPtr.Zero) return null;
        try
        {
            var bitmap = Imaging.CreateBitmapSourceFromHIcon(info.Icon, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
            bitmap.Freeze();
            return bitmap;
        }
        finally { DestroyIcon(info.Icon); }
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct ShellFileInfo
    {
        public IntPtr Icon;
        public int IconIndex;
        public uint Attributes;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string DisplayName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 80)] public string TypeName;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr SHGetFileInfo(string path, uint attributes, out ShellFileInfo info, uint size, uint flags);
    [DllImport("user32.dll")] private static extern bool DestroyIcon(IntPtr icon);
    [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string className, string? title);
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
