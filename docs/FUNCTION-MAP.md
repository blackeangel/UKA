# menu.d function map (old name → new name)

The monolithic `menu` of UKA 5.39 used short, history-grown names (`my3`, `nn`, `fff`, …).
They were renamed mechanically (AST based, no text or comment touched); this table maps old names to new ones.
Functions that were never called anywhere were removed: `nn1`, `nnnnn`, `ext_checkkk`, `ext_check_super`, `my_system`, and the nested `erfs` (unpack_img), `my_sparse` (pack_img), `n` (mmm).

| Module | Old name | New name |
|---|---|---|
| `10_common.sh` | `check_mount` | `no_uka_mounts` |
| `10_common.sh` | `check_size_img` | `calc_image_size` |
| `10_common.sh` | `check_status` | `try_make_ext4` |
| `10_common.sh` | `ext_check` | `is_image_file` |
| `10_common.sh` | `fff` | `confirm_size_bytes` |
| `10_common.sh` | `fff_add` | `confirm_size_to_add` |
| `10_common.sh` | `free_place` | `ask_free_space` |
| `10_common.sh` | `inf_space_menu` | `show_outdir_free_space` |
| `10_common.sh` | `my_size` | `ask_size_bytes` |
| `10_common.sh` | `my_size_add` | `ask_size_to_add` |
| `10_common.sh` | `nn` | `choose_outdir` |
| `10_common.sh` | `qsn` | `choose_outdir_from_list` |
| `30_unpack_img.sh` | `my_new` | `menu_unpack_img` |
| `30_unpack_img.sh` | `my_sin` | `unpack_sin` |
| `30_unpack_img.sh` | `my_super` | `unpack_images_in_dir` |
| `30_unpack_img.sh` | `qqq` | `show_free_space` |
| `30_unpack_img.sh` | `se_img` | `select_img_to_unpack` |
| `30_unpack_img.sh` | `unpack_my_d` | `unpack_images_in_custom_dir` |
| `31_mount.sh` | `mount_my_d` | `mount_images_in_custom_dir` |
| `31_mount.sh` | `my10` | `menu_mount` |
| `31_mount.sh` | `my_mount` | `mount_images_in_dir` |
| `31_mount.sh` | `my_umount` | `umount_mounted_images` |
| `31_mount.sh` | `sel_umount` | `select_mount_to_umount` |
| `32_unpack_dat.sh` | `my3` | `menu_unpack_dat` |
| `32_unpack_dat.sh` | `my_d` | `unpack_dat_in_custom_dir` |
| `32_unpack_dat.sh` | `my_last_dat` | `unpack_dat_in_last_dir` |
| `33_unpack_br.sh` | `my_b` | `unpack_br_in_custom_dir` |
| `33_unpack_br.sh` | `my_br` | `menu_unpack_br` |
| `33_unpack_br.sh` | `my_last_br` | `unpack_br_in_last_dir` |
| `33_unpack_br.sh` | `qqq_br` | `show_free_space_br` |
| `40_build_img.sh` | `check_d` | `has_file_contexts` |
| `40_build_img.sh` | `my5` | `menu_build_img` |
| `40_build_img.sh` | `pack_img_my` | `pack_img_custom_size` |
| `40_build_img.sh` | `pack_img_new` | `pack_img_auto_size` |
| `40_build_img.sh` | `pack_img_orig` | `pack_img_orig_size` |
| `40_build_img.sh` | `pack_img_raw_my` | `pack_img_raw_custom_size` |
| `40_build_img.sh` | `pack_img_raw_new` | `pack_img_raw_auto_size` |
| `40_build_img.sh` | `pack_img_raw_orig` | `pack_img_raw_orig_size` |
| `40_build_img.sh` | `qqq_space` | `show_free_space_outdir` |
| `40_build_img.sh` | `raw_s` | `menu_size_raw` |
| `40_build_img.sh` | `size_papka` | `pick_folder_to_pack` |
| `40_build_img.sh` | `sparse_s` | `menu_size_sparse` |
| `40_build_img.sh` | `symlink` | `menu_symlinks` |
| `41_build_dat.sh` | `my6` | `menu_build_dat` |
| `41_build_dat.sh` | `my_k` | `pack_dat_from_custom_dir` |
| `41_build_dat.sh` | `pack_dat` | `pack_dat_orig_size` |
| `41_build_dat.sh` | `pack_dat_my` | `pack_dat_custom_size` |
| `41_build_dat.sh` | `pack_dat_new` | `pack_dat_auto_size` |
| `42_build_br.sh` | `my7` | `menu_build_br` |
| `42_build_br.sh` | `my_imgbr` | `pack_br_from_img_dir` |
| `42_build_br.sh` | `my_kbr` | `pack_br_from_dat_dir` |
| `43_convert.sh` | `konv_img (nested)` | `convert_raw_to_sparse_in_dir` |
| `43_convert.sh` | `konv_img (nested)` | `convert_sparse_to_raw_in_dir` |
| `43_convert.sh` | `my8` | `menu_convert` |
| `50_tools.sh` | `my2` | `menu_tools` |
| `51_tools_avb.sh` | `choice_vb` | `choose_vbmeta_file` |
| `51_tools_avb.sh` | `extract_key` | `extract_avb_key` |
| `51_tools_avb.sh` | `gen_key` | `generate_avb_key` |
| `51_tools_avb.sh` | `pvbm` | `apply_vbmeta_patch` |
| `51_tools_avb.sh` | `read_avb` | `menu_avb` |
| `51_tools_avb.sh` | `true_vb` | `read_vbmeta_flags` |
| `51_tools_avb.sh` | `vbmeta` | `patch_vbmeta_in_dir` |
| `51_tools_avb.sh` | `vbmeta_info` | `show_avb_info` |
| `52_tools_images.sh` | `comp_lz4` | `menu_compress` |
| `52_tools_images.sh` | `decomp_lz4` | `menu_decompress` |
| `52_tools_images.sh` | `konv (nested)` | `compress_in_dir` |
| `52_tools_images.sh` | `konv (nested)` | `convert_sin_in_dir` |
| `52_tools_images.sh` | `konv (nested)` | `decompress_in_dir` |
| `52_tools_images.sh` | `part_num` | `choose_compression_format` |
| `52_tools_images.sh` | `resize_img` | `resize_ext4_to_blockcount` |
| `52_tools_images.sh` | `sin_img` | `menu_sin_convert` |
| `53_tools_firmware.sh` | `comp_md5` | `menu_md5` |
| `53_tools_firmware.sh` | `my_ozip` | `menu_ozip` |
| `53_tools_firmware.sh` | `payload` | `menu_payload_extract` |
| `53_tools_firmware.sh` | `qfil_img` | `menu_qfil_merge` |
| `53_tools_firmware.sh` | `split_selekt` | `menu_split_super` |
| `53_tools_firmware.sh` | `split_super` | `split_super_img` |
| `53_tools_firmware.sh` | `ss_ozip` | `ozip_decrypt_in_dir` |
| `53_tools_firmware.sh` | `update_app` | `menu_update_app` |
| `54_tools_vendor.sh` | `aa` | `ofp_choose_region` |
| `60_clean.sh` | `del_papka` | `clean_folder` |
| `60_clean.sh` | `my9` | `menu_clean` |
| `61_uninstall.sh` | `del_unpack` | `menu_uninstall` |
| `61_uninstall.sh` | `reb` | `reboot_device` |

`a_atr` keeps its own local `my_d` and `check_d` (they used to shadow the menu functions of the same name once `a_atr` had been sourced).

## Where the other functions are

The table above holds only the functions that 5.39 already had. Everything else is indexed by the
module itself: the line `# Functions: ...` at the top of each `menu.d/*.sh` lists exactly the
functions that module defines (`tests/test-refs.sh` fails when the list and the code disagree).

New in 5.40, so not in the table: `main_menu` (in `menu`, the entry point), the folders and settings
helpers `uka_*` (`00_env.sh`), the language loader `uka_lang_*` (`01_lang.sh`), Settings (`11_settings.sh`),
boot images through `abr` (`20_boot.sh`), the `sdat_*` helpers on top of sdat-tools (`34_sdat.sh`),
and in `10_common.sh` the colour helpers `c_*` and `uka_pick`, in `61_uninstall.sh` `uka_ask_yn`.

The texts the functions print are not in the code at all: they are `binary/lang/*.lang`, see
"Languages" in the README.
