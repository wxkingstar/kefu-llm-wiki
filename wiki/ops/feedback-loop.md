# Feedback Loop — 反馈闭环

> 第四环：从客诉数据和评测结果中发现知识缺口 → 回流到 Ingest。

## 工作流程

```
数据来源                     分析                         行动
─────────                   ─────                       ─────
客诉分类统计  ─┐
               ├──→  对比 Wiki 覆盖度  ──→  发现未覆盖分类  ──→  记录到 gaps.md
评测低分会话  ─┘      趋势变化分析     ──→  发现新问题模式  ──→  创建 Ingest 素材
```

## 数据接口

feedback-loop 需要从外部数据源获取客诉分类统计。通过 `hooks/feedback_data.sh` 提供：

```bash
# hooks/feedback_data.sh 应输出以下格式（TSV）：
# 分类\t数量
# 退款咨询\t150
# 物流查询\t120
# ...
```

## 用法

```bash
bash wiki/ops/feedback-loop.sh --days 7   # 分析最近7天
```

## 建议频率

每周运行一次，与 Lint 配合使用。
