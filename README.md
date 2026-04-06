# kefu-llm-wiki

基于 Karpathy [LLM Knowledge Bases](https://karpathy.ai/blog/llmkb.html) 模式构建的 AI 客服框架。

从真实客服对话中编译知识库，配合实时数据工具、安全规则、任务调度和效果评估，形成客服自动化闭环。**所有业务逻辑通过 hooks 接入，框架本身不绑定任何特定平台。**

> **这不是又一个 prompt 模板集合。** 这是一套经过 70,000+ 条真实客服对话验证的、以知识库为核心资产的运营体系。

## 为什么做这个

大多数 AI 客服方案是这样的：写一个长 prompt → 接上 API → 上线。然后你会发现：
- 知识散落在 prompt 里，改一个地方要担心影响别处
- 没有机制让 AI 从错误中学习，改进全靠人肉
- 无法量化 AI 到底比人工好还是差
- 安全边界模糊，不知道什么时候该转人工

本项目的思路不同：**把知识库当作核心资产来运营**，而不是把所有东西塞进 prompt。参照 Karpathy 提出的 LLM Knowledge Base 模式，建立 BUILD → SERVE → EVAL → LEARN 四个循环，让知识库自我维护、持续改进。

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

5 个层各司其职：

| 层 | 目录 | 职责 |
|----|------|------|
| **知识层** | `wiki/` | Markdown Wiki + 四环运维脚本，知识的编译、检查、摄入、反馈 |
| **工具层** | `cli/` | 查询和操作的统一入口，通过 hooks 对接你的数据源 |
| **安全层** | `guard/` | 隐私脱敏、金额阈值、转人工触发、承诺管控，可通过 YAML 配置 |
| **任务层** | `todo/` | 无法立即解决的问题 → 创建任务 → 自动分配/催促/升级 |
| **评估层** | `compare/` | 影子测试（AI vs 人工对比）、批量评测、持续自动评分 |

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

| 环 | 做什么 | 脚本 |
|----|--------|------|
| **BUILD** | 新素材 → LLM 分析冲突与权威等级 → 更新 Wiki | `wiki/ops/ingest.sh` |
| **BUILD** | 链接完整性、知识缺口、信息一致性检查 | `wiki/ops/lint.sh` |
| **SERVE** | LLM 查知识库 + 查实时数据 → 回答用户 | `agent/system-prompt.md` + `cli/kefu` |
| **EVAL** | Web UI 影子测试 + 批量评测 + 持续自动评分 | `compare/app.py` / `monitor.py` |
| **LEARN** | 客诉分类趋势 → 发现知识缺口 → 回流到 BUILD | `wiki/ops/feedback-loop.sh` |

## 前置要求

- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code) （用于 LLM 调用）
- Python 3.9+
- Bash

## 快速开始

### 1. 克隆项目

```bash
git clone https://github.com/wxkingstar/kefu-llm-wiki.git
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

知识页面的写法可以参考 `wiki/examples/` 中的示例。

### 3. 实现 Hooks

将示例 hook 复制到 `hooks/` 目录并修改为连接你的数据源：

```bash
cp hooks/examples/order_query.sh hooks/order_query.sh
chmod +x hooks/order_query.sh
# 编辑实现，连接你的数据库或 API
```

Hook 可以用任意语言实现（bash/python/node），只要是可执行脚本、遵循约定的输入输出格式即可。

**最小可用集合：** 只需实现 `order_query.sh` 就可以开始 SERVE 环节。其他 hooks 按需实现。

### 4. 配置安全规则

编辑 `guard/config.yaml`，调整金额阈值、转人工关键词等：

```yaml
amount_thresholds:
  low_max: 500      # ≤ 此金额 Agent 可直接执行
  mid_max: 1000     # ≤ 此金额 Agent 执行 + 标记复核
                    # > 此金额 强制转人工
```

### 5. 填充系统提示

编辑 `agent/system-prompt.md`，将 `{{变量}}` 替换为你的业务内容。

### 6. 运行

```bash
# BUILD: 录入新知识
cp 新政策.txt wiki/raw/官方通知/2026-04-10-新政策.txt
bash wiki/ops/ingest.sh

# SERVE: AI 回答用户消息
claude -p \
  --system-prompt agent/system-prompt.md \
  --model sonnet \
  --tools Read,Bash,Glob \
  --add-dir wiki \
  --add-dir cli \
  <<< "我的订单什么时候发货？"

# EVAL: 启动影子测试 Web UI
cd compare && pip install -r requirements.txt && python3 app.py
# → http://localhost:50800

# EVAL: 持续自动监控
python3 compare/monitor.py --since 60 --limit 10
python3 compare/monitor.py --summary

# LEARN: 反馈闭环
bash wiki/ops/feedback-loop.sh --days 7
bash wiki/ops/lint.sh
```

## 目录结构

```
kefu-llm-wiki/
├── wiki/                   知识层
│   ├── CLAUDE.md           LLM 工作规则（Schema）
│   ├── examples/           示例知识域（在线书店，可删除）
│   ├── ops/                四环操作脚本
│   │   ├── ingest.sh       素材摄入（LLM 分析 + 冲突解决 + 更新 Wiki）
│   │   ├── lint.sh         健康检查（链接/缺口/一致性）
│   │   └── feedback-loop.sh 反馈闭环（分类趋势 → 知识缺口）
│   ├── raw/                原始素材投放区（按权威等级分子目录）
│   ├── gaps.md             知识缺口追踪
│   ├── tone.md             语气风格指南
│   └── index.md            全局目录
│
├── cli/                    工具层
│   └── kefu                CLI 主程序（查询/操作，通过 hooks 获取数据）
│
├── guard/                  安全层
│   ├── rules.md            安全规则文档（隐私/金额/转人工/承诺）
│   └── config.yaml         可配置的阈值和关键词
│
├── agent/                  Agent 层
│   └── system-prompt.md    系统提示词模板（{{变量}} 占位）
│
├── todo/                   任务层
│   ├── todo.py             任务管理 CLI（创建/查询/完结）
│   ├── dispatcher.py       调度守护进程（自动分配/催促/升级）
│   └── config.yaml         SLA 时限、催促间隔、升级规则
│
├── compare/                评估层
│   ├── app.py              Flask Web（影子测试 + 批量评测）
│   ├── monitor.py          持续自动评分（AI vs 人工）
│   └── templates/          Web UI
│
└── hooks/                  业务适配层（你来实现）
    ├── README.md           Hook 接口文档
    └── examples/           7 个示例 hook
