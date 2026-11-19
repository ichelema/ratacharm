#!/usr/bin/env bash
# rrdoc.sh - look up the RatatuiRuby API in the installed ratatui_ruby gem.
#
# Usage:
#   rrdoc.sh NAME             RDoc (via ri), Ruby source, RBS signature and,
#                             when the method calls a native _function, the
#                             Rust implementation. NAME can be
#                             RatatuiRuby.poll_event, Frame#render_widget,
#                             RatatuiRuby::Widgets::Paragraph, Paragraph,
#                             line_count, ...
#   rrdoc.sh --guide [PAGE]   list the doc/ guides, or print one (async,
#                             concepts/async, troubleshooting/tui_output, ...)
#   rrdoc.sh --search REGEX   case-insensitive search in the guides and in the
#                             RDoc comments of the gem
#   rrdoc.sh --examples [RE]  list the upstream examples (dirs matching RE)
#
# The gem is the one Bundler resolves for this project (Gemfile.lock).
# Environment: RATATUI_RUBY_GEM (gem dir), RATATUI_RUBY_SRC (upstream clone,
# needed for guides and examples), XDG_CACHE_HOME (ri data cache).
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# The project is the current directory, so the skill also works when it is
# installed as a user skill outside the project.
ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
SRC=${RATATUI_RUBY_SRC:-/mnt/data/Sviluppo/Progetti/Vendor/20261023_RatatuiRuby}
BODY_MAX=60

die() { echo "rrdoc: $*" >&2; exit 2; }

# ri and rdoc are not in the bundle: run them outside Bundler.
nobundle() {
  local unset=() v
  for v in $(compgen -e); do [[ $v == BUNDLE* || $v == RUBYOPT || $v == RUBYLIB ]] && unset+=(-u "$v"); done
  env "${unset[@]}" PATH="${BUNDLER_ORIG_PATH:-$PATH}" "$@"
}

GEM=${RATATUI_RUBY_GEM:-$(cd "$ROOT" && nobundle bundle info --path ratatui_ruby 2>/dev/null || true)}
if [[ -z $GEM || ! -d $GEM/lib ]]; then
  # no bundle with ratatui_ruby here: fall back to the newest installed gem
  GEM=$(nobundle ruby -e 'print Gem::Specification.find_by_name("ratatui_ruby").gem_dir' 2>/dev/null || true)
  [[ -n $GEM && -d $GEM/lib ]] || die "ratatui_ruby gem not found (no bundle in $ROOT, no installed gem); set RATATUI_RUBY_GEM"
  echo "!! no Gemfile with ratatui_ruby in $ROOT: using the newest installed gem" >&2
fi
VERSION=$(basename "$GEM" | sed -E 's/^ratatui_ruby-([0-9][^-]*).*/\1/')
RI_DIR=${XDG_CACHE_HOME:-$HOME/.cache}/ratatui-ruby-ri/$(basename "$GEM")

header() {
  local src_note="guides: no upstream clone at $SRC"
  if [[ -d $SRC/doc ]]; then
    local tag
    tag=$(git -C "$SRC" describe --tags --exact-match 2>/dev/null || echo "not on a tag")
    if [[ $tag == "v$VERSION" ]]; then src_note="guides: $SRC ($tag)"
    else src_note="!! guides: $SRC is at '$tag', the gem is v$VERSION: guides may not match"; fi
  fi
  echo "== ratatui_ruby $VERSION ($GEM)"
  echo "== $src_note"
}

ensure_ri() {
  [[ -f $RI_DIR/cache.ri ]] && return 0
  mkdir -p "$RI_DIR"
  nobundle rdoc --ri --quiet --op "$RI_DIR" --force-output "$GEM/lib" >/dev/null 2>&1 \
    || { rm -rf "$RI_DIR"; die "rdoc --ri failed for $GEM/lib"; }
}

ri_show() { # ri output without the "(from <dir>)" block
  nobundle ri --no-pager -f markdown -d "$RI_DIR" "$1" 2>&1 | awk '
    /^\(from$/ { skip = 1; next }
    skip && /\)$/ { skip = 0; next }
    skip { next }
    { print }'
}

