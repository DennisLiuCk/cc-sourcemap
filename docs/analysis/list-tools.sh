#!/bin/bash
# ============================================================
# 工具列表脚本
# 功能：列出 restored-src/src/tools/ 下的所有工具目录
# 排除 shared、testing、utils.ts，并尝试提取工具描述
# ============================================================

TOOLS_DIR="/home/user/cc-sourcemap/restored-src/src/tools"

if [ ! -d "$TOOLS_DIR" ]; then
    echo "错误：工具目录不存在: $TOOLS_DIR"
    exit 1
fi

echo "========================================"
echo "  工具列表 - restored-src/src/tools/"
echo "========================================"
echo ""

count=0
for entry in "$TOOLS_DIR"/*/; do
    [ -d "$entry" ] || continue
    tool_name=$(basename "$entry")

    # Skip excluded entries
    case "$tool_name" in
        shared|testing) continue ;;
    esac

    count=$((count + 1))
    description=""

    # Try to extract description from various source files
    for candidate in "$entry/index.ts" "$entry/index.tsx" "$entry/${tool_name}.ts" "$entry/${tool_name}.tsx"; do
        [ -f "$candidate" ] || continue

        # Look for description string in various patterns
        # Pattern 1: description: "..." or description: '...'
        desc=$(grep -oP "(?:description|toolDescription)\s*[:=]\s*['\"]([^'\"]+)" "$candidate" 2>/dev/null | head -1 | sed "s/.*['\"]//")
        if [ -n "$desc" ]; then
            description="$desc"
            break
        fi

        # Pattern 2: Executes a given bash command, etc. (first substantial comment or string)
        desc=$(grep -oP '^\s*//\s*(.+)' "$candidate" 2>/dev/null | head -1 | sed 's/^\s*\/\/\s*//')
        if [ -n "$desc" ] && [ ${#desc} -gt 10 ]; then
            description="$desc"
            break
        fi
    done

    # If no description found yet, try prompt.ts for a description
    if [ -z "$description" ] && [ -f "$entry/prompt.ts" ]; then
        desc=$(grep -oP "(?:description|toolDescription)\s*[:=]\s*['\"\`]([^'\"\`]{10,80})" "$entry/prompt.ts" 2>/dev/null | head -1 | sed "s/.*['\"\`]//")
        if [ -n "$desc" ]; then
            description="$desc"
        fi
    fi

    file_count=$(find "$entry" -type f -name '*.ts' -o -name '*.tsx' | wc -l)

    printf "  %2d. %-28s (%d files)" "$count" "$tool_name" "$file_count"
    if [ -n "$description" ]; then
        # Truncate long descriptions
        if [ ${#description} -gt 60 ]; then
            description="${description:0:57}..."
        fi
        printf "\n      描述: %s" "$description"
    fi
    echo ""
done

echo ""
echo "========================================"
echo "  共计 $count 个工具"
echo "========================================"
