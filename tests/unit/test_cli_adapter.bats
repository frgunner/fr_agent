#!/usr/bin/env bats
# test_cli_adapter.bats — cli_adapter.sh ユニットテスト
# Multi-CLI統合設計書 §4.1 準拠

# --- セットアップ ---

setup() {
    unset PERMISSION_FLAG

    # テスト用のtmpディレクトリ
    TEST_TMP="$(mktemp -d)"

    # プロジェクトルート
    PROJECT_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"

    # デフォルトsettings（cliセクションなし = 後方互換テスト）
    cat > "${TEST_TMP}/settings_none.yaml" << 'YAML'
language: ja
shell: bash
display_mode: shout
YAML

    # claude only settings
    cat > "${TEST_TMP}/settings_claude_only.yaml" << 'YAML'
cli:
  default: claude
YAML

    # mixed CLI settings (dict形式)
    cat > "${TEST_TMP}/settings_mixed.yaml" << 'YAML'
cli:
  default: claude
  agents:
    king:
      type: claude
      model: opus
    marshal:
      type: claude
      model: opus
    soldier1:
      type: claude
      model: sonnet
    soldier2:
      type: claude
      model: sonnet
    soldier3:
      type: claude
      model: sonnet
    soldier4:
      type: claude
      model: sonnet
    soldier5:
      type: codex
    soldier6:
      type: codex
    soldier7:
      type: copilot
    soldier8:
      type: copilot
YAML

    # 文字列形式のagent設定
    cat > "${TEST_TMP}/settings_string_agents.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier5: codex
    soldier7: copilot
YAML

    # 不正CLI名
    cat > "${TEST_TMP}/settings_invalid_cli.yaml" << 'YAML'
cli:
  default: claudee
  agents:
    soldier1: invalid_cli
YAML

    # codexデフォルト
    cat > "${TEST_TMP}/settings_codex_default.yaml" << 'YAML'
cli:
  default: codex
YAML

    # 空ファイル
    cat > "${TEST_TMP}/settings_empty.yaml" << 'YAML'
YAML

    # YAML構文エラー
    cat > "${TEST_TMP}/settings_broken.yaml" << 'YAML'
cli:
  default: [broken yaml
  agents: {{invalid
YAML

    # モデル指定付き
    cat > "${TEST_TMP}/settings_with_models.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier1:
      type: claude
      model: haiku
    soldier5:
      type: codex
      model: gpt-5
models:
  marshal: sonnet
YAML

    # kimi CLI settings
    cat > "${TEST_TMP}/settings_kimi.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier3:
      type: kimi
      model: k2.5
    soldier4:
      type: kimi
YAML

    # kimi default settings
    cat > "${TEST_TMP}/settings_kimi_default.yaml" << 'YAML'
cli:
  default: kimi
YAML
}

teardown() {
    unset PERMISSION_FLAG
    rm -rf "$TEST_TMP"
}

# ヘルパー: 特定のsettings.yamlでcli_adapterをロード
load_adapter_with() {
    local settings_file="$1"
    export CLI_ADAPTER_SETTINGS="$settings_file"
    source "${PROJECT_ROOT}/lib/cli_adapter.sh"
}

# =============================================================================
# get_cli_type テスト
# =============================================================================

# --- 正常系 ---

@test "get_cli_type: cliセクションなし → claude (後方互換)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(get_cli_type "king")
    [ "$result" = "claude" ]
}

@test "get_cli_type: claude only設定 → claude" {
    load_adapter_with "${TEST_TMP}/settings_claude_only.yaml"
    result=$(get_cli_type "soldier1")
    [ "$result" = "claude" ]
}

@test "get_cli_type: mixed設定 king → claude" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_cli_type "king")
    [ "$result" = "claude" ]
}

@test "get_cli_type: mixed設定 soldier5 → codex" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_cli_type "soldier5")
    [ "$result" = "codex" ]
}

@test "get_cli_type: mixed設定 soldier7 → copilot" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_cli_type "soldier7")
    [ "$result" = "copilot" ]
}

@test "get_cli_type: mixed設定 soldier1 → claude (個別設定)" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_cli_type "soldier1")
    [ "$result" = "claude" ]
}

@test "get_cli_type: 文字列形式 soldier5 → codex" {
    load_adapter_with "${TEST_TMP}/settings_string_agents.yaml"
    result=$(get_cli_type "soldier5")
    [ "$result" = "codex" ]
}

