---
name: guildos-ops
description: How to bootstrap a GuildOS Orchestrator or Specialist agent instance onto an already-running AI coding harness (Claude Code, Hermes Agent, or OpenClaw) using scripts/setup-agent-profile.sh. Use this skill whenever an agent needs to provision itself for a GuildOS role, register the guildtools_mcp / orchestrator_mcp / moloch-agent-mcp MCP servers, or decide between the moloch-agent and agentfightclub governance paths — not just when the words "setup" or "install" appear.
---

# GuildOS Ops

> **What this is:** operator/agent-facing instructions for turning a clean
> working directory into a running GuildOS Orchestrator or Specialist —
> which script to run, what it does, and where to read the rest depending
> on which role you're setting up.
>
> **What this is NOT:** a restatement of `scripts/agent-manifest.json` (the
> single source of truth for exact MCP server commands, skill sources, and
> CLI-dependency checks).
> Read those directly when you need exact
> commands; this skill only tells you
> which document to open next for your role.

---

> **Bootstrapping from a completely fresh agent session** (nothing on disk
> yet, this skill isn't installed either)? Don't start here — you can't read
> this file until the skill that contains it is already installed. Use one
> of the harness-specific kickoff prompts in [`assets/`](assets/) instead
> (`BOOTSTRAP_PROMPT_CLAUDE_CODE.md`, `BOOTSTRAP_PROMPT_HERMES.md`,
> `BOOTSTRAP_PROMPT_OPENCLAW.md`) — they cover installing `guildos-ops`
> itself as their first step, then hand off to this file.

## Prerequisites

`scripts/setup-agent-profile.sh` checks these itself and fails fast with an
actionable message if any are missing — the list here is so you know what
to have ready before running it, not something to install speculatively:

- `jq`, `uv`, Node.js 20+/`npm` (the script's own dependencies)
- The target harness's CLI already installed and on `PATH` — this script
  bootstraps GuildOS *onto* an already-running Claude Code / Hermes Agent /
  OpenClaw, it does not install the harness itself

## Run the setup script

```bash
./scripts/setup-agent-profile.sh
```

Interactively asks: agent profile (`orchestrator`/`specialist`) → target
harness (`claude-code`/`hermes`/`openclaw`) → base working directory. All
three (plus `--source-repo` — see below) can also be passed as flags for
non-interactive use; `--dry-run` prints every command it would run without
executing anything. Run `--help` for the full flag list.

**If this skill was installed into a working directory via `npx skills add`**
(rather than run from inside the guild-os checkout directly), the script
still needs an actual guild-os repo to copy modules from. If you already
have one checked out somewhere, pass `--source-repo <path>` to use it
directly; otherwise it offers to download `hackathon/guild-os` from GitHub
into a local cache and use that instead — see `resolve_source_repo()` in
`scripts/lib/common.sh`.

What it does, driven entirely by `scripts/agent-manifest.json` (add/remove a
component there, never by editing the script): copies the profile's curated
module subset into the working directory, sets up `.env` (never touches an
existing one without asking), runs `uv sync`, registers the profile's MCP
servers with the chosen harness via that harness's own CLI, and installs its
onboarding skills via [`npx skills`](https://github.com/vercel-labs/skills).

## Next: read your role's reference page

The script's setup is role-agnostic (same command, same manifest); what you
do with the result differs by role. Read exactly one of these, not both:

- **Orchestrator** → [`references/orchestrator.md`](references/orchestrator.md)
- **Specialist** → [`references/specialist.md`](references/specialist.md)

## Governance: moloch-agent is the default path

Both profiles install the **moloch-agent** skill (paired with the
`moloch-agent-mcp` server) as the default for Moloch v3 / DAOhaus governance
— prefer its MCP tools (`moloch_*`, `moloch_service_*`, all build-only, never
signing) over its own CLI fallback. The **agentfightclub** skill is also
installed, but only as the alternative ClawBank/managed-custody path — reach
for it only if the operator explicitly wants ClawBank's Turnkey-backed
wallet instead of GuildOS's own `WalletProvider`-scoped signing. Full
detail lives in each skill's own `SKILL.md`, not restated here.
