# __enhancd::history::pick <kind> <query> sets the candidates from the log
# in _ENHANCD_PICKED, and the missing dirs to forget after cd in
# _ENHANCD_FORGET. kind is history, home or mru (see enhancd.awk).
__enhancd::history::pick()
{
  local out log="${ENHANCD_DIR}/enhancd.log"
  _ENHANCD_PICKED=""
  _ENHANCD_FORGET=""

  # With the zoxide backend the dirs and their order come from zoxide: its
  # frecency order is what mru wants, and it knows no dir that is gone
  if ${ENHANCD_HISTORY_ZOXIDE_BACKEND}; then
    case "${1}" in
      home)
        _ENHANCD_PICKED="$(
          {
            printf '%s\n' "${HOME}"
            __enhancd::history::zoxide_list
          } \
            | __enhancd::command::awk '!seen[$0]++' \
            | __enhancd::filter::exists \
            | __enhancd::history::abbrev
        )"
        ;;
      mru)
        _ENHANCD_PICKED="$(
          __enhancd::history::zoxide_list \
            | __enhancd::command::awk '!seen[$0]++' \
            | __enhancd::filter::exists \
            | head -n "${ENHANCD_HYPHEN_NUM:-10}" \
            | __enhancd::history::abbrev
        )"
        ;;
      history)
        _ENHANCD_PICKED="$(
          __enhancd::history::zoxide_list "${2:-}" \
            | __enhancd::filter::exists \
            | __enhancd::history::abbrev
        )"
        ;;
      *)
        printf 'enhancd: pick: unknown kind: %s\n' "${1}" >&2
        return 1
        ;;
    esac
    return $(( ${#_ENHANCD_PICKED} == 0 ))
  fi

  # The list of the log goes through pipes only: held in a variable of
  # this shell, a long one is slow to pass around. find fails when any dir
  # is missing; with pipefail set by the user, that would fail it all.
  out="$(
    {
      __enhancd::core list "${log}" </dev/null | __enhancd::filter::exists || true
    } | __enhancd::core narrow "${1}" "${PWD}" "${log}" "${2}"
  )" || return 1

  # The candidates, then an empty line and the dirs to forget, if any
  case "${out}" in
    $'\n'*)
      _ENHANCD_FORGET="${out#$'\n'}"
      ;;
    *$'\n\n'*)
      _ENHANCD_PICKED="${out%%$'\n\n'*}"
      _ENHANCD_FORGET="${out#*$'\n\n'}"
      ;;
    *)
      _ENHANCD_PICKED="${out}"
      ;;
  esac
}

# __enhancd::history::zoxide_list [query] prints the dirs from zoxide,
# excluding the current dir, optionally filtered by query
__enhancd::history::zoxide_list()
{
  if [[ -n ${1:-} ]]; then
    command zoxide query --list --exclude "${PWD}" -- "${1}" 2>/dev/null
  else
    command zoxide query --list --exclude "${PWD}" 2>/dev/null
  fi
}

# __enhancd::history::abbrev shows HOME as ~ when ENHANCD_USE_ABBREV is true
__enhancd::history::abbrev()
{
  if ${ENHANCD_USE_ABBREV}; then
    __enhancd::command::awk '
      BEGIN { home = ENVIRON["HOME"] }
      {
        if (home != "" && home != "/") {
          if (length($0) == length(home) && index($0, home) == 1) {
            print "~"
            next
          }
          if (length($0) > length(home) && index($0, home "/") == 1) {
            print "~" substr($0, length(home) + 1)
            next
          }
        }
        print
      }'
  else
    command cat
  fi
}

# __enhancd::history::select prints the dir picked from _ENHANCD_PICKED
__enhancd::history::select()
{
  local selected

  if [[ -z ${_ENHANCD_PICKED} ]]; then
    echo "no entry" >&2
    return 1
  fi
  selected="$(__enhancd::filter::interactive "${_ENHANCD_PICKED}")" || return ${?}

  # ENHANCD_USE_ABBREV shows HOME as ~ in the candidates
  if ${ENHANCD_USE_ABBREV}; then
    case "${selected}" in
      "~" | "~/"*)
        selected="${HOME}${selected#\~}"
        ;;
    esac
  fi
  echo "${selected}"
}
