# UKA - Unpacker Kitchen for Android

Unpack, edit and repack Android firmware on the device itself: `.img` (ext4, f2fs, erofs,
sparse, `super`), boot-family images, `.new.dat` / `.new.dat.br`, `payload.bin`, vbmeta and
more. It is a root shell tool: type `menu` and pick from the list.

One ZIP installs on **Magisk, KernelSU and APatch** (ARM64 devices only).

The `dev` branch builds a ZIP that installs **next to** the original UKA (module `uka-dev`,
command `menu-dev`, files in `/data/local/uka-dev`), so that the two can be compared on one
phone; see [Next to another UKA](#next-to-another-uka-the-dev-build). Everything below that
does not say otherwise is about the plain build (module `UKA`, command `menu`), which is what
`main` builds.

## Install

1. In the module manager open *Modules* and install `UKA_<version>.zip` from storage
   (the dev build: `uka-dev_<version>.zip`).
2. Reboot.
3. In a root shell (for example `su` in Termux) type `menu` (the dev build: `menu-dev`).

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

## Next to another UKA (the dev build)

A ZIP that has a `binary/variant.conf` gets names of its own, so that it can be installed
beside another UKA (the original 5.39, or the plain 5.40) and the two can be compared on one
phone. The `dev` branch is built that way:

| | original UKA | dev build |
|---|---|---|
| ZIP | `UKA_<version>.zip` | `uka-dev_<version>.zip` |
| module (id in the manager) | `UKA` | `uka-dev` |
| command | `menu` | `menu-dev` |
| program | the module folder (5.39: `/data/local/binary`) | `/data/local/uka-dev/binary` |
| work folders (`UnpackerSystem`, ...) | `/data/local` (5.39), or where you set it | `/data/local/uka-dev` |
| settings | `/data/adb/uka` | `/data/adb/uka-dev` |
| scratch files | `/data/local/tmp` | `/data/local/tmp/uka-dev` |

The dev installer **never reads, migrates or removes anything of the original**: not
`/data/local/binary`, `python31`, `python39` or `AIK-mobile`, not your work folders, not
`/data/adb/uka` and `/data/adb/uka-language` (its language comes from its own settings or
the phone's locale). The two can be installed in either order and removed independently.
`tests/test-installer.sh` installs it onto a phone that has everything the original leaves
and compares every path before and after.

* **Install:** the files are usable at once, `sh /data/local/uka-dev/binary/menu`. The
  command `menu-dev` is a symlink of the module (`system/bin/menu-dev`), so it appears after
  a reboot and, on KernelSU and APatch, with a metamodule, like `menu` does.
* **Update:** `binary/` is the only thing that is replaced: the new one is built beside the
  old, then two renames put it in place, as the last step, so a failed install changes
  nothing. Work folders and settings stay.
* **Uninstall:** at the next boot `uninstall.sh` deletes `/data/adb/uka-dev`,
  `/data/local/tmp/uka-dev` and `/data/local/uka-dev/binary`. The work folders in
  `/data/local/uka-dev` hold your unpacked firmware and stay (with them the folder; if it is
  empty, it goes too).

### binary/variant.conf

One `key=value` per line; `#` starts a comment, blank lines are fine. The installer, the
menu and `uninstall.sh` read the same file.

| key | default | meaning |
|---|---|---|
| `id` | `UKA` | module id; it has to be the `id` of `module.prop` |
| `cmd` | `menu` | the command: `system/bin/<cmd>` links to `binary/menu` |
| `home` | none | folder that holds the program, `<home>/binary`; none: the module folder |
| `state` | `/data/adb/uka` | settings folder |
| `tmp` | none | sub-folder of `/data/local/tmp` for the scratch files |
| `legacy` | `yes` | `no`: leave what UKA 5.39 put in `/data/local` alone |

The rules are strict because a wrong value could point at another UKA's files. Names start
with a letter and hold letters, digits, `.`, `_` and `-`. Folders are `/data/adb/uka*` or
`/data/local/uka*`, one level, the same characters. An unknown key, a bad value, a line with
spaces or a Windows line end is an error: the installer and the menu stop with the line
named and create nothing; they never fall back to the plain names. A file that is there is
the only truth. Without the file everything is as in the plain build. `tools/build-zip.sh`
checks the file with the menu's own parser.

## Settings and work folders

`/data/adb/uka/uka.conf` (the dev build: `/data/adb/uka-dev/uka.conf`) holds two lines at
most:

| key | meaning |
|---|---|
| `lang=<code>` | menu language (`ru`, `en`, ...); the menu sets it for you |
| `work=<path>` | the work root: `UnpackerSystem`, `UnpackerSuper`, ... are created here |

The work root is, first match wins: `$UKA_WORK` from the environment, `work=`, the parent of
the `binary` folder when UKA runs from somewhere outside `/data/adb` (portable mode: copy
the folder anywhere and the work folders appear next to it; the dev build's `binary` is in
`/data/local/uka-dev`, so its work folders appear there), `/data/local/UKA`. A folder is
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

Use the menu item *Remove "Unpacker Kitchen for Android"*, or remove the module in the
manager. At the next boot the manager runs `uninstall.sh` (deletes `/data/adb/uka`; the dev
build deletes its own folders, see above) and deletes the module folder. Work folders with
unpacked firmware are never deleted automatically.

## Repository

```
binary/                   everything the module runs, installed as <module>/binary
  menu                    entry point and the main menu; it loads menu.d/*.sh
  menu.d/                 00_env.sh ... 61_uninstall.sh: settings, helpers and one file
                          per submenu (see docs/FUNCTION-MAP.md)
  lang/                   en.lang ru.lang de.lang uk.lang
  variant.conf            only on the dev branch: the names of a build that lives next to
                          another UKA (module id, command, folders)
  VERSIONS.md             tools that come from blackeangel repositories, with checksums
payload/pyroot.tar.xz     python runtime, unpacked to binary/pyroot (see payload/README.md)
customize.sh              installer, one file for all three managers
uninstall.sh  module.prop  update.json  META-INF/
tools/build-zip.sh        builds the flashable ZIP (dist/<id>_<version>.zip)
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
tests/test-erofs-helpers.sh   checks the helpers of unpack_img_erofs (setuid / setgid / sticky bits back
                          into fs_config, the mkfs.erofs options of the repack command)
tests/test-partial-image.sh   checks that a failed build does not leave a half written <name>.new.img
tests/linux/              the real menu on a PC with x86_64 builds of the tools: ext4 and erofs round
                          trips (unpack, build, look at the result with tools that are not UKA's),
                          see tests/linux/README.md
docs/                     FUNCTION-MAP.md (old and new function names),
                          DEPENDENCIES.md (what the code needs: groundwork for the C++26 rewrite)
```

### Build

```sh
tools/build-zip.sh              # -> dist/<id>_<version>.zip: UKA_5.40.zip, uka-dev_5.40-dev.zip
```

Needs `sh`, `zip`, `find`, `grep`, `sed`. It refuses to build when a script has Windows
line endings, when `update.json` does not match `module.prop`, or when `binary/variant.conf`
is wrong or names another id than `module.prop`.

When `dev` is merged into `main`, keep `main`'s `module.prop` and leave `binary/variant.conf`
out: a plain build has none.

### Test the installer

```sh
tests/test-installer.sh         # builds the ZIP, then ~1200 checks under dash and bash
```

No phone and no root are needed: the installer's `UKA_DATA` points into a temp folder instead
of `/data`. It covers the three managers, ARM64 detection, free space, language choice, a
damaged ZIP (the old installation must stay), the migration above, `uninstall.sh`, and both
kinds of builds: the plain one and one with a `binary/variant.conf`. For the dev build it
installs next to the original (before and after, every path outside its own folders must be
the same), in the other order too, over an older dev install, and with failures on purpose
(a damaged ZIP, a bad python archive, a rename that fails): nothing may change then. Every
wrong line of `variant.conf` has to be refused by the installer and by the menu alike.
`KEEP=1` keeps the temp folder with the installer logs. It cannot replace a run on a real
device: SELinux labels, the managers' own busybox and the `/system/bin/menu` mount only exist
there.

### Installer rules

* POSIX `sh` only (it runs in the managers' busybox, in mksh, in recovery).
* The plain build writes nothing outside the module folder until every other step has
  succeeded; any failure removes the half-built module. A build with a home folder builds
  its program in a staging folder inside the home folder and renames it into place as the
  last step; a failure removes the module and the staging folder, and leaves the old program
  and the work folders as they were.
* The installer prints to stdout through `ui_print` and leaves stderr empty
  (the test checks that).
