# Mosaiku para zsh: sugerencias mientras escribes, órdenes en color y el prompt. Se carga desde ~/.zshrc
[[ -o interactive ]] || return 0
zmodload zsh/datetime
autoload -Uz add-zsh-hook add-zle-hook-widget

# ---- lo básico, solo si nadie lo configuró antes
if (( ! $+functions[compdef] )); then
  mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}"
  autoload -Uz compinit && compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zcompdump"
  zstyle ':completion:*' menu select
  zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
  bindkey -e
  bindkey '^[[H' beginning-of-line '^[[F' end-of-line '^[[3~' delete-char '^[[1;5C' forward-word '^[[1;5D' backward-word
elif [[ $(bindkey -lL main) == *viins* ]] && ! grep -qsE 'bindkey -v|vi-mode' ~/.zshrc; then
  bindkey -e      # con EDITOR=nvim, zsh se pasa solo a las teclas de vi: aquí nadie lo pidió
fi
if (( ! SAVEHIST )); then
  HISTFILE=${HISTFILE:-$HOME/.zsh_history} HISTSIZE=50000 SAVEHIST=50000
  setopt share_history hist_ignore_dups hist_ignore_space
fi

# Zen en primer plano hace esperar a gh y a xdg-open hasta que se cierra: el lanzador de mosaiku abre y vuelve enseguida (solo si nadie puso otro navegador)
if [[ -x $HOME/.local/bin/mosaiku-browser ]]; then
  : ${BROWSER:=$HOME/.local/bin/mosaiku-browser}
  : ${GH_BROWSER:=$BROWSER}
  export BROWSER GH_BROWSER
fi

