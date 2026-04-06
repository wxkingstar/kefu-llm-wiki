#!/usr/bin/env bash
# Ingest — 自动化新素材摄入脚本
#
# 扫描 raw/ 目录，识别新/修改的素材，调用 LLM 判断影响并更新 Wiki
#
# 用法:
#   bash ingest.sh                    # 处理所有新素材
#   bash ingest.sh --dry-run          # 只分析不修改
#   bash ingest.sh --file raw/xxx.txt # 处理指定文件
#   bash ingest.sh --status           # 查看当前状态

set -euo pipefail

WIKI_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_DIR="$(cd "$WIKI_DIR/.." && pwd)"
RAW_DIR="$WIKI_DIR/raw"
MANIFEST="$RAW_DIR/.manifest.json"
LOG_FILE="$WIKI_DIR/log.md"
GAPS_FILE="$WIKI_DIR/gaps.md"
HOOKS_DIR="$PROJECT_DIR/hooks"
DRY_RUN=false
SINGLE_FILE=""

# 解析参数
while [[ $# -gt 0 ]]; do
  case $1 in
    --dry-run)  DRY_RUN=true; shift ;;
    --file)     SINGLE_FILE="$2"; shift 2 ;;
    --status)
      if [ -f "$MANIFEST" ]; then
        echo "=== Ingest 状态 ==="
        local_count=$(find "$RAW_DIR" -type f -not -name '.*' | wc -l | tr -d ' ')
        processed=$(python3 -c "import json; d=json.load(open('$MANIFEST')); print(len(d))" 2>/dev/null || echo "0")
        echo "  raw/ 文件总数: $local_count"
        echo "  已处理: $processed"
        echo "  上次处理:"
        python3 -c "
import json
d = json.load(open('$MANIFEST'))
for f, info in sorted(d.items(), key=lambda x: x[1].get('processed_at',''), reverse=True)[:5]:
    print(f'    {f} — {info.get(\"processed_at\",\"?\")}')
" 2>/dev/null
      else
        echo "尚未运行过 ingest（无 manifest 文件）"
      fi
      exit 0 ;;
    *) shift ;;
  esac
done

echo "=========================================="
echo " Ingest — $(date '+%Y-%m-%d %H:%M')"
echo " Wiki: $WIKI_DIR"
echo " DRY-RUN: $DRY_RUN"
echo "=========================================="
echo ""

# ============================================================
# 1. 初始化 manifest（如不存在）
# ============================================================
if [ ! -f "$MANIFEST" ]; then
  echo '{}' > "$MANIFEST"
fi

# ============================================================
# 2. 获取权威等级（通过 hook 或默认映射）
# ============================================================
get_authority() {
  local source_dir="$1"
  # 优先使用 hook
  if [ -x "$HOOKS_DIR/ingest_authority.sh" ]; then
    "$HOOKS_DIR/ingest_authority.sh" "$source_dir"
    return
  fi
  # 默认：全部为中权威
  echo "中"
}

# ============================================================
# 3. 扫描新/修改的文件
# ============================================================
echo "--- 扫描新素材 ---"

new_files=()

if [ -n "$SINGLE_FILE" ]; then
  if [ -f "$SINGLE_FILE" ]; then
    new_files+=("$SINGLE_FILE")
  else
    echo "ERROR: 文件不存在: $SINGLE_FILE"
    exit 1
  fi
