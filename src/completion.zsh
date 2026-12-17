# Tab completion for cd, as in enhancd v1 and v2 and removed from v3:
# typing cd<Tab><Tab> opens the history picker and puts the chosen directory
# on the command line. Set ENHANCD_COMPLETION_KEYBIND to another key, or to
# "none" to turn the binding off.

export ENHANCD_COMPLETION_KEYBIND="${ENHANCD_COMPLETION_KEYBIND:-^I}"

__enhancd::completion::cd()
{
  setopt localoptions noshwordsplit noksh_arrays noposixbuiltins
  local default_widget=${fzf_default_completion:-expand-or-complete}
  local lbuf=${LBUFFER} prefix="" cmd="" arg="" selected kind query

  if [[ ${lbuf} =~ '^([[:space:]]*)([^[:space:]]+)[[:space:]]*(.*)$' ]]; then
    prefix=${match[1]}
    cmd=${match[2]}
    arg=${match[3]}
  fi

  # Complete only cd arguments; everything else keeps its own completion
  if [[ -z ${cmd} ]] || [[ ${cmd} != "${ENHANCD_COMMAND:-cd}" && ${cmd} != cd ]] \
     || (( ${+functions[__enhancd::history::pick]} == 0 )); then
    zle "${default_widget}"
    return
  fi

  # Bare "cd": let the regular completion add the separating space first
  if [[ -z ${arg} && ${lbuf} != *[[:space:]] ]]; then
    zle "${default_widget}"
    return
  fi

  # Explicit paths and options keep regular completion
  if [[ ${arg} == [./~$-]* ]]; then
    zle "${default_widget}"
    return
  fi

  if [[ -z ${arg} ]]; then
    kind=home
    query=""
  else
    kind=history
    query=${arg}
  fi

  __enhancd::history::pick "${kind}" "${query}"
  selected="$(__enhancd::history::select 2>/dev/null)" || {
    zle "${default_widget}"
    return
  }
  [[ -n ${selected} ]] || { zle "${default_widget}"; return; }

  selected="${selected/#\~/${HOME}}"
  [[ ${selected} == */ ]] || selected+="/"
  LBUFFER="${prefix}${cmd} ${(q)selected}"
  CURSOR=${#LBUFFER}
  zle redisplay
}

# Bind the widget. zsh-vi-mode resets the keymaps when it initializes, so
# init.sh also appends this to zvm_after_init_commands when zsh-vi-mode is
# loaded.
__enhancd::completion::bind()
{
  [[ -o interactive ]] || return 0
  (( ${+widgets} )) || return 0
  zle -N __enhancd::completion::cd
  bindkey -M viins "${ENHANCD_COMPLETION_KEYBIND}" __enhancd::completion::cd
  bindkey -M emacs "${ENHANCD_COMPLETION_KEYBIND}" __enhancd::completion::cd
}

if [[ ${ENHANCD_COMPLETION_KEYBIND} != "none" ]]; then
  if (( ${+zvm_after_init_commands} )); then
    zvm_after_init_commands+=(__enhancd::completion::bind)
  fi
  __enhancd::completion::bind
fi
