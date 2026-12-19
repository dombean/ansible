#!/usr/bin/env bash
#
# Checks this repo without needing the vault password. CI runs the first two.
#
#   ./check.sh             Quick checks: lint, playbook syntax, CI coverage, README
#                          links and secrets. Needs shellcheck and ansible.
#   ./check.sh packages    Checks every Ubuntu package still exists in the Ubuntu
#                          versions below. Needs Docker.
#   ./check.sh run TAG     Runs one part of the playbook twice in a new container,
#                          for example `run apps`. The second run shows what isn't
#                          safe to repeat. Leaves out my private dotfiles. Slow on
#                          an Apple Silicon Mac, which has to emulate Intel.

set -uo pipefail

cd -P "$(dirname "${BASH_SOURCE[0]}")" || exit 1

UBUNTU_VERSIONS="24.04 26.04"

failures=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

pass() { echo "  ok    $*"; }
fail() {
  echo "  FAIL  $*"
  failures=$((failures + 1))
}
# check "description" command...: passes when the command succeeds.
check() {
  local name="$1" out
  shift
  if out="$("$@" 2>&1)"; then
    pass "$name"
  else
    fail "$name"
    [ -z "$out" ] || printf '%s\n' "$out" | head -n 40 | sed 's/^/        /'
  fi
}
finish() {
  echo
  [ "$failures" -eq 0 ] || {
    echo "$failures check(s) failed."
    exit 1
  }
  echo "All checks passed."
  exit 0
}
need() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "$1 is needed for this." >&2
    exit 2
  }
}

# A copy of the playbook that needs no password: it leaves out the encrypted
# variables, and my dotfiles, which need the GitHub token in them.
copy_without_secrets() {
  cp -R tasks vars "$1/"
  sed -e '/vars_files:/d' -e '/- secrets\.yml/d' main.yml >"$1/main.yml"
}

# Ansible's own Python always has a YAML parser; the system one may not.
ansible_python() { head -n 1 "$(command -v ansible-playbook)" | sed 's/^#! *//'; }

# --- packages ---------------------------------------------------------------

