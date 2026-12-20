#!/usr/bin/env bash
#
# Checks this repo without needing the vault password. CI runs the quick checks
# and `packages`.
#
#   ./check.sh             Quick checks: lint, playbook syntax, CI coverage, README
#                          links, and that nothing private is in the files or the
#                          history. Needs shellcheck and ansible.
#   ./check.sh staged      Checks what is about to be committed for anything
#                          private. The pre-commit hook runs this. Needs only git.
#   ./check.sh history [REV...]
#                          Checks every commit, or REV and the commits before it,
#                          for anything private. The pre-push hook runs this.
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

# --- privacy ----------------------------------------------------------------

# This repository is public. These checks print only where they found something,
# a file and line or a commit, never what it was, so it never reaches a CI log.

VAULT_FILES="secrets.yml generate_ssh_github.sh"

# Tokens and private keys.
PRIVATE='gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{60}|AKIA[0-9A-Z]{16}'
PRIVATE+='|sk-(ant|proj)-[A-Za-z0-9_-]{20,}|sk-[A-Za-z0-9]{40,}|glpat-[A-Za-z0-9_-]{20}'
PRIVATE+='|xox[abeoprs]-[A-Za-z0-9-]{10,}|AIza[A-Za-z0-9_-]{35}|BEGIN [A-Z ]*PRIVATE KEY'
# Older tokens have no prefix, so also catch long values given to a secret's name.
PRIVATE+="|([Tt]oken|TOKEN|[Ss]ecret|SECRET|[Pp]assw(or)?d|PASSW(OR)?D|[Aa]pi_?[Kk]ey|API_?KEY)"
PRIVATE+="[\"']?[:=] ?[\"']?[A-Za-z0-9_/+=-]{20,}"
# Email addresses, and home folders, which name a user.
PRIVATE+='|[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}'
PRIVATE+='|/(Users|home)/[A-Za-z][A-Za-z0-9._-]*'

# Reads lines of PLACE:TEXT and prints each place whose text has something
# private in it. First it removes what is fine to publish: GitHub's own
# addresses (its SSH login, Dependabot's sign-off, no-reply ones), and the home
# folders of Docker, CI and Homebrew.
find_private() {
  sed -E -e 's/[A-Za-z0-9._%+-]*@(users\.noreply\.)?github\.com//g' \
    -e 's#/(Users|home)/(docker|runner|linuxbrew|Shared)([^A-Za-z0-9._-]|$)#\3#g' |
    grep -E "$PRIVATE" | cut -d: -f1,2 | sort -u
}

# Passes when the command prints nothing, and shows what it printed otherwise.
none_found() {
  local out
  out="$("$@")"
  [ -z "$out" ] || {
    printf '%s\n' "$out"
    return 1
  }
}

# Every line of the files in the working tree (tracked or not, unless ignored),
# or with --cached of what is staged, as FILE:LINE:TEXT.
private_in_files() { git grep "$1" -nI -e '' | find_private; }

# Every line that REV... and the commits before them added or removed, and their
# messages, as COMMIT:diff:TEXT or COMMIT:message:TEXT.
private_in_history() {
  git log --no-color --no-ext-diff --no-textconv -p --format='@commit@ %h%n%B' "$@" |
    awk '
      /^@commit@ / { commit = $2; part = "message"; next }
      /^diff --git / { part = "header"; next }
      part == "header" && /^@@ / { part = "diff" }
      part == "message" { print commit ":message:" $0 }
      part == "diff" && /^[+-]/ { print commit ":diff:" $0 }' |
    find_private
}

# Reads lines of PLACE EMAIL and prints each place whose email isn't one of
# GitHub's no-reply addresses, which keep my real one out of the history.
find_real_emails() {
  grep -vE ' ([^ ]+@users\.noreply\.github\.com|noreply@github\.com)$' | cut -d' ' -f1 | sort -u
}
real_email_in_next_commit() {
  {
    echo "author $(git var GIT_AUTHOR_IDENT)"
    echo "committer $(git var GIT_COMMITTER_IDENT)"
  } | sed -E 's/^([a-z]+) .*<(.*)>.*/\1 \2/' | find_real_emails
}
real_email_in_history() { git log --format='%h %ae%n%h %ce' "$@" | find_real_emails; }

# Passes when what it reads is encrypted with Ansible Vault.
is_encrypted() {
  case "$(sed -n 1p)" in
    "\$ANSIBLE_VAULT;"*) return 0 ;;
    *) return 1 ;;
  esac
}

# Checks the vault files in the working tree, or with --cached what is staged.
vault_files_are_encrypted() {
  local file status=0
  for file in $VAULT_FILES; do
    if [ "${1:-}" = --cached ]; then
      git cat-file -p ":$file" 2>/dev/null
    else
      cat "$file"
    fi | is_encrypted || {
      echo "$file is NOT encrypted: don't commit it"
      status=1
    }
  done
  return "$status"
}
vault_history_is_encrypted() {
  local file commit status=0
  for file in $VAULT_FILES; do
    for commit in $(git log --format=%h "$@" -- "$file"); do
      git cat-file -e "$commit:$file" 2>/dev/null || continue # deleted here
      git cat-file -p "$commit:$file" | is_encrypted || {
        echo "$file is not encrypted in commit $commit"
        status=1
      }
    done
  done
  return "$status"
}

# A shallow clone would pass without checking most of the history.
whole_history() {
  [ "$(git rev-parse --is-shallow-repository)" = false ] ||
    echo "This clone is shallow: run git fetch --unshallow first"
}
history_checks() {
  check "the whole history is here to check" none_found whole_history
  check "vault files were always encrypted" vault_history_is_encrypted "$@"
  check "no commit has anything private in it" none_found private_in_history "$@"
  check "every commit uses a no-reply email" none_found real_email_in_history "$@"
}

if [ "${1:-}" = staged ]; then
  check "staged vault files are encrypted" vault_files_are_encrypted --cached
  check "nothing private is staged" none_found private_in_files --cached
  check "the commit uses a no-reply email" none_found real_email_in_next_commit
  finish
fi

if [ "${1:-}" = history ]; then
  shift
  [ $# -gt 0 ] || set -- HEAD --remotes --tags
  history_checks "$@"
  finish
fi

[ $# -eq 0 ] || {
  sed -n '3,/^$/s/^# \{0,1\}//p' "$0"
  exit 2
}

# --- quick checks -----------------------------------------------------------

need shellcheck
need ansible-playbook

# generate_ssh_github.sh is encrypted, so it can't be linted.
check "ShellCheck finds no problems" shellcheck --severity=warning \
  check.sh setup.sh entrypoint.sh download_appimages.sh .githooks/pre-commit .githooks/pre-push \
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

check "vault files are encrypted" vault_files_are_encrypted
check "no file has anything private in it" none_found private_in_files --untracked
history_checks HEAD --remotes --tags

# CI doesn't commit, so it needs no hooks.
hooks_are_on() {
  [ "$(git config core.hooksPath)" = .githooks ] ||
    echo "Turn them on with: git config core.hooksPath .githooks"
}
[ -n "${CI:-}" ] || check "commit and push hooks are on" none_found hooks_are_on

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