# Print a Ruby or Rust definition: from the matching line to the line that
# closes it at the same indentation ("end" or "}"), at most BODY_MAX lines.
print_block() { # print_block FILE LINE
  awk -v start="$2" -v max="$BODY_MAX" '
    NR < start { next }
    NR == start {
      match($0, /^[ \t]*/); ind = substr($0, 1, RLENGTH); print; n = 0
      # one-line forms: endless def, def ...; end, fn ... { ... }
      if ($0 ~ /def [^(]*(\([^)]*\))? *=[^=>~]/ || $0 ~ /; *end[ \t]*$/ || $0 ~ /\{.*\}[ \t]*$/) exit
      next
    }
    {
      print
      if (substr($0, 1, length(ind)) == ind && substr($0, length(ind) + 1) ~ /^(end|\})([ \t;,)]|$)/) exit
      if (++n >= max) { print "    ... (truncated)"; exit }
    }' "$1"
}

class_names() { # all class/module names known to ri
  nobundle ri --list -d "$RI_DIR" 2>/dev/null
}

# Resolve NAME to ri queries. Prints one name per line.
resolve() {
  local name=$1
  if [[ $name =~ ^[A-Z][A-Za-z0-9]*$ ]]; then
    class_names | grep -E "(^|::)${name}$" || true
  elif [[ $name =~ ^[A-Z][A-Za-z0-9]*([.#].+)$ && $name != RatatuiRuby* ]]; then
    local cls=${name%%[.#]*} rest c
    rest=${name#"$cls"}
    for c in $(class_names | grep -E "(^|::)${cls}$" || true); do echo "$c$rest"; done
  else
    echo "$name"
  fi
}

# Locate Ruby definitions in the gem for a resolved name and print them,
# then the RBS signatures and the Rust code behind any native call.
show_code() {
  local q=$1 cls meth kind file line natives=""
  if [[ $q == *"#"* ]]; then cls=${q%%#*}; meth=${q#*#}; kind=instance
  elif [[ $q =~ ^(.*[A-Z][A-Za-z0-9]*)\.([a-z_][A-Za-z0-9_]*[?!=]?)$ ]]; then cls=${BASH_REMATCH[1]}; meth=${BASH_REMATCH[2]}; kind=singleton
  elif [[ $q =~ ^[A-Z] ]]; then cls=$q; meth=""; kind=class
  else cls=""; meth=$q; kind=any; fi
  local last=${cls##*::}

  echo; echo "==== RUBY SOURCE: $q"
  local defs=()
  if [[ $kind == class ]]; then
    mapfile -t defs < <(grep -rnE --include='*.rb' "^[[:space:]]*(class|module) ([A-Za-z:]*::)?${last}\b" "$GEM/lib" || true)
    if ((${#defs[@]})); then printf '  %s\n' "${defs[@]}" | sed "s#$GEM/##"; else echo "  (no class definition found)"; fi
  else
    local re="^[[:space:]]*def (self\.)?${meth//\?/\\?}([[:space:](=]|$)"
    # singleton: also "def meth" in a module that the class extends
    [[ $kind == instance ]] && re="^[[:space:]]*def ${meth//\?/\\?}([[:space:](=]|$)"
    mapfile -t defs < <(grep -rnE --include='*.rb' "$re" "$GEM/lib" || true)
    # singleton: a "def self.meth" wins over "def meth" of other classes
    if [[ $kind == singleton ]]; then
      local selfdefs=() d
      for d in "${defs[@]}"; do [[ $d == *"def self."* ]] && selfdefs+=("$d"); done
      ((${#selfdefs[@]})) && defs=("${selfdefs[@]}")
    fi
    # keep the files that define the class, when it is known
    if [[ -n $last && ${#defs[@]} -gt 1 ]]; then
      local keep=() d
      for d in "${defs[@]}"; do
        file=${d%%:*}
        grep -qE "^[[:space:]]*(class|module) ([A-Za-z:]*::)?${last}\b" "$file" && keep+=("$d")
      done
      ((${#keep[@]})) && defs=("${keep[@]}")
    fi
    # a method that lib.rs binds by its own name is (also) native
    grep -q "\"${meth}\"" "$GEM/ext/ratatui_ruby/src/lib.rs" && natives=" $meth"
    if ((${#defs[@]} == 0)); then
      if [[ -n ${natives// } ]]; then echo "  (no Ruby definition: lib.rs binds \"$meth\" straight to Rust, see NATIVE)"
      else echo "  (no Ruby definition found: attribute, alias or generated method)"; fi
    fi
    local d
    for d in "${defs[@]:0:4}"; do
      file=${d%%:*}; line=${d#*:}; line=${line%%:*}
      echo; echo "-- ${file#"$GEM/"}:$line --"
      local body; body=$(print_block "$file" "$line")
      printf '%s\n' "$body"
      natives+=" $(grep -oE '(RatatuiRuby\.|^|[^A-Za-z0-9_.])_[a-z][a-z0-9_]*' <<<"$body" | grep -oE '_[a-z][a-z0-9_]*' | sort -u | tr '\n' ' ' || true)"
    done
    ((${#defs[@]} > 4)) && echo "  ... $((${#defs[@]} - 4)) more definitions"
  fi

  echo; echo "==== RBS: $q"
  if [[ $kind == class ]]; then
    mapfile -t defs < <(grep -rnE "^[[:space:]]*(class|module) ([A-Za-z:]*::)?${last}\b" "$GEM/sig/ratatui_ruby" || true)
    for d in "${defs[@]:0:2}"; do
      file=${d%%:*}; line=${d#*:}; line=${line%%:*}
      echo "-- ${file#"$GEM/"}:$line --"; print_block "$file" "$line"
    done
    ((${#defs[@]})) || echo "  (no RBS)"
  else
    local out
    out=$(grep -rnE -A3 "^[[:space:]]*def (self\.)?${meth//\?/\\?}:" "$GEM/sig/ratatui_ruby" \
      | awk '/^--$/ { chain = 0; next }
             /\.rbs:[0-9]+:/ { print; chain = 1; next }
             chain && /\.rbs-[0-9]+-[[:space:]]*\|/ { print; next }
             { chain = 0 }' \
      | sed "s#$GEM/##" | head -n 30 || true)
    [[ -n $out ]] && printf '%s\n' "$out" || echo "  (no RBS)"
  fi

  [[ -n ${natives// } ]] || return 0
  local n map target fn modpath f hit fnre
  for n in $(tr ' ' '\n' <<<"$natives" | sort -u); do
    echo; echo "==== NATIVE: $n"
    local maps=()
    # one Rust statement per record, so a binding never borrows the next line's target
    mapfile -t maps < <(awk -v RS=';' -v name="\"$n\"" 'index($0, name) {
        if (match($0, /(function|method)!\([A-Za-z0-9_:]+/)) print substr($0, RSTART, RLENGTH) }' \
      "$GEM/ext/ratatui_ruby/src/lib.rs" | sort -u)
    if ((${#maps[@]} == 0)); then echo "  (no binding for $n in ext/ratatui_ruby/src/lib.rs)"; continue; fi
    for map in "${maps[@]}"; do
      target=${map#*(}; fn=${target##*::}; modpath=${target%::*}
      [[ $modpath == "$target" ]] && modpath=""
      modpath=${modpath//:://}
      echo "  lib.rs binds $n -> $target"
      f=""; hit=""; fnre="^[[:space:]]*(pub(\([a-z]+\))? )?fn ${fn}\b"
      # the module file first, then its directory (pub use re-exports), then all of src
      if [[ -n $modpath ]]; then
        for f in "$GEM/ext/ratatui_ruby/src/$modpath.rs" "$GEM/ext/ratatui_ruby/src/$modpath/mod.rs"; do
          [[ -f $f ]] || continue
          hit=$(grep -nE "$fnre" "$f" | head -n1 || true); [[ -n $hit ]] && { hit="$f:$hit"; break; }
        done
        if [[ -z $hit && -d $GEM/ext/ratatui_ruby/src/$modpath ]]; then
          hit=$(grep -rnE "$fnre" "$GEM/ext/ratatui_ruby/src/$modpath" | head -n1 || true)
        fi
      fi
      [[ -z $hit ]] && hit=$(grep -rnE "$fnre" "$GEM/ext/ratatui_ruby/src" | head -n1 || true)
      if [[ -z $hit ]]; then echo "  (fn $fn not found)"; continue; fi
      f=${hit%%:*}; hit=${hit#*:}; local line=${hit%%:*}
      echo "-- ${f#"$GEM/"}:$line --"
      print_block "$f" "$line"
    done
  done
}

cmd_name() {
  local name=$1 q found=0
  [[ $name =~ ^[A-Za-z_][A-Za-z0-9_:]*([.#][A-Za-z_][A-Za-z0-9_]*[?!=]?)?$ ]] || die "not a Ruby constant or method name: $name"
  header; ensure_ri
  mapfile -t qs < <(resolve "$name")
  if ((${#qs[@]} == 0)); then echo; echo "-- no class or module named $name"; exit 1; fi
  if ((${#qs[@]} > 1)) && [[ $name =~ ^[A-Z][A-Za-z0-9]*$ ]]; then
    echo; echo "-- $name is ambiguous; ask again with the full name:"; printf '  %s\n' "${qs[@]}"; exit 1
  fi
  for q in "${qs[@]}"; do
    echo; echo "==== RDOC: $q"
    local doc; doc=$(ri_show "$q" || true)
    if [[ $doc == "Nothing known about"* && $q =~ [.#]([a-z_][A-Za-z0-9_]*[?!=]?)$ ]]; then
      local short=${BASH_REMATCH[1]} alt
      alt=$(ri_show "$short" || true)
      if [[ $alt != "Nothing known about"* ]]; then
        doc="(not documented as $q; ri entries for $short, e.g. a module that RatatuiRuby extends)"$'\n'"$alt"
      fi
    fi
    printf '%s\n' "$doc"
    show_code "$q"
    found=1
  done
  ((found))
}

guides() { [[ -d $SRC/doc ]] || die "no upstream clone at $SRC (set RATATUI_RUBY_SRC); online: https://github.com/setdef/RatatuiRuby/tree/v$VERSION/doc"; }

cmd_guide() {
  header; guides
  if [[ -z ${1:-} ]]; then
    local f
    while IFS= read -r f; do
      local title; title=$(grep -m1 -E '^#+ ' "$f" | sed -E 's/^#+ //' || true)
      printf '%-48s %s\n' "${f#"$SRC/doc/"}" "${title:-(empty upstream: license header only)}"
    done < <(find "$SRC/doc" -name '*.md' -not -path '*/contributors/*' | sort)
    echo "(contributor docs: $SRC/doc/contributors/)"
    return
  fi
  local page=${1%.md} matches
  mapfile -t matches < <(find "$SRC/doc" -name '*.md' | grep -E "/${page}\.md$" | sort)
  case ${#matches[@]} in
    0) die "no guide $page; run --guide for the list" ;;
    1) echo; awk 'NR == 1 && /^<!--/ { c = 1 } c { if (/-->/) c = 0; next } { print }' "${matches[0]}" ;;
    *) echo; echo "-- $page is ambiguous:"; printf '  %s\n' "${matches[@]#"$SRC/doc/"}" ;;
  esac
}

cmd_search() {
  local re=$1
  header
  if [[ -d $SRC/doc ]]; then
    echo; echo "==== GUIDES"
    grep -rniE --include='*.md' -- "$re" "$SRC/doc" | grep -v '/contributors/' | sed "s#$SRC/##" | cut -c1-220 | head -n 40 || true
  fi
  echo; echo "==== RDOC COMMENTS (gem lib)"
  grep -rniE --include='*.rb' -- "^[[:space:]]*#.*($re)" "$GEM/lib" | grep -v 'SPDX' | sed "s#$GEM/##" | cut -c1-220 | head -n 40 || true
}

cmd_examples() {
  header; guides
  local re=${1:-.} d
  for d in "$SRC"/examples/*/; do
    d=${d%/}
    [[ $(basename "$d") =~ $re ]] || continue
    printf '%-32s %s\n' "$(basename "$d")" "$(grep -m1 -E '^# ' "$d/README.md" 2>/dev/null | sed 's/^# //')"
  done
  echo "(dir: $SRC/examples)"
}

case ${1:-} in
  ""|-h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  --guide)    cmd_guide "${2:-}" ;;
  --search)   [[ $# -eq 2 ]] || die "usage: --search REGEX"; cmd_search "$2" ;;
  --examples) cmd_examples "${2:-}" ;;
  -*)         die "unknown option $1" ;;
  *)          [[ $# -eq 1 ]] || die "one name at a time"; cmd_name "$1" ;;
esac
