# UKA - Unpacker Kitchen for Android

Unpack, edit and repack Android firmware on the device itself: `.img` (ext4, f2fs, erofs,
sparse, `super`), boot-family images, `.new.dat` / `.new.dat.br`, `payload.bin`, vbmeta and
more. It is a root shell tool: type `menu` and pick from the list.

One ZIP installs on **Magisk, KernelSU and APatch** (ARM64 devices only).

## Install

1. In the module manager open *Modules* and install `UKA_<version>.zip` from storage.
2. Reboot.
3. In a root shell (for example `su` in Termux) type `menu`.

It needs about 260 MB free in `/data`. Everything UKA runs is unpacked into its own module
folder (`/data/adb/modules/UKA`); nothing is written to `/data/local` any more.

If `menu` is not found, start it by its full path:

```sh
sh /data/adb/modules/UKA/binary/menu
```

The `menu` command is a symlink `system/bin/menu` that the installer creates inside the
module. Recent KernelSU and APatch builds add a module's `/system` files only while a
*metamodule* (OverlayFS, Magic Mount, ...) is installed; without one the full path above
is the way in. Magisk needs nothing extra.

### Upgrading from UKA 5.39 and older

The installer takes care of it, after everything else has succeeded (a failed install
leaves the old setup as it was):

* `/data/local/binary`, `/data/local/python31`, `/data/local/python39` and
  `/data/local/AIK-mobile` are removed; AIK-mobile is asked to uninstall itself first.
  A folder that contains `menu.d/` is a portable copy of the new UKA and is left alone.
* Your language (`/data/adb/uka-language`) and your saved output folders
  (`path_list.txt`) are imported.
* Your work folders (`/data/local/Unpacker*`, `UnpackerSystem` and the rest) are **never**
  touched. If they exist, UKA keeps working in `/data/local`; change that in the menu
  under Settings.

## Settings and work folders

`/data/adb/uka/uka.conf` holds two lines at most:

| key | meaning |
|---|---|
| `lang=<code>` | menu language (`ru`, `en`, ...); the menu sets it for you |
| `work=<path>` | the work root: `UnpackerSystem`, `UnpackerSuper`, ... are created here |

The work root is, first match wins: `$UKA_WORK` from the environment, `work=`, the parent of
the `binary` folder when UKA runs from somewhere outside `/data/adb` (portable mode: copy
the folder anywhere and the work folders appear next to it), `/data/local/UKA`. A folder is
used only if it keeps symlinks and permission bits, so `/sdcard` is not accepted.

## Languages

Texts live in `binary/lang/<code>.lang`, one `KEY=value` per line (see the header of
`en.lang` for the rules). English is always loaded first, so a missing text shows in English
instead of breaking. To add a language, copy `en.lang` to `<code>.lang`, set `LANG_NAME`
and translate; the installer and the menu list it by themselves. Every text of the menu,
of the worker scripts it runs (unpack_img, mmm, image_sign, ...), of the Python program that
prints some (`ubifs_unpack.py`, it reads the same files) and of the installer is in these
files, none is left in the code. `ru` and `en` are
complete; `de` and `uk` translate the installer only, the rest of their menu shows English.
`tests/test-lang.sh` checks the files (format, the same `%s` in every language, no unused
and no missing keys, no Cyrillic in the scripts or the Python programs).

## Uninstall

Use the menu item *Remove "Unpacker Kitchen for Android"*, or remove the module in the manager. At the next boot the
manager runs `uninstall.sh` (deletes `/data/adb/uka`) and deletes the module folder. Work
folders with unpacked firmware are never deleted automatically.

## Repository

```
binary/                   everything the module runs, installed as <module>/binary
  menu                    entry point and the main menu; it loads menu.d/*.sh
  menu.d/                 00_env.sh ... 61_uninstall.sh: settings, helpers and one file
                          per submenu (see docs/FUNCTION-MAP.md)
  lang/                   en.lang ru.lang de.lang uk.lang
  VERSIONS.md             tools that come from blackeangel repositories, with checksums
payload/pyroot.tar.xz     python runtime, unpacked to binary/pyroot (see payload/README.md)
customize.sh              installer, one file for all three managers
uninstall.sh  module.prop  update.json  META-INF/
tools/build-zip.sh        builds the flashable ZIP
tools/make-pyroot.sh      rebuilds payload/pyroot.tar.xz from the old python tree
tools/deps-report.py      counts the busybox applets, system commands and bundled tools the
                          scripts run (what a rewrite has to replace, see docs/DEPENDENCIES.md)
tests/test-installer.sh   runs the installer against a pretend Magisk / KernelSU / APatch
tests/test-lang.sh        checks binary/lang/*.lang and that the code uses them
tests/test-refs.sh        checks that every tool, helper and busybox applet the scripts name exists,
                          that #! lines and python calls can work on a device, and that the
                          "# Functions:" index at the top of each menu.d module is right
tests/test-atrib.sh       checks binary/atrib.py (attributes typed in the a_atr dialog)
tests/test-variant.sh     checks how the menu picks its folders (menu.d/00_env.sh), for the plain
                          build and for one with a binary/variant.conf
docs/                     FUNCTION-MAP.md (old and new function names),
                          DEPENDENCIES.md (what the code needs: groundwork for the C++26 rewrite)
```

### Build

```sh
tools/build-zip.sh              # -> dist/UKA_<version>.zip
```

Needs `sh`, `zip`, `find`, `grep`, `sed`. It refuses to build when a script has Windows
line endings or `update.json` does not match `module.prop`.

### Test the installer

```sh
tests/test-installer.sh         # builds the ZIP, then ~500 checks under dash and bash
```

No phone and no root are needed: the installer's `UKA_DATA` points into a temp folder instead
of `/data`. It covers the three managers, ARM64 detection, free space, language choice, a
damaged ZIP (the old installation must stay), the migration above and `uninstall.sh`.
`KEEP=1` keeps the temp folder with the installer logs. It cannot replace a run on a real
device: SELinux labels, the managers' own busybox and the `/system/bin/menu` mount only exist
there.

### Installer rules

* POSIX `sh` only (it runs in the managers' busybox, in mksh, in recovery).
* The installer writes nothing outside the module folder until every other step has
  succeeded; any failure removes the half-built module.
* The installer prints to stdout through `ui_print` and leaves stderr empty
  (the test checks that).
