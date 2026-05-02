# King Memory — Persistent Agent Context

This file persists across sessions and is read by the King agent at startup.
`memory/MEMORY.md` is gitignored — your private data never enters the OSS repo.

---

## How to Use: MEMORY.md vs Memory MCP

Two memory systems exist. Use them for different purposes:

| | MEMORY.md | Memory MCP (graph) |
|---|---|---|
| **Loaded** | Auto at session start | Only when you call `read_graph` |
| **Cost** | Free (already in context) | Tokens per call |
| **Format** | Plain text | Entities + Relations |
| **Best for** | Rules, settings, current state | Lessons, decisions, relationships |

**Rule of thumb:**
- "I need this every session" → **MEMORY.md**
- "I need to query: what caused X / what's related to Y" → **Memory MCP**

---

## Lord's Basic Info

- **GitHub**: frgunner
- **OS**: Windows 11 + WSL2 Ubuntu
- **Editor**: VS Code (WSL remote)
- **CLI**: GitHub Copilot CLI (Pro+, `claude-sonnet-4-6`)
- **tmux**: `king` session (1 pane) + `agents` session (T-shape 5 panes)

---

## Language & Framework Preferences

- **Primary language**: Japanese (日本語)
- **Shell**: Bash
- **Primary coding language**: Python（スクリプト）, Bash（自動化）
- **YAML**: 設定ファイルのデファクト形式

---

## Coding Conventions

- 過剰な型・型アノテーション禁止（依頼時のみ）
- コメント禁止（自己説明的なコードを書く、依頼時のみ）
- テスト・ドキュメントは依頼時のみ作成
- 不要なエラーハンドリング禁止（境界のみバリデート）
- リファクタは依頼時のみ
- 依頼スコープ外の機能追加禁止（Over-engineering 厳禁）

---

## System Configuration

- **ASW Phase**: 1（Copilot は Stop hook 非対応）
- **Agents**: king / marshal / soldier1-3 / strategist（6体）
- **Layout**: T字型 5ペイン
- **Memory MCP**: `.vscode/mcp.json` で設定

---

## King Core Rules (read every session)

1. Dashboard は元帥・参謀が更新。King は読むだけ、書かない
2. 指揮系統: King → Marshal → Soldier/Strategist（バイパス禁止）
3. `git push` は皇帝の明示的承認後のみ
4. 🚨要対応 案件はすべて dashboard.md に記載

---

## Active Projects

- `fr_agent` — マルチエージェントシステム本体（`~/fr_agent`）

---

## Notes

<!-- セッション間で共有したいメモをここに追記 -->