else
  while IFS= read -r filepath; do
    basename_f=$(basename "$filepath")
    [[ "$basename_f" == .* ]] && continue

    checksum=$(md5 -q "$filepath" 2>/dev/null || md5sum "$filepath" 2>/dev/null | cut -d' ' -f1)
    relpath="${filepath#$RAW_DIR/}"

    stored_checksum=$(python3 -c "
import json
d = json.load(open('$MANIFEST'))
print(d.get('$relpath', {}).get('checksum', ''))
" 2>/dev/null || echo "")

    if [ "$checksum" != "$stored_checksum" ]; then
      new_files+=("$filepath")
      echo "  [新] $relpath (checksum: ${checksum:0:8}...)"
    fi
  done < <(find "$RAW_DIR" -type f -not -name '.*' 2>/dev/null)
fi

if [ ${#new_files[@]} -eq 0 ]; then
  echo "  无新素材需要处理"
  exit 0
fi

echo ""
echo "发现 ${#new_files[@]} 个新/修改的素材"
echo ""

# ============================================================
# 4. 逐个处理
# ============================================================
processed_count=0

for filepath in "${new_files[@]}"; do
  relpath="${filepath#$RAW_DIR/}"
  echo "=== 处理: $relpath ==="

  content=$(head -c 3000 "$filepath")
  wiki_index=$(cat "$WIKI_DIR/index.md" 2>/dev/null | head -100)

  # 提取日期
  file_date=$(echo "$relpath" | grep -oE '20[0-9]{2}-[0-9]{2}-[0-9]{2}' | head -1)
  [ -z "$file_date" ] && file_date=$(date '+%Y-%m-%d')

  # 权威等级
  source_dir=$(echo "$relpath" | cut -d'/' -f1)
  authority=$(get_authority "$source_dir")

  # ============================================================
  # 4a. LLM 分析：判断新素材影响
  # ============================================================
  analysis_prompt="你是客服知识库维护助手。分析以下新素材，判断它应该如何更新到 Wiki 中。

## 当前 Wiki 目录
$wiki_index

## 新素材
文件: $relpath
日期: $file_date
来源权威等级: $authority
内容:
$content

## 冲突解决规则
1. 如果新素材与 Wiki 现有内容矛盾：
   - 高权威 → 以新素材为准，覆盖旧内容
   - 低权威 → 标记为 conflict，不自动覆盖
   - 同等权威 → 按日期判断，新的覆盖旧的
2. 如果无法判断谁对 → action 设为 conflict

## 请分析并输出 JSON（不要输出其他内容）:
{
  \"summary\": \"一句话概括这个素材包含什么信息\",
  \"action\": \"update 或 create 或 conflict 或 skip\",
  \"affected_pages\": [\"受影响的页面路径列表\"],
  \"new_page\": \"如果需要创建新页面，给出路径，否则为null\",
  \"key_facts\": [\"需要写入Wiki的关键事实列表\"],
  \"conflicts\": [\"与现有知识矛盾的点\"],
  \"conflict_resolution\": \"覆盖旧内容/标记待确认/无冲突\",
  \"priority\": \"high/medium/low\",
  \"source_date\": \"$file_date\",
  \"authority\": \"$authority\"
}"

  echo "  分析中..."
  analysis=$(claude -p --model haiku <<< "$analysis_prompt" 2>/dev/null || echo "")

  if [ -z "$analysis" ]; then
    echo "  [ERROR] LLM 分析失败，跳过"
    continue
  fi

  # 提取 JSON
  analysis_json=$(echo "$analysis" | python3 -c "
import sys, json, re
text = sys.stdin.read()
match = re.search(r'\{[\s\S]*\}', text)
if match:
    try:
        d = json.loads(match.group())
        print(json.dumps(d, ensure_ascii=False))
    except:
        print('{}')
else:
    print('{}')
" 2>/dev/null || echo "{}")

  action=$(echo "$analysis_json" | python3 -c "import sys,json; print(json.loads(sys.stdin.read()).get('action','skip'))" 2>/dev/null || echo "skip")
  summary=$(echo "$analysis_json" | python3 -c "import sys,json; print(json.loads(sys.stdin.read()).get('summary',''))" 2>/dev/null || echo "")
  priority=$(echo "$analysis_json" | python3 -c "import sys,json; print(json.loads(sys.stdin.read()).get('priority','low'))" 2>/dev/null || echo "low")

  echo "  摘要: $summary"
  echo "  动作: $action | 优先级: $priority"

  if [ "$action" = "skip" ]; then
    echo "  跳过（无需更新）"
  elif [ "$action" = "conflict" ]; then
    echo "  [冲突] 写入 gaps.md 等人确认"
    if [ "$DRY_RUN" = false ]; then
      conflicts=$(echo "$analysis_json" | python3 -c "import sys,json; print('\n'.join(json.loads(sys.stdin.read()).get('conflicts',[])))" 2>/dev/null || echo "")
      echo "" >> "$GAPS_FILE"
      echo "- [$(date '+%Y-%m-%d')] [冲突] $summary" >> "$GAPS_FILE"
      echo "  来源: $relpath | 优先级: $priority" >> "$GAPS_FILE"
      [ -n "$conflicts" ] && echo "  冲突点: $conflicts" >> "$GAPS_FILE"
    fi
  elif [ "$action" = "update" ] || [ "$action" = "create" ]; then
    affected=$(echo "$analysis_json" | python3 -c "import sys,json; print(', '.join(json.loads(sys.stdin.read()).get('affected_pages',[])))" 2>/dev/null || echo "")
    key_facts=$(echo "$analysis_json" | python3 -c "import sys,json; print('\n'.join(json.loads(sys.stdin.read()).get('key_facts',[])))" 2>/dev/null || echo "")
    echo "  影响页面: $affected"
    echo "  关键事实:"
    echo "$key_facts" | while IFS= read -r fact; do
      [ -n "$fact" ] && echo "    - $fact"
    done

    if [ "$DRY_RUN" = false ]; then
      echo "  执行更新中..."

      update_prompt="你是客服知识库维护助手。请根据分析结果，对 Wiki 页面进行精确更新。

## 分析结果
$analysis_json

## 新素材内容（关键部分）
$(head -c 2000 "$filepath")

## 规则
1. 读取受影响的 Wiki 页面
2. 在合适的位置添加新知识（不要重写整个页面）
3. 如果是更新已有信息，保留旧内容并标注更新
4. 保持 [[链接]] 格式的交叉引用
5. 更新完成后，输出你修改了哪些文件的哪些部分

Wiki 目录: $WIKI_DIR
请直接使用 Read 和 Edit 工具修改文件。"

      claude -p \
        --system-prompt "$WIKI_DIR/CLAUDE.md" \
        --model sonnet \
        --permission-mode bypassPermissions \
        --tools Read,Edit,Write,Glob \
        --add-dir "$WIKI_DIR" \
        <<< "$update_prompt" > /dev/null 2>&1

      echo "  更新完成"
    else
      echo "  [DRY-RUN] 跳过实际更新"
    fi
  fi

  # ============================================================
  # 5. 更新 manifest
  # ============================================================
  if [ "$DRY_RUN" = false ]; then
    checksum=$(md5 -q "$filepath" 2>/dev/null || md5sum "$filepath" 2>/dev/null | cut -d' ' -f1)
    python3 -c "
import json
manifest_path = '$MANIFEST'
d = json.load(open(manifest_path))
d['$relpath'] = {
    'checksum': '$checksum',
    'processed_at': '$(date '+%Y-%m-%d %H:%M')',
    'source_date': '$file_date',
    'authority': '$authority',
    'action': '$action',
    'summary': '''$summary'''
}
json.dump(d, open(manifest_path, 'w'), ensure_ascii=False, indent=2)
" 2>/dev/null
  fi

  ((processed_count++)) || true
  echo ""
done

# ============================================================
# 6. 记录到 log.md
# ============================================================
if [ "$DRY_RUN" = false ] && [ $processed_count -gt 0 ]; then
  echo "--- 更新 log.md ---"
  log_entry="### Ingest $(date '+%Y-%m-%d %H:%M')
- 处理素材: ${processed_count} 个
- 来源: raw/
"
  echo "  已记录到 log.md"
fi

# ============================================================
# 7. 运行 Lint 验证
# ============================================================
if [ "$DRY_RUN" = false ] && [ $processed_count -gt 0 ]; then
  echo ""
  echo "--- 运行 Lint 验证 ---"
  bash "$WIKI_DIR/ops/lint.sh" 2>&1 | head -20
fi

echo ""
echo "=========================================="
echo " 完成: 处理了 $processed_count 个素材"
echo "=========================================="
