#!/bin/bash
#
# check_brew.sh
#
# Compares this Mac with setup_brew_mac.sh and reports:
#   1. packages in the script that Homebrew has renamed, retired or removed
#   2. packages installed here that the script is missing
#   3. packages in the script that Homebrew hasn't installed here
#   4. apps that came from neither Homebrew nor the App Store
#
# It only reads: nothing is installed, removed or edited. Exits with 1 if the
# script needs fixing (the first list isn't empty). Needs jq.

set -uo pipefail

SETUP="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/setup_brew_mac.sh"

# Not reported: apps README.md says to install by hand, and GPG Keychain, which
# is part of gpg-suite.
IGNORED_APPS="Aliento|Exodus|GPG Keychain|open_yazi|pCloud Drive"

for tool in brew jq; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "$tool is needed: run setup_brew_mac.sh first." >&2
    exit 2
  }
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Package names from the script's `brew install` lines, without taps or comments.
script_names() {
  grep '^brew install' "$SETUP" | sed 's/#.*//' | grep "$@" -e '--cask' |
    sed -e 's/^brew install//' -e 's/--cask//' | tr -s ' ' '\n' | grep .
}

# Writes details of the named packages to $1. One unknown name makes brew reject
# the whole list, so in that case look them up one at a time.
look_up() {
  local out="$1" kind="$2" name
  shift 2
  if brew info --json=v2 $kind "$@" >"$out" 2>/dev/null; then
    return
  fi
  : >"$out"
  for name in "$@"; do
    brew info --json=v2 $kind "$name" >>"$out" 2>/dev/null || echo "$name: not in Homebrew" >>"$tmp/stale"
  done
}

show() {
  echo
  echo "$1"
  if [ -s "$2" ]; then sed 's/^/  /' "$2"; else echo "  none"; fi
}

echo "Checking (this can take a minute)..."
: >"$tmp/stale"
# shellcheck disable=SC2046 # package names never contain spaces
look_up "$tmp/formulae.json" "" $(script_names -v)
# shellcheck disable=SC2046
look_up "$tmp/casks.json" --cask $(script_names)
brew info --json=v2 --installed >"$tmp/installed.json" 2>/dev/null
cat "$tmp/formulae.json" "$tmp/casks.json" >"$tmp/script.json"

# 1. Renamed packages still install for now, but the old name will stop working.
jq -r '(.formulae[] | {name, disabled, deprecated}), (.casks[] | {name: .token, disabled, deprecated})
  | select(.disabled or .deprecated)
  | "\(.name): \(if .disabled then "no longer installable" else "will be retired" end)"' \
  "$tmp/script.json" >>"$tmp/stale"
{
  script_names -v
  script_names
} | sed 's#.*/##' | sort -u >"$tmp/script_names"
jq -r '(.formulae[] | .name as $new | .oldnames[]? | "\(.) \($new)"),
  (.casks[] | .token as $new | .old_tokens[]? | "\(.) \($new)")' "$tmp/script.json" |
  while read -r old new; do
    grep -qxF "$old" "$tmp/script_names" && echo "$old: renamed to $new"
  done >>"$tmp/stale"

# 2. Names can be aliases or old names, so compare with every known one.
jq -r '(.formulae[] | .name, .aliases[]?, .oldnames[]?), (.casks[] | .token, .old_tokens[]?)' \
  "$tmp/script.json" | sort -u >"$tmp/known"
{
  brew leaves --installed-on-request
  brew list --cask -1
} 2>/dev/null | sed 's#.*/##' | sort -u | comm -23 - "$tmp/known" >"$tmp/extra"

# 3. An app that is here anyway was installed by hand. Apps set up by a .pkg are
# only named in the cask's uninstall steps, so look at every .app mentioned.
jq -r '(.formulae[] | select(.installed | length == 0) | .name),
  (.casks[] | select(.installed == null)
    | [.token, (.artifacts | .. | strings | select(endswith(".app")) | split("/") | last)] | join("|"))' \
  "$tmp/script.json" | while IFS='|' read -r -a entry; do
  note=""
  for app in "${entry[@]:1}"; do
    [ -d "/Applications/$app" ] && note=" (installed by hand)"
  done
  echo "${entry[0]}$note"
done | sort -u >"$tmp/missing"

# 4. Some casks don't name their app at all, so compare the names as well.
cat "$tmp/script.json" "$tmp/installed.json" |
  jq -r '.casks[].artifacts | .. | strings | select(endswith(".app")) | split("/") | last' |
  sort -u >"$tmp/brew_apps"
jq -r '.casks[].token' "$tmp/script.json" "$tmp/installed.json" | sort -u >"$tmp/tokens"
# True if a cask's name starts with the app's name, or the other way round.
named_like_cask() {
  local name token
  name="$(echo "${1%.app}" | tr '[:upper:] ' '[:lower:]-')"
  while read -r token; do
    case "$name" in "$token" | "$token"-*) return 0 ;; esac
    case "$token" in "$name"-*) return 0 ;; esac
  done <"$tmp/tokens"
  return 1
}
: >"$tmp/other_apps"
for path in /Applications/*.app; do
  app="$(basename "$path")"
  [ -d "$path/Contents/_MASReceipt" ] && continue
  grep -qxF "$app" "$tmp/brew_apps" && continue
  [[ "${app%.app}" =~ ^($IGNORED_APPS)$ ]] && continue
  named_like_cask "$app" && continue
  case "$(defaults read "$path/Contents/Info" CFBundleIdentifier 2>/dev/null)" in
    com.apple.*) continue ;;
  esac
  echo "${app%.app}" >>"$tmp/other_apps"
done

show "1. Needs fixing in setup_brew_mac.sh:" "$tmp/stale"
show "2. Installed here, but not in the script:" "$tmp/extra"
show "3. In the script, but not installed by Homebrew here:" "$tmp/missing"
show "4. Apps from neither Homebrew nor the App Store:" "$tmp/other_apps"

[ ! -s "$tmp/stale" ]
