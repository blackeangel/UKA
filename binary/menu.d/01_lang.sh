# ============================================================================
# menu.d/01_lang.sh
# Translations
#
# Texts live in lang/<code>.lang next to the tools ($UKA_BIN/lang), one file per
# language, one "KEY=value" line per text. A key becomes the variable M_<KEY>:
#
#     echo "$M_main_exit"                       # plain text
#     printf "$M_free_space\n" "$free"          # text with %s placeholders
#
# lang/en.lang is always loaded first, so a language file may be incomplete: every
# missing text falls back to English. Values are data, never code: the loader does
# not evaluate them. Rules for translators are at the top of lang/en.lang.
#
# Adding a language = copy lang/en.lang to lang/<code>.lang, translate the values,
# set LANG_NAME. Nothing else has to change.
#
# Functions: uka_lang_load_file, uka_lang_detect, uka_lang_init, uka_lang_menu
# ============================================================================

# uka_lang_load_file FILE -> defines M_<KEY> for every KEY=value line
uka_lang_load_file() {
  [ -r "$1" ] || return 1
  while IFS= read -r _ll_l || [ -n "$_ll_l" ]; do
    case $_ll_l in
      '' | '#'*) continue ;;
    esac
    _ll_k=${_ll_l%%=*}
    _ll_v=${_ll_l#*=}
    case $_ll_k in
      '' | *[!A-Za-z0-9_]*) continue ;;
    esac
    eval "M_$_ll_k=\$_ll_v"
  done <"$1"
  return 0
}

# uka_lang_detect -> prints the language code to use
#   UKA_LANG (environment), saved setting, Android/system locale, else en
uka_lang_detect() {
  for _ld_c in "$UKA_LANG" "$(uka_conf_get lang)" \
    "$(getprop persist.sys.locale 2>/dev/null)" "$(getprop ro.product.locale 2>/dev/null)" \
    "$LC_ALL" "$LC_MESSAGES" "$LANG"; do
    [ -n "$_ld_c" ] || continue
    case $_ld_c in
      C | POSIX) continue ;;
    esac
    # ru-RU, ru_RU.UTF-8, zh-Hans-CN -> ru, ru, zh
    _ld_c=${_ld_c%%[-_.@]*}
    _ld_c=$(printf '%s' "$_ld_c" | busybox tr 'A-Z' 'a-z')
    case $_ld_c in
      '' | *[!a-z]*) continue ;;
    esac
    if [ -r "$UKA_BIN/lang/$_ld_c.lang" ]; then
      printf '%s\n' "$_ld_c"
      return 0
    fi
  done
  printf 'en\n'
}

# uka_lang_init [CODE] -> loads English, then CODE (default: detected) over it
uka_lang_init() {
  UKA_LANG=${1:-$(uka_lang_detect)}
  uka_lang_load_file "$UKA_BIN/lang/en.lang" || {
    echo "UKA: $UKA_BIN/lang/en.lang is missing" >&2
    return 1
  }
  [ "$UKA_LANG" = en ] || uka_lang_load_file "$UKA_BIN/lang/$UKA_LANG.lang"
  export UKA_LANG
  return 0
}

# uka_lang_menu -> lets the user pick a language; saves it to uka.conf
uka_lang_menu() {
  _lm_codes=
  _lm_names=
  for _lm_f in "$UKA_BIN"/lang/*.lang; do
    [ -r "$_lm_f" ] || continue
    _lm_c=${_lm_f##*/}
    _lm_c=${_lm_c%.lang}
    _lm_n=
    while IFS= read -r _lm_l || [ -n "$_lm_l" ]; do
      case $_lm_l in
        LANG_NAME=*)
          _lm_n=${_lm_l#LANG_NAME=}
          break
          ;;
      esac
    done <"$_lm_f"
    _lm_codes="$_lm_codes $_lm_c"
    _lm_names="$_lm_names|$_lm_c  ${_lm_n:-$_lm_c}"
  done
  echo
  echo "$M_lang_choose"
  echo
  _lm_i=0
  for _lm_c in $_lm_codes; do
    _lm_i=$((_lm_i + 1))
    _lm_n=$(printf '%s' "$_lm_names" | busybox cut -d'|' -f$((_lm_i + 1)))
    if [ "$_lm_c" = "$UKA_LANG" ]; then
      echo "   $_lm_i) $_lm_n  *"
    else
      echo "   $_lm_i) $_lm_n"
    fi
  done
  echo "   0) $M_back"
  echo
  printf '%s' "=> "
  read -r _lm_r
  case $_lm_r in
    '' | 0 | *[!0-9]*) return 0 ;;
  esac
  _lm_i=0
  for _lm_c in $_lm_codes; do
    _lm_i=$((_lm_i + 1))
    if [ "$_lm_i" -eq "$_lm_r" ]; then
      uka_lang_init "$_lm_c"
      uka_conf_set lang "$_lm_c"
      return 0
    fi
  done
  return 0
}
