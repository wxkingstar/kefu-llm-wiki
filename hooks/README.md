# Hooks — 业务适配接口

本目录存放业务适配脚本。每个 hook 是一个可执行脚本（bash/python/node 均可），实现标准化接口。

## CLI 数据 Hooks

CLI 工具通过以下 hook 获取数据和执行操作：

| Hook 文件 | 用途 | 调用方式 |
|-----------|------|---------|
| `order_query.sh` | 订单查询 | `order_query.sh info <订单号>` / `order_query.sh list <用户ID>` |
| `order_action.sh` | 订单操作 | `order_action.sh cancel <订单号> <原因>` / `order_action.sh refund ...` |
| `product_query.sh` | 商品查询 | `product_query.sh info <商品ID>` / `product_query.sh search <关键词>` |
| `shipping_query.sh` | 物流查询 | `shipping_query.sh track <订单号>` |
| `ticket_action.sh` | 工单操作 | `ticket_action.sh create <分类> <摘要> [--user-id ID]` |

## Wiki 操作 Hooks

| Hook 文件 | 用途 | 调用方式 |
|-----------|------|---------|
| `ingest_authority.sh` | 素材权威等级 | `ingest_authority.sh <目录名>` → 输出"高/中/低" |
| `lint_checks.sh` | 自定义一致性检查 | `lint_checks.sh <wiki目录>` |
| `feedback_data.sh` | 客诉分类统计 | `feedback_data.sh --days N --type categories\|trends` |

## 任务调度 Hooks

| Hook 文件 | 用途 | 调用方式 |
|-----------|------|---------|
| `notify_handler.sh` | 通知内部对接人 | `notify_handler.sh <handler> <message>` |
| `notify_customer.sh` | 通知用户 | `notify_customer.sh <user_id> <message>` |
| `session_source.sh` | 获取客服会话 | `session_source.sh --since N --limit M` |

## 输出格式约定

- 查询类 hook 输出 **key=value** 格式（每行一个字段），方便 LLM 解析
- 列表类 hook 输出 **TSV** 格式（Tab 分隔）
- 操作类 hook 输出操作结果的简短描述
- 出错时 exit code 非零，stderr 输出错误信息

## 快速开始

1. 复制 `examples/` 下的模板到本目录
2. 修改为连接你的数据源
3. `chmod +x` 使其可执行

```bash
cp hooks/examples/order_query.sh hooks/order_query.sh
# 编辑实现
chmod +x hooks/order_query.sh
```