@test "get_cli_type: 文字列形式 soldier7 → copilot" {
    load_adapter_with "${TEST_TMP}/settings_string_agents.yaml"
    result=$(get_cli_type "soldier7")
    [ "$result" = "copilot" ]
}

@test "get_cli_type: kimi設定 soldier3 → kimi" {
    load_adapter_with "${TEST_TMP}/settings_kimi.yaml"
    result=$(get_cli_type "soldier3")
    [ "$result" = "kimi" ]
}

@test "get_cli_type: kimi設定 soldier4 → kimi (モデル指定なし)" {
    load_adapter_with "${TEST_TMP}/settings_kimi.yaml"
    result=$(get_cli_type "soldier4")
    [ "$result" = "kimi" ]
}

@test "get_cli_type: kimiデフォルト設定 → kimi" {
    load_adapter_with "${TEST_TMP}/settings_kimi_default.yaml"
    result=$(get_cli_type "soldier1")
    [ "$result" = "kimi" ]
}

@test "get_cli_type: 未定義agent → default継承" {
    load_adapter_with "${TEST_TMP}/settings_codex_default.yaml"
    result=$(get_cli_type "soldier3")
    [ "$result" = "codex" ]
}

@test "get_cli_type: 空agent_id → claude" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_cli_type "")
    [ "$result" = "claude" ]
}

# --- 全soldier パターン ---

@test "get_cli_type: mixed設定 soldier1-8全パターン" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    [ "$(get_cli_type soldier1)" = "claude" ]
    [ "$(get_cli_type soldier2)" = "claude" ]
    [ "$(get_cli_type soldier3)" = "claude" ]
    [ "$(get_cli_type soldier4)" = "claude" ]
    [ "$(get_cli_type soldier5)" = "codex" ]
    [ "$(get_cli_type soldier6)" = "codex" ]
    [ "$(get_cli_type soldier7)" = "copilot" ]
    [ "$(get_cli_type soldier8)" = "copilot" ]
}

# --- エラー系 ---

@test "get_cli_type: 不正CLI名 → claude フォールバック" {
    load_adapter_with "${TEST_TMP}/settings_invalid_cli.yaml"
    result=$(get_cli_type "soldier1")
    [ "$result" = "claude" ]
}

@test "get_cli_type: 不正default → claude フォールバック" {
    load_adapter_with "${TEST_TMP}/settings_invalid_cli.yaml"
    result=$(get_cli_type "marshal")
    [ "$result" = "claude" ]
}

@test "get_cli_type: 空YAMLファイル → claude" {
    load_adapter_with "${TEST_TMP}/settings_empty.yaml"
    result=$(get_cli_type "king")
    [ "$result" = "claude" ]
}

@test "get_cli_type: YAML構文エラー → claude" {
    load_adapter_with "${TEST_TMP}/settings_broken.yaml"
    result=$(get_cli_type "soldier1")
    [ "$result" = "claude" ]
}

@test "get_cli_type: 存在しないファイル → claude" {
    load_adapter_with "/nonexistent/path/settings.yaml"
    result=$(get_cli_type "king")
    [ "$result" = "claude" ]
}

# =============================================================================
# build_cli_command テスト
# =============================================================================

@test "build_cli_command: claude + model → claude --model opus --dangerously-skip-permissions" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(build_cli_command "king")
    [ "$result" = "claude --model opus --dangerously-skip-permissions" ]
}

@test "build_cli_command: PERMISSION_FLAG override → claude --permission-mode auto-approved" {
    PERMISSION_FLAG="--permission-mode auto-approved"
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(build_cli_command "king")
    [ "$result" = "claude --model opus --permission-mode auto-approved" ]
}

@test "build_cli_command: codex + default model → codex --model gpt-5.3-codex ..." {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(build_cli_command "soldier5")
    [ "$result" = "codex --model gpt-5.3-codex --search --dangerously-bypass-approvals-and-sandbox --no-alt-screen" ]
}

@test "build_cli_command: copilot → copilot --yolo --model claude-sonnet-4.6" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(build_cli_command "soldier7")
    [ "$result" = "copilot --yolo --model claude-sonnet-4.6" ]
}

@test "build_cli_command: kimi + model → kimi --yolo --model k2.5" {
    load_adapter_with "${TEST_TMP}/settings_kimi.yaml"
    result=$(build_cli_command "soldier3")
    [ "$result" = "kimi --yolo --model k2.5" ]
}

