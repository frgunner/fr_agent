# fr_agent プロジェクト 引き継ぎドキュメント

## 0. プロジェクト概要

`yohey-w/multi-agent-shogun` を fork し、以下の方針で自分仕様のマルチエージェント・オーケストレーションシステムを構築する。

- **目的**: ソフトウェア開発を中心に、複数 AI エージェントを並列稼働させて作業効率化
- **アーキテクチャ**: tmux + YAML ファイル経由の階層型エージェント連携（API 連携コストゼロ）
- **主 CLI**: GitHub Copilot CLI（Pro+ プラン）

---

## 1. 確定事項（Decisions）

### 1-1. 命名体系（戦国メタファ → 王朝/軍制メタファ）

| 旧（戦国） | 新（英字 ID） | 日本語呼称 | 数 | 役割 |
|---|---|---|---|---|
| —（人間） | Emperor | 皇帝 | 1（操作者） | 最終命令者 |
| Shogun（将軍） | `king` | 王 | 1 | ユーザー窓口・即座委譲のみ |
| Karo（家老） | `marshal` | 元帥 | 1 | タスク分解・配分・QC・dashboard 管理 |
| Ashigaru（足軽） 1〜7 | `soldier1`〜`soldier3` | 兵 | **3**（7→3 に削減） | 並列実装ワーカー |
| Gunshi（軍師） | `strategist` | 参謀 | 1 | 分析・設計・評価 |

**合計エージェント数**: 6 体（オリジナル 9 体から削減）

### 1-2. リポジトリ・環境

| 項目 | 値 |
|---|---|
| GitHub fork 先 | `frgunner/fr_agent` |
| ローカルパス | `~/fr_agent`（WSL2 Ubuntu 内） |
| upstream | `yohey-w/multi-agent-shogun` |
| 作業ブランチ | `personal/main`（main は本家同期専用に温存） |
| OS | Windows 11 + WSL2 Ubuntu |
| エディタ | VS Code（WSL リモート接続） |

### 1-3. CLI / モデル

| 項目 | 値 |
|---|---|
| 主 CLI | GitHub Copilot CLI |
| プラン | GitHub Copilot Pro+ |
| デフォルトモデル | `claude-sonnet-4-6`（Copilot 経由）想定 |
| Extended Thinking | 参謀（strategist）のみ有効 |
| ASW Phase | **1 固定**（Copilot は Stop hook 非対応のため Phase 2/3 不可） |
| Memory | Copilot CLI の MCP に Memory MCP サーバを別途接続（`memory/agent_memory.jsonl`） |

### 1-4. 削除する機能

| 機能 | 理由 |
|---|---|
| シャウトモード（戦国エコー） | API トークン節約 + メタファ不要 |
| SayTask（音声タスク管理） | 用途外 |
| ntfy（スマホ通知） | 用途外 |
| Android 専用アプリ | 用途外 |
| Claude Code Stop hook (`.claude/settings.json`) | Copilot 主体のため不要 |

### 1-5. tmux レイアウト（T 字型・5 ペイン構成）

```
session: king（1 ペイン）
┌────────────────────────────────────┐
│              king (王)             │
└────────────────────────────────────┘

session: agents（5 ペイン T 字）
┌────────────────────────────────────┐
│           marshal (元帥)           │
├──────────┬──────────┬──────────────┤
│ soldier1 │ soldier2 │   soldier3   │
├──────────┴──────────┴──────────────┤
│         strategist (参謀)          │
└────────────────────────────────────┘
```

### 1-6. upstream 追従ポリシー

- `main` ブランチ: 本家の `upstream/main` と同期するためだけに使う
- `personal/main` ブランチ: 自分の改造はすべてここに積む
- 本家更新の取り込みは手動チェリーピック方式

```bash
git fetch upstream
git checkout main && git merge upstream/main
git checkout personal/main
git diff main personal/main   # 影響確認後
git merge main                # or cherry-pick で部分取り込み
```

### 1-7. 作業哲学（指示書 `instructions/common/` に注入予定）

- 過剰な型・コメント禁止
- テスト・ドキュメントは依頼時のみ
- 不要なエラーハンドリング禁止（境界でのみバリデート）
- リファクタは依頼時のみ

