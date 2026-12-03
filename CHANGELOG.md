# Changelog

Notable changes, newest first. Versions follow [Semantic Versioning](https://semver.org/)
loosely: while the major version is 0, the interface (`rice` commands, `hosts.toml`
keys, installer flags) can still change between minors.

## [Unreleased]

### Changed
- yazi: `.` (or `g .`) shows/hides hidden files and folders, with an "ocultos" marker in the status bar while they are visible; `show_hidden = true` in `yazi.toml` starts with them visible.
- `~/.config/kdeglobals` gets `ColorScheme=WhiteSurDark` through a chezmoi `modify_` script (profile=personal): Dolphin no longer shows black file names on a dark background when focused.
- `SUPER+E` opens yazi (in kitty); `file_manager` in hosts.toml is no longer bound.
- hypridle: lock after 30 min, screens off after 31 min (was 5/10).
- environment.d: `${HOME}` instead of `%h`, which environment.d does not expand.
- `.chezmoiignore`: CHANGELOG, CONTRIBUTING and SECURITY no longer land in `$HOME`.

### Added
- Screenshots in the README (personal details blurred).
- grootshell fork updated (Tahoe glass, Ajustes `SUPER+C`, i18n pt-BR/en, floating
  Control Center and notifications, Bluetooth panel, peripheral batteries, screen
  capture, quick note `SUPER+SHIFT+N`); see its `FORK.md`.
- `hypr/grootshell-overlay.lua`: merges `~/.config/hypr/{monitors,input}.json`
  (written by Ajustes) over `machine.lua`.
- Hyprland: Tahoe look (rounding 20, blur 8×3, softer shadow, layer rules for the
  shell's glass), drag floating windows by their top strip without stealing clicks
  from title-bar buttons, `SUPER+P`/`SUPER+SHIFT+P` go through the shell's capture.
- `grootshell-ipc` wrapper in `~/.local/bin`; Grootshell Konsole profile (personal).
- yazi: copy/cut/paste keys, size+date linemode, office previews via pandoc.
- Dependencies: bluez, NetworkManager, upower, ddcutil, pipewire-utils, swappy,
  python3, konsole, pandoc.
- `rec`: replay clips and screen recording with gpu-screen-recorder (`SUPER+CTRL+R` saves the last 60 s, `SUPER+CTRL+SHIFT+R` toggles a full recording, sticky REC notification and sounds). See `docs/recording.md`.

## [0.1.0] - 2026-10-08

First tagged state. Everything below was built before tagging; this entry is the
baseline to pin to (`git checkout v0.1.0`).

### Added
- **Arch family** (Arch, EndeavourOS, CachyOS, Garuda; Manjaro if its repos carry
  Hyprland 0.55+). Installs with `pacman -Syu --needed`; Artix is refused
  (needs systemd). Verified in containers only.
- **Guided installer** (`install.sh`, `rice tui`): scans what is missing, shows the exact
  commands, installs after confirmation, configures and verifies. English and Português.
- **End-to-end test harness** (`make e2e-check`): the installer driven through a pty in
  containers, cells in parallel, one verdict line per cell.
- **Debian family** support (Debian 13 with backports, Ubuntu, Mint, Kali, Parrot, Pop!_OS)
  with Hyprland 0.55+ detection, and `make distro-check` (package names, guest install,
  `hyprland.lua` validation in containers).
- **`rice` command family**: `apply` (diff, backup, confirm), `rollback`, `uninstall`,
  `onboard` (git identity, wallpaper, host autodetection), `doctor`.
- **Profiles and hosts**: `guest` / `personal` profile, per-host monitors, keyboard
  layout, GPU env and apps from `.chezmoidata/hosts.toml`.
- CI: shellcheck, gitleaks, template/unit tests on every push; the slow distro matrix on
  relevant paths, weekly and on demand.

### Changed
- Repository migrated from GNU Stow to chezmoi (see `docs/track-E.md`).
- Git history rewritten once before going public (secrets audit).

### Known gaps
- No full desktop run confirmed on real Arch or Debian-family hardware.
- No screenshots yet.
- Theme engine (track A), perf pass and stylua/schema CI are still on the
  [roadmap](docs/ROADMAP.md).

[0.1.0]: https://github.com/lainciano/dotfiles/releases/tag/v0.1.0