@test "build_cli_command: kimi (モデル指定なし) → kimi --yolo --model k2.5" {
    load_adapter_with "${TEST_TMP}/settings_kimi.yaml"
    result=$(build_cli_command "soldier4")
    [ "$result" = "kimi --yolo --model k2.5" ]
}

@test "build_cli_command: cliセクションなし → claude フォールバック" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(build_cli_command "soldier1")
    [[ "$result" == claude*--dangerously-skip-permissions ]]
}

@test "build_cli_command: settings読取失敗 → claude フォールバック" {
    load_adapter_with "/nonexistent/settings.yaml"
    result=$(build_cli_command "soldier1")
    [[ "$result" == claude*--dangerously-skip-permissions ]]
}

# =============================================================================
# get_instruction_file テスト
# =============================================================================

@test "get_instruction_file: king + claude → instructions/king.md" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_instruction_file "king")
    [ "$result" = "instructions/king.md" ]
}

@test "get_instruction_file: marshal + claude → instructions/marshal.md" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_instruction_file "marshal")
    [ "$result" = "instructions/marshal.md" ]
}

@test "get_instruction_file: soldier1 + claude → instructions/soldier.md" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_instruction_file "soldier1")
    [ "$result" = "instructions/soldier.md" ]
}

@test "get_instruction_file: soldier5 + codex → instructions/generated/codex-soldier.md" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_instruction_file "soldier5")
    [ "$result" = "instructions/generated/codex-soldier.md" ]
}

@test "get_instruction_file: soldier7 + copilot → instructions/generated/copilot-soldier.md" {
    load_adapter_with "${TEST_TMP}/settings_mixed.yaml"
    result=$(get_instruction_file "soldier7")
    [ "$result" = "instructions/generated/copilot-soldier.md" ]
}

@test "get_instruction_file: soldier3 + kimi → instructions/generated/kimi-soldier.md" {
    load_adapter_with "${TEST_TMP}/settings_kimi.yaml"
    result=$(get_instruction_file "soldier3")
    [ "$result" = "instructions/generated/kimi-soldier.md" ]
}

@test "get_instruction_file: king + kimi → instructions/generated/kimi-king.md" {
    load_adapter_with "${TEST_TMP}/settings_kimi_default.yaml"
    result=$(get_instruction_file "king")
    [ "$result" = "instructions/generated/kimi-king.md" ]
}

@test "get_instruction_file: cli_type引数で明示指定 (codex)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(get_instruction_file "king" "codex")
    [ "$result" = "instructions/generated/codex-king.md" ]
}

@test "get_instruction_file: cli_type引数で明示指定 (copilot)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(get_instruction_file "marshal" "copilot")
    [ "$result" = "instructions/generated/copilot-marshal.md" ]
}

@test "get_instruction_file: 全CLI × 全role組み合わせ" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    # claude
    [ "$(get_instruction_file king claude)" = "instructions/king.md" ]
    [ "$(get_instruction_file marshal claude)" = "instructions/marshal.md" ]
    [ "$(get_instruction_file soldier1 claude)" = "instructions/soldier.md" ]
    # codex
    [ "$(get_instruction_file king codex)" = "instructions/generated/codex-king.md" ]
    [ "$(get_instruction_file marshal codex)" = "instructions/generated/codex-marshal.md" ]
    [ "$(get_instruction_file soldier3 codex)" = "instructions/generated/codex-soldier.md" ]
    # copilot
    [ "$(get_instruction_file king copilot)" = "instructions/generated/copilot-king.md" ]
    [ "$(get_instruction_file marshal copilot)" = "instructions/generated/copilot-marshal.md" ]
    [ "$(get_instruction_file soldier5 copilot)" = "instructions/generated/copilot-soldier.md" ]
    # kimi
    [ "$(get_instruction_file king kimi)" = "instructions/generated/kimi-king.md" ]
    [ "$(get_instruction_file marshal kimi)" = "instructions/generated/kimi-marshal.md" ]
    [ "$(get_instruction_file soldier7 kimi)" = "instructions/generated/kimi-soldier.md" ]
}

@test "get_instruction_file: 不明なagent_id → 空文字 + return 1" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    run get_instruction_file "unknown_agent"
    [ "$status" -eq 1 ]
}

