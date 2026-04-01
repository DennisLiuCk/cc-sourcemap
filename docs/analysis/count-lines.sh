#!/bin/bash
# ============================================================
# 统计代码行数脚本
# 功能：统计 restored-src/src/ 下每个主要目录的代码行数
# 输出：目录名称、文件数量、总行数，按行数降序排列
# ============================================================

SRC_DIR="/home/user/cc-sourcemap/restored-src/src"

if [ ! -d "$SRC_DIR" ]; then
    echo "错误：源代码目录不存在: $SRC_DIR"
    exit 1
fi

echo "========================================"
echo "  代码行数统计 - restored-src/src/"
echo "========================================"
printf "%-30s %10s %12s\n" "目录" "文件数" "总行数"
printf "%-30s %10s %12s\n" "------------------------------" "----------" "------------"

total_files=0
total_lines=0

# Collect results, then sort
{
    for entry in "$SRC_DIR"/*/; do
        [ -d "$entry" ] || continue
        dir_name=$(basename "$entry")
        file_count=$(find "$entry" -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \) | wc -l)
        if [ "$file_count" -eq 0 ]; then
            line_count=0
        else
            line_count=$(find "$entry" -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \) -exec cat {} + | wc -l)
        fi
        echo "$line_count $file_count $dir_name"
    done

    # Also count top-level .ts/.tsx files directly in src/
    toplevel_files=$(find "$SRC_DIR" -maxdepth 1 -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \) | wc -l)
    if [ "$toplevel_files" -gt 0 ]; then
        toplevel_lines=$(find "$SRC_DIR" -maxdepth 1 -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \) -exec cat {} + | wc -l)
    else
        toplevel_lines=0
    fi
    echo "$toplevel_lines $toplevel_files (top-level files)"
} | sort -rn -k1 | while read -r lines files name; do
    printf "%-30s %10s %12s\n" "$name" "$files" "$lines"
    total_files=$((total_files + files))
    total_lines=$((total_lines + lines))
done

echo "========================================"
# Compute totals separately
all_files=$(find "$SRC_DIR" -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \) | wc -l)
all_lines=$(find "$SRC_DIR" -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \) -exec cat {} + | wc -l)
printf "%-30s %10s %12s\n" "合计 (TOTAL)" "$all_files" "$all_lines"
echo "========================================"
