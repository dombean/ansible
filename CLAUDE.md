# CLAUDE.md

Sets up my machines: a Homebrew script for macOS, an Ansible playbook for Ubuntu, and
LazyVim installers for both and for Windows. See [README.md](README.md) for usage.

**This repository is public.** Never commit tokens, email addresses, personal paths or
details from my private dotfiles. `secrets.yml` and `generate_ssh_github.sh` must stay
encrypted with Ansible Vault: don't decrypt or print them.

## Checks

```sh
./check.sh             # before every commit; needs no password
./check.sh packages    # after changing Ubuntu packages; needs Docker
./check.sh run apps    # after changing tasks: runs that tag twice in a container
./mac_scripts/check_brew.sh   # compares this Mac with the Homebrew script
git config core.hooksPath .githooks   # once per clone: privacy checks on commit and push
```

`run` leaves out `tasks/dotfiles.yml`, which needs the vault password, so only CI tests
that part.

## Rules

- **Every task needs a tag** that is also listed in `.github/workflows/ci.yml`, as CI runs
  each tag as its own job. Each part must work alone in a new container.
- **Keep `tasks/apps.yml` last** in `main.yml`, because it can end the playbook.
- **Apps** go in `vars/apps.yml`: the vendor's own apt repository if there is one, then an
  official `.deb`. Use the latest version rather than pinning, and check signing keys
  against a fingerprint the vendor publishes.
- **Support both Ubuntu LTS releases** listed in `check.sh`. Package names change between
  them.
- **Don't use `api.github.com`**: it allows 60 requests an hour, which CI runs out of. Use
  `releases/latest` links instead.
- **Tasks must be safe to repeat**: a second run should change nothing.
- **Facts:** write `ansible_facts.env`, not `ansible_env`, which Ansible 2.24 removes.
- **Mac scripts** must work in macOS's bash 3.2.
- **Writing:** British English, short comments, and `--` instead of an em dash.
- **Commits:** `type: summary`, such as `fix: ...`. No Claude attribution. Commit straight to
  `main`, but only commit or push when asked.

## Things that catch you out

- **CI clones my private dotfiles**, so push those first when a change needs both.
- **Containers don't run systemd**, so services can't start there. Proton VPN is only
  test-installed in CI.
- **Spotify's signing key changes about once a year**, and its URL with it.
