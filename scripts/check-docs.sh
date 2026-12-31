#!/usr/bin/env bash
# Checks Markdown files for relative links to missing files or headings and for
# `make` targets that do not exist. External URLs are not checked, so the result
# does not depend on the network. Usage: scripts/check-docs.sh
set -euo pipefail

cd "$(dirname "$0")/.."
status=0

fail() {
  echo "$1: $2" >&2
  status=1
}

# Prints "link <target>" and "make <target>" for a Markdown file. Links are read
# from prose, `make` commands from inline code and fenced code blocks.
references() {
  awk '
    function make_targets(text) {
      while (match(text, /(^|[ (;&])make [a-z][a-z0-9_-]*/)) {
        target = substr(text, RSTART, RLENGTH)
        sub(/.*make /, "", target)
        print "make " target
        text = substr(text, RSTART + RLENGTH)
      }
    }
    /^ *```/ { fenced = !fenced; next }
    fenced { make_targets($0); next }
    {
      prose = ""
      count = split($0, parts, "`")
      for (i = 1; i <= count; i++) {
        if (i % 2 == 0) make_targets(parts[i])
        else prose = prose parts[i]
      }
      while (match(prose, /\]\([^) ]+/)) {
        print "link " substr(prose, RSTART + 2, RLENGTH - 2)
        prose = substr(prose, RSTART + RLENGTH)
      }
    }' "$1"
}

# Prints the GitHub anchor of every heading in a Markdown file.
anchors() {
  awk '/^ *```/ { fenced = !fenced; next } !fenced && /^#+ / { sub(/^#+ +/, ""); print }' "$1" |
    tr '[:upper:]' '[:lower:]' | sed -e 's/[^a-z0-9 _-]//g' -e 's/ /-/g'
}

while IFS= read -r file; do
  [[ -f "$file" ]] || continue
  while read -r kind target; do
    case "$kind:$target" in
      make:*)
        grep -Eq "^$target:" Makefile || fail "$file" "unknown make target '$target'"
        ;;
      link:*://* | link:mailto:*) ;;
      link:*)
        path="${target%%#*}"
        resolved="${path:+$(dirname "$file")/$path}"
        resolved="${resolved:-$file}"
        if [[ ! -e "$resolved" ]]; then
          fail "$file" "broken link '$target'"
        elif [[ "$target" == *.md#* || "$target" == "#"* ]] &&
          ! anchors "$resolved" | grep -Fxq -- "${target#*#}"; then
          fail "$file" "missing heading '$target'"
        fi
        ;;
    esac
  done < <(references "$file")
done < <(git ls-files --cached --others --exclude-standard -- '*.md')

exit "$status"
