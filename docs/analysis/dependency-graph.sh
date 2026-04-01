#!/bin/bash
# ============================================================
# 依赖关系图脚本
# 功能：分析 src/ 下顶层目录之间的 import 依赖关系
# 输出：每个目录引用其他顶层目录的次数矩阵
# ============================================================

SRC_DIR="/home/user/cc-sourcemap/restored-src/src"

if [ ! -d "$SRC_DIR" ]; then
    echo "错误：源代码目录不存在: $SRC_DIR"
    exit 1
fi

echo "========================================"
echo "  依赖关系分析 - restored-src/src/"
echo "========================================"
echo ""

# Collect top-level directory names
dirs=()
for entry in "$SRC_DIR"/*/; do
    [ -d "$entry" ] || continue
    dirs+=("$(basename "$entry")")
done

# For each source directory, count imports referencing other top-level dirs
echo "来源目录 (From) --> 目标目录 (To): 引用次数 (Count)"
echo "--------------------------------------------------------"
echo ""

for from_dir in "${dirs[@]}"; do
    from_path="$SRC_DIR/$from_dir"
    has_deps=false
    deps_line="$from_dir --> "
    dep_entries=()

    for to_dir in "${dirs[@]}"; do
        [ "$from_dir" = "$to_dir" ] && continue

        # Count import/require statements that reference the target directory
        # Patterns: from '../to_dir', from '../../to_dir', from '@/to_dir', etc.
        count=$(grep -r -E "from\s+['\"](\.\./)*${to_dir}(/|['\"])" "$from_path" --include='*.ts' --include='*.tsx' 2>/dev/null | wc -l)

        if [ "$count" -gt 0 ]; then
            dep_entries+=("$to_dir($count)")
            has_deps=true
        fi
    done

    if [ "$has_deps" = true ]; then
        printf "  %-20s --> %s\n" "$from_dir" "$(IFS=', '; echo "${dep_entries[*]}")"
    fi
done

echo ""
echo "========================================"
echo "  依赖热度排行 (Most Depended Upon)"
echo "========================================"
echo ""

# Count how many times each directory is imported by others
declare -A import_counts
for to_dir in "${dirs[@]}"; do
    total=0
    for from_dir in "${dirs[@]}"; do
        [ "$from_dir" = "$to_dir" ] && continue
        from_path="$SRC_DIR/$from_dir"
        count=$(grep -r -E "from\s+['\"](\.\./)*${to_dir}(/|['\"])" "$from_path" --include='*.ts' --include='*.tsx' 2>/dev/null | wc -l)
        total=$((total + count))
    done
    import_counts["$to_dir"]=$total
done

# Sort and display
for dir in "${dirs[@]}"; do
    echo "${import_counts[$dir]} $dir"
done | sort -rn | while read -r count name; do
    if [ "$count" -gt 0 ]; then
        printf "  %-25s %d 次被引用\n" "$name" "$count"
    fi
done

echo ""
echo "========================================"
