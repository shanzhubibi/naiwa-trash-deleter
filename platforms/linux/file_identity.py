import os
import stat


def identity(path):
    if not os.path.isabs(path) or os.path.normpath(path) != path or path == "/" or os.path.ismount(path):
        raise ValueError("无效的文件路径")
    entry = os.lstat(path)
    return entry.st_dev, entry.st_ino, stat.S_IFMT(entry.st_mode), entry.st_ctime_ns