# =============================================================================
# validate_cli_availability テスト
# =============================================================================

@test "validate_cli_availability: claude → 0 (インストール済み)" {
    command -v claude >/dev/null 2>&1 || skip "claude not installed (CI environment)"
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    run validate_cli_availability "claude"
    [ "$status" -eq 0 ]
}

@test "validate_cli_availability: 不正CLI名 → 1 + エラーメッセージ" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    run validate_cli_availability "invalid_type"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unknown CLI type"* ]]
}

@test "validate_cli_availability: 空文字 → 1" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    run validate_cli_availability ""
    [ "$status" -eq 1 ]
}

@test "validate_cli_availability: codex mock (PATH操作)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    # モックcodexコマンドを作成
    mkdir -p "${TEST_TMP}/bin"
    echo '#!/bin/bash' > "${TEST_TMP}/bin/codex"
    chmod +x "${TEST_TMP}/bin/codex"
    PATH="${TEST_TMP}/bin:$PATH" run validate_cli_availability "codex"
    [ "$status" -eq 0 ]
}

@test "validate_cli_availability: copilot mock (PATH操作)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    mkdir -p "${TEST_TMP}/bin"
    echo '#!/bin/bash' > "${TEST_TMP}/bin/copilot"
    chmod +x "${TEST_TMP}/bin/copilot"
    PATH="${TEST_TMP}/bin:$PATH" run validate_cli_availability "copilot"
    [ "$status" -eq 0 ]
}

@test "validate_cli_availability: kimi-cli mock (PATH操作)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    mkdir -p "${TEST_TMP}/bin"
    echo '#!/bin/bash' > "${TEST_TMP}/bin/kimi-cli"
    chmod +x "${TEST_TMP}/bin/kimi-cli"
    PATH="${TEST_TMP}/bin:$PATH" run validate_cli_availability "kimi"
    [ "$status" -eq 0 ]
}

@test "validate_cli_availability: kimi mock (PATH操作)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    mkdir -p "${TEST_TMP}/bin"
    echo '#!/bin/bash' > "${TEST_TMP}/bin/kimi"
    chmod +x "${TEST_TMP}/bin/kimi"
    PATH="${TEST_TMP}/bin:$PATH" run validate_cli_availability "kimi"
    [ "$status" -eq 0 ]
}

@test "validate_cli_availability: codex未インストール → 1 + エラーメッセージ" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    # PATHからcodexを除外（空PATHは危険なのでminimal PATHを設定）
    PATH="/usr/bin:/bin" run validate_cli_availability "codex"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Codex CLI not found"* ]]
}

@test "validate_cli_availability: kimi未インストール → 1 + エラーメッセージ" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    PATH="/usr/bin:/bin" run validate_cli_availability "kimi"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Kimi CLI not found"* ]]
}

# =============================================================================
# get_agent_model テスト
# =============================================================================

@test "get_agent_model: cliセクションなし king → opus (デフォルト)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(get_agent_model "king")
    [ "$result" = "opus" ]
}

@test "get_agent_model: cliセクションなし marshal → sonnet (デフォルト)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(get_agent_model "marshal")
    [ "$result" = "sonnet" ]
}

@test "get_agent_model: cliセクションなし soldier1 → sonnet (デフォルト)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(get_agent_model "soldier1")
    [ "$result" = "sonnet" ]
}

@test "get_agent_model: cliセクションなし soldier5 → sonnet (デフォルト)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(get_agent_model "soldier5")
    [ "$result" = "sonnet" ]
}

@test "get_agent_model: YAML指定 soldier1 → haiku (オーバーライド)" {
    load_adapter_with "${TEST_TMP}/settings_with_models.yaml"
    result=$(get_agent_model "soldier1")
    [ "$result" = "haiku" ]
}

@test "get_agent_model: modelsセクションから取得 marshal → sonnet" {
    load_adapter_with "${TEST_TMP}/settings_with_models.yaml"
    result=$(get_agent_model "marshal")
    [ "$result" = "sonnet" ]
}

@test "get_agent_model: codexエージェントのmodel soldier5 → gpt-5" {
    load_adapter_with "${TEST_TMP}/settings_with_models.yaml"
    result=$(get_agent_model "soldier5")
    [ "$result" = "gpt-5" ]
}

