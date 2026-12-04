# android-linux-scripts

Shell scripts that make **Linux running inside an Android proot environment**
(Nomone / Termux-style, where every process runs as root) usable as a daily
desktop: Electron apps that refuse to start, dock icons that vanish after
package updates, dev servers squatting on ports.

Tested on: Android 15 (kernel 6.6) + proot Debian, running as root, with
Plank as the dock and X11.

## Scripts

| Script              | What it does                                                              |
|---------------------|---------------------------------------------------------------------------|
| `fix-electron-apps` | Make Electron apps (Cursor, ZCode, …) start at all: wraps their binary with `--no-sandbox --disable-gpu --disable-dev-shm-usage` and fixes `.desktop` shortcuts |
| `restore-dock-icons`| Re-pin Cursor and ZCode in the Plank dock and keep the icons from vanishing again |
| `update-cursor`     | Update Cursor via apt and automatically re-apply both fixes above          |
| `update-zcode`      | Install/update the ZCode desktop app from a provided .deb and re-apply the fixes |
| `list-scripts`      | List your custom scripts with the first line of their header comment       |
| `kill-port`         | Free a TCP port by killing the process listening on it (proot-safe fallback) |

## Why these exist

### Electron apps won't start (FATAL: Running as root without --no-sandbox)

Chromium's SUID sandbox cannot work in a proot container where every process
is root. `fix-electron-apps` finds every Electron app on the system and:

1. Renames the real binary `<app>` → `<app>.bin`
2. Installs a wrapper at the original path that always passes
   `--no-sandbox --disable-gpu --disable-dev-shm-usage` (args pass through,
   so CLI usage and `.desktop` `Exec=` lines keep working)
3. Rewrites `.desktop` shortcuts it could not wrap (e.g. AppImages)

Because the fix lives at the binary path, it survives apps rewriting their
own `.desktop` files and fixes both menu icons and terminal launches.

**Re-run it after any Electron app updates itself** — the update replaces the
wrapper with a fresh unfixed binary (or just use `update-cursor`).

```bash
fix-electron-apps             # find + fix everything (idempotent)
fix-electron-apps -n          # dry run
fix-electron-apps --restore   # undo: put original binaries back
```

### Dock icons disappear after a package update

Plank pins dock icons via `~/.config/plank/dock1/launchers/*.dockitem` files,
each pointing at a `.desktop` launcher. Plank watches that launcher: when
dpkg reinstalls an app, the `.desktop` file briefly disappears during unpack
and **Plank silently deletes the dockitem** — the icon vanishes from the dock.

`restore-dock-icons` works around it permanently:

1. Keeps a stable copy of each app's `.desktop` in `~/.local/share/applications/`
   (same desktop-file-id, so it shadows the system entry without duplicate
   menu items — and dpkg never touches the home dir, so Plank never sees it
   disappear)
2. Recreates the `cursor.dockitem` / `zcode.dockitem` pointing at those copies
   (Plank picks them up live, no restart needed)
3. Sanity-checks that each icon resolves
4. Normalizes `StartupWMClass` mismatches (e.g. ZCode's window reports
   lowercase `zcode.zcode` while the `.desktop` says `ZCode`, which made
   Plank show the running window as a second icon)

```bash
restore-dock-icons            # fix everything (idempotent)
restore-dock-icons -n         # dry run
```

### One-shot Cursor updates

```bash
update-cursor            # apt upgrade + fix-electron-apps + restore-dock-icons
update-cursor --check    # show installed vs available version only
```

Note: this environment's `apt-get update` may exit non-zero because of
unrelated broken third-party repos — `update-cursor` warns and falls back to
the cached index.

### Updating ZCode

ZCode ships as a plain `.deb` with no public apt repo, and its built-in
updater points at a local feed (`http://localhost:8081`) that only exists
when the host serves it. `update-zcode` installs whatever `.deb` you point
it at and automatically re-applies the proot fixes afterwards:

```bash
update-zcode /path/to/zcode_<version>_arm64.deb          # from a local file
update-zcode https://example.com/zcode_..._arm64.deb     # or download it
update-zcode                          # probe the local feed, else guidance
update-zcode --check                  # show installed version
update-zcode -n <file.deb>            # dry run
```

When the local feed is alive it also handles the whole flow unattended:
fetches `latest-linux.yml`, verifies the package's sha512, downloads,
installs and re-applies the fixes.

### Freeing a port, proot-safe

```bash
kill-port 3000                   # SIGTERM whatever listens on :3000
kill-port 3000 3001 8080         # several ports at once
kill-port -l 5173                # only list what would be killed
kill-port -9 3000                # SIGKILL immediately
```

PID resolution tries `lsof`, `fuser`, `ss` in order. On Android/proot hosts
where `/proc/net` and netlink are blocked, it falls back to a `/proc` scan
that only ever matches known dev-server processes (`next`, `vite`, `webpack`,
their `node`/`bun`/`npm` wrappers), so unrelated processes cannot be killed.

### Inventory of your own scripts

```bash
list-scripts             # name + description table
list-scripts -p          # absolute paths only
```

Scans `/usr/local/bin`, `~/.local/bin` and `~/bin` for executables starting
with a `#!` shebang and prints the first header comment as the description.

## Install

Requires: bash, coreutils, a Debian/Ubuntu-based proot or normal Linux.

```bash
git clone https://github.com/sillyas2010/android-linux-scripts.git
cd android-linux-scripts
./install.sh              # root → /usr/local/bin, else → ~/.local/bin
./install.sh ~/bin        # or any custom directory
```

`install.sh` is idempotent — re-run it after `git pull` to update.

Manual alternative:

```bash
git clone https://github.com/sillyas2010/android-linux-scripts.git
sudo cp android-linux-scripts/{fix-electron-apps,restore-dock-icons,update-cursor,list-scripts,kill-port} /usr/local/bin/
sudo chmod 755 /usr/local/bin/{fix-electron-apps,restore-dock-icons,update-cursor,list-scripts,kill-port}
```

## Adapting to your setup

- **Different pinned apps:** edit the `APPS=(cursor zcode)` array at the top
  of `restore-dock-icons`.
- **GPU acceleration:** the wrappers install `--disable-gpu` because proot
  hosts usually have no working GPU passthrough. To experiment, edit the
  generated wrapper (e.g. `/usr/share/cursor/cursor`) and remove that flag.
- **Undo the Electron fixes:** `fix-electron-apps --restore` (note:
  `.desktop` `Exec=` rewrites are intentionally left as-is).

## License

MIT