---

## 2. 進捗状況（Phase 別）

| Phase | 状態 | 内容 |
|---|---|---|
| Phase 0: fork & 基盤 | ✅ 完了 | fork、clone、upstream 設定、`personal/main` ブランチ作成、VS Code 接続 |
| Phase 1: 不要機能削除 | ✅ 完了 (5760cc6) | SayTask / ntfy / Android / シャウト / Claude 専用機構の削除 |
| Phase 2: 命名リネーム | ✅ 完了 (82b0bf1 → merged 61ba441) | 全用語を king/marshal/soldier/strategist に統一、`personal/main` へマージ済 |
| Phase 3: 構成変更（9→6） | ✅ 完了 | エージェント削減（9→6）、tmux T 字 5 ペインレイアウト適用 |
| Phase 4: Copilot 主体最適化 | ✅ 完了 | Copilot CLI 統合、MCP 接続、ASW Phase 1 設定 |
| Phase 5: 業務埋め込み | ✅ 完了 | 指示書注入、projects.yaml 設定、screenshot.path 設定、memory/MEMORY.md 初期化 |
| Phase 6: 検証 | 🟡 一部完了 | 静的チェック完了。E2E・Memory永続化はtmux起動後に手動確認要 |

### Phase 0 完了の証跡

```bash
$ git remote -v
origin    https://github.com/frgunner/fr_agent.git           (fetch/push)
upstream  https://github.com/yohey-w/multi-agent-shogun.git  (fetch/push)

$ git branch
* personal/main
  main
```

---

### Phase 6 検証記録（2026-05-02）

#### 静的チェック結果（自動実施済み）

| # | 検証項目 | 結果 |
|---|---|---|
| 1 | `start.sh` 構文チェック | ✅ OK（`bash -n` pass） |
| 2 | `agent_status.sh` 構文チェック | ✅ OK（`bash -n` pass、ヘルプ表示正常） |
| 5 | メタファ残存ゼロ（旧用語 grep） | ✅ **0件**（HANDOFF.md・CHANGELOG.md・reports/ 除外） |
| 6 | upstream マージ試行 | ✅ **コンフリクトなし**（`git merge --no-commit upstream/main` → Already up to date） |

**upstream 状況**: `personal/main` は `upstream/main` (v4.6.0) のすべてのコミットを含む。コンフリクトなし。

#### 手動確認が必要な項目（tmux 起動後に実施）

| # | 検証項目 | 手順 |
|---|---|---|
| 3 | E2E 動作確認 | `./start.sh` 起動 → 「TS型ユーティリティ3つ調査して比較」コマンドを king ペインに入力 → 兵3体並列 → dashboard 集約確認 |
| 4 | Memory 永続化 | king ペインで `/clear` → 再起動後 `memory/MEMORY.md` の内容が反映されているか確認 |

---

### Phase 5 完了記録（2026-05-02）

**ブランチ**: `feat/phase5-business-setup` → `personal/main` へマージ予定

#### 変更概要
- `config/settings.yaml`: `screenshot.path` を明示（`/mnt/c/Users/<USER>/Pictures/fr_agent/`）
- `instructions/common/forbidden_actions.md`: 作業哲学ルール（W001〜W007）を追加
  - W001: 型アノテーション禁止（依頼時のみ）
  - W002: コメント禁止（依頼時のみ）
  - W003: テスト禁止（依頼時のみ）
  - W004: ドキュメント禁止（依頼時のみ）
  - W005: 境界以外のエラーハンドリング禁止
  - W006: リファクタ禁止（依頼時のみ）
  - W007: スコープ外機能追加禁止
- `config/projects.yaml`: プロジェクト一覧ファイル新規作成（`.gitignore` に除外例外を追加）
- `memory/MEMORY.md`: King 用永続記憶ファイル初期化（MEMORY.md.sample ベース、好み・規約・設定を記録）

---

### Phase 4 完了記録（2026-05-02）

**ブランチ**: `feat/copilot` → `personal/main` へマージ予定