```

## Hooks 接口

所有外部依赖通过 `hooks/` 目录下的可执行脚本接入，框架不绑定任何特定平台或数据库。

### 数据 Hooks（对接你的业务系统）

| Hook | 用途 | 输出格式 | 四环 |
|------|------|---------|------|
| `order_query.sh` | 订单查询 | key=value | SERVE |
| `order_action.sh` | 订单操作（取消/退款/改地址） | 操作结果 | SERVE |
| `product_query.sh` | 商品查询 | key=value | SERVE |
| `shipping_query.sh` | 物流轨迹查询 | key=value + 轨迹 | SERVE |
| `session_source.sh` | 获取历史客服会话 | JSON 数组 | EVAL |
| `feedback_data.sh` | 客诉分类统计 | TSV | LEARN |

### 通知 Hooks（对接你的通讯工具）

| Hook | 用途 | 支持 |
|------|------|------|
| `notify_handler.sh` | 通知内部对接人 | 企微/Slack/飞书/钉钉/Email/任意 Webhook |
| `notify_customer.sh` | 通知用户 | 同上 |

### 配置 Hooks（自定义规则）

| Hook | 用途 |
|------|------|
| `ingest_authority.sh` | 素材目录 → 权威等级（高/中/低） |
| `lint_checks.sh` | 自定义知识一致性检查 |

详见 [hooks/README.md](hooks/README.md) 和 `hooks/examples/` 中的示例实现。

## 运维节奏

| 频率 | 动作 | 命令 |
|------|------|------|
| 持续 | 任务调度（后台） | `python3 todo/dispatcher.py &` |
| 每天 | 查看监控汇总 | `python3 compare/monitor.py --summary` |
| 每周 | Wiki 健康检查 | `bash wiki/ops/lint.sh` |
| 每周 | 趋势分析 | `bash wiki/ops/feedback-loop.sh --days 7` |
| 每月 | 批量评测出报告 | 访问 `http://localhost:50800/batch` |
| 按需 | 新知识录入 | 放 `wiki/raw/` → `bash wiki/ops/ingest.sh` |
| 按需 | 冲突解决 | 查 `wiki/gaps.md` → 确认 → 丢权威素材 |

## 核心设计理念

### 1. 知识库是核心资产

不是把所有知识塞进 prompt，而是编译成结构化的 Markdown Wiki。每个知识域有入口页（`_overview.md`），页面间通过 `[[链接]]` 交叉引用。LLM 在回答时按需检索，而不是一次性加载全部知识。

### 2. 四环自我维护

知识库不是一次性搭建完就不管了。四个循环让它持续改进：
- **Ingest** 消化新素材，带权威等级的冲突解决
- **Lint** 检查健康状态，发现断裂链接和信息矛盾
- **Feedback Loop** 从实际对话中发现知识缺口
- **Eval** 量化 AI 表现，用数据驱动改进

### 3. Hook 驱动，零绑定

框架不关心你用什么数据库、什么客服平台、什么通讯工具。实现几个 shell 脚本就能对接。今天用七鱼，明天换 Zendesk，只需要改 hook，框架代码一行不动。

### 4. 安全是内置的，不是附加的

隐私脱敏、金额阈值、频率限制、转人工规则、承诺管控——这些不是可选的 feature，而是框架的一部分。通过 `guard/config.yaml` 配置，不需要写代码。

### 5. 可量化

影子测试让你对比 AI 和人工的回答质量。批量评测出具多维度评分报告。持续监控追踪趋势。不是"感觉 AI 不错"，而是"AI 胜率 79%，准确性 7.2 分，弱势场景是尺码查询"。

## 技术栈

- **LLM**: [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code)（推荐 Sonnet 服务 / Haiku 评分），可替换
- **CLI**: Bash
- **Web**: Flask + vanilla JS
- **任务调度**: Python + YAML 配置
- **知识库**: Markdown Wiki（Karpathy LLM-KB 模式）
- **存储**: JSON 文件（可替换为数据库）

## 适用场景

- 电商客服（订单/物流/退换货）
- SaaS 产品支持（工单/功能咨询/故障排查）
- 金融客服（账户/交易/理财咨询）
- 任何需要知识库 + 数据查询 + 安全规则的客服场景

## 灵感来源

- [Karpathy: LLM Knowledge Bases](https://karpathy.ai/blog/llmkb.html) — 核心架构理念
- 基于 70,000+ 条真实客服对话的生产实践验证（AI 胜率 79%，综合评分 7.0/10）

## Contributing

欢迎贡献！特别是：

- 更多 hook 示例（对接不同的客服平台、数据库、通讯工具）
- 其他行业的知识库模板
- 评估维度和评分方法的改进
- 文档翻译

请提 Issue 或 PR。

## License

[MIT](LICENSE)
