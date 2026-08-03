# Bootstrap Prompt — OpenClaw

> Kickoff prompt for a **brand-new OpenClaw session** with nothing on disk
> yet — no guild-os checkout, no `guildos-ops` skill installed. Fill in
> `<ROLE>` and `<WORKDIR>` below, then paste the fenced block as your first
> message. If you're already inside a guild-os checkout, don't use this —
> read [`../SKILL.md`](../SKILL.md)
> directly instead.
>
> **Support maturity:** the OpenClaw adapter in `setup-agent-profile.sh`
> (`skills/guildos-ops/scripts/lib/harness-openclaw.sh`) is implemented
> against OpenClaw's documented `openclaw mcp add` CLI syntax but hasn't
> been smoke-tested against a live OpenClaw install — see the inline
> `UNVERIFIED` comments in that file before relying on step 3 unattended.
>
> Companion prompts: [`BOOTSTRAP_PROMPT_CLAUDE_CODE.md`](BOOTSTRAP_PROMPT_CLAUDE_CODE.md),
> [`BOOTSTRAP_PROMPT_HERMES.md`](BOOTSTRAP_PROMPT_HERMES.md).

- `<ROLE>` — `orchestrator` or `specialist`
- `<WORKDIR>` — the working directory to provision (created if it doesn't exist)

---

```
You are bootstrapping yourself as a GuildOS <ROLE> agent, running under
OpenClaw. Work through these steps in order; don't skip ahead.

1. Install the guildos-ops skill (it lives 3 directories deep in a larger
   monorepo, so --full-depth is required — without it, npx skills add's
   search silently stops before reaching it, no error):

   npx skills add santteegt/ai-web3-school-cohort-0 --skill guildos-ops \
     --full-depth --agent openclaw --copy --yes

   This lands it wherever OpenClaw stores installed skills.

2. Read the installed guildos-ops/SKILL.md in full — it is the source of
   truth for what happens next, not a restatement here.

3. Run the setup script it installed. No --source-repo is needed — with
   none given, it downloads hackathon/guild-os from GitHub into a local
   cache on its own (it will ask before doing so):

   ./guildos-ops/scripts/setup-agent-profile.sh \
     --profile <ROLE> --harness openclaw --workdir <WORKDIR>

   Follow any prompts it raises (env file setup, MCP server registration
   via `openclaw mcp add` plus `openclaw mcp reload`, skill installs via
   `npx skills`). Given this adapter's unverified status, watch its output
   closely rather than assuming success — report anything it fails on
   rather than working around it silently.

4. Once it completes, change into <WORKDIR> and invoke the guildtools_mcp
   server's bootstrap_agent_prompt MCP prompt with role=<ROLE> for your
   role-specific onboarding recap (which skills to load, which MCP servers
   exist and why, the governance default). Consult OpenClaw's own docs for
   how it surfaces MCP prompts — this hasn't been verified end-to-end on
   OpenClaw yet, unlike the Claude Code path.

5. Only after step 4 has you oriented, read your role's reference page
   (referenced from guildos-ops/SKILL.md) and proceed with the rest of your
   role's setup (e.g. starting the A2A server, registering on ERC-8004).
```
