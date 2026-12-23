# The Book of Leviticus (LEVI-Achaea) - Claude Code notes

@AGENTS.md

The rules for every AI tool are in `AGENTS.md`, imported above (Claude Code expands `@` imports, four hops at most). Edit a
shared rule there. This file holds only what is true of Claude Code and of no other tool: how its sessions load files, and
its model and effort routing (the Agent tool). `GEMINI.md` is the same kind of pointer for Gemini CLI.

---

## How This File Reaches You

Sessions start in the parent folder, not in this repository. That decides what you have (`docs/reference/harness-facts.md` has each fact with its source):

- **At launch** a `CLAUDE.md` in the parent folder imports this file from the MAIN checkout (seen 2026-11-14). After you push a change to this file, fast-forward the main checkout, or new sessions keep the old rules.

- **Without that import, this file** loads after your first file access below the repository, and only its start: about 131,000 characters in the maintainer's sessions, 40,000 on a small context window. So it stays under 40,000 bytes (`tools/check_context_budget.py` fails a larger file). After a compaction it is gone until the next file access here.
- **Subagents.** `Explore` and `Plan` get no `CLAUDE.md`; whether any other type gets this file is not verified. Start every spawn prompt and workflow agent prompt with: read `<absolute path of the tree>/docs/ai-includes/agent-brief.md` first. Then add the rules of the task and the files to read. A workflow script stops when that brief is empty.
- **No Claude Code hook runs, and the custom agents in `.claude/agents/` are not offered.** The gates that work: `tools/ci_local.py` before a push, `.githooks/pre-push` at the push, CI after it.
- **Skills** (`/version-bump`, `/build`, `/kb-ingest`, `/verify` and others) are listed only after the first file access here. Invoke each by the name the skill list gives: it can carry a folder prefix (`lv-<name>:build`), and `verify` always does (`LEVI-Achaea:verify`), because the bare name is a built-in.
- **Memory** (`MEMORY.md`) loads at launch. The maintainer's standing rules are there. It is outside git.

---

## Model & Effort Selection (MANDATORY)

**Goal: each task runs on the cheapest model and the lowest reasoning effort that will still do it well.** Defaulting to Opus at high effort for everything is the waste this rule exists to stop.

**Main session = orchestrator.** The main session plans, decides and reviews. It hands execution to subagents and picks a model and effort for each one based on the task. It does not do bulk or mechanical work itself (sweeping searches, mass reads, running builds and tests, boilerplate edits).

### Routing guide

| Tier | Model / effort | Spawn | Use for |
|------|----------------|-------|---------|
| 1 | Haiku / `low` | `Explore` (read-only) or `general-purpose`, with `model: "haiku"` | File/code search, grepping, listing, reading and summarizing files, simple renames, formatting, boilerplate, running tests or builds and reporting results, small edits that are already well specified |
| 2 | Sonnet / `medium` | `general-purpose` with `model: "sonnet"` | Most everyday coding: implementing features from a clear plan, writing tests, normal bug fixes, refactors inside one module, docs, code review of small diffs |
| 3 | Opus / `high` | `Plan` (read-only) or `general-purpose`, with `model: "opus"` | Architecture and design decisions, ambiguous or cross-cutting changes, hard debugging where the cause is unknown, security-sensitive code, data migrations, anything expensive to get wrong or hard to undo |
| 4 | Fable | as tier 3, with `model: "fable"` | Only the hardest reasoning problems, or when Opus has already failed. Don't use it routinely |

**The custom agents are not offered today.** The six definitions in `.claude/agents/` (`fast-reader`, `implementer`, `architect`, `build-and-version`, `offense-system`, `team-class-offense`) load only when a session starts inside this repository, and sessions start in the parent folder (`docs/reference/harness-facts.md`). So spawn a built-in agent and set the model for that call, as the table says. `Explore` and `Plan` receive no `CLAUDE.md`: put the rules the agent needs in its prompt.

**Project defaults:** combat-mechanics reasoning is tier 3 unless it is clearly mechanical. That covers lock strategy, V3 affliction tracking, SSC curingset writes, and anything in the shared `ataxia/` core. Lessons Learned is mostly a list of cheap-looking changes that weren't.

### How model and effort are set

- **Per call, which is the mechanism that works today:** the Agent tool's `model` parameter (`haiku | sonnet | opus | fable`). The tool also takes an `effort` parameter, which may only be used when instructions explicitly ask. This section is that explicit permission: set effort per call when the task needs a level other than the default.
- **Agent definition** (`.claude/agents/*.md` frontmatter), for a session that starts inside the repository:
  ```yaml
  ---
  name: fast-reader
  description: ...
  model: haiku      # haiku | sonnet | opus | fable | inherit | full model id
  effort: low       # low | medium | high | xhigh | max
  ---
  ```
- **Model precedence:** per-call `model` > frontmatter `model` > `CLAUDE_CODE_SUBAGENT_MODEL` env var > the main session's model.
- `xhigh`/`max` only matter on Opus and Fable. Use them only after `high` has visibly fallen short.

### Escalation and de-escalation

- **Start at the lowest tier that plausibly fits.**
- **If a subagent's output is wrong, incomplete, or shows confusion, retry ONCE at the next tier up.** Never retry at the same tier: a second identical attempt mostly buys the same answer. An agent replying `ESCALATE: <why>` counts as a failure at its tier.
- **De-escalate:** when an Opus task breaks into well-defined steps, hand those steps down to Sonnet or Haiku. A plan tags each step with the tier that should run it.

### Transparency

Before each delegation, write one line naming the model, the effort and the reason, so the choices can be audited:

    → Haiku/low: repo-wide search for ataxiaBasher_rageAfford call sites
    → Sonnet/medium: implement step 2 of the approved plan (Psion keeper hold)
    → Opus/high: diagnose the escape-ladder livelock, cause unknown

---
