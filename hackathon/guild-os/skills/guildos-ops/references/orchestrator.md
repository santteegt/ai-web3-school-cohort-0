# Orchestrator setup

Read this after running `scripts/setup-agent-profile.sh --profile orchestrator`
(see `../SKILL.md` if you haven't run it yet).

## What's in the working directory

`src/orchestrator/` (server + A2A client), `src/cli/` (human gates + the
coordination runner), plus the shared modules every profile gets
(`src/shared/`, `src/guild/`) and
`assets/erc8004_specialist_profile.json` (the MVP-hardcoded talent-query
profile — see `talent_query()` in `src/orchestrator/tools.py`).

## MCP servers registered

- **`orchestrator_mcp`** — the 7 coordination tools (`guild_launch`,
  `talent_query`, `task_invite`, `task_delegate`, `deliverable_review`,
  `settle`, `reputation_write`). Started BY your harness's own stdio MCP
  client when it needs a tool — don't run this manually in a terminal.
- **`guildtools_mcp`** — ERC-8004 identity register/read (shared with the
  Specialist profile, but each agent's own running instance — never a
  process shared across agents; see `src/guild/server.py`'s module
  docstring for why).
- **`moloch-agent-mcp`** — DAO governance, paired with the `moloch-agent`
  skill (see `../SKILL.md` "Governance"). Used for guild-related Moloch v3
  operations outside the 7 tools above.

## What you run manually

The Orchestrator's A2A server is a plain background process, not harness-
registered — start it yourself, in its own terminal, from the working
directory:

```bash
uv run python -m src.orchestrator.a2a_server
```

Listens on `$ORCHESTRATOR_A2A_PORT` (default `10000`); receives proactive
`task/delivered` and `feedback/request` from the Specialist.

## Driving the coordination loop

`src/cli/runner.py` drives the full 15-step MVP flow end to end — guild
launch, talent query, the six human gates (0, 0.5, 1, 2, 3, 4), A2A task
delegation, deliverable review, settlement, and reputation write-back:

```bash
uv run python -m src.cli.runner "<task description>"
```

Every gate halts at a `[y/N]` prompt and waits — never scripted past. See
`README.md` "Minimum Demo Loop" for the full 15 steps and
`specs/10-technical-design.md` §2 for the sequence diagram.

## Known limitation

`guild_context.json` (the mock guild-state store) is per-working-directory.
If the Specialist is bootstrapped into a separate working directory (the
whole point of `setup-agent-profile.sh`), the two agents' guild state does
**not** stay in sync automatically — a pre-existing architectural limit of
the mock store, not something this setup script can paper over.
