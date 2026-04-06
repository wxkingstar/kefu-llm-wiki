# kefu-llm-wiki

基于 Karpathy [LLM Knowledge Bases](https://karpathy.ai/blog/llmkb.html) 模式构建的 AI 客服框架。

从真实客服对话中编译知识库，配合实时数据工具、安全规则、任务调度和效果评估，形成客服自动化闭环。**所有业务逻辑通过 hooks 接入，框架本身不绑定任何特定平台。**

## 架构

```
┌──────────────────────────────────────────────────────────────┐
│                      客服 LLM Agent                          │
│                                                              │
│  ┌─────────────┐  ┌─────────────┐  ┌──────────────────────┐ │
│  │  wiki/       │  │  cli/       │  │  todo/               │ │
│  │  知识层      │  │  工具层      │  │  任务层              │ │
│  │             │  │             │  │                      │ │
│  │ Markdown    │  │ 查询/操作    │  │ 创建/分配/催促/关闭   │ │
│  │ Wiki + 四环  │  │ Hook 驱动   │  │ LLM 驱动调度         │ │
│  └─────────────┘  └─────────────┘  └──────────────────────┘ │
│                                                              │
│  ┌──────────────────────┐  ┌───────────────────────────────┐ │
│  │  guard/               │  │  compare/                     │ │
│  │  安全层               │  │  评估层                       │ │
│  │  隐私保护/金额阈值    │  │  影子测试/批量评测/持续监控    │ │
│  │  转人工规则/承诺管控   │  │  AI vs 人工对比               │ │
│  └──────────────────────┘  └───────────────────────────────┘ │
│                                                              │
│                   ┌──────────────┐                           │
│                   │  agent/       │                           │
│                   │  系统提示模板  │                           │
│                   └──────────────┘                           │
│                                                              │
│  ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─  │
│                   ┌──────────────┐                           │
│                   │  hooks/       │ ← 你的业务适配层          │
│                   │  数据/通知/   │                           │
│                   └──────────────┘                           │
└──────────────────────────────────────────────────────────────┘
```

## Karpathy 四环

```
┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐
│ 1. BUILD  │───→│ 2. SERVE │───→│ 3. EVAL  │───→│ 4. LEARN │──┐
│  构建知识  │    │  服务用户 │    │  评估效果 │    │  学习改进 │  │
│           │    │           │    │           │    │           │  │
│ Ingest    │    │ Agent     │    │ Compare   │    │ Feedback  │  │
│ Lint      │    │ CLI       │    │ Monitor   │    │ Loop      │  │
└──────────┘    └──────────┘    └──────────┘    └──────────┘  │
     ▲                                                         │
     └─────────────────────────────────────────────────────────┘
```

| 环 | 脚本 | 功能 |
|----|------|------|
| BUILD | `wiki/ops/ingest.sh` | 新素材 → LLM 分析 → 更新 Wiki |
| BUILD | `wiki/ops/lint.sh` | 链接完整性、知识缺口、一致性检查 |
| SERVE | `agent/system-prompt.md` + `cli/kefu` | LLM 查知识库 + 查数据 → 回答 |
| EVAL | `compare/app.py` | Web UI 影子测试 + 批量评测 |
| EVAL | `compare/monitor.py` | 持续自动评分 |
| LEARN | `wiki/ops/feedback-loop.sh` | 分类趋势 → 发现知识缺口 → 回流 Ingest |

## 目录结构

```
kefu-llm-wiki/
├── wiki/                   知识层
│   ├── CLAUDE.md           LLM 工作规则（Schema）
│   ├── examples/           示例知识域（在线书店）
│   ├── ops/                四环操作脚本
│   │   ├── ingest.sh       素材摄入
│   │   ├── lint.sh         健康检查
│   │   └── feedback-loop.sh 反馈闭环
│   ├── raw/                原始素材投放区
│   ├── gaps.md             知识缺口追踪
│   ├── tone.md             语气风格指南
│   └── index.md            全局目录
│
├── cli/                    工具层
│   └── kefu                CLI 主程序（通过 hooks 获取数据）
│
├── guard/                  安全层
│   ├── rules.md            安全规则文档
│   └── config.yaml         阈值/关键词配置
│
├── agent/                  Agent 层
│   └── system-prompt.md    系统提示词模板
│
├── todo/                   任务层
│   ├── todo.py             任务管理 CLI
│   ├── dispatcher.py       LLM 驱动调度守护进程
│   └── config.yaml         SLA/催促/升级配置
│
├── compare/                评估层
│   ├── app.py              Flask Web 应用（影子测试 + 批量评测）
│   ├── monitor.py          持续自动评分
│   └── templates/          Web UI 模板
│
├── hooks/                  业务适配层（你来实现）
│   ├── README.md           接口文档
│   └── examples/           示例 hook 实现
│       ├── order_query.sh
│       ├── product_query.sh
│       ├── shipping_query.sh
│       ├── notify_handler.sh
│       ├── ingest_authority.sh
│       ├── feedback_data.sh
│       └── session_source.sh
│
├── README.md
└── LICENSE
```

## 快速开始

### 1. 克隆项目

```bash
git clone https://github.com/yourname/kefu-llm-wiki.git
cd kefu-llm-wiki
```

### 2. 创建你的知识库

删除示例目录，创建你的知识域：

```bash
rm -rf wiki/examples/

# 创建你的知识域（以电商为例）
mkdir -p wiki/{订单管理,退换货,物流配送,商品咨询}

# 每个目录需要一个 _overview.md 入口
cat > wiki/订单管理/_overview.md << 'EOF'
# 订单管理

覆盖场景：查询订单、取消订单、修改订单、退款。

## 页面

- [[取消与退款]] — 取消和退款的条件与流程
- [[修改订单]] — 修改地址、修改信息
EOF
```

### 3. 实现 Hooks

将示例 hook 复制出来并修改为连接你的数据源：

```bash
# 复制示例
cp hooks/examples/order_query.sh hooks/order_query.sh
cp hooks/examples/session_source.sh hooks/session_source.sh
chmod +x hooks/*.sh

# 编辑实现，连接你的数据库/API
# vim hooks/order_query.sh
```

**最小可用集合：** 只需实现 `order_query.sh` 就可以开始 SERVE 环节。其他 hooks 按需实现。

### 4. 配置安全规则

编辑 `guard/config.yaml`，调整金额阈值、关键词等：

```yaml
amount_thresholds:
  low_max: 500
  mid_max: 1000
```

### 5. 填充系统提示

编辑 `agent/system-prompt.md`，将 `{{变量}}` 替换为你的业务内容。

### 6. 运行

```bash
# BUILD: 摄入知识
cp 新政策.txt wiki/raw/官方通知/2026-04-10-新政策.txt
bash wiki/ops/ingest.sh

# SERVE: AI 回答用户
claude -p \
  --system-prompt agent/system-prompt.md \
  --model sonnet \
  --tools Read,Bash,Glob \
  --add-dir wiki \
  --add-dir cli \
  <<< "用户消息"

# EVAL: 启动评测 Web
cd compare && pip install -r requirements.txt && python3 app.py
# → http://localhost:50800

# EVAL: 持续监控
python3 compare/monitor.py --since 60 --limit 10

# LEARN: 反馈闭环
bash wiki/ops/feedback-loop.sh --days 7
bash wiki/ops/lint.sh
```

## Hooks 接口

所有外部依赖通过 `hooks/` 目录下的可执行脚本接入。支持 bash/python/node 任意语言。

| Hook | 用途 | 何时需要 |
|------|------|---------|
| `order_query.sh` | 订单查询 | SERVE |
| `order_action.sh` | 订单操作（取消/退款） | SERVE |
| `product_query.sh` | 商品查询 | SERVE |
| `shipping_query.sh` | 物流查询 | SERVE |
| `ticket_action.sh` | 工单/任务创建 | SERVE |
| `notify_handler.sh` | 通知内部对接人 | 任务调度 |
| `notify_customer.sh` | 通知用户 | 任务调度 |
| `session_source.sh` | 获取历史会话 | EVAL |
| `feedback_data.sh` | 客诉分类统计 | LEARN |
| `ingest_authority.sh` | 素材权威等级 | BUILD |
| `lint_checks.sh` | 自定义一致性检查 | BUILD |

详见 [hooks/README.md](hooks/README.md)。

## 运维节奏

| 频率 | 动作 | 命令 |
|------|------|------|
| 持续 | 任务调度 | `python3 todo/dispatcher.py &` |
| 每天 | 查看监控汇总 | `python3 compare/monitor.py --summary` |
| 每周 | Wiki 健康检查 | `bash wiki/ops/lint.sh` |
| 每周 | 趋势分析 | `bash wiki/ops/feedback-loop.sh --days 7` |
| 每月 | 批量评测 | `http://localhost:50800/batch` |
| 按需 | 新知识录入 | 放 `wiki/raw/` → `bash wiki/ops/ingest.sh` |

## 技术栈

- **LLM**: Claude（推荐 Sonnet 服务 / Haiku 评分），可替换为其他模型
- **CLI**: Bash
- **Web**: Flask + vanilla JS
- **任务调度**: Python
- **知识库**: Markdown Wiki（Karpathy LLM-KB 模式）

## 设计理念

1. **知识库是核心资产** — 不是 prompt 模板，而是从真实对话编译的结构化知识
2. **四环自我维护** — BUILD/SERVE/EVAL/LEARN 形成闭环，知识库持续改进
3. **Hook 驱动** — 框架不绑定任何平台，通过 hooks 适配你的业务系统
4. **安全优先** — 隐私脱敏、金额阈值、转人工规则、承诺管控
5. **可量化** — 影子测试 + 自动评分，用数据驱动改进

## 灵感

- [Karpathy: LLM Knowledge Bases](https://karpathy.ai/blog/llmkb.html)
- 基于 71,000+ 条真实客服对话的实践验证

## License

MIT
