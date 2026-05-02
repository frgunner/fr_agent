#!/usr/bin/env bash
# 🏯 multi-agent-king startスクリプト（毎日の起動用）
# Daily Deployment Script for Multi-Agent Orchestration System
#
# 使用方法:
#   ./start.sh           # 全エージェント起動（前回の状態を維持）
#   ./start.sh -c        # キューをリセットして起動（クリーンスタート）
#   ./start.sh -s        # セットアップのみ（Claude起動なし）
#   ./start.sh --auto-mode-on          # Claude permission auto-approved で起動
#   ./start.sh --permission-mode plan  # Claude permission mode を明示指定
#   ./start.sh -h        # ヘルプ表示

set -e

# スクリプトのディレクトリを取得
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 言語設定を読み取り（デフォルト: ja）
LANG_SETTING="ja"
if [ -f "./config/settings.yaml" ]; then
    LANG_SETTING=$(grep "^language:" ./config/settings.yaml 2>/dev/null | awk '{print $2}' || echo "ja")
fi

# シェル設定を読み取り（デフォルト: bash）
SHELL_SETTING="bash"
if [ -f "./config/settings.yaml" ]; then
    SHELL_SETTING=$(grep "^shell:" ./config/settings.yaml 2>/dev/null | awk '{print $2}' || echo "bash")
fi

# ═══════════════════════════════════════════════════════════════════════════════
# Python venv プリフライトチェック
# ───────────────────────────────────────────────────────────────────────────────
# inbox_write.sh, inbox_watcher.sh, cli_adapter.sh が .venv/bin/python3 に依存。
# venv が存在しない場合は自動作成する（git pull 後の初回起動対策）。
# ═══════════════════════════════════════════════════════════════════════════════
VENV_DIR="$SCRIPT_DIR/.venv"
if [ ! -f "$VENV_DIR/bin/python3" ] || ! "$VENV_DIR/bin/python3" -c "import yaml" 2>/dev/null; then
    echo -e "\033[1;33m【報】\033[0m Python venv をセットアップ中..."
    if command -v python3 &>/dev/null; then
        python3 -m venv "$VENV_DIR" 2>/dev/null || {
            echo -e "\033[1;31m【ERROR】\033[0m python3 -m venv に失敗しました。python3-venv パッケージが必要かもしれません。"
            echo "  Ubuntu/Debian: sudo apt-get install python3-venv"
            exit 1
        }
        "$VENV_DIR/bin/pip" install -r "$SCRIPT_DIR/requirements.txt" -q 2>/dev/null || {
            echo -e "\033[1;31m【ERROR】\033[0m pip install に失敗しました。"
            exit 1
        }
        echo -e "\033[1;32m【成】\033[0m Python venv セットアップ完了"
    else
        echo -e "\033[1;31m【ERROR】\033[0m python3 が見つかりません。first_setup.sh を実行してください。"
        exit 1
    fi
fi

# CLI Adapter読み込み（Multi-CLI Support）
if [ -f "$SCRIPT_DIR/lib/cli_adapter.sh" ]; then
    source "$SCRIPT_DIR/lib/cli_adapter.sh"
    CLI_ADAPTER_LOADED=true
else
    CLI_ADAPTER_LOADED=false
fi

# SoldierIDリストと人数を動的に取得（settings.yaml から）
if [ "$CLI_ADAPTER_LOADED" = true ]; then
    _SOLDIER_IDS_STR=$(get_soldier_ids)
else
    _SOLDIER_IDS_STR="soldier1 soldier2 soldier3"
fi
_SOLDIER_COUNT=$(echo "$_SOLDIER_IDS_STR" | wc -w | tr -d ' ')

# 色付きログ関数（中世風）
log_info() {
    echo -e "\033[1;33m【報】\033[0m $1"
}

log_success() {
    echo -e "\033[1;32m【成】\033[0m $1"
}

log_war() {
    echo -e "\033[1;31m【戦】\033[0m $1"
}

# ═══════════════════════════════════════════════════════════════════════════════
# プロンプト生成関数（bash/zsh対応）
# ───────────────────────────────────────────────────────────────────────────────
# 使用法: generate_prompt "ラベル" "色" "シェル"
# 色: red, green, blue, magenta, cyan, yellow
# ═══════════════════════════════════════════════════════════════════════════════
generate_prompt() {
    local label="$1"
    local color="$2"
    local shell_type="$3"

    if [ "$shell_type" == "zsh" ]; then
        # zsh用: %F{color}%B...%b%f 形式
        echo "(%F{${color}}%B${label}%b%f) %F{green}%B%~%b%f%# "
    else
        # bash用: \[\033[...m\] 形式
        local color_code
        case "$color" in
            red)     color_code="1;31" ;;
            green)   color_code="1;32" ;;
            yellow)  color_code="1;33" ;;
            blue)    color_code="1;34" ;;
            magenta) color_code="1;35" ;;
            cyan)    color_code="1;36" ;;
            *)       color_code="1;37" ;;  # white (default)
        esac
        echo "(\[\033[${color_code}m\]${label}\[\033[0m\]) \[\033[1;32m\]\w\[\033[0m\]\$ "
    fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# オプション解析
# ═══════════════════════════════════════════════════════════════════════════════
SETUP_ONLY=false
OPEN_TERMINAL=false
CLEAN_MODE=false
ALL_OPUS_MODE=false
KING_NO_THINKING=false
SHELL_OVERRIDE=""
# Permission flag (default: dangerously-skip-permissions for backward compat)
PERMISSION_FLAG="--dangerously-skip-permissions"

