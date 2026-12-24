#!/bin/bash

# Mini Pet's job: empty the user's trash and print how many top-level items
# were in it. Prints "ERR" and exits non-zero when the trash cannot be emptied.

set -uo pipefail

if [[ -z "${HOME:-}" ]]; then
  echo ERR
  exit 1
fi

trash="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"

count_home() {
  [[ -d $trash/files && ! -L $trash && ! -L $trash/files ]] || { echo 0; return; }
  find "$trash/files" -mindepth 1 -maxdepth 1 -printf . 2>/dev/null | wc -c
}

if command -v gio >/dev/null 2>&1; then
  # gio sees every trash can (home and removable drives).
  count=$(timeout 10 gio list trash:// 2>/dev/null | wc -l)
  if timeout 60 gio trash --empty 2>/dev/null; then
    echo "$count"
    exit 0
  fi
fi

count=$(count_home)
if [[ -d $trash && ! -L $trash ]]; then
  for sub in files info expunged; do
    [[ -d $trash/$sub && ! -L $trash/$sub ]] && find "$trash/$sub" -mindepth 1 -delete 2>/dev/null
  done
  if [[ -d $trash/files && ! -L $trash/files ]] && [[ -n $(find "$trash/files" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null) ]]; then
    echo ERR
    exit 1
  fi
fi
echo "$count"