#### 変更概要
- `config/settings.yaml` 新規作成: 全 6 エージェント `cli: copilot`、`asw_phase: 1` を明示
- `lib/cli_adapter.sh`:
  - `build_cli_command()`: copilot にモデルフラグ（`--model`）追加
  - `get_instruction_file()`: copilot の指示書を `instructions/generated/copilot-{role}.md` に変更
  - `validate_cli_availability()`: copilot のインストール手順を Ubuntu/WSL2 対応に更新
  - `get_startup_prompt()`: copilot にも Session Start 起動プロンプトを追加（codex と共通化）
- `first_setup.sh`:
  - STEP 5: Copilot CLI のインストール確認・認証指示を実装（プレースホルダから実側に）
  - STEP 11: Memory MCP 設定を `claude mcp add` から `.vscode/mcp.json` 方式に変更
  - 「次のステップ」案内を Copilot 認証手順に変更（`copilot auth login`）
- `scripts/inbox_watcher.sh`:
  - `ASW_PHASE` デフォルトを 2 → 1 に変更（Copilot は Stop hook 非対応）
  - copilot `/clear` 再起動を `build_cli_command()` 経由に変更（settings.yaml のモデル設定を反映）

---

### Phase 3 完了記録（2026-05-02）

**コミット**: `personal/main` 直接コミット

#### 変更概要
- `start.sh`: 9ペイン 3×3 グリッド → T字 5ペイン（marshal/soldier1-3/strategist）に変更
  - STEP 5.1 コメント・ログ文言を更新
  - 起動サマリー図を T字 ASCII アートに差し替え
  - soldier fallback を `soldier1 soldier2 soldier3`（7→3）に変更
- `lib/cli_adapter.sh`: `get_soldier_ids()` fallback を `soldier1 soldier2 soldier3` に変更
- `instructions/roles/marshal_role.md`: Soldier 1-7 / agents:0.1-0.7 → Soldier 1-3 / agents:0.1-0.3

---

### Phase 2 完了記録（2026-05-02）

**コミット**: `82b0bf1` → `feat/rename` → merge commit `61ba441` (`personal/main`)

#### 変更概要
- `CLAUDE.md` / `AGENTS.md` / `.github/copilot-instructions.md`: 全面書き換え
- `skills/shogun-*` → `king-*` (5 ディレクトリ git mv + 内容更新)
- `start.sh`: バナー刷新（天下布武/足軽 ASCII 除去）、`--kessen` → `--all-opus` にリネーム
- `README.md` / `README_ja.md` / `CONTRIBUTING.md` / `SECURITY.md` / `docs/philosophy.md` 更新
- `instructions/` 全体、`tests/`、`lib/`、`scripts/`、`Makefile` 更新
- `git grep` で旧用語 **0 件** 確認済み（HANDOFF.md・CHANGELOG.md・reports/ 除く）

---

## 3. Phase 1 の詳細実行計画（完了済み・記録のみ）

### 3-1. 削除対象ファイル/ディレクトリ

```
saytask/                              # SayTask 全削除
android/                              # Android アプリ全削除
scripts/ntfy.sh                       # ntfy 通知送信
scripts/ntfy_listener.sh              # ntfy リスナー
config/ntfy_auth.env.sample           # ntfy 認証テンプレート
.claude/settings.json                 # Claude Code Stop hook
skills/shogun-readme-sync/            # README 同期スキル不要
```

### 3-2. 編集対象ファイル

| ファイル | 編集内容 |
|---|---|
| `config/settings.yaml` | `ntfy_topic` 節削除、`saytask` 関連設定削除、`asw_phase: 1` を明示 |
| `shutsujin_departure.sh` | ntfy リスナー起動部削除、`--silent` フラグ関連削除（シャウト機構ごと撤去）、SayTask 関連削除 |
| `instructions/roles/karo.md` | シャウト用 `echo_message` 生成節削除 |
| `instructions/common/*.md` | ntfy / SayTask / Android への言及削除 |
| `first_setup.sh` | Memory MCP の Claude 用設定を削除（Phase 4 で Copilot 用に置換） |
| `README.md` / `README_ja.md` | 一旦そのまま放置（Phase 6 で自分用に書き直し） |

### 3-3. 作業手順

