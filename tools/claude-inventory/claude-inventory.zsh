#!/usr/bin/env zsh
# List every Claude Code instruction and config file, with a content hash so
# identical copies sort together. Read-only: prints paths and hashes, never contents.

emulate -R zsh
setopt pipe_fail

prog=${0:t:r}

usage() {
  cat <<EOF
usage: $prog [DIR...]

List the instruction and config files Claude Code uses: your own, those of every
project recorded in ~/.claude.json, and those of every project under each DIR
(default: ~/src).

Prints tab-separated columns, sorted by hash:
  hash   first 10 characters of the git blob hash; "-" if the file can't be read
  path   where Claude Code finds the file
  target the real file, only when the path goes through a symlink

  -h, --help  show this help
EOF
}

dirs=()
while (( $# )); do
  case $1 in
    -h|--help) usage; exit 0 ;;
    --) shift; dirs+=("$@"); break ;;
    -*) print -ru2 -- "$prog: unknown option: $1"; usage >&2; exit 2 ;;
    *) dirs+=("$1") ;;
  esac
  shift
done

(( $+commands[git] )) || { print -ru2 -- "$prog: git is not on PATH"; exit 1 }

for d in $dirs; do
  [[ -d $d ]] || { print -ru2 -- "$prog: not a folder: $d"; exit 1 }
done
(( $#dirs )) || dirs=(~/src(N/))

# CLAUDE_CONFIG_DIR moves both ~/.claude and ~/.claude.json
config=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
state=${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json

if [[ -f $state ]]; then
  if (( $+commands[jq] )); then
    dirs+=(${(f)"$(jq -r '.projects // {} | keys[]' $state)"}) ||
      print -ru2 -- "$prog: couldn't read the projects in $state"
  else
    print -ru2 -- "$prog: jq is not on PATH, so skipping the projects recorded in $state"
  fi
fi

typeset -A root_of  # file -> the folder it was found from

add() {  # add ROOT FILE...
  local root=$1 f; shift
  for f; do (( ${+root_of[$f]} )) || root_of[$f]=$root; done
}

# The files in one .claude folder. Follows symlinks, because shared rules and
# skills are often linked in. Looks only where instructions live, so it never
# walks session data or worktrees.
scan_config() {  # scan_config ROOT CONFIG_DIR
  local root=$1 c=$2 sub
  add $root $c/{CLAUDE,CLAUDE.local,AGENTS}.md(N) $c/settings*.json(N)
  for sub in rules output-styles agents commands; do
    [[ -d $c/$sub ]] || continue
    add $root ${(0)"$(find -L $c/$sub ! -type d -name '*.md' -print0)"}
  done
  [[ -d $c/skills ]] &&
    add $root ${(0)"$(find -L $c/skills -name .trash -prune -o ! -type d -name SKILL.md -print0)"}
}

# Everything below a project folder. Doesn't follow symlinks outside .claude,
# so links such as Nix's ./result aren't searched.
scan_tree() {
  local root=$1 f
  for f in ${(0)"$(find $root \( -name node_modules -o -name .git \) -prune -o \
      -name .claude -prune -print0 -o ! -type d \( -name CLAUDE.md -o \
      -name CLAUDE.local.md -o -name AGENTS.md -o -name .mcp.json \) -print0)"}; do
    if [[ ${f:t} == .claude ]]; then scan_config $root $f; else add $root $f; fi
  done
}

[[ -d $config ]] && scan_config $config $config
# Files directly in the home folder apply to every project below it
add $HOME $HOME/{CLAUDE,CLAUDE.local,AGENTS}.md(N)

roots=()
for d in ${(ou)dirs:a}; do
  [[ -d $d && $d != / && $d != $HOME ]] || continue
  # Skip folders an earlier root covers, unless scan_tree would have pruned them
  for r in $roots; do
    [[ $d == $r/* && ! ${d#$r}/ =~ '/(node_modules|\.git|\.claude)/' ]] && continue 2
  done
  roots+=($d)
  scan_tree $d
done

for f in ${(k)root_of}; do
  hash=$(git hash-object --no-filters -- $f 2>/dev/null) || hash=-
  root=$root_of[$f]
  line="${hash[1,10]}"$'\t'"$f"
  real=${f:A}
  [[ $real == ${root:A}${f#$root} ]] || line+=$'\t'"$real"
  print -r -- $line
done | sort
