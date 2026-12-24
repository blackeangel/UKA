# What UKA needs

An inventory of everything that the code of UKA 5.40 runs or relies on, counted from the code itself.
It is the groundwork for items 10 and 11 of the plan: a rewrite in C++26 that first does without
busybox and the other Unix tools and in the end is one static program for Windows, Linux and Android
that depends only on the specific tools of `binary/`. That rewrite is a separate, long project; this
file lists what it has to replace and what it can build on. Nothing here changes how UKA works today.

The numbers are made by `tools/deps-report.py` (section 9). A *call site* is a command word found in
the code, not a call that is made at run time.

## At a glance

| Layer | What | Size |
|---|---|---|
| Shell code | `binary/menu`, 21 modules in `binary/menu.d/`, 25 worker scripts in `binary/` | 169 + 7 673 + 5 175 lines; run by mksh or bash (the menus are 91 `select` loops) |
| Texts | `binary/lang/*.lang`, `KEY=value` | keys: en 628, ru 628, de 34, uk 34 (de and uk are installer-only) |
| Unix commands | `busybox NAME` and commands of the Android system | 46 + 24 names, 1 674 + 825 call sites (section 1) |
| Bundled tools | ELF files for aarch64 in `binary/` | 42: 32 static, 10 dynamic (section 3) |
| Python programs | `avbtool.py`, `bin_system/`, `OppoDecrypt-main/`, `ubifs_unpack.py`, `atrib.py` | about 10 400 lines (section 4) |
| Python runtime | `payload/pyroot.tar.xz`, unpacked by the installer | 28 MB packed, about 180 MB unpacked (section 6) |

## 1. Unix commands in the shell code

46 busybox applets are run as `busybox NAME` (1 674 call sites) and 24 commands by plain
name (825 sites). A plain name is not busybox's: `binary/` is first in the PATH of the menu, but it
holds no links for the applets, so on a phone such a command is normally the Android system's own
(toybox). Commands that `xargs` and `find -exec` start are counted too. Apart from shell builtins, UKA's
own functions, the tools of section 3, the python programs of section 4, the scripts that UKA writes
itself (section 5) and `getprop` (3 sites: system language and A/B slot), the code starts nothing else.

