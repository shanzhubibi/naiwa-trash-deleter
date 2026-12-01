from pathlib import Path
import subprocess

from gi.repository import GObject, Nautilus


class NaiwaMenu(GObject.GObject, Nautilus.MenuProvider):
    def get_file_items(self, files):
        if not files or any(not item.get_location().is_native() for item in files):
            return []
        paths = [item.get_location().get_path() for item in files]
        item = Nautilus.MenuItem(name="Naiwa::Feed", label="喂给奶蛙……")
        item.connect("activate", self.activate, paths)
        return [item]

    def activate(self, _item, paths):
        pointer = Path.home() / ".config" / "naiwa-trash-deleter" / "launcher"
        try:
            launcher = Path(pointer.read_text().strip())
            subprocess.Popen(["/usr/bin/python3", str(launcher), "--", *paths], close_fds=True)
        except OSError:
            return