```bash
# 1. 作業前確認
cd ~/fr_agent
git status                       # 変更がないことを確認

# 2. 削除（git rm でステージング込み）
git rm -r saytask/
git rm -r android/
git rm scripts/ntfy.sh scripts/ntfy_listener.sh
git rm config/ntfy_auth.env.sample
git rm .claude/settings.json
git rm -r skills/shogun-readme-sync/

# 3. 設定ファイル編集（VS Code 上で実施）
# - config/settings.yaml
# - shutsujin_departure.sh
# - instructions/roles/karo.md
# - instructions/common/*.md
# - first_setup.sh

# 4. 動作影響検査
grep -rn "ntfy\|saytask\|android" --include="*.sh" --include="*.md" --include="*.yaml" .
# → 残存箇所を確認して個別対応

# 5. コミット
git add -A
git commit -m "Phase 1: Remove SayTask, ntfy, Android, shout mode, Claude-specific hooks"
```

### 3-4. 検証ポイント

- `git ls-files | grep -E "saytask|android|ntfy"` が **0 件**
- `grep -rn "ntfy_topic\|saytask\|echo_message" .` の残存が想定範囲内
- このコミットを reset すれば元に戻せる状態を維持

---

## 4. Phase 2 以降の概要

### Phase 2: 命名リネーム

- **専用ブランチ** `feat/rename` を切って実施
- 置換マップ:

```
shogun     → king
karo       → marshal
ashigaru1〜3 → soldier1〜3（4〜7 はファイルごと削除）
gunshi     → strategist
multiagent → agents（tmux session 名）
shutsujin_departure.sh → start.sh
```

- 戦国用語（殿/上様/出陣/八刃一志/先陣/陣形 等）も実務語に置換
- 検証: `git grep -iE "shogun|karo|ashigaru|gunshi|sengoku|shutsujin|戦国|出陣|殿|足軽|家老|将軍|軍師"` が 0 件

### Phase 3: 構成変更（9 → 6 体）

- `config/settings.yaml`: エージェント定義を 6 体に
- `start.sh`: tmux T 字レイアウト実装（`split-window`, `select-layout` 等）
- `lib/agent_status.sh`: 6 体対応にペイン番号マップ更新
- `scripts/inbox_watcher.sh`: 監視対象 inbox を 6 個に
- `instructions/roles/marshal.md`: 「兵 3 体への分配」前提でタスク粒度設計を見直す指示追加

### Phase 4: Copilot 主体への最適化

- `first_setup.sh` を Copilot CLI インストール手順に書き換え
  - `npm install -g @github/copilot`（または公式推奨手順）
  - 認証フロー案内
- `config/settings.yaml`:
  - 全 6 エージェント `cli: copilot`
  - `asw_phase: 1`
- `lib/cli_adapter.sh`:
  - `build_cli_command()` を Copilot のフラグ仕様に対応
  - `get_startup_prompt()` を Copilot 用に
- **Copilot MCP 設定** で Memory MCP サーバを接続（要事前調査: Copilot CLI の MCP 設定機構の正確な仕様）
- `scripts/inbox_watcher.sh`: Copilot のプロンプト復帰挙動に合わせ閾値を実測調整

### Phase 5: 業務埋め込み

- `config/settings.yaml`: `language: ja`、`screenshot.path` を Windows パスに
- `instructions/common/` に作業哲学を注入
- `config/projects.yaml` + `projects/<id>.yaml` に開発案件登録（gitignore 済）
- Memory MCP に好み（言語/フレームワーク/規約）を初期記録

### Phase 6: 検証

1. `./start.sh` で 6 ペイン起動、`copilot` プロセス確認
2. `bash scripts/agent_status.sh` が `king/marshal/soldier1-3/strategist` 表示
3. E2E: 「TS 型ユーティリティ 3 つ調査して比較」→ 兵 3 体並列 → dashboard 集約
4. Memory 永続化: `/clear` 後も好み反映
5. メタファ残存ゼロ: `git grep -iE "shogun|karo|..."` が 0 件
6. upstream マージ試行: `git merge --no-commit upstream/main` でコンフリクト範囲把握

---

## 5. 既知のリスク・要調査事項

### 5-1. Copilot CLI の機能制約

