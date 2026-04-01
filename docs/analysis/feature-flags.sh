#!/bin/bash
# ============================================================
# 功能标志搜索脚本
# 功能：搜索代码中所有 feature('FLAG') 或 feature("FLAG") 模式
# 输出：按出现次数降序排列的唯一标志名称列表
# ============================================================

SRC_DIR="/home/user/cc-sourcemap/restored-src/src"

if [ ! -d "$SRC_DIR" ]; then
    echo "错误：源代码目录不存在: $SRC_DIR"
    exit 1
fi

echo "========================================"
echo "  功能标志分析 - restored-src/src/"
echo "========================================"
echo ""

# Extract all feature flag names
flags=$(grep -r -ohP "feature\(['\"]([^'\"]+)['\"]\)" "$SRC_DIR" --include='*.ts' --include='*.tsx' 2>/dev/null \
    | grep -oP "(?<=feature\(['\"])[^'\"]+")

if [ -z "$flags" ]; then
    echo "  未找到任何功能标志 (No feature flags found)"
    exit 0
fi

total_occurrences=$(echo "$flags" | wc -l)
unique_count=$(echo "$flags" | sort -u | wc -l)

printf "%-40s %s\n" "功能标志名称 (Flag Name)" "出现次数 (Count)"
printf "%-40s %s\n" "----------------------------------------" "----------------"

echo "$flags" | sort | uniq -c | sort -rn | while read -r count name; do
    printf "  %-38s %d\n" "$name" "$count"
done

echo ""
echo "========================================"
echo "  共计: $unique_count 个唯一标志, $total_occurrences 次总出现"
echo "========================================"

echo ""
echo "--- 标志使用位置示例 (Sample Locations) ---"
echo ""

# Show top 5 most-used flags with file locations
echo "$flags" | sort | uniq -c | sort -rn | head -5 | while read -r count name; do
    echo "  [$name] ($count 次):"
    grep -r -l "feature(['\"]${name}['\"])" "$SRC_DIR" --include='*.ts' --include='*.tsx' 2>/dev/null | while read -r filepath; do
        # Show relative path
        relpath="${filepath#$SRC_DIR/}"
        echo "    - $relpath"
    done
    echo ""
done