| Command | `busybox` | plain name | Used for → in C++26 |
|---|--:|--:|---|
| `clear` |  | 593 | clear the screen before each menu → an ANSI sequence (VT mode on Windows) |
| `grep` | 224 | 17 | filter command output and files → `std::string_view`, `std::ranges` |
| `sed` | 216 | 9 | edit lines: paths, lists, version strings → string edits |
| `awk` | 207 |  | pick a field (`print $2`), small sums → `std::views::split`, `std::from_chars` |
| `cat` | 129 | 45 | read a file or join files → `std::ifstream`, mmap |
| `find` | 141 | 14 | list the files, folders and symlinks of a tree → `std::filesystem::recursive_directory_iterator` |
| `test` | 124 |  | file and string tests → `std::filesystem::status`, comparisons |
| `rm` | 53 | 31 | delete files and folders → `std::filesystem::remove_all` |
| `hexdump` | 79 |  | read the first bytes and look for a magic number (section 2) → `pread` + compare |
| `cut` | 60 | 3 | pick a column → `std::string_view` slicing |
| `expr` | 60 | 2 | integer arithmetic, string length → C++ integers, `<charconv>` |
| `sort` | 45 | 8 | sort file names and lists → `std::ranges::sort` |
| `echo` | 49 |  | text out; values into pipes (`echo "$x" \| sed`), most of them in `pack_super_img` → `std::print` |
| `mkdir` | 9 | 36 | create folders → `std::filesystem::create_directories` |
| `mv` | 37 | 1 | rename or move → `std::filesystem::rename` |
| `chmod` | 1 | 35 | set the mode of output files and folders and of generated scripts (`avb.sh`) → `std::filesystem::permissions` |
| `stat` | 32 | 1 | owner, group and mode of every file for `fs_config` (`stat -c "%N %u %g %a"`), file size → `stat(2)` |
| `tail` | 29 |  | last line of a result (free space, last match) → line ranges |
| `df` | 24 |  | free space of a folder → `std::filesystem::space` |
| `head` | 18 |  | first line(s) of a result → line ranges |
| `cp` | 10 | 7 | copy files → `std::filesystem::copy` |
| `printf` | 16 |  | format text and numbers (`%d` of a hex value) → `std::format`, `std::print` |
| `basename` | 15 |  | file name without the folder → `std::filesystem::path::filename` |
| `xargs` | 12 | 3 | feed a list to another command → a loop |
| `dd` | 11 |  | copy bytes at an offset (cut a signature, dump a partition) → `pread` / `pwrite` |
| `du` | 11 |  | size of a folder → sum of `file_size` over the tree |
| `tr` | 5 | 5 | delete or map characters → string edits |
| `sleep` | 2 | 7 | pause → `std::this_thread::sleep_for` |
| `tar` | 8 |  | save and restore the symlinks of an unpacked tree (`config/<name>_sim.tar`), make an Odin `.tar` → ustar writer and reader |
| `mount` | 7 |  | mount an image or a partition → `mount(2)`; Linux and Android only |
| `losetup` | 4 | 1 | attach an image to a loop device → loop-control ioctls; Linux and Android only |
| `ls` | 4 | 1 | list a folder → `std::filesystem::directory_iterator` |
| `strings` | 5 |  | find printable text in a binary (MTK preloader name, Rockchip version) → scan for printable runs |
| `diff` | 4 |  | which lines are new in a list (`a_atr`), are two lists equal → set difference |
| `readlink` | 3 | 1 | target of a symlink → `std::filesystem::read_symlink` |
| `blockdev` | 3 |  | size of a block device (`--getsize64`) → `ioctl(BLKGETSIZE64)`; Linux and Android only |
| `truncate` | 2 | 1 | set a file to an exact size → `std::filesystem::resize_file` |
| `uniq` | 3 |  | drop repeated lines → `std::ranges::unique` |
| `wc` | 3 |  | count lines → a counter |
| `sha1sum` | 2 |  | fingerprint of a key file → SHA-1 |
| `tee` |  | 2 | print and save at once → write twice |
| `date` | 1 |  | time stamp for a name → `std::chrono` |
| `ln` |  | 1 | make a symlink → `std::filesystem::create_symlink` |
| `md5sum` | 1 |  | the MD5 trailer of an Odin `.tar.md5` → MD5 |
| `mknod` | 1 |  | create loop device nodes → `mknod(2)`; Linux and Android only |
| `realpath` | 1 |  | absolute path → `std::filesystem::canonical` |
| `reboot` |  | 1 | reboot the phone after UKA is removed → `reboot(2)`; device only |
| `seq` | 1 |  | counter for a loop → a loop |
| `touch` | 1 |  | create an empty file → `std::ofstream` |
| `umount` | 1 |  | unmount → `umount2(2)`; Linux and Android only |
| **50 commands** | **1 674** | **825** | |

Reading the table:

- `clear` alone is 593 of the plain-name sites: every screen starts with it.
- A large part of `grep`, `sed`, `awk`, `cut`, `sort`, `head`, `tail` and `tr` only reshapes the output
  of other tools and the `config/*` files that UKA wrote itself. When that data is kept in structures
  instead of text, these calls are not replaced one by one, they disappear.