@test "get_agent_model: copilotのsonnet別名 → claude-sonnet-4.6 に正規化" {
    cat > "${TEST_TMP}/settings_copilot_alias.yaml" << 'YAML'
cli:
  default: copilot
  agents:
    soldier1:
      type: copilot
      model: sonnet
YAML
    load_adapter_with "${TEST_TMP}/settings_copilot_alias.yaml"
    result=$(get_agent_model "soldier1")
    [ "$result" = "claude-sonnet-4.6" ]
}

@test "get_agent_model: 未知agent → sonnet (デフォルト)" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(get_agent_model "unknown_agent")
    [ "$result" = "sonnet" ]
}

@test "get_agent_model: kimi CLI soldier3 → k2.5 (YAML指定)" {
    load_adapter_with "${TEST_TMP}/settings_kimi.yaml"
    result=$(get_agent_model "soldier3")
    [ "$result" = "k2.5" ]
}

@test "get_agent_model: kimi CLI soldier4 → k2.5 (デフォルト)" {
    load_adapter_with "${TEST_TMP}/settings_kimi.yaml"
    result=$(get_agent_model "soldier4")
    [ "$result" = "k2.5" ]
}

@test "get_agent_model: kimi CLI king → k2.5 (デフォルト)" {
    load_adapter_with "${TEST_TMP}/settings_kimi_default.yaml"
    result=$(get_agent_model "king")
    [ "$result" = "k2.5" ]
}

@test "get_agent_model: kimi CLI marshal → k2.5 (デフォルト)" {
    load_adapter_with "${TEST_TMP}/settings_kimi_default.yaml"
    result=$(get_agent_model "marshal")
    [ "$result" = "k2.5" ]
}

# =============================================================================
# get_model_display_name テスト
# =============================================================================

@test "get_model_display_name: Sonnet + thinking:true → Sonnet+T" {
    cat > "${TEST_TMP}/settings_display.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier1:
      type: claude
      model: claude-sonnet-4-6
      thinking: true
YAML
    load_adapter_with "${TEST_TMP}/settings_display.yaml"
    result=$(get_model_display_name "soldier1")
    [ "$result" = "Sonnet+T" ]
}

@test "get_model_display_name: Opus + thinking:true → Opus+T" {
    cat > "${TEST_TMP}/settings_display.yaml" << 'YAML'
cli:
  default: claude
  agents:
    strategist:
      type: claude
      model: claude-opus-4-6
      thinking: true
YAML
    load_adapter_with "${TEST_TMP}/settings_display.yaml"
    result=$(get_model_display_name "strategist")
    [ "$result" = "Opus+T" ]
}

@test "get_model_display_name: Haiku + thinking:false → Haiku" {
    cat > "${TEST_TMP}/settings_display.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier2:
      type: claude
      model: claude-haiku-4-5-20251001
      thinking: false
YAML
    load_adapter_with "${TEST_TMP}/settings_display.yaml"
    result=$(get_model_display_name "soldier2")
    [ "$result" = "Haiku" ]
}

@test "get_model_display_name: Sonnet + thinking未設定 → Sonnet+T (default ON)" {
    cat > "${TEST_TMP}/settings_display.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier3:
      type: claude
      model: claude-sonnet-4-6
YAML
    load_adapter_with "${TEST_TMP}/settings_display.yaml"
    result=$(get_model_display_name "soldier3")
    [ "$result" = "Sonnet+T" ]
}

@test "get_model_display_name: Codex Spark → Spark (thinking無関係)" {
    cat > "${TEST_TMP}/settings_display.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier4:
      type: codex
      model: gpt-5.3-codex-spark
YAML
    load_adapter_with "${TEST_TMP}/settings_display.yaml"
    result=$(get_model_display_name "soldier4")
    [ "$result" = "Spark" ]
}

@test "get_model_display_name: Codex 5.3 → Codex5.3" {
    cat > "${TEST_TMP}/settings_display.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier5:
      type: codex
      model: gpt-5.3-codex
YAML
    load_adapter_with "${TEST_TMP}/settings_display.yaml"
    result=$(get_model_display_name "soldier5")
    [ "$result" = "Codex5.3" ]
}

@test "get_model_display_name: Kimi → Kimi" {
    cat > "${TEST_TMP}/settings_display.yaml" << 'YAML'
cli:
  default: kimi
  agents:
    soldier6:
      type: kimi
      model: k2.5
YAML
    load_adapter_with "${TEST_TMP}/settings_display.yaml"
    result=$(get_model_display_name "soldier6")
    [ "$result" = "Kimi" ]
}

