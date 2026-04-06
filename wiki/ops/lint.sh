#!/usr/bin/env bash
# Wiki Lint — 自动健康检查脚本
# 用法: bash lint.sh
# 检查项: 链接完整性、信息一致性、待补充标记、知识缺口

set -euo pipefail

WIKI_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_DIR="$(cd "$WIKI_DIR/.." && pwd)"
HOOKS_DIR="$PROJECT_DIR/hooks"
RED='\033[0;31m'
YELLOW='\033[0;33m'
GREEN='\033[0;32m'
NC='\033[0m'

echo "=========================================="
echo " Wiki Lint — $(date '+%Y-%m-%d %H:%M')"
echo " 目录: $WIKI_DIR"
echo "=========================================="
echo ""

errors=0
warnings=0

# ============================================================
# 1. 链接完整性检查
# ============================================================
echo "--- 1. 链接完整性检查 ---"

link_issues=0
while IFS= read -r file; do
  filedir=$(dirname "$file")
  while IFS= read -r link; do
    [ -z "$link" ] && continue
    case "$link" in
      *"文件名"*|*"example"*) continue ;;
    esac
    resolved=""
    if [ -f "$filedir/${link}.md" ]; then
      resolved="$filedir/${link}.md"
    elif [ -f "$WIKI_DIR/${link}.md" ]; then
      resolved="$WIKI_DIR/${link}.md"
    else
      basename_link=$(basename "$link")
      target=$(find "$WIKI_DIR" -name "${basename_link}.md" 2>/dev/null | head -1)
      if [ -n "$target" ]; then
        resolved="$target"
      fi
    fi
    if [ -z "$resolved" ]; then
      relfile="${file#$WIKI_DIR/}"
      echo -e "  ${RED}[断裂]${NC} $relfile → [[${link}]]"
      ((link_issues++)) || true
      ((errors++)) || true
    fi
  done < <(grep -oE '\[\[[^]]+\]\]' "$file" 2>/dev/null | sed 's/\[\[//;s/\]\]//' || true)
done < <(find "$WIKI_DIR" -name "*.md" -not -path "*/raw/*" -not -path "*/ops/*" 2>/dev/null)

# 孤立页面检查
echo ""
echo "  孤立页面检查:"
orphan_count=0
all_links_tmp=$(mktemp)
find "$WIKI_DIR" -name "*.md" -not -path "*/raw/*" -not -path "*/ops/*" -exec grep -ohE '\[\[[^]]+\]\]' {} + 2>/dev/null | sed 's/\[\[//;s/\]\]//' > "$all_links_tmp" || true

while IFS= read -r mdfile; do
  basename_noext=$(basename "$mdfile" .md)
  case "$basename_noext" in
    index|CLAUDE|README|log|gaps|tone|_overview) continue ;;
  esac
  if ! grep -q "$basename_noext" "$all_links_tmp" 2>/dev/null; then
    echo -e "  ${YELLOW}[孤立]${NC} $basename_noext.md — 无其他页面引用"
    ((orphan_count++)) || true
    ((warnings++)) || true
  fi
done < <(find "$WIKI_DIR" -name "*.md" -not -path "*/raw/*" -not -path "*/ops/*" 2>/dev/null)
rm -f "$all_links_tmp"

if [ "$link_issues" -eq 0 ]; then
  echo -e "  ${GREEN}[OK]${NC} 无断裂链接"
fi
echo ""

# ============================================================
# 2. 待补充标记统计
# ============================================================
echo "--- 2. 待补充标记统计 ---"

todo_count=0
while IFS= read -r file; do
  count=$(grep -c '待补充\|TODO\|待确认\|待更新' "$file" 2>/dev/null || echo "0")
  count="${count//[^0-9]/}"
  if [ "${count:-0}" -gt 0 ]; then
    relpath="${file#$WIKI_DIR/}"
    echo -e "  ${YELLOW}[待补充]${NC} $relpath — ${count}处"
    todo_count=$((todo_count + count))
    ((warnings++)) || true
  fi
done < <(find "$WIKI_DIR" -name "*.md" -not -path "*/raw/*" -not -path "*/ops/*" 2>/dev/null)

echo "  合计: ${todo_count} 处待补充"
echo ""

# ============================================================
# 3. 知识缺口检查
# ============================================================
echo "--- 3. 知识缺口检查 ---"
GAPS_FILE="$WIKI_DIR/gaps.md"

if [ -f "$GAPS_FILE" ]; then
  pending_items=$(sed -n '/^## 待填充/,/^## /p' "$GAPS_FILE" | grep -c '^\- ' 2>/dev/null || echo "0")
  pending_items="${pending_items//[^0-9]/}"
  echo "  待填充缺口: ${pending_items} 条"
else
  echo -e "  ${YELLOW}gaps.md 不存在${NC}"
fi
echo ""

# ============================================================
# 4. 自定义一致性检查（通过 hook）
# ============================================================
echo "--- 4. 一致性检查 ---"
if [ -x "$HOOKS_DIR/lint_checks.sh" ]; then
  "$HOOKS_DIR/lint_checks.sh" "$WIKI_DIR"
else
  echo "  （未配置 hooks/lint_checks.sh，跳过自定义一致性检查）"
fi
echo ""

# ============================================================
# 5. 页面统计
# ============================================================
echo "--- 5. Wiki 统计 ---"
total_pages=$(find "$WIKI_DIR" -name "*.md" -not -path "*/raw/*" -not -path "*/ops/*" | wc -l | tr -d ' ')
total_words=$(find "$WIKI_DIR" -name "*.md" -not -path "*/raw/*" -not -path "*/ops/*" -exec cat {} + 2>/dev/null | wc -c | tr -d ' ')
echo "  总页面数: $total_pages"
echo "  总字符数: $total_words"
echo ""

# ============================================================
# 汇总
# ============================================================
echo "=========================================="
echo " 汇总"
echo "=========================================="
echo -e "  ${RED}错误: $errors${NC}"
echo -e "  ${YELLOW}警告: $warnings${NC}"
echo ""

if [ "$errors" -gt 0 ]; then
  echo -e "${RED}发现 $errors 个错误，建议尽快修复${NC}"
  exit 1
elif [ "$warnings" -gt 0 ]; then
  echo -e "${YELLOW}发现 $warnings 个警告，建议定期处理${NC}"
  exit 0
else
  echo -e "${GREEN}Wiki 健康状态良好！${NC}"
  exit 0
fi
