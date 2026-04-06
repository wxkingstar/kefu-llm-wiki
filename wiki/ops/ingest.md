# Ingest — 素材摄入规范

> 第二环：新素材投入 raw/ → LLM 编译 → 更新 Wiki 页面。

## 素材投放

### 文件命名
`YYYY-MM-DD-描述.txt`（日期用于冲突时判断新旧）

### 投放目录与权威等级

在 `raw/` 下创建子目录，按权威等级分类。每个子目录在 `hooks/ingest_authority.sh` 中配置权威等级。

| 权威等级 | 冲突处理 | 适用场景 |
|---------|---------|---------|
| 高 | 自动覆盖旧内容 | 官方通知、政策法规 |
| 中 | 同日期则覆盖，否则标记冲突 | 品牌资料、技术变更 |
| 低 | 标记冲突，不自动覆盖 | 用户反馈、对话记录 |

### 冲突解决规则

1. 高权威素材 vs 旧内容 → 新的覆盖旧的
2. 低权威素材 vs 旧内容 → 标记冲突写入 `gaps.md`，等人确认
3. 同等权威 → 按日期判断，新的覆盖旧的
4. 无法判断 → 标记冲突

### 冲突解决实操

1. `gaps.md` 中出现 `[冲突]` 标记
2. 找业务方确认正确答案
3. 写一个确认文件丢进高权威目录（自动覆盖），或直接改 Wiki
4. `gaps.md` 中冲突条目移到「已填充」

### 状态追踪

`raw/.manifest.json` 记录每个文件的 checksum，已处理的文件不会重复 ingest。

## 用法

```bash
bash wiki/ops/ingest.sh              # 处理所有新素材
bash wiki/ops/ingest.sh --dry-run    # 只分析不修改
bash wiki/ops/ingest.sh --file raw/xxx.txt  # 处理指定文件
bash wiki/ops/ingest.sh --status     # 查看处理状态
```