# Names every package that the tasks install with apt.
list_packages() {
  $(ansible_python) - tasks/*.yml <<'PY'
import sys
import yaml


def find(node):
    """Yields package names from every `apt` task below this node."""
    if isinstance(node, list):
        for item in node:
            yield from find(item)
    elif isinstance(node, dict):
        apt = node.get("apt")
        if isinstance(apt, str):
            apt = dict(part.split("=", 1) for part in apt.split())
        if isinstance(apt, dict) and "name" in apt and apt.get("state") != "absent":
            names = apt["name"]
            yield from names if isinstance(names, list) else [names]
        for value in node.values():
            yield from find(value)


names = {name for path in sys.argv[1:] for name in find(yaml.safe_load(open(path)))}
print("\n".join(sorted(name for name in names if "{{" not in name)))
PY
}

# Asks apt to plan the install, which fails if any package is missing.
packages_exist() {
  # shellcheck disable=SC2016 # expanded inside the container
  docker run --rm --platform linux/amd64 -i "ubuntu:$1" bash -c '
    apt-get update -qq >/dev/null 2>&1
    xargs apt-get install --simulate >/tmp/out 2>&1 ||
      { grep -E "^E:|Depends|unmet" /tmp/out; exit 1; }' <"$tmp/packages"
}

if [ "${1:-}" = packages ]; then
  need docker
  need ansible-playbook
  list_packages >"$tmp/packages"
  count="$(wc -l <"$tmp/packages" | tr -d ' ')"
  [ "$count" -gt 0 ] || fail "found no packages to check"
  for version in $UBUNTU_VERSIONS; do
    check "Ubuntu $version has all $count packages" packages_exist "$version"
  done
  finish
fi

# --- run TAG ----------------------------------------------------------------

if [ "${1:-}" = run ]; then
  tag="${2:-}"
  [ -n "$tag" ] || {
    echo "Usage: ./check.sh run TAG (see the tags in main.yml)" >&2
    exit 2
  }
  need docker
  copy_without_secrets "$tmp"
  # Drop the dotfiles import and the tag on the line after it.
  sed '/tasks\/dotfiles\.yml/{N;d;}' "$tmp/main.yml" >"$tmp/edited" && mv "$tmp/edited" "$tmp/main.yml"
  cp Dockerfile .dockerignore entrypoint.sh "$tmp/"
  docker build --platform linux/amd64 -t ansible-check "$tmp" || exit 1
  docker run --rm --platform linux/amd64 --entrypoint bash ansible-check -c "
    ansible-playbook main.yml --tags '$tag' &&
      echo '=== Second run: anything changed here is not safe to repeat' &&
      ansible-playbook main.yml --tags '$tag'"
  exit
fi

[ $# -eq 0 ] || {
  sed -n '3,14s/^# \{0,1\}//p' "$0"
  exit 2
}

# --- quick checks -----------------------------------------------------------

need shellcheck
need ansible-playbook

# generate_ssh_github.sh is encrypted, so it can't be linted.
check "ShellCheck finds no problems" shellcheck --severity=warning \
  check.sh setup.sh entrypoint.sh download_appimages.sh \
  mac_scripts/setup_brew_mac.sh mac_scripts/check_brew.sh \
  mac_scripts/open_yazi.app/Contents/MacOS/open_yazi.sh \
  lazyvim/install_lazyvim_mac.sh lazyvim/install_lazyvim_ubuntu.sh

copy_without_secrets "$tmp"
check "playbook syntax is valid" \
  ansible-playbook -i localhost, --syntax-check "$tmp/main.yml"

# CI runs each tag as its own job, so an untagged task would never be tested on a
# push. The "always" tasks run in every job.
count_tasks() {
  ansible-playbook -i localhost, "$tmp/main.yml" --list-tasks "$@" 2>/dev/null |
    grep 'TAGS: \[' | grep -v 'play #' | grep -vc '\[always\]'
}
ci_covers_every_task() {
  local tags all covered
  tags="$(sed -nE "s/.*'push' && '\[([^]]*)\]'.*/\1/p" .github/workflows/ci.yml | tr -d '" ')"
  all="$(count_tasks)"
  covered="$(count_tasks --tags "$tags")"
  echo "$covered of $all tasks are covered by ci.yml's tags: $tags"
  [ "$all" -gt 0 ] && [ "$all" = "$covered" ]
}
check "CI runs every task" ci_covers_every_task

vault_files_are_encrypted() {
  local file status=0
  for file in secrets.yml generate_ssh_github.sh; do
    case "$(head -n 1 "$file")" in
      "\$ANSIBLE_VAULT"*) ;;
      *)
        echo "$file is NOT encrypted: don't commit it"
        status=1
        ;;
    esac
  done
  return "$status"
}
check "vault files are encrypted" vault_files_are_encrypted

no_tokens() {
  local pattern='gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{60}|AKIA[0-9A-Z]{16}'
  pattern+='|sk-ant-[A-Za-z0-9_-]{20}|BEGIN [A-Z ]*PRIVATE KEY-'
  # Older tokens have no prefix, so also catch long values assigned to *token.
  pattern+="|token[\"']?[:=] ?[\"']?[A-Za-z0-9_-]{20,}"
  # -l prints file names only, so a real token never reaches the CI log.
  git grep --untracked -lIE "$pattern"
  [ $? -eq 1 ] # 1 means no match; anything else is a match or an error
}
check "no tokens or private keys found" no_tokens

readme_links_work() {
  $(ansible_python) - <<'PY'
import re
import sys
from pathlib import Path

text = Path("README.md").read_text(encoding="utf-8")
prose = re.sub(r"```.*?```", "", text, flags=re.S)


def slug(heading):
    """Returns the anchor GitHub gives a heading."""
    kept = re.sub(r"[^\w\- ]", "", heading.strip().lower())
    return kept.replace(" ", "-")


anchors = {slug(h) for h in re.findall(r"^#+ (.*)$", prose, re.M)}
links = re.findall(r"\]\(#([^)]+)\)", text)
paths = re.findall(r"`((?:tasks|vars|lazyvim|mac_scripts|\.github)/[\w./-]+)`", text)
broken = [f"#{link}" for link in links if link.replace("\ufe0f", "") not in anchors]
broken += [path for path in paths if not Path(path).exists()]
print("\n".join(broken))
sys.exit(bool(broken))
PY
}
check "README links and paths work" readme_links_work

finish
