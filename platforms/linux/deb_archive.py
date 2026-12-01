"""Write a Debian archive on hosts without dpkg-deb."""
import io
from pathlib import Path
import sys
import tarfile


def rooted(info):
    info.uid = info.gid = 0
    info.uname = info.gname = "root"
    return info


def archive(paths):
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream, mode="w:xz", format=tarfile.GNU_FORMAT) as tar:
        for path, name in paths:
            tar.add(path, arcname=name, filter=rooted)
    return stream.getvalue()


def add_member(file, name, contents):
    header = f"{name:<16}{0:<12}{0:<6}{0:<6}{'100644':<8}{len(contents):<10}`\n"
    file.write(header.encode("ascii"))
    file.write(contents)
    if len(contents) % 2:
        file.write(b"\n")


def main(root, destination):
    with destination.open("wb") as file:
        file.write(b"!<arch>\n")
        add_member(file, "debian-binary", b"2.0\n")
        add_member(file, "control.tar.xz", archive([(root / "DEBIAN", ".")]))
        add_member(file, "data.tar.xz", archive([(root / "usr", "./usr")]))


if __name__ == "__main__":
    main(*(Path(arg) for arg in sys.argv[1:]))