while [[ $# -gt 0 ]]; do
    case $1 in
        -s|--setup-only)
            SETUP_ONLY=true
            shift
            ;;
        -c|--clean)
            CLEAN_MODE=true
            shift
            ;;
        -k|--all-opus)
            ALL_OPUS_MODE=true
            shift
            ;;
        -t|--terminal)
            OPEN_TERMINAL=true
            shift
            ;;
        --king-no-thinking)
            KING_NO_THINKING=true
            shift
            ;;
        --auto-mode-on)
            PERMISSION_FLAG="--permission-mode auto-approved"
            shift
            ;;
        --permission-mode)
            if [[ -n "$2" && "$2" != -* ]]; then
                PERMISSION_FLAG="--permission-mode $2"
                shift 2
            else
                echo "エラー: --permission-mode オプションにはモード名を指定してください"
                exit 1
            fi
            ;;
        -shell|--shell)
            if [[ -n "$2" && "$2" != -* ]]; then
                SHELL_OVERRIDE="$2"
                shift 2
            else
                echo "エラー: -shell オプションには bash または zsh を指定してください"
                exit 1
            fi
            ;;
        -h|--help)
            echo ""
            echo "🏯 multi-agent-king startスクリプト"
            echo ""
            echo "使用方法: ./start.sh [オプション]"
            echo ""
            echo "オプション:"
            echo "  -c, --clean         キューとダッシュボードをリセットして起動（クリーンスタート）"
            echo "                      未指定時は前回の状態を維持して起動"
            echo "  -k, --all-opus        全軍Opusモード（全SoldierをOpusで起動）"
            echo "                      未指定時は平時の陣（Soldier1-7=Sonnet, Strategist=Opus）"
            echo "  -s, --setup-only    tmuxセッションのセットアップのみ（Claude起動なし）"
            echo "  -t, --terminal      Windows Terminal で新しいタブを開く"
            echo "  -shell, --shell SH  シェルを指定（bash または zsh）"
            echo "                      未指定時は config/settings.yaml の設定を使用"
            echo "  --auto-mode-on      Claude を --permission-mode auto-approved で起動"
            echo "  --permission-mode M Claude の permission mode を明示指定"
            echo "  -h, --help          このヘルプを表示"
            echo ""
            echo "例:"
            echo "  ./start.sh              # 前回の状態を維持してstart"
            echo "  ./start.sh -c           # クリーンスタート（キューリセット）"
            echo "  ./start.sh -s           # セットアップのみ（手動でClaude起動）"
            echo "  ./start.sh -t           # 全エージェント起動 + ターミナルタブ展開"
            echo "  ./start.sh -shell bash  # bash用プロンプトで起動"
            echo "  ./start.sh -k           # 全軍Opusモード（全SoldierOpus）"
            echo "  ./start.sh -c -k         # クリーンスタート＋全軍Opusモード"
            echo "  ./start.sh -shell zsh   # zsh用プロンプトで起動"
            echo "  ./start.sh --king-no-thinking  # Kingのthinkingを無効化（中継特化）"
            echo "  ./start.sh --auto-mode-on        # permission auto-approved で起動"
            echo "  ./start.sh --permission-mode plan  # permission mode を明示指定"
            echo "  ./start.sh -S           # サイレントモード（echo表示なし）"
            echo ""
            echo "モデル構成:"
            echo "  King:      Opus（デフォルト。--king-no-thinkingで無効化）"
            echo "  Marshal:      Sonnet（高速タスク管理）"
            echo "  Strategist:      Opus（戦略立案・設計判断）"
            echo "  Soldier1-7:   Sonnet（実働部隊）"
            echo ""
            echo "陣形:"
            echo "  平時の陣（デフォルト）: Soldier1-7=Sonnet, Strategist=Opus"
            echo "  全軍Opusモード（--all-opus）:   全Soldier=Opus, Strategist=Opus"
            echo ""
            echo "エイリアス:"
            echo "  csst  → cd $HOME/multi-agent-king && ./start.sh"
            echo "  css   → tmux attach-session -t king"
            echo "  csm   → tmux attach-session -t agents"
            echo ""
            exit 0
            ;;
        *)
            echo "不明なオプション: $1"
            echo "./start.sh -h でヘルプを表示"
            exit 1
            ;;
    esac
done

# シェル設定のオーバーライド（コマンドラインオプション優先）
if [ -n "$SHELL_OVERRIDE" ]; then
    if [[ "$SHELL_OVERRIDE" == "bash" || "$SHELL_OVERRIDE" == "zsh" ]]; then
        SHELL_SETTING="$SHELL_OVERRIDE"
    else
        echo "エラー: -shell オプションには bash または zsh を指定してください（指定値: $SHELL_OVERRIDE）"
        exit 1
    fi
fi

# ═══════════════════════════════════════════════════════════════════════════════
# 起動バナー表示
# ═══════════════════════════════════════════════════════════════════════════════
show_startup_banner() {
    clear
    echo ""
    echo -e "\033[1;36m╔══════════════════════════════════════════════════════════════════════════════════╗\033[0m"
    echo -e "\033[1;36m║\033[0m \033[1;37m fr_agent \033[0m\033[1;36m— Multi-Agent Parallel Development Platform\033[0m                       \033[1;36m║\033[0m"
    echo -e "\033[1;36m╠══════════════════════════════════════════════════════════════════════════════════╣\033[0m"
    echo -e "\033[1;36m║\033[0m  \033[1;35mKing\033[0m: 統括   \033[1;31mMarshal\033[0m: 管理   \033[1;33mStrategist\033[0m: 戦略   \033[1;34mSoldier\033[0m: 実働×7      \033[1;36m║\033[0m"
    echo -e "\033[1;36m╚══════════════════════════════════════════════════════════════════════════════════╝\033[0m"
    echo ""
}

# バナー表示実行
show_startup_banner

echo -e "  \033[1;33m起動シーケンス開始\033[0m (Setting up the battlefield)"
echo ""

# ═══════════════════════════════════════════════════════════════════════════════
# STEP 1: 既存セッションクリーンアップ
# ═══════════════════════════════════════════════════════════════════════════════
log_info "🧹 既存の陣を撤収中..."
tmux kill-session -t agents 2>/dev/null && log_info "  └─ agents陣、撤収完了" || log_info "  └─ agents陣は存在せず"
tmux kill-session -t king 2>/dev/null && log_info "  └─ king本陣、撤収完了" || log_info "  └─ king本陣は存在せず"

# ═══════════════════════════════════════════════════════════════════════════════
# STEP 1.5: 前回記録のバックアップ（--clean時のみ、内容がある場合）
# ═══════════════════════════════════════════════════════════════════════════════
if [ "$CLEAN_MODE" = true ]; then
    BACKUP_DIR="./logs/backup_$(date '+%Y%m%d_%H%M%S')"
    NEED_BACKUP=false

    if [ -f "./dashboard.md" ]; then
        if grep -q "cmd_" "./dashboard.md" 2>/dev/null; then
            NEED_BACKUP=true
        fi
    fi

    # 既存の dashboard.md 判定の後に追加
    if [ -f "./queue/king_to_marshal.yaml" ]; then
        if grep -q "id: cmd_" "./queue/king_to_marshal.yaml" 2>/dev/null; then
            NEED_BACKUP=true
        fi
    fi

    if [ "$NEED_BACKUP" = true ]; then
        mkdir -p "$BACKUP_DIR" || true
        cp "./dashboard.md" "$BACKUP_DIR/" 2>/dev/null || true
        cp -r "./queue/reports" "$BACKUP_DIR/" 2>/dev/null || true
        cp -r "./queue/tasks" "$BACKUP_DIR/" 2>/dev/null || true
        cp "./queue/king_to_marshal.yaml" "$BACKUP_DIR/" 2>/dev/null || true
        log_info "📦 前回の記録をバックアップ: $BACKUP_DIR"
    fi
fi

# ═══════════════════════════════════════════════════════════════════════════════
# STEP 2: キューディレクトリ確保 + リセット（--clean時のみリセット）
# ═══════════════════════════════════════════════════════════════════════════════

