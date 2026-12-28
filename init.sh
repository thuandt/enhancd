#!/bin/bash
# vim: ft=zsh

# Exit early if not in an interactive terminal
if [[ ! -t 0 ]]; then
  return 2>/dev/null || exit
fi

export ENHANCD_ROOT
export ENHANCD_COMMAND
export ENHANCD_FILTER
export ENHANCD_DIR="${ENHANCD_DIR:-$HOME/.enhancd}"
export ENHANCD_ENABLE_DOUBLE_DOT="${ENHANCD_ENABLE_DOUBLE_DOT:-true}"
export ENHANCD_ENABLE_SINGLE_DOT=${ENHANCD_ENABLE_SINGLE_DOT:-true}
export ENHANCD_ENABLE_HYPHEN="${ENHANCD_ENABLE_HYPHEN:-true}"
export ENHANCD_ENABLE_HOME="${ENHANCD_ENABLE_HOME:-true}"
export ENHANCD_ARG_DOUBLE_DOT="${ENHANCD_ARG_DOUBLE_DOT:-..}"
export ENHANCD_ARG_SINGLE_DOT="${ENHANCD_ARG_SINGLE_DOT:-.}"
export ENHANCD_ARG_HYPHEN="${ENHANCD_ARG_HYPHEN:--}"
export ENHANCD_ARG_HOME="${ENHANCD_ARG_HOME:-}"
export ENHANCD_HYPHEN_NUM="${ENHANCD_HYPHEN_NUM:-10}"
export ENHANCD_USE_ABBREV="${ENHANCD_USE_ABBREV:-false}"
export ENHANCD_LOG_LIMIT
export ENHANCD_IGNORE
export ENHANCD_FORGET

export ENHANCD_HISTORY_ZOXIDE_BACKEND="${ENHANCD_HISTORY_ZOXIDE_BACKEND:-false}"

if [[ -n ${BASH_VERSION} ]]; then
  # BASH
  ENHANCD_ROOT="$(builtin cd "$(command dirname "${BASH_SOURCE}")" && pwd)"
elif [[ -n ${ZSH_VERSION} ]]; then
  # ZSH
  # The Zsh Plugin Standard's $0 handling: a plugin manager that copies
  # plugins elsewhere passes the original path in ZERO
  0="${ZERO:-${${0:#$ZSH_ARGZERO}:-${(%):-%N}}}"
  0="${${(M)0:#/*}:-$PWD/$0}"
  ENHANCD_ROOT="${0:A:h}"
  # Complete __enhancd::cd, which cd is an alias of, as cd.
  # Set _comps directly instead of calling compdef: plugin managers such as
  # Zinit replace compdef while loading a deferred plugin, only recording the
  # call for a later replay that can run before the plugin loads. When
  # compinit has not run yet, wait for the first prompt, when .zshrc has
  # finished, and register once _comps exists.
  if (( ${+_comps} )); then
    _comps[__enhancd::cd]=_cd
  else
    __enhancd::compdef()
    {
      (( ${+_comps} )) || return 0
      _comps[__enhancd::cd]=_cd
      add-zsh-hook -d precmd __enhancd::compdef
      unfunction __enhancd::compdef
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook precmd __enhancd::compdef
  fi
fi

export _ENHANCD_VERSION="$(command cat "${ENHANCD_ROOT}/VERSION" 2>/dev/null)"

# Append the zoxide version when the zoxide history backend is enabled.
# Without zoxide there is no zoxide backend: the log is used instead
if ${ENHANCD_HISTORY_ZOXIDE_BACKEND} && ! command -v zoxide &>/dev/null; then
  export ENHANCD_HISTORY_ZOXIDE_BACKEND=false
fi
if ${ENHANCD_HISTORY_ZOXIDE_BACKEND}; then
  export _ENHANCD_VERSION="$_ENHANCD_VERSION ($(command zoxide --version))"
fi

# core files
for src in ${ENHANCD_ROOT}/src/*.sh
do
  source "${src}"
done

# tab completion of cd (zsh only)
if [[ -n ${ZSH_VERSION} ]]; then
  source "${ENHANCD_ROOT}/src/completion.zsh"
fi

# make a log file and a root directory
if [[ ! -d ${ENHANCD_DIR} ]]; then
  mkdir -p "${ENHANCD_DIR}"
fi
# With the zoxide backend there is no log to make
if [[ ! -f ${ENHANCD_DIR}/enhancd.log ]] && ! ${ENHANCD_HISTORY_ZOXIDE_BACKEND}; then
  touch "${ENHANCD_DIR}/enhancd.log"
fi

# expose as command
: "${ENHANCD_COMMAND:=cd}"

if [[ -n ${ZSH_VERSION} ]]; then
  eval "${ENHANCD_COMMAND}"'() { __enhancd::cd "$@"; }'
  (( $+functions[compdef] )) && compdef _cd "${ENHANCD_COMMAND}"
else
  eval "alias ${ENHANCD_COMMAND}=__enhancd::cd"
fi

# Set the filter if empty
if [[ -z ${ENHANCD_FILTER} ]]; then
  ENHANCD_FILTER="fzy:fzf:peco:sk:zf"
fi
