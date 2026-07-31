# Specialist setup

Read this after running `scripts/setup-agent-profile.sh --profile specialist`
(see `../SKILL.md` if you haven't run it yet).

## What's in the working directory

`src/specialist/` (A2A server + outbound A2A client) plus the shared modules
every profile gets (`src/shared/`, `src/guild/`). No `src/orchestrator/` or
`src/cli/` — the Specialist never launches the coordination loop, only
responds to it.

## MCP servers registered

- **`guildtools_mcp`** — ERC-8004 identity register/read. This is the
  Specialist's **own** running instance — never share a process with the
  Orchestrator's; see `src/guild/server.py`'s module docstring for why
  (using another agent's `GuildToolsServer` would make that agent's wallet
  the on-chain owner of your identity).
- **`moloch-agent-mcp`** — DAO governance, paired with the `moloch-agent`
  skill (see `../SKILL.md` "Governance").

No `orchestrator_mcp` — the Specialist has no MCP server of its own beyond
`guildtools_mcp`; it doesn't need the Orchestrator's coordination tools.

## What you run manually

The Specialist's A2A server is a plain background process — start it
yourself, in its own terminal, from the working directory:

```bash
uv run python -m src.specialist.agent
```

Listens on `$SPECIALIST_A2A_PORT` (default `10001`); exposes its Agent Card
at `http://localhost:10001/.well-known/agent-card.json`. Receives
`task/invite` and `task/send` from the Orchestrator; sends proactive
`task/delivered` and `feedback/request` back via `SpecialistA2AClient`.

## What this setup does NOT give you

`handle_task_send()` (`src/specialist/agent.py`) currently returns a
simulated deliverable synchronously — there is no live delegation to a
coding harness yet. Wiring the Specialist up to actually execute real
coding tasks via a harness ("the harness work engine") is tracked
separately by GitHub issues #40/#10 and is out of scope for this setup
skill; running `setup-agent-profile.sh` gets you the A2A/MCP plumbing, not
that piece.