- `hexdump` is mostly format sniffing: section 2 lists what it looks for.
- `tar` has two jobs: the list of symlinks of an unpacked tree (`config/<name>_sim.tar`, written by
  the unpack scripts, restored by `menu_symlinks`; for ext4 `imgextractor1.py` writes the same file
  with python's `tarfile`) and the Odin `.tar` with its MD5 trailer. A small ustar reader and writer is
  enough.
- `mount`, `umount`, `losetup`, `mknod`, `blockdev` and `reboot` (and `fuser` and `bootctl` of section 3)
  need a Linux kernel and root: see section 7.

## 2. Formats that the scripts recognise by magic number

The scripts read the first bytes with `hexdump -C` (a few places use `xxd -p`) and look for these.
Several checks are looser than the format: they search the first 2 000 or 20 000 bytes instead of one
exact offset, which is how a signed super image (a signature in front of the sparse header) is still
found. A port has to decide per format whether it keeps that.

| Bytes | Meaning | Looked for in |
|---|---|---|
| `3a ff 26 ed` | Android sparse image (0xED26FF3A) | 10_common, 31_mount, 34_sdat, 43_convert, 53_tools_firmware, konvert_raw_sparse, konvert_sparse_raw, pack_super_img, unpack_img, unpack_img_erofs, unpack_img_f2fs |
| `30 50 4c 41` | LP metadata header: a super image | 10_common, 30_unpack_img, 34_sdat, 43_convert, 53_tools_firmware, mmm, pack_super_img, unpack_img, unpack_img_erofs, unpack_img_f2fs |
| `53 ef` | ext2/3/4 superblock magic 0xEF53: bytes 8 and 9 of the `hexdump -C` line at 0x430, i.e. offset 0x438 | 10_common, 31_mount, 34_sdat, 43_convert, konvert_raw_sparse, konvert_sparse_raw, mmm |
| `e2 e1 f5 e0` | EROFS superblock (0xE0F5E1E2) | 10_common, 34_sdat, 43_convert, mmm, unpack_img, unpack_img_erofs, unpack_img_f2fs |
| `10 20 f5 f2` | F2FS superblock (0xF2F52010) | 10_common, 43_convert, mmm, unpack_img |
| `55 42 49 23` | UBI erase-counter header, `UBI#` | 10_common, unpack_img |
| `28 b5 2f fd` | Zstandard frame | 10_common, 52_tools_images, unpack_img |
| `4d 4f 54 4f` | `MOTO`: accepted as an image by `is_image_file` | 10_common |
| `53 53 53 53` | `SSSS`: a signature in front of a sparse super image; `unpack_img` cuts it off | unpack_img |
| `41 56 42 30` | `AVB0`: vbmeta header, AVB footer | 51_tools_avb, extract_key, rem_key |
| `41 4e 44 52 4f 49 44 21` | `ANDROID!`: boot image header | image_sign |
| `00 00 08 00` | AVB key header, 2048 bits (also `00 00 10 00` for 4096, `00 00 20 00` for 8192) | rem_key |
| `43 72 41 55` | `CrAU`: `payload.bin` | 53_tools_firmware |
| `55 aa 5a a5` | Huawei `UPDATE.APP` | 53_tools_firmware |
| `52 4b 46 57` | Rockchip `RKFW` | 54_tools_vendor |
| `52 4b 41 46` | Rockchip `RKAF` | 54_tools_vendor |
| `49 4d 41 47 45 57 54 59` | Allwinner `IMAGEWTY` | 54_tools_vendor |
| `56 19 b5 27` | Amlogic burn image | 54_tools_vendor |
| `4d 4d 4d 01 38` | MediaTek preloader header (`MMM\x01 8`) | mmm |
| `45 4d 4d 43 5f 42 4f 4f 54` | MediaTek `EMMC_BOOT` header | mmm |

## 3. Bundled tools (`binary/`)

42 ELF files, all aarch64. 32 are static. 10 are dynamic and need Android's
linker (`/system/bin/linker64`), so they run only on a phone; `bootctl` also needs Android's system
libraries (libhidlbase, libutils, libcutils, liblog, libc++). 34 of the files are started by name
from the scripts (99 call sites), 7 appear only in command lines that the unpack scripts
write for the build step (section 5), and `busybox` is run as `busybox NAME`.

Not C or C++: `sdat-tools`, `ampack` and `otadump7x64` are built with Rust, `payload-dumper` with Go.
That matters when the aim is one C++ program: those four can be rewritten or kept as helpers, but not
linked in. `sdat-tools` is rewritten already (`bin_utils sdat-tools`); the Rust file is the fallback
until the module carries a `bin_utils` that has it.

"Origin or version" gives only what the file itself says (`strings`) or what `binary/VERSIONS.md`
records; "not recorded" means 5.39 shipped the file without a note and nothing in it names its source.
The checksums of `abr`, `sdat-tools` and the three erofs tools are in `binary/VERSIONS.md`.

| Tool | Used for | Call sites | Origin or version | Link |
|---|---|---|---|---|
| `abr` | unpack, pack and info of boot, vendor_boot, recovery, vbmeta, dtbo... images (`20_boot`) | 3 sites in 1 file: 20_boot | blackeangel/bootimg_repacker 1.20261206.2 | dynamic |
| `bootpatch` | unpack a boot image, drop `,avb` from the fstab of its DTB, repack (`boot_patch_dtb_avb`) | 2 sites in 1 file: 20_boot | not recorded | static |
| `lz4` | decompress an `.lz4` boot image (`-df`, `20_boot`) | 1 sites in 1 file: 20_boot | lz4 1.9.3 | static |
| `simg2img` | sparse → raw | 9 sites in 4 files: 53_tools_firmware, unpack_img, konvert_sparse_raw, 34_sdat | AOSP libsparse, clang 9.0.8 | static |
| `img2simg` | raw → sparse | 4 sites in 4 files: konvert_raw_sparse, 40_build_img, pack_img_e2fsdroid, pack_img_erofs | AOSP libsparse, clang 9.0.8 | static |
| `e2fsck` | check an ext image and turn block maps into extents (`-pf -E bmap2extent`) before it is unpacked | 1 sites in 1 file: unpack_img | e2fsprogs, library v1.45.4-867-g4bc58792 | static |
| `tune2fs` | read the superblock (`-l`): block count, free blocks | 8 sites in 7 files: pack_img_raw, konvert_raw_sparse, konvert_sparse_raw, 34_sdat, and 3 more | e2fsprogs, library v1.45.4-867-g4bc58792 | static |
| `resize2fs` | shrink an ext image to its minimum size (`-M`) | 3 sites in 1 file: pack_img_e2fsdroid | e2fsprogs, library v1.45.4-867-g4bc58792 | static |
| `mke2fs` | create an ext image (build step) | generated command lines | e2fsprogs, library v1.45.4-867-g4bc58792 | static |
| `e2fsdroid` | fill an ext image from a folder with fs_config and file_contexts (build step) | generated command lines | library android-t-qpr1-beta-2-gpl-317-gf5bb4815 | static |
| `make_ext4fs` | tries to build an ext4 image of a given size (the size search in `10_common`); also written into build command lines | 3 sites in 2 files: 10_common, mmm | not recorded | static |
| `perm-fs.android` | make the `fs_config` list for a folder (`perm_fs`); only the fallback now, `bin_utils perm_fs` does it when the build has that function | 1 sites in 1 file: perm_fs | not recorded | static |
| `dump.erofs` | read the superblock and its features (`-s`) | 1 sites in 1 file: unpack_img_erofs | blackeangel/erofs-tools, erofs-utils v1.9.4-gf36cadb5 | static |
| `extract.erofs` | unpack an EROFS image | 1 sites in 1 file: unpack_img_erofs | blackeangel/erofs-tools, erofs-utils v1.9.4-gf36cadb5 | static |
| `mkfs.erofs` | build an EROFS image (build step) | generated command lines | blackeangel/erofs-tools, erofs-utils v1.9.4-gf36cadb5 | static |
| `dump.f2fs` | read the size of an F2FS image (`-d 1`) | 1 sites in 1 file: unpack_img_f2fs | f2fs-tools, version not recorded | static |
| `unf2fs` | unpack an F2FS image | 1 sites in 1 file: unpack_img_f2fs | f2fs-tools, unf2fs 1.0.241016 | static |
| `mkfs.ubifs` | build a UBIFS image (build step, command line from `ubifs_unpack.py`) | generated command lines | mtd-utils, version not recorded | dynamic |
| `ubinize` | wrap UBIFS volumes into a UBI image (build step) | generated command lines | mtd-utils, version not recorded | dynamic |
| `lpdump` | print the metadata and the sizes of a super image (`--slot=N`) | 11 sites in 4 files: unpack_img, ai, 53_tools_firmware, mmm | AOSP liblp | static |
| `lpunpack` | unpack a super image (`--slot=N`) | 4 sites in 1 file: unpack_img | AOSP liblp, clang 14.0.1 | static |
| `lpmake` | build a super image (build step, command line from `pack_super_img`) | generated command lines | AOSP liblp, clang 14.0.1 | static |
| `chunk_split` | cut an image into pieces of a given size (`ai`) | 1 sites in 1 file: ai | not recorded | static |
| `sdat-tools` | `.new.dat` / `.new.dat.br` ↔ raw (`34_sdat`); only the fallback now, `bin_utils sdat-tools` does it when the build has that function | 1 sites in 1 file: 34_sdat | blackeangel/sdat-tools 0.3.0, Rust | dynamic |
| `brotli` | recompress `.dat` to `.dat.br` (`konvert_dat_br`); only the fallback now, `bin_utils brotli` does it when the build has that function | 1 sites in 1 file: 34_sdat | not recorded | static |
| `zstd64` | decompress `.zst`, `.lz4`, `.xz`, `.lzma`, `.gz` files (`52_tools_images`) | 3 sites in 2 files: 52_tools_images, unpack_img | zstd 1.5.2, built with lzma, lz4 and zlib | static |
| `file` | file type by `binary/magic` (`52_tools_images`) | 1 sites in 1 file: 52_tools_images | not recorded | static |
| `openssl` | generate AVB keys (`genpkey`); also run by `avbtool.py` | 5 sites in 5 files: 51_tools_avb, pack_img, pack_img_e2fsdroid, pack_img_erofs, and 1 more | OpenSSL 3.0.12 | dynamic |
| `bin_utils` | find the offset of a byte pattern in an image (`foffset`), write a key into it (`writekey`), list the partitions of the phone (`block_finder`, menu 3 of `mmm`), make the `fs_config` list for a folder (`perm_fs`, the C++26 port of perm-fs), convert images to and from `.new.dat[.br]` and compress with brotli (`sdat-tools`, `brotli`, the C++26 port of sdat-tools) | 10 sites in 6 files: 34_sdat, perm_fs, rem_key, extract_key, and 2 more | blackeangel/utils (multi-call) | static |
| `xxd` | read fields at fixed offsets (AVB key offset and size, sparse header), carve bytes out | 12 sites in 5 files: 34_sdat, pack_img, extract_key, rem_key, and 1 more | Vim xxd V1.10 27oct98 | dynamic |
| `otadump7x64` | `payload.bin` extractor (preferred) | 1 sites in 1 file: 53_tools_firmware | crazystylus/otadump, Rust | dynamic |
| `payload-dumper` | `payload.bin` extractor, the "old method" fallback | 1 sites in 1 file: 53_tools_firmware | ssut/payload-dumper-go, Go | static |
| `afptool` | Rockchip RKAF unpack and pack | 3 sites in 1 file: 54_tools_vendor | not recorded | static |
| `img_unpack` | Rockchip RKFW unpack | 1 sites in 1 file: 54_tools_vendor | not recorded | static |
| `img_maker` | Rockchip RKFW pack (command line written by `54_tools_vendor`) | generated command lines | not recorded | static |
| `awimage` | Allwinner IMAGEWTY unpack | 1 sites in 1 file: 54_tools_vendor | not recorded | static |
| `ampack` | Amlogic burn image unpack and pack | 2 sites in 1 file: 54_tools_vendor | Rust, version not recorded | dynamic |
| `pacextractor` | Spreadtrum `.pac` unpack | 1 sites in 1 file: 54_tools_vendor | not recorded | static |
| `sony_dump` | Sony `.sin` unpack | 2 sites in 2 files: 30_unpack_img, 52_tools_images | not recorded | static |
| `bootctl` | current A/B slot (`get-current-slot`, `mmm`) | 1 sites in 1 file: mmm | built against Android system libraries (HIDL) | Android libs |
| `fuser` | list (`-vm`) and kill (`-skm`) what holds a mount point (`my_unmounting`) | 2 sites in 1 file: my_unmounting | psmisc-style options | dynamic |
| `busybox` | all the applets of section 1 (`busybox NAME`) | 1 674 sites | v1.32.1-osm0sis (2021-03-31) | static |

## 4. Python programs

Everything runs through `binary/python31`, a shell wrapper that starts the python of section 6.
`avbtool` and the two `ubireader_*` files are wrappers of the same kind. 12 command lines start
`python31` (two of them are in the `ubireader_*` wrappers) and 38 start `avbtool`.

| Program | Lines | What it does | Started from | Needs besides the standard library |
|---|--:|---|---|---|
| `avbtool.py` (wrapper `avbtool`) | 5 008 | avbtool 1.3.0 as shipped in 5.39: read, make and sign vbmeta images and footers | `rem_key`, `image_sign`, `pack_img`, `pack_img_raw`, `extract_key`, `51_tools_avb`, `10_common`, `pack_img_e2fsdroid`, `pack_img_erofs`, `unpack_img`, `unpack_img_erofs`, `unpack_img_f2fs` | `openssl` (`rsa -modulus`, `rsautl`, `asn1parse`); `fec` only for `--generate_fec`, which is not shipped |
| `bin_system/imgextractor1.py` and `ext4.py` | 1 684 | reads an ext4 image without mounting it; writes the tree, `fs_config`, `file_contexts`, the size files, the symlink list and the repack command lines | `unpack_img` | nothing |
| `bin_system/main.py` | 192 | the Magisk patch for 32-bit SAR kernels (GPL-3, Alexander Kravchenko), `boot_patch_kernel` | `20_boot` | `7zz` or `7z`: it is found through the PATH of `python31`, which puts the python tree first (`usr/bin/7z`) |
| `bin_system/qfil1.py` | 67 | merges the chunks listed in a Qualcomm `rawprogram` XML into one image | `53_tools_firmware` | nothing |
| `bin_system/splitapp_v2.py` | 224 | extracts the images of a Huawei `UPDATE.APP` | `53_tools_firmware` | nothing |
| `bin_system/ozipdecrypt.py` | 291 | decrypts OPPO `.ozip` | `53_tools_firmware` | `Crypto` (AES), `docopt` |
| `OppoDecrypt-main/` | 2 614 in 67 files | decrypts OPPO and Realme `.ofp` and `.ops` firmware (`-c mtk`, `-c qualcomm`) | `54_tools_vendor` | `Cryptodome`, `InquirerPy`, `prompt_toolkit`, `dependency_injector`, `loguru`, `yaml` |
| `ubifs_unpack.py` | 254 | unpacks a UBIFS image with `ubireader` and writes the command lines that rebuild it | `unpack_img` | `ubireader`, `lzo` (python tree) |
| `atrib.py` | 29 | turns the "owner group mode" typed in the `a_atr` dialog into the three numbers | `a_atr` | nothing |

Apart from what the last column names, every program uses only python's standard library. Each can be
rewritten on its own, and each has an output that can be compared with the old one.

## 5. Command lines that the scripts write and run later

The unpack scripts record how to rebuild what they unpacked, as shell text in `config/`
(`<name>_pack_*.sh`, `pack.sh`, `pack_super.sh`); the build menus run it. That is why seven bundled
tools have no call count in section 3: no script has them in command position. They are written by
`unpack_img`, `unpack_img_erofs`, `unpack_img_f2fs`, `pack_super_img`, `bin_system/imgextractor1.py`,
`ubifs_unpack.py` and `54_tools_vendor.sh`:

`e2fsdroid`, `mke2fs`, `mkfs.erofs`, `lpmake`, `mkfs.ubifs`, `ubinize`, `img_maker`

(`make_ext4fs` is written there too, besides its three direct calls.)

In a port these become data (one recipe per image: tool, options, file lists) kept in `config/`,
not shell text.

## 6. The python runtime (`payload/pyroot.tar.xz`)

Python 3.11 for arm64 with the packages below: 28 409 560 bytes packed, about 180 MB unpacked, built by
`tools/make-pyroot.sh` from the tree of 5.39 (`payload/README.md`). The figures here are disk usage (`du`).

What the programs of section 4 import (a scan of the `import` statements of all of them and of the
packages they load):

| Package | Needed by |
|---|---|
| `Crypto` (pycryptodome) | `ozipdecrypt.py` |
| `Cryptodome` (pycryptodomex) | `OppoDecrypt-main` |
| `InquirerPy`, `pfzy`, `prompt_toolkit`, `wcwidth` | `OppoDecrypt-main` (its interactive menu) |
| `dependency_injector` | `OppoDecrypt-main` (`containers/ApplicationContainer.py`, `__main__.py`): **it cannot go** |
| `loguru`, `yaml` | `OppoDecrypt-main` |
| `docopt` | `ozipdecrypt.py` |
| `ubireader`, `lzo` | `ubifs_unpack.py` (through `ubireader_extract_files` and `ubireader_utils_info`) |
| `usr/bin/7z`, `usr/bin/python3.11`, `usr/bin/ubireader_*` | `main.py` (7z), the wrapper `python31`, the two `ubireader_*` wrappers |

About 36 MB of `site-packages` is this list. The rest, by what the scan found, is not used by UKA.
The scan sees `import` statements only, so something loaded with `importlib` or `__import__` would be
missed: a lighter payload has to be tested on a phone before it ships. This is a list for that test,
nothing here was removed:

| Group | Disk usage | Notes |
|---|--:|---|
| Packages that nothing imports: `pip` (13 MB), `zstandard` (9 MB), `google` (protobuf), `multiprocess`, `dill`, `bs4`, `soupsieve`, `requests`, `urllib3`, `idna`, `certifi`, `charset_normalizer`, `libxml2` bindings, `xcbgen`, `PySquashfsImage`, `xattr`, `crcmod`, `bsdiff4`, `googlesearch`, `fix`, `pyc`, `six`, `poetpy`, `setuptools_cythonize`, `common` | about 34 MB | no `import` of any of them in the programs or in the packages of the table above |
| Build tools: `Cython` (9 MB), `setuptools` and `pkg_resources` (11 MB), `wheel`, `cffi` and `pycparser` (3 MB) | about 24 MB | only `Cryptodome`/`Crypto` mention `cffi`, as an optional import: without it they fall back to `ctypes` |
| `usr/bin` extras: `busybox` v1.36.1.1 with 358 applet links, `openssl` (byte-identical to `binary/openssl`), the console scripts of pip, wheel and cython | about 8 MB | `python31` puts `usr/bin` first on the PATH, so a python program that starts `openssl` or `clear` by name gets these copies; without them it gets `binary/openssl` (when `binary/` is on the PATH, as it is when the menu starts it) and the system's `clear` |
| Standard library parts a phone does not use: `idlelib`, `tkinter` (`_tkinter` cannot load: no Tcl/Tk), `turtledemo`, `lib2to3`, `ensurepip` | about 13 MB | |

## 7. What works only on a phone, or only on Linux

- Mounting (`31_mount`, `my_mounting`, `my_unmounting`): `mount`, `umount`, `losetup`, `mknod`,
  `blockdev` and `fuser` need the kernel's loop devices and root. On Windows there is nothing to mount:
  the unpack flows that need no mount (EROFS, F2FS, ext4 through `imgextractor1.py`, UBIFS, sdat, super)
  are the ones that port.
- Partition dumps (`mmm`): it opens `/dev/block/...` (`mmcblk0boot0`, the `by-name` links, `super`,
  `mapper`), asks `bootctl` and `getprop ro.boot.slot_suffix` for the active slot, and `dd`s partitions.
- `reboot` after UKA is removed (`61_uninstall`) and `getprop` for the system language (`01_lang`).
- The installer (`customize.sh`, `uninstall.sh`, `META-INF/`) exists for the three module managers only;
  a stand-alone program has no installer.

## 8. Groundwork for the rewrite

What is already in a shape a port can use:

- **Texts are outside the code.** Every message is a key in `binary/lang/en.lang` (and `ru.lang`); the
  code uses `M_<KEY>`, and `tests/test-lang.sh` checks that every key that is used exists and that no key
  is left unused, in the shell code and in the python programs (`M("key")`). A port can `#embed` the
  files, build an enum from the keys at compile time and keep the placeholders (`%s`, `%d`) as format
  fields.
- **Menus are tables in disguise.** Each menu is a list of texts and a `case $REPLY` on the number. The
  main menu is in `binary/menu`, the others in `binary/menu.d/` (`# Functions:` at the top of every
  module is its index; `docs/FUNCTION-MAP.md` maps the 5.39 names).
- **One place for the environment.** `00_env.sh` sets `UKA_BIN`, `UKA_WORK`, `UKA_STATE` and `UKA_TMP`
  (and `UKA_PY`, which follows `UKA_BIN`). `/data/adb` and `/data/local` are named only there, as
  places to try in order and as the names a build can take in its `binary/variant.conf` (module id,
  command, home, settings and temp folder, so that it can live next to another UKA); no worker script
  keeps a folder of its own. In a port that is one context object and one small config file.
- **The repack recipes** are already recorded at unpack time (section 5).
- **A format sniffer** is written down: section 2.
- **Tests that state what must hold**: `tests/test-refs.sh` (every name the code starts exists, `#!`
  lines, function index), `tests/test-lang.sh`, `tests/test-atrib.sh`, `tests/test-installer.sh`.
- **This inventory.** When a command no longer shows up in the output of `tools/deps-report.py`, the
  code no longer starts it.

What a self-contained binary has to carry, because the tools it replaces or the python they run bring it
today: AES (`ozipdecrypt`, `OppoDecrypt`); RSA with SHA-256 for AVB signing (`avbtool.py` through
`openssl`); SHA-1 and MD5 (`sha1sum`, `md5sum`); zlib (`ubireader`, `main.py`); LZO (`ubireader`,
`mkfs.ubifs`); zstd, lz4 and brotli (`zstd64`, `lz4`, `brotli`, `sdat-tools`); LZMA and xz (`zstd64` is
built with both and the menu uses it for `.xz` and `.lzma`); protobuf and the payload compressions
(`otadump7x64`, `payload-dumper`). The bundled tools themselves stay behind the same command lines until each
is replaced.

A suggested order (a suggestion, not a plan that is agreed):

1. A core that needs no external tool: format detection (section 2), the sparse reader and writer,
   `fs_config` and `file_contexts` handling, the text tables and the menu engine. Output of the old tools
   (`simg2img`, `img2simg`, `avbtool.py info_image`, `lpdump`, `dump.erofs`) is the test oracle: the
   correctness criterion is a byte-exact round trip.
2. Read-only parsers: ext4 (`imgextractor1.py` and `ext4.py` are a working reference of
   1 684 lines), LP metadata, AVB structures, boot headers (`abr` is already C++ and can become a
   library), EROFS and UBIFS readers, `payload.bin`.
3. Writers, one by one: sparse, `fs_config`-driven ext4 and EROFS builders, `lpmake`, AVB signing.
4. Vendor containers (Rockchip, Allwinner, Amlogic, Spreadtrum, Qualcomm QFIL, Huawei, Sony, OPPO/OnePlus
   ozip and ofp) and the Android-only parts (section 7) last, the latter behind an interface that does
   not exist on Windows.

## 9. Keeping this file true

```sh
python3 tools/deps-report.py            the tables of section 1 and the counts of section 3
python3 tools/deps-report.py --json     the same, for other programs
sh tests/test-refs.sh                   every name the code starts exists; the module indexes are right
sh tests/test-refs.sh --applets         the applet table of binary/busybox (tests/busybox-applets.txt)
```

`tools/deps-report.py` is a small lexer, not a shell parser; for these scripts it finds the same command
words as the syntax tree of `shfmt` (compared once), but a new kind of construct can fool it. A command put
together at run time from variables is not seen, which is what section 5 is about. Section 6 comes from
`du` and a scan of the python files of the unpacked payload, section 2 from the scripts; they are not
generated by a tool of the repository, so they have to be checked by hand when the code changes.
