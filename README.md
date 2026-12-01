# Zeltro CLI

## A home for all your projects, on your Linux box or server

**Each project in its own container, with an AI agent already set up to build in it, using whichever AI subscription you already pay for. Free and open source (MIT).**

| | AI without Zeltro | AI with Zeltro |
|---|---|---|
| **Standing up an OSS app** | Re-derives the image, compose and env vars | `zeltro install grafana` |
| ↳ agent steps | 4–6, sometimes including a crash loop to fix | None: the installer runs without AI |
| ↳ AI cost | About $0.20 per app with Claude Sonnet ([measured](https://zeltro.ai/ai-app-builder-cost-comparison/#we-measured-the-tokens)) | $0 |
| ↳ time | 2–4 minutes of agent time | About a minute |
| **Databases** | One bundled per project: 5 projects ≈ 670 MB of RAM | One shared: ≈ 170 MB ([measured](https://zeltro.ai/benchmarks/2026-09-30-shared-db-memory/README.txt)) |
| **Addresses** | `localhost:3002`? `:3003`? | One per project, printed by `zeltro status` |
| **Project layout** | Reinvented every session | Fixed names, addresses, images, credentials |
| **Other machines** | "Worked on my laptop" | Identical |

📖 **[Full documentation →](https://zeltro.ai/guide/)**

---

## Why

- **It's a project manager.** Every project gets a name, its own address, and the same shared services. Ten projects, one Postgres.
- **It keeps AI in bounds.** Left alone, an agent invents its own ports, database and compose file, ignoring everything else on your machine. Zeltro hands it a fixed environment instead.
- **It saves tokens.** Networking, scaffolding, secrets and 200+ app installs are pre-baked. The agent builds your app, not the plumbing.
- **The containers are already built.** PHP 8.3 and Python 3 with their database drivers, and Node 22, each with nginx and supervisor. No image hunting, no Dockerfiles.
- **Configure once.** One `zeltro configure`, then no per-project YAML or env spelunking.

---

## Install

```bash
curl -fsSL https://dist.canebaycomputers.com/zeltro/cli/ubuntu | bash
```

Swap `ubuntu` for `fedora` or `arch`. Run it as your normal user, then log out
and back in so your user can use Docker. Zeltro runs on Linux only.

Then, once:

```bash
zeltro configure
```

Log out and back in so Docker group access takes effect. Details: **[Installation](https://zeltro.ai/guide/installation/)**.

---

## Start here

```bash
zeltro create "A timeclock for employees in Django"
```

Describe what you want. **Zeltro** builds the project, database, environment and URL. The AI only customizes what sits on top — that's where the savings come from.

Name a framework if you have a preference — or don't, and let the agent choose:

```bash
zeltro create "A tool to track my guitar pedal collection"
```

Give it as much detail as you like:

```bash
zeltro create "A customer intake system for a small law firm. Clients submit a
form with their contact info, case type and a short description. Staff log in
to review submissions, assign each one to an attorney, and move it through new,
in progress and closed. Email the client whenever the status changes."
```

---

## Prefer to drive it yourself?

```bash
zeltro new flask my-api        # scaffold a project you write
zeltro install grafana         # deploy a ready-made app
zeltro clone work-directly <repo-url>
zeltro up my-api               # start it
```

Everything else — frameworks, the 200+ app library, the full command reference, architecture, and scripting — is in the **[docs](https://zeltro.ai/guide/)**.

---

## Prefer not to use a terminal?

The **Zeltro app** is an optional desktop front end: same projects, same shared
services, same addresses, just visible and clickable. On Linux it installs with
one command, which also installs this CLI if `zeltro` is missing:

```bash
curl -fsSL https://dist.canebaycomputers.com/zeltro/ubuntu | bash
```

It works on Ubuntu/Debian, Fedora/RHEL and Arch. The app drives Zeltro on this
computer and on other Linux machines you add under **Settings → Remotes →
Hosts** (a home server, a Pi, an EC2 instance) over SSH. Packages are on the
[releases page](https://github.com/CaneBayComputers/zeltro-releases/releases).

---

Zeltro runs on Linux. Both the CLI and the [desktop app](https://github.com/CaneBayComputers/zeltro-gui) are free and open source under the MIT license.