- **Stop hook 非対応**: ASW Phase 2/3 は使えない、Phase 1 固定で運用
- **MCP 対応状況**: Copilot CLI は `mcp.json` 設定不可（Claude Code 専用機能）
  - 代替済み: `memory/MEMORY.md` を startup prompt 注入で自動読込（`start.sh`）
  - Memory MCP (graph) は marshal/strategist が `mcp__memory__read_graph` で利用中
- **`--dangerously-skip-permissions` 相当**: `copilot --yolo` で対応済み（`lib/cli_adapter.sh` L178）

### 5-2. 並列実行レートリミット

- Copilot Pro+ で 6 並列が安定するか要実測
- 不安定なら兵を 3 → 2 に減らすか、兵間で時間差起動

### 5-3. upstream マージのコンフリクト

- 命名リネーム後は本家更新との衝突が頻発見込み
- 対処: 月 1 でチェリーピック、機能だけ取り込む運用

---

## 6. 主要ファイル早見表

| ファイル | 役割 | Phase |
|---|---|---|
| `config/settings.yaml` | エージェント定義/モデル/ASW Phase | 1, 3, 4 |
| `lib/cli_adapter.sh` | CLI 起動コマンド組み立て | 4 |
| `scripts/inbox_watcher.sh` | inbox 監視・nudge エスカレーション | 1, 4 |
| `instructions/roles/{role}.md` | 各エージェントの指示書 | 1, 2 |
| `instructions/cli_specific/copilot_tools.md` | Copilot 主体運用の主指示書 | 4 |
| `instructions/common/*.md` | 全エージェント共通の作業哲学 | 1, 5 |
| `shutsujin_departure.sh` → `start.sh` | 起動スクリプト・tmux レイアウト | 1, 2, 3 |
| `first_setup.sh` | 初回セットアップ | 1, 4 |
| `queue/inbox/*.yaml` | エージェント別メッセージ受信箱 | 2, 3 |
| `lib/agent_status.sh` | 稼働/待機判定（共有ライブラリ） | 3 |
| `dashboard.md` | リアルタイム状況一覧（元帥が更新） | — |

---

## 7. 引き継ぎ後の最初のアクション

1. このドキュメントを参照しながら Phase 1 を開始
2. 各 Phase 完了時に commit + push（`git push origin personal/main`）
3. Phase 完了ごとに本ドキュメントの「進捗状況」表を更新

---

## 8. 命名規則の詳細マッピング（リネーム作業用）

### ファイル名

| 旧 | 新 |
|---|---|
| `shutsujin_departure.sh` | `start.sh` |
| `queue/shogun_to_karo.yaml` | `queue/king_to_marshal.yaml` |
| `queue/inbox/shogun.yaml` | `queue/inbox/king.yaml` |
| `queue/inbox/karo.yaml` | `queue/inbox/marshal.yaml` |
| `queue/inbox/ashigaru1.yaml`〜`ashigaru3.yaml` | `queue/inbox/soldier1.yaml`〜`soldier3.yaml` |
| `queue/inbox/ashigaru4.yaml`〜`ashigaru7.yaml` | **削除** |
| `queue/inbox/gunshi.yaml` | `queue/inbox/strategist.yaml` |
| `instructions/roles/shogun.md` | `instructions/roles/king.md` |
| `instructions/roles/karo.md` | `instructions/roles/marshal.md` |
| `instructions/roles/ashigaru.md` | `instructions/roles/soldier.md` |
| `instructions/roles/gunshi.md` | `instructions/roles/strategist.md` |

### tmux セッション名

| 旧 | 新 |
|---|---|
| `shogun` | `king` |
| `multiagent` | `agents` |

### エイリアス（`first_setup.sh` で `~/.bashrc` に追加されるもの）

| 旧 | 新 |
|---|---|
| `csst` (= `cd ... && shutsujin_departure.sh`) | `astart` (= `cd ~/fr_agent && ./start.sh`) |
| `css` (= `tmux attach -t shogun`) | `aking` (= `tmux attach -t king`) |
| `csm` (= `tmux attach -t multiagent`) | `aagents` (= `tmux attach -t agents`) |
