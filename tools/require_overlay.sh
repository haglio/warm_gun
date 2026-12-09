#!/bin/zsh
overlay="WarmGun/content.local.json"
primary=$(cd "$(dirname "$(git rev-parse --git-common-dir)")" && pwd)
if [[ ! -f "$overlay" && -f "$primary/$overlay" ]]; then
  echo "No $overlay in this checkout, but $primary has one." >&2
  echo "The build would install an app with no lanes. Run:" >&2
  echo "  cp \"$primary/$overlay\" $overlay" >&2
  exit 1
fi
if [[ "$PWD" != "$primary" && -f "$primary/$overlay" && "$primary/$overlay" -nt "$overlay" ]]; then
  echo "$overlay here is older than $primary's, so the build would show what production no longer does." >&2
  echo "Unless this branch changed it on purpose, run:" >&2
  echo "  cp \"$primary/$overlay\" $overlay" >&2
  exit 1
fi