# ---- sugerencias, colores y búsqueda en el historial con las flechas (en este orden)
: ${ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE:='fg=8'}
for _m in zsh-autosuggestions:_zsh_autosuggest_start zsh-syntax-highlighting:_zsh_highlight zsh-history-substring-search:history-substring-search-up; do
  _f=/usr/share/zsh/plugins/${_m%:*}/${_m%:*}.zsh
  if (( ! $+functions[${_m#*:}] )) && [[ -r $_f ]]; then
    source $_f
    [[ $_m == *substring* ]] && bindkey '^[[A' history-substring-search-up '^[OA' history-substring-search-up '^[[B' history-substring-search-down '^[OB' history-substring-search-down
  fi
done
unset _m _f

# ---- el prompt. Hay cinco y se eligen en Ajustes, Terminal; el elegido se lee en cada turno, así que cambia también en lo ya abierto
#   ruta      ~/Pr/c/carpeta on rama !2 $                    took 8s at 17:25:56
#   minimo    carpeta rama* ❯
#   lineas    ╭─ ~/Pr/c/carpeta on rama !2   y debajo   ╰─ ❯
#   bloques   la carpeta y la rama en dos bloques de color, unidos por una flecha
#   capsulas  lo mismo en cápsulas sueltas, y otra roja si algo falló
if (( $+functions[p10k] || $+functions[prompt_powerlevel9k_setup] )); then
  # ya hay un Powerlevel10k con su aspecto: solo cambia el signo
  typeset -g POWERLEVEL9K_PROMPT_CHAR_{OK,ERROR}_VIINS_CONTENT_EXPANSION='\$'
  return 0
fi

typeset -g _mk_dir _mk_git _mk_mark _mk_took _mk_from _mk_fd _mk_style=ruta _mk_ink=0 _mk_sign _mk_bad _mk_branch
typeset -gA _mk_n

# cada carpeta de en medio, con las letras justas para no confundirse con sus vecinas; la última y los repositorios, enteros
_mk_path() {
  emulate -L zsh -o extended_glob
  local -a parts=("${(@s:/:)${PWD/#$HOME/~}}") same
  local base part short out i n
  for (( i = 1; i <= $#parts; i++ )); do
    part=$parts[i]
    if (( i == 1 )); then
      base=${${part:#\~}:+$part} out="%B%F{12}${part//\%/%%}%f%b"
      [[ $part == '~' ]] && base=$HOME
      continue
    fi
    if (( i == $#parts )) || [[ -e $base/$part/.git ]]; then
      out+="%F{4}/%B%F{12}${part//\%/%%}%f%b"
    else
      for (( n = 1; n < $#part; n++ )); do
        short=${part[1,n]}
        same=($base/${(b)short}*(N/Y2))
        (( $#same < 2 )) && break
      done
      out+="%F{4}/%F{8}${${part[1,n]}//\%/%%}%f"
    fi
    base+=/$part
  done
  [[ $PWD == / ]] && out='%B%F{12}/%f%b'
  _mk_dir=$out
}

# git se pregunta aparte: en un repositorio enorme el prompt sale igual y la rama llega después
_mk_ask() {
  [[ -n $_mk_fd ]] && { zle -F $_mk_fd; exec {_mk_fd}<&-; _mk_fd= }
  exec {_mk_fd}< <(command git --no-optional-locks status --porcelain=v2 --branch 2>/dev/null)
  zle -F $_mk_fd _mk_hear
}
_mk_hear() {
  emulate -L zsh
  local all line head oid ahead behind out
  local -i new=0 staged=0 dirty=0 clash=0
  IFS= read -r -d '' -u $1 all
  zle -F $1; exec {_mk_fd}<&-; _mk_fd=
  for line in ${(f)all}; do
    case $line in
      '# branch.oid '*) oid=${line##* } ;;
      '# branch.head '*) head=${line#\# branch.head } ;;
      '# branch.ab '*) ahead=${${line#*+}%% *} behind=${line##*-} ;;
      '? '*) new+=1 ;;
      'u '*) clash+=1 ;;
      [12]' '*) [[ $line[3] != . ]] && staged+=1; [[ $line[4] != . ]] && dirty+=1 ;;
    esac
  done
  [[ $head == '(detached)' ]] && head=@${oid[1,8]}
  _mk_branch=${head//\%/%%}
  _mk_n=(behind ${behind:-0} ahead ${ahead:-0} clash $clash staged $staged dirty $dirty new $new)
  out=$_mk_git
  _mk_shape
  [[ $out == $_mk_git ]] && return
  zle && zle reset-prompt
}

# la rama con lo que haya pendiente, a la manera del prompt elegido
_mk_shape() {
  emulate -L zsh
  local b=$_mk_branch plain=
  _mk_git=
  (( _mk_n[behind] )) && plain+=" <$_mk_n[behind]"
  (( _mk_n[ahead] )) && plain+=" >$_mk_n[ahead]"
  case $_mk_style in
    minimo)
      [[ -n $b ]] && _mk_git=" %F{8}$b%f"
      [[ -n $b ]] && (( _mk_n[clash] + _mk_n[staged] + _mk_n[dirty] + _mk_n[new] )) && _mk_git+="%F{3}*%f" ;;
    bloques|capsulas)
      (( _mk_n[clash] )) && plain+=" ~$_mk_n[clash]"
      (( _mk_n[staged] )) && plain+=" +$_mk_n[staged]"
      (( _mk_n[dirty] )) && plain+=" !$_mk_n[dirty]"
      (( _mk_n[new] )) && plain+=" ?$_mk_n[new]"
      if [[ $_mk_style == bloques ]]; then
        _mk_git=$'%k%F{4}\ue0b0%f'
        [[ -n $b ]] && _mk_git=$'%K{2}%F{4}\ue0b0'"%F{$_mk_ink} $b$plain "$'%k%F{2}\ue0b0%f'
      elif [[ -n $b ]]; then
        _mk_git=$' %F{2}\ue0b6%K{2}'"%F{$_mk_ink}$b$plain"$'%k%F{2}\ue0b4%f'
      fi ;;
    *)
      [[ -n $b ]] || return
      _mk_git=" on %F{2}$b$plain"
      (( _mk_n[clash] )) && _mk_git+=" %F{1}~$_mk_n[clash]"
      (( _mk_n[staged] )) && _mk_git+=" %F{3}+$_mk_n[staged]"
      (( _mk_n[dirty] )) && _mk_git+=" %F{3}!$_mk_n[dirty]"
      (( _mk_n[new] )) && _mk_git+=" %F{6}?$_mk_n[new]"
      _mk_git+=%f ;;
  esac
}

_mk_start() { _mk_from=$EPOCHREALTIME }
_mk_turn() {
  local -i code=$? s=0
  local t=
  _mk_mark="%F{$(( code ? 1 : 2 ))}"
  [[ -n $_mk_from ]] && s=$(( EPOCHREALTIME - _mk_from ))
  _mk_from=
  (( s >= 86400 )) && t+="$(( s / 86400 ))d "
  (( s >= 3600 )) && t+="$(( s / 3600 % 24 ))h "
  (( s >= 60 )) && t+="$(( s / 60 % 60 ))m "
  _mk_took=
  (( s >= 3 )) && _mk_took="took %F{3}${t}$(( s % 60 ))s%f "
  local style= tone= chosen=$HOME/.local/state/mosaiku/prompt
  [[ -r $chosen ]] && read -r style tone < $chosen
  _mk_style=${style:-ruta} _mk_ink=0 _mk_sign='%(!.#.❯)' _mk_bad=
  [[ $tone == light ]] && _mk_ink=15        # letras sobre color: en claro, el negro de la paleta no se leería
  _mk_shape
  case $_mk_style in
    minimo) PROMPT='%B%F{12}%1~%f%b${_mk_git} ${_mk_mark}${_mk_sign}%f ' ;;
    lineas) _mk_path; PROMPT=$'%F{8}╭─%f ${_mk_dir}${_mk_git}\n%F{8}╰─%f ${_mk_mark}${_mk_sign}%f ' ;;
    bloques)
      (( code )) && _mk_bad="%F{1}$code%f "
      PROMPT='%K{4}%F{${_mk_ink}} %(4~|…/%3~|%~) ${_mk_git} ${_mk_bad}' ;;
    capsulas)
      (( code )) && _mk_bad=$' %F{1}\ue0b6%K{1}'"%F{$_mk_ink}$code"$'%k%F{1}\ue0b4%f'
      PROMPT=$'%F{4}\ue0b6%K{4}%F{${_mk_ink}}%(4~|…/%3~|%~)%k%F{4}\ue0b4%f${_mk_git}${_mk_bad} ' ;;
    *) _mk_path; _mk_sign='%(!.#.$)'; PROMPT='${_mk_dir}${_mk_git} ${_mk_mark}${_mk_sign}%f ' ;;
  esac
  RPROMPT='${VIRTUAL_ENV:+"%F{6}${VIRTUAL_ENV:t}%f "}${_mk_took}at %F{6}%*%f'
  [[ $_mk_style == minimo ]] && RPROMPT='${VIRTUAL_ENV:+"%F{6}${VIRTUAL_ENV:t}%f "}${_mk_took}'
  _mk_ask
}
_mk_moved() { _mk_branch= _mk_n=() }
# al dar Intro, lo ya escrito se queda solo con el signo: la pantalla se llena de órdenes, no de rutas
_mk_fold() {
  PROMPT='${_mk_mark}${_mk_sign}%f ' RPROMPT=
  zle reset-prompt
}
export VIRTUAL_ENV_DISABLE_PROMPT=1
setopt prompt_subst
add-zsh-hook preexec _mk_start
add-zsh-hook precmd _mk_turn
add-zsh-hook chpwd _mk_moved
zle -N _mk_fold
add-zle-hook-widget line-finish _mk_fold
