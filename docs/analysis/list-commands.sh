#!/bin/bash
# ============================================================
# 命令列表脚本
# 功能：列出 restored-src/src/commands/ 下的所有命令
# 并按类型分类（目录型命令 vs 单文件命令）
# ============================================================

COMMANDS_DIR="/home/user/cc-sourcemap/restored-src/src/commands"

if [ ! -d "$COMMANDS_DIR" ]; then
    echo "错误：命令目录不存在: $COMMANDS_DIR"
    exit 1
fi

echo "========================================"
echo "  命令列表 - restored-src/src/commands/"
echo "========================================"

# Categorize commands
dir_commands=()
file_commands=()

for entry in "$COMMANDS_DIR"/*; do
    name=$(basename "$entry")
    if [ -d "$entry" ]; then
        file_count=$(find "$entry" -type f \( -name '*.ts' -o -name '*.tsx' \) | wc -l)
        dir_commands+=("$name|$file_count")
    elif [ -f "$entry" ]; then
        case "$name" in
            *.ts|*.tsx|*.js|*.jsx)
                file_commands+=("$name")
                ;;
        esac
    fi
done

echo ""
echo "--- 目录型命令 (Directory Commands): ${#dir_commands[@]} 个 ---"
echo ""
printf "  %-35s %s\n" "命令名" "文件数"
printf "  %-35s %s\n" "-----------------------------------" "------"

# Group by rough category
declare -A categories
for item in "${dir_commands[@]}"; do
    name="${item%%|*}"
    files="${item##*|}"

    # Try to categorize
    case "$name" in
        bridge|bridge-kick*|teleport|remote-*)
            cat="远程/桥接 (Remote/Bridge)";;
        login|logout|oauth-*|install-*|onboarding)
            cat="认证/安装 (Auth/Install)";;
        commit*|branch|diff|pr_*|review*|autofix-*)
            cat="Git/代码审查 (Git/Review)";;
        config|permissions|privacy-*|sandbox-*)
            cat="配置/权限 (Config/Permissions)";;
        mcp|plugin|skills|reload-*)
            cat="插件/扩展 (Plugins/Extensions)";;
        doctor|debug-*|perf-*|heapdump|stats|status*)
            cat="调试/诊断 (Debug/Diagnostics)";;
        theme|color|vim|voice|ide|desktop|mobile|chrome)
            cat="界面/平台 (UI/Platform)";;
        session|resume|share|export|context|memory|compact)
            cat="会话管理 (Session Management)";;
        *)
            cat="其他 (Other)";;
    esac

    categories["$cat"]+="  $(printf '%-35s %s files' "$name" "$files")"$'\n'
done

# Print by category
prev_cat=""
for item in "${dir_commands[@]}"; do
    name="${item%%|*}"
    files="${item##*|}"
    case "$name" in
        bridge|bridge-kick*|teleport|remote-*)
            cat="远程/桥接 (Remote/Bridge)";;
        login|logout|oauth-*|install-*|onboarding)
            cat="认证/安装 (Auth/Install)";;
        commit*|branch|diff|pr_*|review*|autofix-*)
            cat="Git/代码审查 (Git/Review)";;
        config|permissions|privacy-*|sandbox-*)
            cat="配置/权限 (Config/Permissions)";;
        mcp|plugin|skills|reload-*)
            cat="插件/扩展 (Plugins/Extensions)";;
        doctor|debug-*|perf-*|heapdump|stats|status*)
            cat="调试/诊断 (Debug/Diagnostics)";;
        theme|color|vim|voice|ide|desktop|mobile|chrome)
            cat="界面/平台 (UI/Platform)";;
        session|resume|share|export|context|memory|compact)
            cat="会话管理 (Session Management)";;
        *)
            cat="其他 (Other)";;
    esac

    if [ "$cat" != "$prev_cat" ]; then
        echo ""
        echo "  [$cat]"
        prev_cat="$cat"
    fi
    printf "    %-35s %s files\n" "$name" "$files"
done

echo ""
echo "--- 单文件命令 (Single-File Commands): ${#file_commands[@]} 个 ---"
echo ""
for f in "${file_commands[@]}"; do
    printf "    %s\n" "$f"
done

echo ""
echo "========================================"
total=$((${#dir_commands[@]} + ${#file_commands[@]}))
echo "  共计: $total 个命令 (${#dir_commands[@]} 目录型 + ${#file_commands[@]} 单文件型)"
echo "========================================"
