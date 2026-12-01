#!/usr/bin/python3
import math
import sys
import time
from pathlib import Path

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
from gi.repository import Gdk, Gio, GLib, Gtk

from file_identity import identity

CUES = {
    "walk": [(5, "stepA"), (26, "stepB"), (48, "stepA"), (70, "stepB")],
    "look": [(11, "stepB")],
    "laugh": [(0, "laugh")],
    "eat": [(41, "gulp"), (69, "burp")],
    "squat": [(29, "strain"), (41, "release"), (50, "pop")],
    "depart": [(5, "stepA"), (26, "stepB"), (48, "stepA"), (70, "stepB"), (76, "bin")],
}

ASSETS = Path(__file__).resolve().parents[2] / "Assets"


class Naiwa(Gtk.Application):
    def __init__(self, smoke=False):
        super().__init__(application_id="io.github.naiwa.TrashDeleter",
                         flags=Gio.ApplicationFlags.HANDLES_OPEN)
        self.window = None
        self.smoke = smoke
        self.preview_completed = False

    def do_activate(self):
        self.show([])

    def show_usage_guide(self, window, on_dismiss=None):
        dialog = Gtk.MessageDialog(
            transient_for=window, modal=True, buttons=Gtk.ButtonsType.OK,
            text="怎么喂给奶蛙？",
            secondary_text=(
                "在 GNOME 的「文件」中右键文件或文件夹，选择「喂给奶蛙……」。\n"
                "如果刚安装，请重启「文件」后再试。系统自带的删除照常工作。"
            ),
        )

        def dismiss(*_):
            try:
                marker = Path(GLib.get_user_config_dir()) / "naiwa-trash-deleter" / "usage-guide-seen"
                marker.parent.mkdir(parents=True, exist_ok=True)
                marker.touch()
            except OSError as error:
                print(f"Could not save the usage guide preference: {error}", file=sys.stderr)
            dialog.destroy()
            if on_dismiss is not None:
                on_dismiss()

        dialog.connect("response", dismiss)
        dialog.present()

    def do_open(self, files, _count, _hint):
        self.show([f.get_path() for f in files])

    def show(self, paths):
        if self.window:
            self.window.present()
            return
        window = self.window = Gtk.ApplicationWindow(application=self, title="奶蛙删除器")
        window.set_default_size(560, 430)
        if not paths and not self.smoke:
            header = Gtk.HeaderBar()
            help_button = Gtk.Button(label="使用说明")
            help_button.connect("clicked", lambda *_: self.show_usage_guide(window))
            header.pack_end(help_button)
            window.set_titlebar(header)
        layout = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        window.set_child(layout)
        sprite, stop, feet = 250, 295, 282
        target_x, target_y, bin_x, bin_y = 445, 159, 508, 270
        stage = Gtk.Fixed()
        stage.set_size_request(544, 310)
        stage.set_halign(Gtk.Align.CENTER)
        picture = Gtk.Picture()
        picture.set_can_shrink(True)
        picture.set_size_request(sprite, sprite)
        token = Gtk.Image.new_from_icon_name("text-x-generic-symbolic")
        prop = Gtk.Picture.new_for_filename(str(ASSETS / "frames" / "poop" / "000.png"))
        prop.set_can_shrink(True)
        prop.set_content_fit(Gtk.ContentFit.FILL)
        prop.set_size_request(100, 100)
        bin_icon = Gtk.Image.new_from_icon_name("user-trash-symbolic")
        bin_icon.set_pixel_size(28)
        stage.put(bin_icon, bin_x - 14, bin_y - 14)
        stage.put(token, target_x - 20, target_y - 20)
        stage.put(prop, 0, 0)
        stage.put(picture, 0, 0)
        prop.set_opacity(0)
        bin_icon.set_opacity(0)
        layout.append(stage)
        label = Gtk.Label(label="确定是这个吗？" if paths else "动画预览")
        layout.append(label)
        details = Gtk.TextView(editable=False, cursor_visible=False)
        details.get_buffer().set_text("\n".join(repr(p) for p in paths) or "动画预览.pdf")
        scroll = Gtk.ScrolledWindow(min_content_height=65, child=details)
        layout.append(scroll)
        controls = Gtk.Box(spacing=12, halign=Gtk.Align.CENTER)
        layout.append(controls)
        cancel = Gtk.Button(label="取消")
        confirm = Gtk.Button(label="确定")
        controls.append(cancel)
        controls.append(confirm)
        confirm.set_sensitive(False)
        players = {}
        timer = None

        def close(*_):
            nonlocal timer
            if timer is not None:
                stage.remove_tick_callback(timer)
                timer = None
            for player in players.values():
                player.pause()
            self.window = None
            return False

        window.connect("close-request", close)
        cancel.connect("clicked", lambda _: window.close())
        keys = Gtk.EventControllerKey()
        keys.connect("key-pressed", lambda _c, key, *_: (window.close() or True) if key == Gdk.KEY_Escape else False)
        window.add_controller(keys)

        def unit(value):
            return max(0.0, min(1.0, value))

        def smooth(value):
            return value * value * (3 - 2 * value)

        def compose(clip, elapsed):
            departing = clip == "depart"
            travel = unit((elapsed - 7 / 30) / (2.9 - 7 / 30))
            ramp = unit(travel / 0.09)
            x = stop
            if clip == "walk":
                x = 135 + 143 * unit(elapsed / 2.9)
            elif clip == "look":
                x = stop - 17 * (1 - unit(elapsed / (1.2 * 0.62))) ** 2
            elif departing:
                x -= 160 * travel * ramp * (2 - ramp)
            stage.move(picture, x - sprite / 2, feet - sprite * 0.915)
            picture.set_opacity(unit((2.9 - elapsed) / 0.55) if departing else 1)

            flight = unit((elapsed - 0.24) / (41 / 30 - 0.24))
            p = flight * (0.18 + flight * (2.64 - 1.82 * flight)) if clip == "eat" else 0
            opacity = 1
            if clip == "eat":
                opacity = unit((elapsed - 0.24) / 0.065) * (1 - unit((p - 0.77) / 0.23))
            elif departing or clip == "squat":
                opacity = 0
            side = round(40 * (1 - 0.94 * p))
            token.set_pixel_size(side)
            token.set_opacity(opacity)
            stage.move(token, target_x + (stop + sprite * 0.153 - target_x) * p - side / 2,
                       target_y + (feet - sprite * 0.53 - target_y) * p
                       - math.sin(p * math.pi) * sprite * 0.073 - side / 2)

            to_bin = smooth(unit((elapsed - 26 / 30) / (2.52 - 26 / 30))) if departing else 0
            visible = (departing or (clip == "squat" and elapsed >= 41 / 30)) and to_bin < 1
            bin_icon.set_opacity(1 if departing else 0)
            prop.set_opacity(1 if visible else 0)
            if visible:
                drop = unit((elapsed * 30 - 41) / 9)
                landed = elapsed - 50 / 30
                compression = 0 if departing else 0.18 * unit(landed / 0.045) * (1 - smooth(unit((landed - 0.045) / 0.16)))
                size = sprite * 0.40 * (1 - 0.75 * to_bin ** 3)
                width, height = size * (1 + 0.34 * compression), size * (1 - compression)
                spawn_x, spawn_y = stop - sprite * 0.031901, feet - sprite * 0.010052
                prop.set_size_request(round(width), round(height))
                stage.move(prop, spawn_x + (bin_x - spawn_x) * to_bin - width / 2,
                           spawn_y + (bin_y - spawn_y) * to_bin - height * 0.885
                           - (0 if departing else sprite * 0.20 * (1 - drop * drop)))

        def play(clips, complete):
            nonlocal timer
            started = time.monotonic()
            previous = None
            fired = set()

            def tick(_widget, _frame_clock):
                nonlocal timer, previous
                elapsed = (time.monotonic() - started) * 30
                frame = int(elapsed)
                fraction = elapsed - frame
                for clip, count in clips:
                    if frame < count:
                        compose(clip, (frame + fraction) / 30)
                        key = (clip, frame)
                        if key != previous:
                            for cue_frame, cue in CUES.get(clip, ()):
                                cue_key = (clip, cue_frame)
                                if frame >= cue_frame and cue_key not in fired:
                                    fired.add(cue_key)
                                    if cue not in players:
                                        players[cue] = Gtk.MediaFile.new_for_filename(str(ASSETS / "audio" / (cue + ".wav")))
                                    player = players[cue]
                                    player.seek(0)
                                    player.play()
                            if clip == "walk":
                                folder, number = "walk", (1 + frame * 80 // 87) % 40
                            elif clip == "depart":
                                folder, number = ("leaveStart", frame) if frame < 12 else ("depart", (frame - 12) % 40)
                            else:
                                folder, number = clip, frame
                            picture.set_filename(str(ASSETS / "frames" / folder / f"{number:03}.png"))
                            previous = key
                        return GLib.SOURCE_CONTINUE
                    frame -= count
                timer = None
                complete()
                return GLib.SOURCE_REMOVE

            timer = stage.add_tick_callback(tick)

        try:
            snapshot = {path: identity(path) for path in paths}
        except (OSError, ValueError, TypeError):
            label.set_text("所选项目无法访问或不在本机")
            window.present()
            return

        def complete_preview():
            self.preview_completed = not snapshot and picture.get_paintable() is not None
            window.close()

        def execute(_):
            confirm.set_sensitive(False)
            try:
                if any(identity(p) != initial for p, initial in snapshot.items()):
                    raise ValueError()
            except (OSError, ValueError):
                label.set_text("所选项目已移动或变更")
                return
            moved = 0
            for p in snapshot:
                try:
                    if Gio.File.new_for_path(p).trash(None):
                        moved += 1
                except GLib.Error:
                    pass
            if moved != len(snapshot):
                label.set_text(f"已移入废纸篓 {moved} 项，{len(snapshot) - moved} 项失败")
                return
            label.set_text("已移入废纸篓" if snapshot else "动画预览")
            play([("eat", 97), ("squat", 98),
                  ("depart", 87)], complete_preview)

        confirm.connect("clicked", execute)
        window.present()
        marker = Path(GLib.get_user_config_dir()) / "naiwa-trash-deleter" / "usage-guide-seen"
        def start_preview():
            play([("walk", 87), ("look", 36), ("laugh", 88), ("point", 79)],
                 lambda: execute(None) if self.smoke else confirm.set_sensitive(True))

        if not paths and not self.smoke and not marker.is_file():
            self.show_usage_guide(window, on_dismiss=start_preview)
        else:
            start_preview()


if __name__ == "__main__":
    smoke = sys.argv[1:] == ["--smoke-preview"]
    app = Naiwa(smoke)
    status = app.run(sys.argv[:1] if smoke else sys.argv)
    raise SystemExit(status or int(smoke and not app.preview_completed))
