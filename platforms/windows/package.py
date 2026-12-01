"""Archive a published Windows app with per-user install commands."""
import hashlib
from pathlib import Path
import sys
from zipfile import ZIP_DEFLATED, ZipFile


def package(publish, dist, version="1.36.6"):
    root = Path(__file__).resolve().parents[2]
    executable = publish / "Naiwa.exe"
    with executable.open("rb") as file:
        if file.read(2) != b"MZ":
            raise ValueError("Expected the published Windows executable")
    dist.mkdir(parents=True, exist_ok=True)
    output = dist / f"Naiwa-{version}-windows-x64.zip"
    with ZipFile(output, "w", compression=ZIP_DEFLATED) as archive:
        for path in sorted(publish.rglob("*")):
            if path.is_file():
                archive.write(path, "app/" + path.relative_to(publish).as_posix())
        archive.write(root / "LICENSE", "LICENSE")
        archive.writestr("Open Naiwa.cmd", r'@start "" "%LOCALAPPDATA%\Programs\NaiwaTrashDeleter\Naiwa.exe"' + "\r\n")
        for name, option in (("Install", "--install"), ("Uninstall", "--uninstall")):
            archive.writestr(name + ".cmd", f'@echo off\r\n"%~dp0app\\Naiwa.exe" {option}\r\n')
    with output.open("rb") as file:
        hexdigest = hashlib.file_digest(file, "sha256").hexdigest()
    output.with_suffix(".zip.sha256").write_text(f"{hexdigest}  {output.name}\n", encoding="ascii")


if __name__ == "__main__":
    package(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), *sys.argv[3:])