@test "get_model_display_name: 全モデル × thinking組み合わせ" {
    cat > "${TEST_TMP}/settings_display_all.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier1:
      type: claude
      model: claude-sonnet-4-6
      thinking: true
    soldier2:
      type: claude
      model: claude-opus-4-6
      thinking: false
    soldier3:
      type: claude
      model: claude-haiku-4-5-20251001
      thinking: true
    soldier4:
      type: codex
      model: gpt-5.3-codex-spark
    soldier5:
      type: codex
      model: gpt-5.3-codex
YAML
    load_adapter_with "${TEST_TMP}/settings_display_all.yaml"
    [ "$(get_model_display_name soldier1)" = "Sonnet+T" ]
    [ "$(get_model_display_name soldier2)" = "Opus" ]
    [ "$(get_model_display_name soldier3)" = "Haiku+T" ]
    [ "$(get_model_display_name soldier4)" = "Spark" ]
    [ "$(get_model_display_name soldier5)" = "Codex5.3" ]
}

# =============================================================================
# build_cli_command Thinking制御テスト
# =============================================================================

@test "build_cli_command: thinking:true → MAX_THINKING_TOKENS=0 なし" {
    cat > "${TEST_TMP}/settings_thinking.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier1:
      type: claude
      model: claude-sonnet-4-6
      thinking: true
YAML
    load_adapter_with "${TEST_TMP}/settings_thinking.yaml"
    result=$(build_cli_command "soldier1")
    [ "$result" = "claude --model claude-sonnet-4.6 --dangerously-skip-permissions" ]
}

@test "build_cli_command: thinking:false → MAX_THINKING_TOKENS=0 prefix" {
    cat > "${TEST_TMP}/settings_thinking.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier1:
      type: claude
      model: claude-sonnet-4-6
      thinking: false
YAML
    load_adapter_with "${TEST_TMP}/settings_thinking.yaml"
    result=$(build_cli_command "soldier1")
    [ "$result" = "MAX_THINKING_TOKENS=0 claude --model claude-sonnet-4.6 --dangerously-skip-permissions" ]
}

@test "build_cli_command: thinking未設定 → MAX_THINKING_TOKENS=0 なし (デフォルトThinking ON)" {
    cat > "${TEST_TMP}/settings_thinking.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier1:
      type: claude
      model: claude-sonnet-4-6
YAML
    load_adapter_with "${TEST_TMP}/settings_thinking.yaml"
    result=$(build_cli_command "soldier1")
    [ "$result" = "claude --model claude-sonnet-4.6 --dangerously-skip-permissions" ]
}

@test "build_cli_command: legacy Copilot model spelling is normalized" {
    cat > "${TEST_TMP}/settings_copilot_legacy_model.yaml" << 'YAML'
cli:
  default: copilot
  default_model: claude-sonnet-4-6
  agents:
    soldier1:
      type: copilot
YAML
    load_adapter_with "${TEST_TMP}/settings_copilot_legacy_model.yaml"
    result=$(build_cli_command "soldier1")
    [ "$result" = "copilot --yolo --model claude-sonnet-4.6" ]
}

@test "_cli_adapter_infer_cli_type_from_model: claude-sonnet-4.6 + current copilot → copilot" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(_cli_adapter_infer_cli_type_from_model "claude-sonnet-4.6" "copilot")
    [ "$result" = "copilot" ]
}

@test "_cli_adapter_infer_cli_type_from_model: claude-sonnet-4.6 + no current CLI → copilot" {
    load_adapter_with "${TEST_TMP}/settings_none.yaml"
    result=$(_cli_adapter_infer_cli_type_from_model "claude-sonnet-4.6" "")
    [ "$result" = "copilot" ]
}

@test "build_cli_command: codex + thinking:false → MAX_THINKING_TOKENS=0 なし (Codexには無関係)" {
    cat > "${TEST_TMP}/settings_thinking.yaml" << 'YAML'
cli:
  default: claude
  agents:
    soldier5:
      type: codex
      model: gpt-5.3-codex
      thinking: false
YAML
    load_adapter_with "${TEST_TMP}/settings_thinking.yaml"
    result=$(build_cli_command "soldier5")
    [[ "$result" != MAX_THINKING_TOKENS* ]]
    [[ "$result" == codex* ]]
}