# queue ディレクトリが存在しない場合は作成（初回起動時に必要）
[ -d ./queue/reports ] || mkdir -p ./queue/reports
[ -d ./queue/tasks ] || mkdir -p ./queue/tasks
# inbox はLinux FSにシンボリックリンク（WSL2の/mnt/c/ではinotifywaitが動かないため）
# macOSではfswatch使用のためシンボリックリンク不要
if [ "$(uname -s)" != "Darwin" ]; then
    INBOX_LINUX_DIR="$HOME/.local/share/multi-agent-king/inbox"
    if [ ! -L ./queue/inbox ]; then
        mkdir -p "$INBOX_LINUX_DIR"
        [ -d ./queue/inbox ] && cp ./queue/inbox/*.yaml "$INBOX_LINUX_DIR/" 2>/dev/null && rm -rf ./queue/inbox
        ln -sf "$INBOX_LINUX_DIR" ./queue/inbox
        log_info "  └─ inbox → Linux FS ($INBOX_LINUX_DIR) にシンボリックリンク作成"
    fi
else
    [ -d ./queue/inbox ] || mkdir -p ./queue/inbox
fi

if [ "$CLEAN_MODE" = true ]; then
    log_info "📜 前回の軍議記録を破棄中..."

    # Soldierタスクファイルリセット
    for i in $(seq 1 "$_SOLDIER_COUNT"); do
        cat > ./queue/tasks/soldier${i}.yaml << EOF
# Soldier${i}専用タスクファイル
task:
  task_id: null
  parent_cmd: null
  description: null
  target_path: null
  status: idle
  timestamp: ""
EOF
    done

    # Strategistタスクファイルリセット
    cat > ./queue/tasks/strategist.yaml << EOF
# Strategist専用タスクファイル
task:
  task_id: null
  parent_cmd: null
  description: null
  target_path: null
  status: idle
  timestamp: ""
EOF

    # Soldierレポートファイルリセット
    for i in $(seq 1 "$_SOLDIER_COUNT"); do
        cat > ./queue/reports/soldier${i}_report.yaml << EOF
worker_id: soldier${i}
task_id: null
timestamp: ""
status: idle
result: null
EOF
    done

    # Strategistレポートファイルリセット
    cat > ./queue/reports/strategist_report.yaml << EOF
worker_id: strategist
task_id: null
timestamp: ""
status: idle
result: null
EOF

    # agent inbox リセット
    for agent in king marshal $_SOLDIER_IDS_STR strategist; do
        echo "messages:" > "./queue/inbox/${agent}.yaml"
    done

    log_success "✅ 陣払い完了"
else
    log_info "📜 前回の陣容を維持してstart..."
    log_success "✅ キュー・報告ファイルはそのまま継続"
fi

# ═══════════════════════════════════════════════════════════════════════════════
# STEP 3: ダッシュボード初期化（--clean時のみ）
# ═══════════════════════════════════════════════════════════════════════════════
if [ "$CLEAN_MODE" = true ]; then
    log_info "📊 戦況報告板を初期化中..."
    TIMESTAMP=$(date "+%Y-%m-%d %H:%M")

    if [ "$LANG_SETTING" = "ja" ]; then
        # 日本語のみ
        cat > ./dashboard.md << EOF
# 📊 戦況報告
最終更新: ${TIMESTAMP}

## 🚨 要対応 - 皇帝のご判断をお待ちしております
なし

## 🔄 進行中 - 只今、戦闘中でござる
なし

## ✅ 本日の戦果
| 時刻 | 戦場 | 任務 | 結果 |
|------|------|------|------|

## 🎯 スキル化候補 - 承認待ち
なし

## 🛠️ 生成されたスキル
なし

## ⏸️ 待機中
なし

## ❓ 伺い事項
なし
EOF
    else
        # 日本語 + 翻訳併記
        cat > ./dashboard.md << EOF
# 📊 戦況報告 (Battle Status Report)
最終更新 (Last Updated): ${TIMESTAMP}

## 🚨 要対応 - 皇帝のご判断をお待ちしております (Action Required - Awaiting Lord's Decision)
なし (None)

## 🔄 進行中 - 只今、戦闘中でござる (In Progress - Currently in Battle)
なし (None)

## ✅ 本日の戦果 (Today's Achievements)
| 時刻 (Time) | 戦場 (Battlefield) | 任務 (Mission) | 結果 (Result) |
|------|------|------|------|

## 🎯 スキル化候補 - 承認待ち (Skill Candidates - Pending Approval)
なし (None)

## 🛠️ 生成されたスキル (Generated Skills)
なし (None)

## ⏸️ 待機中 (On Standby)
なし (None)

## ❓ 伺い事項 (Questions for Lord)
なし (None)
EOF
    fi

    log_success "  └─ ダッシュボード初期化完了 (言語: $LANG_SETTING, シェル: $SHELL_SETTING)"
else
    log_info "📊 前回のダッシュボードを維持"
fi
echo ""

# ═══════════════════════════════════════════════════════════════════════════════
# STEP 4: tmux の存在確認
# ═══════════════════════════════════════════════════════════════════════════════
if ! command -v tmux &> /dev/null; then
    echo ""
    echo "  ╔════════════════════════════════════════════════════════╗"
    echo "  ║  [ERROR] tmux not found!                              ║"
    echo "  ║  tmux が見つかりません                                 ║"
    echo "  ╠════════════════════════════════════════════════════════╣"
    echo "  ║  Run first_setup.sh first:                            ║"
    echo "  ║  まず first_setup.sh を実行してください:               ║"
    echo "  ║     ./first_setup.sh                                  ║"
    echo "  ╚════════════════════════════════════════════════════════╝"
    echo ""
    exit 1
fi

# ═══════════════════════════════════════════════════════════════════════════════
# STEP 5: king セッション作成（1ペイン・window 0 を必ず確保）
# ═══════════════════════════════════════════════════════════════════════════════
log_war "👑 Kingの本陣を構築中..."

# king セッションがなければ作る（-s 時もここで必ず king が存在するようにする）
# window 0 のみ作成し -n main で名前付け（第二 window にするとアタッチ時に空ペインが開くため 1 window に限定）
if ! tmux has-session -t king 2>/dev/null; then
    tmux new-session -d -s king -n main
fi

# スマホ等の小画面クライアント対策: aggressive-resize + latest
# css関数がスマホ用に専用ウィンドウを作るので、PCのウィンドウに干渉しない
tmux set-option -g window-size latest
tmux set-option -g aggressive-resize on

# Kingペインはウィンドウ名 "main" で指定（base-index 1 環境でも動く）
KING_PROMPT=$(generate_prompt "King" "magenta" "$SHELL_SETTING")
tmux send-keys -t king:main "cd \"$(pwd)\" && export PS1='${KING_PROMPT}' && clear" Enter
tmux select-pane -t king:main -P 'bg=#002b36'  # Kingの Solarized Dark
tmux set-option -p -t king:main @agent_id "king"

log_success "  └─ Kingの本陣、構築完了"
echo ""

# pane-base-index を取得（1 の環境ではペインは 1,2,... になる）
PANE_BASE=$(tmux show-options -gv pane-base-index 2>/dev/null || echo 0)

# ═══════════════════════════════════════════════════════════════════════════════
# STEP 5.1: agents セッション作成（T字5ペイン：marshal / soldier1-3 / strategist）
# ═══════════════════════════════════════════════════════════════════════════════
log_war "🪖 Marshal・Soldier・Strategistのセッションを構築中（5ペイン T字）..."

# 最初のペイン作成
if ! tmux new-session -d -s agents -n "agents" 2>/dev/null; then
    echo ""
    echo "  ╔════════════════════════════════════════════════════════════╗"
    echo "  ║  [ERROR] Failed to create tmux session 'agents'          ║"
    echo "  ║  tmux セッション 'agents' の作成に失敗しました           ║"
    echo "  ╠════════════════════════════════════════════════════════════╣"
    echo "  ║  An existing session may be running.                     ║"
    echo "  ║  既存セッションが残っている可能性があります              ║"
    echo "  ║                                                          ║"
    echo "  ║  Check: tmux ls                                          ║"
    echo "  ║  Kill:  tmux kill-session -t agents                      ║"
    echo "  ╚════════════════════════════════════════════════════════════╝"
    echo ""
    exit 1
fi

# T字レイアウト（5ペイン）:
#   pane 0: marshal   (上段 全幅)
#   pane 1: soldier1  (中段 1/3)
#   pane 2: soldier2  (中段 1/3)
#   pane 3: soldier3  (中段 1/3)
#   pane 4: strategist(下段 全幅)
#
# 構築手順:
#   1. pane0 (marshal) が初期ペイン
#   2. pane0 を垂直分割 → pane1 (soldier行の左)
#   3. pane1 を水平分割 × 2 → pane2, pane3
#   4. pane1 を垂直分割 → pane4 (strategist)

# T字レイアウト構築:
#   pane0: marshal    (上段 全幅)
#   pane1: soldier1   (中段 左)
#   pane2: soldier2   (中段 中)
#   pane3: soldier3   (中段 右)
#   pane4: strategist (下段 全幅)
#
# 手順:
#   1. pane0(marshal) を垂直分割 → 上段(marshal) + 下半分(pane1)
#   2. pane1 を垂直分割 → 中段(pane1) + 下段(pane2=strategist)
#   3. pane1 を水平 × 2 分割 → soldier1/2/3

# Step 1: marshal / 残り(中+下) に分割
tmux split-window -v -l "67%" -t "agents:agents.${PANE_BASE}"
# pane0=marshal(上33%), pane1=残り(下67%)

# Step 2: 残り(pane1) を 中段(soldier行) / 下段(strategist) に分割
tmux split-window -v -l "40%" -t "agents:agents.$((PANE_BASE+1))"
# pane0=marshal, pane1=soldier行(上60%), pane2=strategist(下40%)

# Step 3: soldier行(pane1) を 3列均等に分割
tmux split-window -h -t "agents:agents.$((PANE_BASE+1))"
# pane0=marshal, pane1=soldier1(左50%), pane2=soldier2(右50%), pane3=strategist
tmux split-window -h -t "agents:agents.$((PANE_BASE+1))"
# pane0=marshal, pane1=soldier1, pane2=soldier2_or_3, pane3=..., pane4=strategist
# → even-horizontal で soldier 行だけ均等化 (PANE_BASE+1 〜 PANE_BASE+3)
# tmux は split 後に兄弟ペインを再番号付けするため、最終的なペイン番号は:
#   PANE_BASE+0=marshal, PANE_BASE+1=soldier1, PANE_BASE+2=soldier2,
#   PANE_BASE+3=soldier3, PANE_BASE+4=strategist (pane-base-index=0 の場合)
# ※ pane-base-index=1 環境では +1 ずれる（PANE_BASE が補正済み）

# ペインラベル・エージェントID・色設定 — settings.yaml から動的に構築
PANE_LABELS=("marshal")
AGENT_IDS=("marshal")
PANE_COLORS=("red")
for _ai in $_SOLDIER_IDS_STR; do
    PANE_LABELS+=("$_ai")
    AGENT_IDS+=("$_ai")
    PANE_COLORS+=("blue")
done
PANE_LABELS+=("strategist")
AGENT_IDS+=("strategist")
PANE_COLORS+=("yellow")

# モデル名設定（pane-border-format で常時表示するため）- 動的構築
MODEL_NAMES=()
for _ai in "${AGENT_IDS[@]}"; do
    if [[ "$_ai" == "strategist" ]]; then
        MODEL_NAMES+=("Opus")
    elif [ "$ALL_OPUS_MODE" = true ]; then
        MODEL_NAMES+=("Opus")
    else
        MODEL_NAMES+=("Sonnet")
    fi
done

# CLI Adapter経由でモデル表示名を統一形式で設定
# get_model_display_name(): Sonnet, Opus+T, Haiku, Codex, Spark 等の短縮名を返す
if [ "$CLI_ADAPTER_LOADED" = true ]; then
    for i in "${!AGENT_IDS[@]}"; do
        _agent="${AGENT_IDS[$i]}"
        MODEL_NAMES[$i]=$(get_model_display_name "$_agent")
    done
fi

for i in "${!AGENT_IDS[@]}"; do
    p=$((PANE_BASE + i))
    tmux select-pane -t "agents:agents.${p}" -T "${MODEL_NAMES[$i]}"
    tmux set-option -p -t "agents:agents.${p}" @agent_id "${AGENT_IDS[$i]}"
    tmux set-option -p -t "agents:agents.${p}" @model_name "${MODEL_NAMES[$i]}"
    tmux set-option -p -t "agents:agents.${p}" @current_task ""
    PROMPT_STR=$(generate_prompt "${PANE_LABELS[$i]}" "${PANE_COLORS[$i]}" "$SHELL_SETTING")
    tmux send-keys -t "agents:agents.${p}" "cd \"$(pwd)\" && export PS1='${PROMPT_STR}' && clear" Enter
done

# Marshal・Strategistペインの背景色（Soldierとの視覚的区別）
# 注: グループセッションで背景色が引き継がれない問題があるため、コメントアウト（2026-02-14）
# tmux select-pane -t "agents:agents.${PANE_BASE}" -P 'bg=#501515'          # Marshal: 赤
# tmux select-pane -t "agents:agents.$((PANE_BASE+8))" -P 'bg=#454510'      # Strategist: 金

# pane-border-format でモデル名を常時表示
tmux set-option -t agents -w pane-border-status top
tmux set-option -t agents -w pane-border-format '#{?pane_active,#[reverse],}#[bold]#{@agent_id}#[default] (#{@model_name}) #{@current_task}'

log_success "  └─ Marshal・Soldier・Strategistの陣、構築完了"
echo ""

# ═══════════════════════════════════════════════════════════════════════════════
# STEP 6: Claude Code 起動（-s / --setup-only のときはスキップ）
# ═══════════════════════════════════════════════════════════════════════════════
if [ "$SETUP_ONLY" = false ]; then
    # CLI の存在チェック（Multi-CLI対応）
    if [ "$CLI_ADAPTER_LOADED" = true ]; then
        _default_cli=$(get_cli_type "")
        if ! validate_cli_availability "$_default_cli"; then
            exit 1
        fi
    else
        if ! command -v claude &> /dev/null; then
            log_info "⚠️  claude コマンドが見つかりません"
            echo "  first_setup.sh を再実行してください:"
            echo "    ./first_setup.sh"
            exit 1
        fi
    fi

    # 前セッションのstaleフラグをクリア
    rm -f /tmp/king_idle_*
    echo "idle flags cleared"

    log_war "👑 全軍に Claude Code を召喚中..."

    # King: CLI Adapter経由でコマンド構築
    _king_cli_type="claude"
    _king_cmd="claude --model opus --effort max $PERMISSION_FLAG"
    if [ "$CLI_ADAPTER_LOADED" = true ]; then
        _king_cli_type=$(get_cli_type "king")
        _king_cmd=$(build_cli_command "king")
    fi
    # --king-no-thinking → settings.yaml の thinking を一時的に false にして build_cli_command に任せる
    if [ "$KING_NO_THINKING" = true ] && [ "$CLI_ADAPTER_LOADED" = true ]; then
        "$CLI_ADAPTER_PROJECT_ROOT/.venv/bin/python3" -c "
import yaml
f = '${CLI_ADAPTER_SETTINGS}'
with open(f) as fh: d = yaml.safe_load(fh) or {}
d.setdefault('cli',{}).setdefault('agents',{}).setdefault('king',{})['thinking'] = False
with open(f,'w') as fh: yaml.safe_dump(d, fh, default_flow_style=False, allow_unicode=True, sort_keys=False)
" 2>/dev/null
        _king_cmd=$(build_cli_command "king")
        log_info "  └─ King settings.yaml thinking=false に設定"
    fi
    tmux set-option -p -t "king:main" @agent_cli "$_king_cli_type"
    tmux send-keys -t king:main "$_king_cmd"
    tmux send-keys -t king:main Enter
    _king_display=$(get_model_display_name "king" 2>/dev/null || echo "Opus")
    tmux set-option -p -t "king:main" @model_name "$_king_display" 2>/dev/null || true
    log_info "  └─ King（${_king_cli_type} / ${_king_display}）、召喚完了"

    # 少し待機（安定のため）
    sleep 1

    # Marshal（pane 0）: CLI Adapter経由でコマンド構築（デフォルト: Sonnet）
    p=$((PANE_BASE + 0))
    _marshal_cli_type="claude"
    _marshal_cmd="claude --model sonnet --effort max $PERMISSION_FLAG"
    if [ "$CLI_ADAPTER_LOADED" = true ]; then
        _marshal_cli_type=$(get_cli_type "marshal")
        _marshal_cmd=$(build_cli_command "marshal")
    fi
    # Codex等の初期プロンプト付加（サジェストUI停止問題対策）
    _startup_prompt=$(get_startup_prompt "marshal" 2>/dev/null)
    if [[ -n "$_startup_prompt" ]]; then
        if [[ "$_marshal_cli_type" == "copilot" ]]; then
            _marshal_cmd="$_marshal_cmd -i \"$_startup_prompt\""
        else
            _marshal_cmd="$_marshal_cmd \"$_startup_prompt\""
        fi
    fi
    tmux set-option -p -t "agents:agents.${p}" @agent_cli "$_marshal_cli_type"
    tmux send-keys -t "agents:agents.${p}" "$_marshal_cmd"
    tmux send-keys -t "agents:agents.${p}" Enter
    _marshal_display=$(get_model_display_name "marshal" 2>/dev/null || echo "Sonnet")
    tmux set-option -p -t "agents:agents.${p}" @model_name "$_marshal_display" 2>/dev/null || true
    log_info "  └─ Marshal（${_marshal_display}）、召喚完了"

    if [ "$ALL_OPUS_MODE" = true ]; then
        # 全軍Opusモード: CLI Adapter経由（claudeはOpus強制）
        for i in $(seq 1 "$_SOLDIER_COUNT"); do
            p=$((PANE_BASE + i))
            _ashi_cli_type="claude"
            _ashi_cmd="claude --model opus --effort max $PERMISSION_FLAG"
            if [ "$CLI_ADAPTER_LOADED" = true ]; then
                _ashi_cli_type=$(get_cli_type "soldier${i}")
                if [ "$_ashi_cli_type" = "claude" ]; then
                    _ashi_cmd="claude --model opus --effort max $PERMISSION_FLAG"
                else
                    _ashi_cmd=$(build_cli_command "soldier${i}")
                fi
            fi
            # Codex等の初期プロンプト付加（サジェストUI停止問題対策）
            _startup_prompt=$(get_startup_prompt "soldier${i}" 2>/dev/null)
            if [[ -n "$_startup_prompt" ]]; then
                if [[ "$_ashi_cli_type" == "copilot" ]]; then
                    _ashi_cmd="$_ashi_cmd -i \"$_startup_prompt\""
                else
                    _ashi_cmd="$_ashi_cmd \"$_startup_prompt\""
                fi
            fi
            tmux set-option -p -t "agents:agents.${p}" @agent_cli "$_ashi_cli_type"
            tmux send-keys -t "agents:agents.${p}" "$_ashi_cmd"
            tmux send-keys -t "agents:agents.${p}" Enter
        done
        log_info "  └─ Soldier1-${_SOLDIER_COUNT}（全軍Opusモード）、召喚完了"
    else
        # 平時の陣: CLI Adapter経由（デフォルト: 全Soldier=Sonnet）
        for i in $(seq 1 "$_SOLDIER_COUNT"); do
            p=$((PANE_BASE + i))
            _ashi_cli_type="claude"
            _ashi_cmd="claude --model sonnet --effort max $PERMISSION_FLAG"
            if [ "$CLI_ADAPTER_LOADED" = true ]; then
                _ashi_cli_type=$(get_cli_type "soldier${i}")
                _ashi_cmd=$(build_cli_command "soldier${i}")
            fi
            # Codex等の初期プロンプト付加（サジェストUI停止問題対策）
            _startup_prompt=$(get_startup_prompt "soldier${i}" 2>/dev/null)
            if [[ -n "$_startup_prompt" ]]; then
                if [[ "$_ashi_cli_type" == "copilot" ]]; then
                    _ashi_cmd="$_ashi_cmd -i \"$_startup_prompt\""
                else
                    _ashi_cmd="$_ashi_cmd \"$_startup_prompt\""
                fi
            fi
            tmux set-option -p -t "agents:agents.${p}" @agent_cli "$_ashi_cli_type"
            tmux send-keys -t "agents:agents.${p}" "$_ashi_cmd"
            tmux send-keys -t "agents:agents.${p}" Enter
        done
        log_info "  └─ Soldier1-${_SOLDIER_COUNT}（平時の陣）、召喚完了"
    fi

    # Strategist（pane _SOLDIER_COUNT+1）: Opus Thinking — 戦略立案・設計判断専任
    p=$((PANE_BASE + _SOLDIER_COUNT + 1))
    _strategist_cli_type="claude"
    _strategist_cmd="claude --model opus --effort max $PERMISSION_FLAG"
    if [ "$CLI_ADAPTER_LOADED" = true ]; then
        _strategist_cli_type=$(get_cli_type "strategist")
        _strategist_cmd=$(build_cli_command "strategist")
    fi
    # Codex等の初期プロンプト付加（サジェストUI停止問題対策）
    _startup_prompt=$(get_startup_prompt "strategist" 2>/dev/null)
    if [[ -n "$_startup_prompt" ]]; then
        if [[ "$_strategist_cli_type" == "copilot" ]]; then
            _strategist_cmd="$_strategist_cmd -i \"$_startup_prompt\""
        else
            _strategist_cmd="$_strategist_cmd \"$_startup_prompt\""
        fi
    fi
    tmux set-option -p -t "agents:agents.${p}" @agent_cli "$_strategist_cli_type"
    tmux send-keys -t "agents:agents.${p}" "$_strategist_cmd"
    tmux send-keys -t "agents:agents.${p}" Enter
    _strategist_display=$(get_model_display_name "strategist" 2>/dev/null || echo "Opus+T")
    tmux set-option -p -t "agents:agents.${p}" @model_name "$_strategist_display" 2>/dev/null || true
    log_info "  └─ Strategist（${_strategist_display}）、召喚完了"

    if [ "$ALL_OPUS_MODE" = true ]; then
        log_success "✅ 全軍Opusモードでstart！全軍Opus！"
    else
        log_success "✅ 平時の陣でstart（Marshal=Sonnet, Soldier=Sonnet, Strategist=Opus）"
    fi
    echo ""

    # ═══════════════════════════════════════════════════════════════════════════
    # STEP 6.5: 各エージェントに指示書を読み込ませる
    # ═══════════════════════════════════════════════════════════════════════════
    log_war "📜 各エージェントに指示書を読み込ませ中..."
    echo ""

    # ═══════════════════════════════════════════════════════════════════════════
    # 忍者戦士（syntax-samurai/ryu - CC0 1.0 Public Domain）
    # ═══════════════════════════════════════════════════════════════════════════
    echo -e "\033[1;35m  ┌────────────────────────────────────────────────────────────────────────────────────────────────────────────┐\033[0m"
    echo -e "\033[1;35m  │\033[0m                              \033[1;37m【 忍 者 戦 士 】\033[0m  Ryu Hayabusa (CC0 Public Domain)                        \033[1;35m│\033[0m"
    echo -e "\033[1;35m  └────────────────────────────────────────────────────────────────────────────────────────────────────────────┘\033[0m"

    cat << 'NINJA_EOF'
...................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                        ...................................
..................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                        ...................................
..................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                        ...................................
..................................░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                        ...................................
..................................░░░░░░░░░░░░░░░░░░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                        ...................................
..................................░░░░░░░░░░░░░░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒░░░░░░░░▒▒▒▒▒▒                         ...................................
..................................░░░░░░░░░░░░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒  ▒▒▒▒▒▒░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒░░░░░░░░▒▒▒▒▒▒▒                         ...................................
..................................░░░░░░░░░░░░░░░░▒▒▒▒          ▒▒▒▒▒▒▒▒░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒░░░░▒▒▒▒▒▒▒▒▒                             ...................................
..................................░░░░░░░░░░░░░░▒▒▒▒               ▒▒▒▒▒░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                ...................................
..................................░░░░░░░░░░░░░▒▒▒                    ▒▒▒▒░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                    ...................................
..................................░░░░░░░░░░░░▒                            ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                        ...................................
..................................░░░░░░░░░░░      ░░░░░░░░░░░░░                                      ░░░░░░░░░░░░       ▒          ...................................
..................................░░░░░░░░░░ ▒    ░░░▓▓▓▓▓▓▓▓▓▓▓▓░░                                 ░░░░░░░░░░░░░░░ ░               ...................................
..................................░░░░░░░░░░     ░░░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░                          ░░░░░░░░░░░░░░░░░░░                ...................................
..................................░░░░░░░░░ ▒  ░░░░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░             ░░▓▓▓▓▓▓▓▓░░░░░░░░░░░░░░░░  ░   ▒         ...................................
..................................░░░░░░░░ ░  ░░░░░░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░░░░░░░▓▓▓▓▓▓▓▓▓▓░░░░░░░░░░░░░░░░░ ░  ▒         ...................................
..................................░░░░░░░░ ░  ░░░░░░░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░░░▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░░░░░░░  ░    ▒        ...................................
..................................░░░░░░░░░▒  ░ ░               ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░▓▓▓▓▓▓▓▓▓▓▓░                 ░            ...................................
.................................░░░░░░░░░░   ░░░  ░                 ▓▓▓▓▓▓▓▓░▓▓▓▓░░░▓░░░░░░▓▓▓▓▓                    ░ ░   ▒         ..................................
.................................░░░░░░░░▒▒   ░░░░░ ░                  ▓▓▓▓▓▓░▓▓▓▓░░▓▓▓░░░░░░▓▓                    ░  ░ ░  ▒         ..................................
.................................░░░░░░░░▒    ░░░░░░░░░ ░                 ░▓░░▓▓▓▓▓░▓▓▓░░░░░                   ░ ░░ ░░ ░   ▒         ..................................
.................................░░░░░░░▒▒    ░░░░░░░   ░░                    ▓▓▓▓▓▓▓▓▓░░                   ░░    ░ ░░ ░    ▒        ..................................
.................................░░░░░░░▒▒    ░░░░░░░░░░                      ░▓▓▓▓▓▓▓░░░                     ░░░  ░  ░ ░   ▒        ..................................
.................................░░░░░░░ ▒    ░░░░░░                         ░░░▓▓▓░▓░░░░      ░                  ░ ░░ ░    ▒        ..................................
.................................░░░░░░░ ▒    ░░░░░░░     ▓▓        ▓  ░░ ░░░░░░░░░░░░░  ░   ░░  ▓        █▓       ░  ░ ░   ▒▒       ..................................
..................................░░░░░▒ ▒    ░░░░░░░░  ▓▓██  ▓  ██ ██▓  ▓ ░░░▓░  ░ ░ ░░░░  ▓   ██ ▓█  ▓  ██▓▓  ░░░░  ░ ░    ▒      ...................................
..................................░░░░░▒ ▒▒   ░░░░░░░░░  ▓██  ▓▓  ▓ ██▓  ▓░░░░▓▓░  ░░░░░░░░ ▓  ▓██ ▓   ▓  ██▓▓ ░░░░░░░ ░     ▒      ...................................
..................................░░░░░  ▒░   ░░░░░░░▓░░ ▓███  ▓▓▓▓ ███░  ░░░░▓▓░░░░░░░░░░    ░▓██  ▓▓▓  ███▓ ░░▓▓░░  ░    ▒ ▒      ...................................
...................................░░░░  ▒░    ░░░░▓▓▓▓▓▓░  ███    ██      ░░░░░▓▓▓▓▓░░░░░░░     ███   ████ ░░▓▓▓▓░░  ░    ▒ ▒      ...................................
...................................░░░░ ▒ ░▒    ░░▓▓▓▓▓▓▓▓▓▓ ██████  ▓▓▓░░ ░░░░▓▓▓▓▓▓░░░░░░░░░▓▓▓   █████  ▓▓▓▓▓▓▓░░░░    ▒▒ ▒      ...................................
...................................░░░░ ░ ░░     ░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓█░░░░░░░▓▓▓▓▓▓▓░░░░ ░░   ░░▓░▓▓░░░░░░░▓▓▓▓▓▓░░      ▒▒ ▒      ...................................
...................................░░░░ ░ ░░      ░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓██  ░░░░░░░▓▓▓▓▓▓▓░░░░  ░░░░░   ░░░░░░░░░▓▓▓▓▓░░ ░    ▒▒  ▒      ...................................
...................................░░░░▒░░▒░░      ░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░▓▓▓▓▓▓▓▓░░░  ░░░░░░░░░░░░░░░░░░▓▓░░░░      ▒▒  ▒     ....................................
...................................░░░░▒░░ ░░       ░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░▓▓▓▓▓▓▓▓▓░░░░  ░░░░░░░░░░░░░░░░░░░░░        ▒▒  ▒     ....................................
...................................░░░░░░░ ▒░▒       ░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░▓▓▓░░   ░░░░░  ░░░░░░░░░░░░░░░░░░░░         ▒   ▒     ....................................
...................................░░░░░░░░░░░           ░▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓              ░    ░░░░░░░░░░░░░░░            ▒   ▒     ....................................
....................................░░░░░░░░░░░▒  ▒▒        ▓▓▓▓▓▓▓▓▓▓▓▓▓  ░░░░░░░░░░▒▒                         ▒▒▒▒▒   ▒    ▒    .....................................
....................................░░░░░░░░░░ ░▒ ▒▒▒░░░        ▓▓▓▓▓▓   ░░░░░░░░░░░░░▒▒▒      ▒▒▒▒▒░░░░▒▒    ▒▒▒▒▒▒▒  ▒▒    ▒    .....................................
....................................░░░░░░░░░░ ░░░ ▒▒▒░░░░░░          ░░░░░ ░░░░░░░░░░▒░▒     ▒▒▒▒▒▒░░░░░░▒▒▒▒▒░▒▒▒▒   ▒▒         .....................................
.....................................░░░░░░░░░░ ░░░░░  ▒▒░░░░░░░░░░░░░    ░░░░░░░░░  ▒░▒▒    ▒▒▒▒▒░░░░▒▒▒▒▒▒░░▒▒▒   ▒▒▒         ......................................
.....................................░░░░░░░░░░░░░░░░░░  ▒░░░░░░░░░░░   ░░░░░░░░░░░░░░   ▒   ▒▒▒▒▒▒▒░▒▒▒▒▒▒░░░░▒▒▒   ▒▒          ......................................
.....................................░░░░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░      ▒▒▒▒▒▒▒    ▒  ░░░▒▒▒▒  ▒▒▒          ......................................
......................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ ▒░▒▒▒ ▒▒▒    ▒░░░░░░░░░░▒   ▒▒▒▒      ▒   .......................................
......................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒  ░░▒▒▒▒▒▒░░░░░░░░░░░░░▒  ░▒▒▒▒       ▒   .......................................
......................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒ ▒▒░▒▒▒▒▒▒▒░░░░░░░░░░  ░░▒▒▒▒▒       ▒   .......................................
......................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒ ░▒▒▒▒▒▒▒▒▒░░▒░░░░░░ ░░▒▒▒▒▒▒      ▒    .......................................
.......................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒░░▒░▒▒▒ ▒▒▒▒▒░░░░░░░░░▒▒▒▒▒        ▒    .......................................
.......................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▒▒░▒▒▒▒▒     ░░░░░░░░▒▒▒▒▒▒        ▒    .......................................
.......................................░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▒░░▒░▒▒▒▒▒▒  ▒░░░░░░░▒▒▒▒▒▒        ▒     .......................................
NINJA_EOF

    echo ""
    echo -e "                                    \033[1;35m「 起動完了 」\033[0m"
    echo ""
    echo -e "                               \033[0;36m[ASCII Art: syntax-samurai/ryu - CC0 1.0 Public Domain]\033[0m"
    echo ""

    echo "  Claude Code の起動を待機中（最大30秒）..."

    # Kingの起動を確認（最大30秒待機）
    for i in {1..30}; do
        if tmux capture-pane -t king:main -p | grep -q "bypass permissions"; then
            echo "  └─ Kingの Claude Code 起動確認完了（${i}秒）"
            break
        fi
        sleep 1
    done

    # ═══════════════════════════════════════════════════════════════════
    # STEP 6.6: inbox_watcher起動（全エージェント）
    # ═══════════════════════════════════════════════════════════════════
    log_info "📬 メールボックス監視を起動中..."

    # inbox ディレクトリ初期化（シンボリックリンク先のLinux FSに作成）
    mkdir -p "$SCRIPT_DIR/logs"
    for agent in king marshal $_SOLDIER_IDS_STR strategist; do
        [ -f "$SCRIPT_DIR/queue/inbox/${agent}.yaml" ] || echo "messages:" > "$SCRIPT_DIR/queue/inbox/${agent}.yaml"
    done

    # 既存のwatcherと孤児inotifywait/fswatchをkill
    pkill -f "inbox_watcher.sh" 2>/dev/null || true
    pkill -f "inotifywait.*queue/inbox" 2>/dev/null || true
    pkill -f "fswatch.*queue/inbox" 2>/dev/null || true
    sleep 1

    # Kingのwatcher（安全モード: phase2/phase3エスカレーションは無効、timeout周期処理も無効）
    _king_watcher_cli=$(tmux show-options -p -t "king:main" -v @agent_cli 2>/dev/null || echo "claude")
    nohup env ASW_DISABLE_ESCALATION=1 ASW_PROCESS_TIMEOUT=0 ASW_DISABLE_NORMAL_NUDGE=0 \
        bash "$SCRIPT_DIR/scripts/inbox_watcher.sh" king "king:main" "$_king_watcher_cli" \
        >> "$SCRIPT_DIR/logs/inbox_watcher_king.log" 2>&1 &
    disown

    # Marshalのwatcher
    _marshal_watcher_cli=$(tmux show-options -p -t "agents:agents.${PANE_BASE}" -v @agent_cli 2>/dev/null || echo "claude")
    nohup bash "$SCRIPT_DIR/scripts/inbox_watcher.sh" marshal "agents:agents.${PANE_BASE}" "$_marshal_watcher_cli" \
        >> "$SCRIPT_DIR/logs/inbox_watcher_marshal.log" 2>&1 &
    disown

    # Soldierのwatcher
    for i in $(seq 1 "$_SOLDIER_COUNT"); do
        p=$((PANE_BASE + i))
        _ashi_watcher_cli=$(tmux show-options -p -t "agents:agents.${p}" -v @agent_cli 2>/dev/null || echo "claude")
        nohup bash "$SCRIPT_DIR/scripts/inbox_watcher.sh" "soldier${i}" "agents:agents.${p}" "$_ashi_watcher_cli" \
            >> "$SCRIPT_DIR/logs/inbox_watcher_soldier${i}.log" 2>&1 &
        disown
    done

    # Strategistのwatcher
    p=$((PANE_BASE + _SOLDIER_COUNT + 1))
    _strategist_watcher_cli=$(tmux show-options -p -t "agents:agents.${p}" -v @agent_cli 2>/dev/null || echo "claude")
    nohup bash "$SCRIPT_DIR/scripts/inbox_watcher.sh" "strategist" "agents:agents.${p}" "$_strategist_watcher_cli" \
        >> "$SCRIPT_DIR/logs/inbox_watcher_strategist.log" 2>&1 &
    disown

    log_success "  └─ $((_SOLDIER_COUNT + 3))エージェント分のinbox_watcher起動完了（King+Marshal+Soldier${_SOLDIER_COUNT}+Strategist）"

    # STEP 6.7 は廃止 — CLAUDE.md Session Start (step 1: tmux agent_id) で各自が自律的に
    # 自分のinstructions/*.mdを読み込む。検証済み (2026-02-08)。
    log_info "📜 指示書読み込みは各エージェントが自律実行（CLAUDE.md Session Start）"
    echo ""
fi


# ═══════════════════════════════════════════════════════════════════════════════
# STEP 7: 環境確認・完了メッセージ
# ═══════════════════════════════════════════════════════════════════════════════
log_info "🔍 陣容を確認中..."
echo ""
echo "  ┌──────────────────────────────────────────────────────────┐"
echo "  │  📺 Tmux陣容 (Sessions)                                  │"
echo "  └──────────────────────────────────────────────────────────┘"
tmux list-sessions | sed 's/^/     /'
echo ""
echo "  ┌──────────────────────────────────────────────────────────┐"
echo "  │  📋 布陣図 (Formation)                                   │"
echo "  └──────────────────────────────────────────────────────────┘"
echo ""
echo "     【kingセッション】Kingの本陣"
echo "     ┌─────────────────────────────┐"
echo "     │  Pane 0: King (KING)      │  ← 総大将・プロジェクト統括"
echo "     └─────────────────────────────┘"
echo ""
echo "     【agentsセッション】Marshal・Soldier・Strategistの陣（T字 = 5ペイン）"
echo "     ┌──────────────────────────────────┐"
echo "     │          marshal (元帥)           │"
echo "     ├──────────┬──────────┬─────────────┤"
echo "     │ soldier1 │ soldier2 │   soldier3  │"
echo "     ├──────────┴──────────┴─────────────┤"
echo "     │         strategist (参謀)          │"
echo "     └──────────────────────────────────┘"
echo ""

echo ""
echo "  ╔══════════════════════════════════════════════════════════╗"
echo "  ║  🏯 start準備完了                              ║"
echo "  ╚══════════════════════════════════════════════════════════╝"
echo ""

if [ "$SETUP_ONLY" = true ]; then
    echo "  ⚠️  セットアップのみモード: Claude Codeは未起動です"
    echo ""
    echo "  手動でClaude Codeを起動するには:"
    echo "  ┌──────────────────────────────────────────────────────────┐"
    echo "  │  # Kingを召喚                                            │"
    echo "  │  tmux send-keys -t king:main \\                         │"
    echo "  │    'claude ${PERMISSION_FLAG}' Enter         │"
    echo "  │                                                          │"
    echo "  │  # Marshal・Soldierを一斉召喚                                  │"
    echo "  │  for p in \$(seq $PANE_BASE $((PANE_BASE+8))); do                                 │"
    echo "  │      tmux send-keys -t agents:agents.\$p \\            │"
    echo "  │      'claude ${PERMISSION_FLAG}' Enter       │"
    echo "  │  done                                                    │"
    echo "  └──────────────────────────────────────────────────────────┘"
    echo ""
fi

echo "  次のステップ:"
echo "  ┌──────────────────────────────────────────────────────────┐"
echo "  │  Kingの本陣にアタッチして命令を開始:                      │"
echo "  │     tmux attach-session -t king   (または: css)        │"
echo "  │                                                          │"
echo "  │  Marshal・Soldierの陣を確認する:                                │"
echo "  │     tmux attach-session -t agents   (または: csm)    │"
echo "  │                                                          │"
echo "  │  ※ 各エージェントは指示書を読み込み済み。                 │"
echo "  │    すぐに命令を開始できます。                             │"
echo "  └──────────────────────────────────────────────────────────┘"
echo ""
echo "  ════════════════════════════════════════════════════════════"
echo "   起動完了 (Ready!)"
echo "  ════════════════════════════════════════════════════════════"
echo ""

# ═══════════════════════════════════════════════════════════════════════════════
# STEP 8: Windows Terminal でタブを開く（-t オプション時のみ）
# ═══════════════════════════════════════════════════════════════════════════════
if [ "$OPEN_TERMINAL" = true ]; then
    log_info "📺 Windows Terminal でタブを展開中..."

    # Windows Terminal が利用可能か確認
    if command -v wt.exe &> /dev/null; then
        wt.exe -w 0 new-tab wsl.exe -e bash -c "tmux attach-session -t king" \; new-tab wsl.exe -e bash -c "tmux attach-session -t agents"
        log_success "  └─ ターミナルタブ展開完了"
    else
        log_info "  └─ wt.exe が見つかりません。手動でアタッチしてください。"
    fi
    echo ""
fi
