# Bundled tools that come from blackeangel repositories

All files are aarch64 Android builds. Everything else in this folder is inherited from
UKA 5.39 and is listed in `docs/DEPENDENCIES.md`.

| File | Version | Source | Replaces | sha256 |
|------|---------|--------|----------|--------|
| `abr` | 1.20261206.2 | github.com/blackeangel/bootimg_repacker, release asset `abr-android-arm64` | AIK-mobile | `4679b1af8f9bbc27c88fccb621c0722f74abdd5476536b93ce8e08d3d4ac4092` |
| `sdat-tools` | 0.3.0 | github.com/blackeangel/sdat-tools, built by the maintainer from source (multi-call: `sdat-tools sdat2img`, `sdat-tools img2sdat`); only the fallback now, `bin_utils` does its work when the build has it | `sdat2img.py`, `img2sdat5.py` and the rest of the python `img2sdat-master` tree | `c520ad00940479a207d07f6aaa11df4841d0bd8c5a24f6a6b943e7bffec11452` |
| `extract.erofs` | v2.0.0-2612071833 (erofs-utils v1.9.4-gf36cadb5) | github.com/blackeangel/erofs-tools, `erofs-tools-v1.9.4-gf36cadb5-261207-Android_arm64-v8a.zip` | `extract.erofs64` | `9e7d57435c11e4dc37baf9c616590d641405b6b7126426729b27b6cf58005970` |
| `mkfs.erofs` | v1.9.4-gf36cadb5 | same archive | old `mkfs.erofs` | `0be3a3fb3b287e1623aac1b7abdf7f3aea01369fb7dd27c7f7f513fb603dbd47` |
| `dump.erofs` | v1.9.4-gf36cadb5 | same archive | old `dump.erofs` | `2d2e498014a6fee0a3437ad602cfec7cb1047565c2f78da9abc9e78601fd7859` |

Not shipped on purpose: `fsck.erofs` and `erofsfuse` (nothing in UKA called them).

## How UKA uses them

* **abr** (`menu.d/20_boot.sh`): `abr unpack -i IMG -o DIR`, `abr pack -i DIR -o IMG`,
  `abr info -i IMG`.
* **sdat-tools** (helpers in `menu.d/34_sdat.sh`; used by `unpack_dat`, `unpack_br`,
  `pack_img_dat`, `pack_img_br`, `konvert_img_dat`), called by sub-command. The helpers run
  `bin_utils sdat-tools` (and `bin_utils brotli`), the C++26 port inside bin_utils, and the
  separate Rust `sdat-tools` (and `brotli`) when bin_utils does not have it: same arguments,
  same files.
  * `sdat-tools sdat2img -f -t LIST -o OUT.img IN.new.dat[.br]`: a `.br` input is detected
    by its extension and read directly (no temporary `.new.dat`).
  * `sdat-tools img2sdat -f --format=N [--brotli=L] -o DIR RAW.img`: needs a raw image
    whose size is a multiple of 4096. A sparse image goes through `simg2img` first; the
    temporary raw file lives in a private `.sdat.<pid>` folder next to the result and is
    removed afterwards, so a failure leaves nothing half-written. Output files are
    `<name>.new.dat[.br]`, `<name>.transfer.list` and `<name>.patch.dat`.
  * The transfer list format `N` comes from `ro.build.version.sdk` of the unpacked system
    (21 -> 1, 22 -> 2, 23 -> 3, 24 and newer -> 4); if that is not found the user is asked.
  * `.br` is written by sdat-tools itself (`--brotli=L`, levels 0-7 offered).
  * brotli on its own is needed by `konvert_dat_br` only (recompressing an existing `.new.dat`
    into `.new.dat.br`): sdat-tools has no such mode.
  * Once the module carries a bin_utils with both, `binary/sdat-tools` and `binary/brotli` can
    be removed (and `sdat-tools` taken out of `UKA_CORE_TOOLS` in `11_settings.sh`).
* **erofs** (`unpack_img_erofs`, `pack_img_erofs`):
  * `extract.erofs -x -f -s -i IMG -o .` writes `./<name>/` and
    `./config/<name>_{fs_config,file_contexts,mkfs_options}`.
  * Those files hold paths relative to the image root (`/bin/sh`). UKA keeps the older
    layout that its other tools expect (`<name>/bin/sh` in fs_config, `/<name>/bin/sh`
    in file_contexts) and gives `mkfs.erofs` the matching `--mount-point=/<name>`.
  * The repack command takes `-z`, `-C`, `-T`, `-U` from `<name>_mkfs_options`.
    `-E^xattr-name-filter` is added only if `dump.erofs -s` shows that the original image
    had no `xattr_filter`. With that, an untouched folder packs back to the same bytes
    (checked on an LZ4HC image with `-C 65536`, with and without the filter).
  * `dump.erofs -s IMG` is used for that one check.
* **bin_utils** (github.com/blackeangel/utils, multi-call: `bin_utils FUNCTION ...`). The file in
  this repository is an older build: it has `block_finder`, it does not have `perm_fs`,
  `sdat-tools` and `brotli`. All of them are optional for UKA, the scripts fall back when a
  function is missing.
  * `bin_utils block_finder OUT.txt` (`mmm`, menu "Search for partitions"): the list of the
    partitions of the phone in one process. Without it the busybox loops of `becap_shell` run.
  * `bin_utils perm_fs FOLDER FS_CONFIG` (`binary/perm_fs`, before every image build): the C++26
    port of perm-fs. It reads the folder on all cores and keeps the computed default permissions in
    `config/<name>/<name>_perm-fs.cache` (the `.gob` file of the Go tool is not used), so the second
    run is nearly instant. Measured on an x86_64 PC with 2 cores, 200 000 files in the page cache:
    about 0.15 s, where the Go tool needs 15-18 s the first time and 0.7 s afterwards (not measured
    on a phone: there both numbers depend on the storage). The result is the same fs_config (compared
    with the Go tool on thousands of random trees). `binary/perm_fs` finds out if the build has the
    function with `perm_fs --license`; if not, the old `perm-fs.android` does the job.
  * `bin_utils sdat-tools sdat2img|img2sdat ...`, `bin_utils brotli ...` (`34_sdat`): the C++26
    port of sdat-tools 0.3.0 with brotli built in, so one static program replaces two more that
    each carry their own brotli, one of them dynamic. brotli compresses on several cores (up to 8);
    unpacking an image over 4 GiB is right (the Rust sdat-tools 0.3.0 wraps 32-bit offsets in
    `sdat2img` and writes a damaged image without an error). `34_sdat` finds out if the build has
    both with `bin_utils sdat-tools --version`.
  * `foffset`, `writekey` (`unpack_img`, `extract_key`, `rem_key`): as before.
  * `perm_fs` needs a build of blackeangel/utils `main` from 2026-12-21 or later (pull request 1;
    C++26: NDK r27 or newer), aarch64, static. `sdat-tools` and `brotli` need a build with pull
    request 4 of the same repository.
