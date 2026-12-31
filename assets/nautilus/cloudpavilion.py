# CloudPavilion emblems for Nautilus. Installed and overwritten by the app.
import json
import os

from gi.repository import Gio, GObject, Nautilus

META = '.cloudpavilion'


def find_root(path):
    while True:
        if os.path.isfile(os.path.join(path, META, 'status.json')):
            return path
        parent = os.path.dirname(path)
        if parent == path:
            return None
        path = parent


_cache = {}


def _read(path):
    mtime = os.stat(path).st_mtime_ns
    if _cache.get(path, (None,))[0] != mtime:
        with open(path, encoding='utf-8') as f:
            _cache[path] = (mtime, json.load(f))
    return _cache[path][1]


def _pending(root, rel, base, exclude):
    path = os.path.join(root, rel)
    if not os.path.isdir(path):
        st = os.stat(path)
        sig = '%d|%d' % (st.st_size, st.st_mtime_ns // 1000000)
        return base.get(rel, [None])[0] != sig
    if rel and rel not in base:
        return True
    # shortcut: walks the whole subtree per folder; if huge trees make
    # Nautilus stutter, have the app publish per-folder state instead.
    with os.scandir(path) as entries:
        for e in entries:
            child = rel + '/' + e.name if rel else e.name
            if child == META or e.name in exclude or e.is_symlink():
                continue
            if _pending(root, child, base, exclude):
                return True
    return False


def emblem_for(path):
    """'synced', 'pending', 'error', or None for files outside sync."""
    root = find_root(path)
    if root is None or os.path.islink(path):
        return None
    try:
        status = _read(os.path.join(root, META, 'status.json'))
        base = _read(os.path.join(root, META, 'state.json'))['entries']
        rel = os.path.relpath(path, root)
        rel = '' if rel == '.' else rel
        parts = rel.split('/')
        exclude = set(status['exclude'])
        if parts[0] == META or exclude.intersection(parts):
            return None
        if not rel:
            if status['failed']:
                return 'error'
            if status['busy']:
                return 'pending'
        elif any(p == rel or p.startswith(rel + '/') for p in status['errors']):
            return 'error'
        return 'pending' if _pending(root, rel, base, exclude) else 'synced'
    except (OSError, ValueError, KeyError):
        return None


class CloudPavilionEmblems(GObject.GObject, Nautilus.InfoProvider):
    def __init__(self):
        super().__init__()
        self._files = {}  # root -> {uri: FileInfo}
        self._monitors = {}

    def update_file_info(self, file):
        path = file.get_location().get_path()
        root = path and find_root(path)
        if not root:
            return
        self._files.setdefault(root, {})[file.get_uri()] = file
        if root not in self._monitors:
            monitor = Gio.File.new_for_path(
                os.path.join(root, META)).monitor_directory(
                    Gio.FileMonitorFlags.WATCH_MOVES, None)
            monitor.connect('changed', self._changed, root)
            self._monitors[root] = monitor
        emblem = emblem_for(path)
        if emblem:
            file.add_emblem('cloudpavilion-' + emblem)

    def _changed(self, monitor, file, other, event, root):
        # The app writes through a temp file, so the real name may be `other`.
        names = {f.get_basename() for f in (file, other) if f}
        if names & {'status.json', 'state.json'}:
            for info in list(self._files[root].values()):
                info.invalidate_extension_info()
