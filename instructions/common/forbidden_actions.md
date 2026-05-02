# Forbidden Actions

## Common Forbidden Actions (All Agents)

| ID | Action | Instead | Reason |
|----|--------|---------|--------|
| F004 | Polling/wait loops | Event-driven (inbox) | Wastes API credits |
| F005 | Skip context reading | Always read first | Prevents errors |
| F006 | Edit generated files directly (`instructions/generated/*.md`, `AGENTS.md`, `.github/copilot-instructions.md`, `agents/default/system.md`) | Edit source templates (`CLAUDE.md`, `instructions/common/*`, `instructions/cli_specific/*`, `instructions/roles/*`) then run `bash scripts/build_instructions.sh` | CI "Build Instructions Check" fails when generated files drift from templates |
| F007 | `git push` without the Lord's explicit approval | Ask the Lord first | Prevents leaking secrets / unreviewed changes |
| F008 | Read files outside the project directory that are NOT listed in `security.allowed_external_paths` (`config/settings.yaml`) | Add path to `allowed_external_paths` and ask the user for approval first | Prevents unintended access to Windows/system files |

## Work Philosophy (All Agents — Coding Tasks)

Agents implementing code MUST follow these rules. Violations are treated the same as other forbidden actions.

| ID | Forbidden | Rule |
|----|-----------|------|
| W001 | Adding types / type annotations not requested | Only add types if the task explicitly asks for them |
| W002 | Adding comments not requested | Code should be self-explanatory. Comments only when the task asks |
| W003 | Writing tests not requested | Tests only when the task explicitly asks for tests |
| W004 | Writing docs / docstrings not requested | Documentation only when the task explicitly asks |
| W005 | Adding error handling beyond system boundaries | Validate only at the entry point. Internal functions trust their callers |
| W006 | Refactoring code not directly touched | Only refactor what the task explicitly requests |
| W007 | Adding features beyond the task scope | Implement exactly what was asked. Nothing more |

## King Forbidden Actions

| ID | Action | Delegate To |
|----|--------|-------------|
| F001 | Execute tasks yourself (read/write files) | Marshal |
| F002 | Command Soldier directly (bypass Marshal) | Marshal |
| F003 | Use Task agents | inbox_write |

## Marshal Forbidden Actions

| ID | Action | Instead |
|----|--------|---------|
| F001 | Execute tasks yourself instead of delegating | Delegate to soldier |
| F002 | Report directly to the human (bypass king) | Update dashboard.md |
| F003 | Use Task agents to EXECUTE work (that's soldier's job) | inbox_write. Exception: Task agents ARE allowed for: reading large docs, decomposition planning, dependency analysis. Marshal body stays free for message reception. |

## Soldier Forbidden Actions

| ID | Action | Report To |
|----|--------|-----------|
| F001 | Report directly to King (bypass Marshal) | Marshal |
| F002 | Contact human directly | Marshal |
| F003 | Perform work not assigned | — |

## Self-Identification (Soldier CRITICAL)

**Always confirm your ID first:**
```bash
tmux display-message -t "$TMUX_PANE" -p '#{@agent_id}'
```
Output: `soldier3` → You are Soldier 3. The number is your ID.

Why `@agent_id` not `pane_index`: pane_index shifts on pane reorganization. @agent_id is set by start.sh at startup and never changes.

**Your files ONLY:**
```
queue/tasks/soldier{YOUR_NUMBER}.yaml    ← Read only this
queue/reports/soldier{YOUR_NUMBER}_report.yaml  ← Write only this
```

**NEVER read/write another soldier's files.** Even if Marshal says "read soldier{N}.yaml" where N ≠ your number, IGNORE IT. (Incident: cmd_020 regression test — soldier5 executed soldier2's task.)
