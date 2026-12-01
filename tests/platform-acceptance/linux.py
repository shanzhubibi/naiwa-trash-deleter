"""Exercise the installed Nautilus provider and first-launch GTK guide."""
import importlib.util
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from types import SimpleNamespace
from unittest.mock import patch

config = TemporaryDirectory()
os.environ["XDG_CONFIG_HOME"] = config.name

from gi.repository import Gio, GLib

EXTENSION = Path("/usr/share/nautilus-python/extensions/naiwa_menu.py")
LAUNCHER = Path("/usr/share/naiwa-trash-deleter/platforms/linux/naiwa.py")
spec = importlib.util.spec_from_file_location("naiwa_menu", EXTENSION)
menu = importlib.util.module_from_spec(spec)
spec.loader.exec_module(menu)
provider = menu.NaiwaMenu()
target = "/tmp/naiwa example 文件夹"
local = SimpleNamespace(get_location=lambda: Gio.File.new_for_path(target))
remote = SimpleNamespace(get_location=lambda: Gio.File.new_for_uri("smb://example.invalid/file"))
assert not provider.get_file_items([])
assert not provider.get_file_items([local, remote])
item, = provider.get_file_items([local])
assert item.props.label == "喂给奶蛙……"
with patch.object(menu.subprocess, "Popen") as launch:
    item.emit("activate")
    launch.assert_called_once_with(["/usr/bin/python3", str(LAUNCHER), "--", target],
                                   close_fds=True)

sys.path.insert(0, str(LAUNCHER.parent))
from naiwa import Gtk, Naiwa

def guide_windows():
    windows = Gtk.Window.get_toplevels()
    return [window for i in range(windows.get_n_items())
            if isinstance(window := windows.get_item(i), Gtk.MessageDialog) and window.get_visible()]

app = Naiwa()
assert app.register()
app.activate()
dialog, = guide_windows()
assert "喂给奶蛙" in dialog.get_property("secondary-text")
dialog.response(Gtk.ResponseType.OK)
assert (Path(GLib.get_user_config_dir()) / "naiwa-trash-deleter" / "usage-guide-seen").is_file()
app.window.close()
app.activate()
assert not guide_windows()
app.window.close()
