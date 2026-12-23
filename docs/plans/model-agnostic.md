# Plan: the repository does not depend on one AI model

Status 2026-12-17: phase 1 (research) and phase 2 (design) done; phase 3a (canonical file, pointers, gate, test) built on branch
`model-agnostic`; phase 3b (the maintainer's rules into the repository) NOT done, waits for the PM to review section 4.

Maintainer, 2026-12-17: "We need to make this system agnostic of any one AI model as we tend to switch AI models quite a bit
(Codex, Gemini, Claude, Kimi, Grok, etc)."

Success condition: a fresh session of any of the five tools, started in a checkout, loads the same rules, can find every skill, and can run
every gate that a Claude hook runs today. Measured by: `tools/check_context_budget.py` (pointers, budget, skill index), and one cheap live
question per tool ("which file did you load, and what is Rule C?"), run by the PM (section 8; not yet run).

## 1. Research: what each tool loads

All pages read 2026-12-17. "Doc" = the vendor's own page. UNVERIFIED = I did not find a primary source.

| Tool | Instruction file, how it is found | Nested files | Size limit | Import | Source |
|---|---|---|---|---|---|
| AGENTS.md convention | `AGENTS.md` at the repository root, plain Markdown | Nearest file wins; a user's chat prompt beats every file | none stated | none | https://agents.md ; stewarded by the Agentic AI Foundation (Linux Foundation); migration advice there: rename, and leave a symlink under the old name |
| OpenAI Codex CLI | Global `<home>/.codex/` (`AGENTS.override.md`, else `AGENTS.md`); then from the project root (usually the git root) down to the cwd, one file per folder: `AGENTS.override.md`, `AGENTS.md`, then `project_doc_fallback_filenames`. Joined root-first, so nearer files override | Yes, per folder | **32 KiB** (`project_doc_max_bytes`) for all files together; it stops adding files at the limit | **None documented** | https://learn.chatgpt.com/docs/agent-configuration/agents-md (redirect of developers.openai.com/codex/guides/agents-md) |
| Gemini CLI | `GEMINI.md`: global `<home>/.gemini/GEMINI.md`, workspace folders and their parents, and "just-in-time" when a tool touches a path (ancestors up to a trusted root). `context.fileName` in `settings.json` takes a list, e.g. `["AGENTS.md","CONTEXT.md","GEMINI.md"]` | Yes, just-in-time | none stated | `@file.md`, relative or absolute | https://github.com/google-gemini/gemini-cli/blob/main/docs/cli/gemini-md.md ; also https://agents.md (the setting) |
| Claude Code | `CLAUDE.md` (and a CLAUDE.md inside `.claude/`, `CLAUDE.local.md`), the start folder and every parent; subfolder files when a file there is read. **Reads `AGENTS.md` itself since v2.1.277, but only when no CLAUDE.md exists above the cwd**; a CLAUDE.md that imports AGENTS.md is the documented way to share one file | Yes | advice: under 200 lines; on-demand file about 40,000 chars on a 200K window (`docs/reference/harness-facts.md`, section 2) | `@path`, four hops at most; on Windows write `/` not `\`; skipped inside code spans; a path outside the working directory asks for approval once | https://code.claude.com/docs/en/memory (sections "Import additional files", "AGENTS.md") |
| Kimi Code CLI (the successor of kimi-cli, which "will be gradually wound down") | `AGENTS.md` in the project root; `<home>/.kimi/AGENTS.md` global; merged from root to cwd, including `.kimi/AGENTS.md` (template variable `${KIMI_AGENTS_MD}`). A `--system-prompt` flag beats both | Yes, root to cwd | none stated | none documented | https://www.kimi.com/en/help/kimi-code/cli-customization (via search result) ; https://raw.githubusercontent.com/MoonshotAI/kimi-cli/HEAD/docs/en/customization/agents.md |
| Grok Build CLI (xAI) | In every folder from the repository root down to the cwd it reads `AGENTS.md`, `Agents.md`, `AGENT.md`, `CLAUDE.md`, `Claude.md`, `CLAUDE.local.md`, and every `*.md` in `.grok/rules/`, `.claude/rules/`, `.cursor/rules/` (no frontmatter handling). Outside git only the cwd. `grok inspect` lists what loaded | Yes, deeper wins | none ("files load in full") | none documented | https://docs.grok.com/build/features/project-rules (redirect of docs.x.ai) |

Skills (the same pages and files):

| Tool | Skill folders | Source |
|---|---|---|
| Claude Code | `.claude/skills/<name>/SKILL.md` | the repository today |
| Kimi Code | project: `.kimi/skills/`, **`.claude/skills/`**, `.codex/skills/`, `.agents/skills/`; user: `<home>/.kimi`, `<home>/.claude`, `<home>/.codex`, `<home>/.config/agents/skills`, `<home>/.agents/skills` | https://raw.githubusercontent.com/MoonshotAI/kimi-cli/HEAD/docs/en/customization/skills.md |
| Gemini CLI | `.gemini/skills/` or its alias `.agents/skills/`; `.claude/skills` is NOT listed | https://raw.githubusercontent.com/google-gemini/gemini-cli/main/docs/cli/skills.md |
| Codex, Grok | UNVERIFIED (the Codex skills page returned 404; Grok's rules page lists no skill folder). Both read a skill index in AGENTS.md like any text | not found |

What this means:
1. **Codex has no import and a 32 KiB cap.** A pointer file cannot work for it; the canonical file must be `AGENTS.md` itself and must be small. Today's `CLAUDE.md` is 34,600 bytes: Codex would cut it, and today Codex reads nothing from this repository at all (it ignores `CLAUDE.md`).
2. **Gemini and Claude both import**; Kimi and Grok read `AGENTS.md` natively. So `AGENTS.md` is the only file that all five read.
3. **Grok also reads `CLAUDE.md` and `.claude/rules/`** (a duplicate load of the pointer text, about 6 KB; harmless, see risks).

Symlink or import on Windows. Documented imports (Claude, Gemini) need no right. A symlink needs Developer Mode or an administrator on Windows, and
Git for Windows checks one out as a plain text file holding the path when `core.symlinks` is false. I did not test this here and I did not find a vendor page on it:
UNVERIFIED, so the design uses no symlink. Claude's own docs say it also does not follow a `CLAUDE.md` symlink that points at a network path.

## 2. Options

| | (a) Canonical `AGENTS.md`, thin pointers | (b) `CLAUDE.md` stays canonical, copies for the others | (c) Do nothing |
|---|---|---|---|
| Codex, Kimi, Grok | read the real rules | read a copy | read nothing (Codex, Kimi) or the Claude file (Grok) |
| Drift | none: one copy; the gate checks the pointers | a copy drifts at the next edit; a gate would need to diff 30 KB files; Codex still cuts a 34 KB copy | the rules are Claude-only |
| Cost | one move of 2 sections, one gate extension (done, section 6) | 2 more copies to sync on every rule change | 0 now; each model switch starts without the rules |
| Risk | Claude loads one more hop; Grok loads a small duplicate; older docs say "CLAUDE.md" | a stale copy gives a model wrong rules and nobody sees it | the maintainer's stated need is not met |
| Undo | `git revert` of one commit; restore the two sections | delete the copies | none needed |

**Chosen: (a).** It is the only one in which one edit reaches every tool, it is the convention that four of the five tools read natively, and Claude's
documentation names the pointer as the way to share one file. What would change the choice: a vendor that stops reading `AGENTS.md`; Claude
Code making `AGENTS.md` and `CLAUDE.md` coexist by default (then the pointer could go).

Named risks and the answer to each:
- **Claude-only text in the shared file.** The two Claude-only sections (how Claude loads files; the Agent tool's model and effort routing, 5,900 bytes) moved to `CLAUDE.md`. The gate refuses them back in `AGENTS.md`.
- **A model reads `.claude/AGENTS.md` (our lessons file) as an instruction file.** Claude reads that name only when no `CLAUDE.md` exists; Codex only if started inside `.claude/`. Not done now: rename it to a new name for it (LESSONS in `.claude/`) later (82 files cite the old name; one mechanical change, with `tools/check_doc_paths.py` as its gate).
- **The parent folder.** Sessions start in `Achaea/`, which is not a git repository (outside git). Claude is covered by the existing parent `CLAUDE.md` (`@LEVI-Achaea/CLAUDE.md`, now two hops). Codex finds no git root there and has no import. **PM action, outside git:** add to the parent folder `AGENTS.md` and `GEMINI.md` the one line "Rules: read LEVI-Achaea/AGENTS.md (a worktree: lv-<name>/AGENTS.md) before any work." and, for Gemini, the import `@LEVI-Achaea/AGENTS.md`. Without them the model must be started inside a checkout; `AGENTS.md` says so.
- **Rules reach a new session only after the main checkout fast-forwards** (unchanged; `CLAUDE.md` of the parent imports the main checkout).

## 3. Where the maintainer's standing rules live (design; NOT moved yet)

Today they are in Claude auto memory (`<home>/.claude/projects/<start folder key>/memory/`, index `MEMORY.md`, 95 files), which no other tool
reads, and which is outside git. Design: one repository file, the file `maintainer-rules` (in `docs/`), one line per rule, each with the date and the
maintainer's own words where short, no names of players, no accounts, no machine paths. `AGENTS.md` gets one line pointing at it (this adds to the
byte budget: write it only when the file exists, because `tools/check_doc_paths.py` refuses a line that cites a missing file). The memory stays as Claude's own cache; a rule changes in the repository first.
Until the file exists, a non-Claude model does not see these rules: that is the open gap, and it is why phase 3b matters.

## 4. Carry-over list for the PM to review (nothing moved)

Rule for the split: **carry** = a standing rule or preference that steers work and contains nothing private; **already home** = the repository already has it, so
the memory copy is a cache; **leave out** = private, personal, other people, machine or account state, or a transient resume card.

**Carry into the file `maintainer-rules` (in `docs/`)** (one or two lines each, rewritten without names):
- `decide-and-build` (decide, build, test, release, then report; no menu of choices), `release-as-ready` (release each tested part at once), `push-back-on-decisions` (push back with the reason), `priority-by-maturity` (say what a request costs and where it fits; only the rule, not the board ids)
- `analysis-self-check` (every action on every axis, a number on every cost, listed assumptions, one blind reviewer), `decision-review-in-analysis` (review class decisions against the decision log; show our own numbers at decision screens), `boon-usage-first` (count how often a condition fired before opining), `worth-before-cost` (weigh a defence's worth before cutting it), `boon-lines-tagged` (tag and count each boon line)
- `blocked-work-and-least-resources` (work on an unblocked task; one run carries every check), `steering-first` (anything that steers everything else is priority 1), `live-checks-to-pm` (every leftover in-game check goes to the PM session)
- `local-build-first` and `user-reimport-workflow` (rebuild locally after each push; say "reimport"; read the profile `config.lua` first when a fix "does not work"; drop the profile paths)
- `only-new-systems` (delete an old script with its callers), `wade-restock` (the only authorised buying is the wade supplies his `gowade` starts; dry run first), `pvp-solo-and-group` and `pvp-adaptive-goal` (his PvP goals, as two lines), `news-and-lore` (every Changes and Classleads line gets a verdict; ONLY that part), `repo-private` (do not make the repository public or mirror it without his word; omit the account name), `mib-clan-guides` (only: guides for players carry no personal information), `mudlet-mcp` (read-only unless approved; commands that only ask the game are allowed; omit the paths)

**Already home** (skip; the repository states them): `clean-up-after-yourself` (AGENTS.md Rule C), `documentation-first`, `ask-the-game`, `class-work-starts-live`, `release-chain-discipline`, `review-refresh`, `secret-scan-owner` (tools/check_secrets.py), `outside-models` (docs/outside-models.md), `system-rename` (docs/plans/system-rename.md), `tutorial-and-other-players`, `ui-style` (style-guide.md), `profile-backup-restore-defect` (issue #177), `chat-lessons`, `classleads`, `wade-analytics`, `stat-impact-project`, `decision-log-project`, `mnemosyne-season-3`, `timing-theorycraft-project`, `gear-audit`, `armour`, `artefacts`, `duplicate-items`, `talismans`, `slc`, `mindnet`, `mudlet-mapper`, `basher`, `basher-overhaul`, `codebase-structure`, `build-system`, `limb-damage-mechanics`, `gmcp-backlog`, `gui-windows`, `affliction-tracking`, `curing`, `bug-patterns` and every class note (`serpent`, `shaman`, `magi`, `apostate`, `blademaster`, `tekura`, `shikudo`, `dwb-runie`, `dragon`, `dwc`, `psion`, `snipe`, `bard`, `runewarden`, `alchemist`, `depthswalker-pvp`, `sentinel-matchup`), `mnemosyne`. CLAUDE.md already says a fact about the code or the game never lives only in memory; the PM should run one gap audit (grep a sample of facts of the large notes `bug-patterns` 134 KB, `mnemosyne` 213 KB, `basher` 67 KB, `serpent` 62 KB in `.claude/AGENTS.md` and `.claude/projects/`) and move what is only in memory. `boon-priority-order` and `nightmare-bleed-decisions` hold decisions about systems: move to `.claude/projects/mnemosyne/` and the basher README, not to the rules file. `sentinel-matchup` and `depthswalker-pvp` name other players: if moved, strip the names first.

**Leave out, with the reason:**
- Notes about the maintainer's own life, his standing in the game and his other projects: private, so they stay out.
- `onedrive-save-conflicts` (mentions a reporting token and the profile folder), `vscode-worktree-counts`, `profile-backup-restore-defect` (machine state).
- `all-classes-program`, `group-offense-wave2`: resume cards (transient state of one session).
- Anything with an email address, a token or a password: none found in the notes I carry; a grep of the carried notes for `@x.com|token|password` hit only `onedrive-save-conflicts` (left out) and `secret-scan-owner` (a gate name).

The PM reviews this list; the carry set is then written by one session, and a second session reads the result for private text before the push.

## 5. Skills for a model without a skill loader

`AGENTS.md` carries a five-row index of all 17 skills (`.claude/skills/<name>/SKILL.md`) and one instruction: open the row's file and follow it, reading
a Claude-only step as its nearest equivalent. Kimi finds `.claude/skills/` itself; Gemini would need `.agents/skills/` (not created: a second copy to keep; a pointer only if a Gemini user needs auto-discovery).
The gate fails when a skill folder is not named in `AGENTS.md`. Skills with Claude-specific steps (`outside-team`, `debate`, `deep-review` start subagents) stay usable as text; their dispatch scripts are model-neutral Python.

## 6. Gates that only Claude hooks run

| Gate | Today | Now |
|---|---|---|
| `tools/hook_python_stdin.py` (PreToolUse) | Claude only, from the start folder's settings | already a CLI: `--judge "<command>"`, exit 2 = refused; named in `AGENTS.md`. Cannot block another tool's call; the rule is also in the agent brief. Stays Claude-enforced, any-model-callable |
| `tools/hook_number_labels.py` (Stop) | Claude only | already a CLI: `--judge "<text>"`, exit 2 = an unlabeled number; named in `AGENTS.md`. Same status |
| `tools/ci_local.py`, `.githooks/pre-push` | any tool | unchanged; these bind every model |
| `.claude/settings*.json` hooks that never load | nobody | unchanged (harness-facts, section 1) |

Honest limit: a hook blocks; a CLI that a model must remember to call does not. The only enforcement that is model-neutral is `pre-push` and CI. Moving the
two checks into `pre-push` (the number-label check on a commit message does not fit; the stdin check has no push to see) is not worth it. They stay SOFT outside Claude.

## 7. Byte budget (`tools/context_budget.json`)

| File | Size now | Ceiling | Why |
|---|---|---|---|
| `AGENTS.md` | 30,313 | 30,500 | Codex stops at 32 KiB; 2 KiB left for a global file. (34,600 before: Rule B, 7 lines, now points to the agent brief; two Claude-only sections moved out; a skill index added) |
| `CLAUDE.md` | 6,312 | 8,000 | the two Claude-only sections |
| `GEMINI.md` | 365 | 1,000 | a pointer |

A ceiling only goes down (`--lower`). `AGENTS.md` has 187 bytes of room: the next rule goes to its one home and AGENTS.md gets a line at most; the ceiling stays under Codex's limit even if more is added elsewhere.
`check_context_budget.py` also fails when a pointer lacks the `@AGENTS.md` line, when a Claude-only section is back in `AGENTS.md`, and when a skill is not indexed; `tools/test_check_context_budget.py` has a case for each, and both are CI steps `budget` and `budget-test`.
`check_context_budget.py --moves --base HEAD --file CLAUDE.md`: 171 rows left the old CLAUDE.md, 161 are verbatim in the new files, 10 are not: the old title, the old "Last Updated" line, and Rule B's eight lines (steps 1-6 are in `docs/ai-includes/agent-brief.md` section "Ask one question, take one answer", wrapped differently; step 7 is in the one-line replacement).

## 8. The outside team (`/outside-team`, `docs/outside-models.md`)

The dispatchers (`agy`, `kimi`, `codex`, `grok` runs) do not change. What changes: a run started inside a checkout (Codex with `--cd` on the tree; Gemini in the tree)
now loads `AGENTS.md` / `GEMINI.md` by itself. Before, Codex loaded nothing and Gemini loaded no file. Effects: (1) a reviewer now sees rules that say "stage by path, push to main" while its packet says read-only; the packet still wins
(a user prompt outranks files in the AGENTS.md convention) but the blind first pass must be re-read for a changed answer; (2) runs in a folder of copies (Kimi, Grok, the documented way) load only what is copied: unchanged, copy `AGENTS.md` into the folder only if the reviewer needs the rules.
**UNVERIFIED, next safe check (owner: PM session):** one Codex question and one Gemini question from a worktree, read-only, "name the instruction files you loaded and give Rule C", and confirm `AGENTS.md` and the 32 KiB cut. The check costs one short run each.

## 9. Done and not done

Done on branch `model-agnostic`, no version (docs and tools only): `AGENTS.md` (canonical), `CLAUDE.md` (import + Claude-only sections), `GEMINI.md`, `tools/context_budget.json`,
the pointer check in `tools/check_context_budget.py`, its tests. Not done, owner PM: section 4 (review, then write the file `maintainer-rules` (in `docs/`) and one line in `AGENTS.md`), the parent-folder pointers (section 2), the Codex/Gemini live question (section 8),
the `.claude/AGENTS.md` rename, a fast-forward of the main checkout after the push (new sessions read the main checkout's file).
Recheck: when a vendor page above changes (Claude Code's `AGENTS.md` support is v2.1.277 and newer; Codex's default limit is 32 KiB), and at each model switch.

## Live check, 2026-12-17 (PM Achaea, read-only questions from this tree)

- **Codex** (gpt-6-astra, `codex exec -s read-only -C <tree>`): loaded `AGENTS.md`; quoted its "## Parallel Sessions
  (MANDATORY)" heading. Its first heading answer ("## Standing rules for recovery") came from the maintainer's global Codex
  instructions, loaded first. PASS.
- **Gemini** (gemini-4-neon-high via tools/gemini_review.py): loaded `AGENTS.md` and `GEMINI.md`, quoted both first headings,
  and said `AGENTS.md` was loaded "with the final 6,520 bytes truncated" (its own report, UNVERIFIED). So Gemini sees about
  the first 23.8 KB. OPEN: trim `AGENTS.md` to 23,000 bytes or less (lower the budget ceiling in tools/context_budget.json),
  moving detail to its homes; until then the sections at its end are not seen by Gemini.
- Claude, Kimi, Grok: not asked in this check (Claude loads CLAUDE.md, which imports AGENTS.md, as documented).
