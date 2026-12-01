---
title: Downloads
nav_order: 3
---

# Downloads

Zeltro comes in two pieces. The **CLI** does the work, and the **app** is a
desktop front end that runs on top of it. The app is released as packages on
the [releases page](https://github.com/CaneBayComputers/zeltro-releases/releases):
`.deb`, `.rpm` and pacman packages for Linux (x86_64). Only the newest release
is kept there. Zeltro runs on Linux only.

Run the commands below as your normal user, not as root.

---

## The Zeltro app (and the CLI with it)

```bash
curl -fsSL https://dist.canebaycomputers.com/zeltro/ubuntu | bash
```

The same command works on Ubuntu/Debian, Fedora/RHEL and Arch (the `fedora` and
`arch` links go to the same installer). It installs the CLI first if `zeltro` is
missing, then adds Zeltro's signed package repository
([packages.zeltro.ai](https://packages.zeltro.ai)) and installs the app
from it with apt, dnf or pacman. The app then appears in your applications menu.
Afterwards, log out and back in once so your user can use Docker.

**Updates arrive with your system's own updates** (`apt upgrade`, `dnf upgrade`,
`pacman -Syu`), like any other package. To add the repository by hand instead,
see the [zeltro-releases README](https://github.com/CaneBayComputers/zeltro-releases#readme).
On Arch the installer runs `pacman -Syu`, which also upgrades the rest of the
system, because Arch doesn't support partial upgrades.

### After installing

On first launch the app shows a short setup form and runs
`zeltro configure` for you. Running `zeltro configure` in a terminal works too.

### Other machines

The app drives Zeltro on the same machine, and on other Linux machines over
SSH: a home server, a Raspberry Pi or an EC2 instance. Add them under
**Settings → Remotes → Hosts**. Each host needs Zeltro already installed and
configured. Projects, containers and files live on the host that runs them.

### What's in it

Create with AI, the full app library, new project and Import from GitHub, start/stop of the
shared services, embedded tabbed terminals for AI sessions, and a Settings panel
with AI agent configuration and a theme picker. Five themes ship: Retro (the
default), Dark, Light, Matrix and Zeltro. Each has its own 16-colour terminal
palette, so output stays readable, including on Light.

---

## Zeltro CLI only

If you don't want the app:

```bash
curl -fsSL https://dist.canebaycomputers.com/zeltro/cli/ubuntu | bash
```

For Fedora or Arch, replace `ubuntu` at the end of the link with `fedora` or
`arch`.

Then run `zeltro configure` once. For supported distro versions and the other
details, see **[Installation](../installation/)**.

The CLI short links redirect to the `install-<os>.sh` scripts in the
[zeltro-cli](https://github.com/CaneBayComputers/zeltro-cli) repository; the app
links go to the installers in
[zeltro-releases](https://github.com/CaneBayComputers/zeltro-releases).

---

## Versions

`zeltro --version` reports the CLI version. The app's About panel shows both.

**The CLI and the app have separate version numbers, and they aren't expected to
match.** The app checks what the installed CLI can do instead of comparing
versions, and it hides any feature the CLI can't support. An older CLI loses
individual features rather than failing outright. You can upgrade either one
on its own.

---

## Source and licensing

The command line tool is open source under the MIT licence:
[CaneBayComputers/zeltro-cli](https://github.com/CaneBayComputers/zeltro-cli).

The desktop app is open source under the MIT licence too:
[CaneBayComputers/zeltro-gui](https://github.com/CaneBayComputers/zeltro-gui).
Both are free for everyone, businesses included. There's no account to create,
and you bring and pay for your own AI agent.
