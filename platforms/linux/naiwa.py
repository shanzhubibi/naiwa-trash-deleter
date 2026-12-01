#!/usr/bin/python3
import sys
import time
from pathlib import Path

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
from gi.repository import Gdk, Gio, GLib, Gtk

from file_identity import identity

CUES = {
    "walk": [(5, "stepA"), (26, "stepB")],
    "look": [(11, "stepB")],
    "laugh": [(0, "laugh")],
    "eat": [(41, "gulp"), (69, "burp")],
    "squat": [(29, "strain"), (41, "release"), (50, "pop")],
    "depart": [(4, "stepA"), (24, "stepB"), (39, "bin")],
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

    def do_open(self, files, _count, _hint):
        self.show([f.get_path() for f in files])

    def show(self, paths):
        if self.window:
            self.window.present()
            return
        window = self.window = Gtk.ApplicationWindow(application=self, title="奶蛙删除器")
        window.set_default_size(560, 430)
        layout = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        window.set_child(layout)
        picture = Gtk.Picture()
        picture.set_size_request(240, 240)
        picture.set_vexpand(True)
        stage = Gtk.Overlay(child=picture)
        token = Gtk.Image.new_from_icon_name("text-x-generic-symbolic")
        token.set_pixel_size(42)
        token.set_halign(Gtk.Align.END)
        token.set_valign(Gtk.Align.CENTER)
        token.set_margin_end(80)
        stage.add_overlay(token)
        prop = Gtk.Picture.new_for_filename(str(ASSETS / "frames" / "poop" / "000.png"))
        prop.set_size_request(55, 55)
        prop.set_halign(Gtk.Align.CENTER)
        prop.set_valign(Gtk.Align.END)
        prop.set_opacity(0)
        stage.add_overlay(prop)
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
                GLib.source_remove(timer)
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

        def play(clips, complete):
            nonlocal timer
            started = time.monotonic()
            previous = None
            fired = set()

            def tick():
                nonlocal timer, previous
                frame = int((time.monotonic() - started) * 30)
                for clip, count in clips:
                    if frame < count:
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
                            flight = max(0, min(1, (frame - 7) / 34)) if clip == "eat" else 0
                            token.set_opacity(0 if clip in ("squat", "leaveStart", "depart") else 1 - flight)
                            token.set_margin_end(int(80 + 160 * flight))
                            travel = max(0, min(1, (frame - 6) / 33)) if clip == "depart" else 0
                            prop.set_opacity(1 - travel if clip in ("leaveStart", "depart") else
                                             int(clip == "squat" and frame >= 41))
                            prop.set_margin_start(int(360 * travel))
                            prop.set_margin_bottom(int(42 * (1 - max(0, min(1, (frame - 41) / 9))))
                                                   if clip == "squat" else 0)
                            picture.set_filename(str(ASSETS / "frames" / clip / f"{frame:03}.png"))
                            previous = key
                        return GLib.SOURCE_CONTINUE
                    frame -= count
                timer = None
                complete()
                return GLib.SOURCE_REMOVE

            timer = GLib.timeout_add(16, tick)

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
                  ("leaveStart", 12), ("depart", 40)], complete_preview)

        confirm.connect("clicked", execute)
        window.present()
        play([("walk", 40), ("look", 36), ("laugh", 88), ("point", 79)],
             lambda: execute(None) if self.smoke else confirm.set_sensitive(True))


if __name__ == "__main__":
    smoke = sys.argv[1:] == ["--smoke-preview"]
    app = Naiwa(smoke)
    status = app.run(sys.argv[:1] if smoke else sys.argv)
    raise SystemExit(status or int(smoke and not app.preview_completed))
