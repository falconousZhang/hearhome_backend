# 心家 (HearHome) - 打卡提醒功能后端更新说明

## 更新概述

本次更新为后端添加了打卡提醒功能的支持，包括：
1. **@提醒 (PostMention)** - 发布动态时可以@其他用户，设置超时时间提醒对方查看
2. **打卡间隔设置** - 空间管理员可以设置定期打卡间隔时间

## 数据库更新

### 1. 创建/更新 post_mentions 表（推荐直接执行脚本）

```bash
mysql -u appuser -p perfect < sql/create_post_mentions_table.sql
```

脚本内容要点（幂等，可重复执行）：
- 创建 `post_mentions` 表及索引：`postId`、`mentionedUserId`、`mentionerUserId`、`status`、`(mentionedUserId, status)`
- 为已存在表补齐缺失索引（条件添加，避免重复错误）
- 检查并添加 `spaces.checkInIntervalSeconds` 字段（存储过程做存在性判断）

如需手动执行，可参考脚本中的 `CREATE TABLE` 与存储过程片段。

## 新增 API 端点

### @提醒相关 (PostMention)

| 方法 | 路径 | 描述 |
|------|------|------|
| `POST` | `/mentions` | 创建提醒（批量@多人） |
| `GET` | `/mentions/user/{userId}` | 获取用户收到的所有提醒 |
| `GET` | `/mentions/user/{userId}/pending` | 获取用户的待处理提醒 |
| `GET` | `/mentions/post/{postId}` | 获取动态的所有提醒 |
| `POST` | `/mentions/{mentionId}/viewed` | 标记为已读（接受打卡） |
| `POST` | `/mentions/{mentionId}/ignored` | 标记为忽略（拒绝打卡） |
| `POST` | `/mentions/{mentionId}/expired` | 标记为超时 |
| `PUT` | `/mentions/{mentionId}/timeout` | 更新超时时间（作者修改） |
| `DELETE` | `/mentions/{mentionId}` | 删除提醒（作者删除） |
| `GET` | `/mentions/user/{userId}/space/{spaceId}/count` | 获取用户在指定空间的未读提醒数量 |
| `POST` | `/mentions/{mentionId}/notified` | 更新最后通知时间 |

### 空间打卡设置

| 方法 | 路径 | 描述 |
|------|------|------|
| `PUT` | `/space/{spaceId}/checkin-interval` | 更新空间的打卡间隔时间 |
| `GET` | `/space/{spaceId}/checkin-interval` | 获取空间的打卡间隔时间 |
| `GET` | `/space/{spaceId}` | 获取空间详情（包含打卡间隔） |

## API 请求/响应示例

### 1. 创建提醒

**请求:**
```http
POST /mentions
Content-Type: application/json

{
    "postId": 1,
    "mentionedUserIds": [2, 3],
    "mentionerUserId": 1,
    "timeoutSeconds": 3600
}
```

**响应:**
```json
[
    {
        "id": 1,
        "postId": 1,
        "mentionedUserId": 2,
        "mentionerUserId": 1,
        "timeoutSeconds": 3600,
        "createdAt": 1704067200000,
        "viewedAt": null,
        "lastNotifiedAt": null,
        "status": "pending"
    },
    {
        "id": 2,
        "postId": 1,
        "mentionedUserId": 3,
        "mentionerUserId": 1,
        "timeoutSeconds": 3600,
        "createdAt": 1704067200000,
        "viewedAt": null,
        "lastNotifiedAt": null,
        "status": "pending"
    }
]
```

### 2. 标记为已读

**请求:**
```http
POST /mentions/1/viewed
```

**响应:**
```json
{
    "success": true,
    "message": "提醒已标记为已读"
}
```

### 3. 更新超时时间

**请求:**
```http
PUT /mentions/1/timeout
Content-Type: application/json

{
    "timeoutSeconds": 7200
}
```

**响应:**
```json
{
    "id": 1,
    "postId": 1,
    "mentionedUserId": 2,
    "mentionerUserId": 1,
    "timeoutSeconds": 7200,
    "createdAt": 1704070800000,
    "viewedAt": null,
    "lastNotifiedAt": null,
    "status": "pending"
}
```

### 4. 更新打卡间隔

**请求:**
```http
PUT /space/1/checkin-interval
Content-Type: application/json

{
    "checkInIntervalSeconds": 86400
}
```

**响应:**
```json
{
    "success": true,
    "message": "打卡间隔已更新"
}
```

## 状态说明

### PostMention 状态 (status)

| 状态 | 说明 |
|------|------|
| `pending` | 待响应，用户尚未操作 |
| `viewed` | 已读，用户选择了"已读"表示接受打卡 |
| `ignored` | 忽略，用户选择了"忽略"表示拒绝打卡 |
| `expired` | 已超时，用户在规定时间内未响应 |

## 部署步骤

1. **更新代码**: 拉取最新的后端代码
2. **运行数据库脚本**: 执行 `sql/create_post_mentions_table.sql`
3. **重新编译**: `./gradlew build`
4. **重启服务**: 重启 Ktor 服务器

## 注意事项

1. 超时检测由客户端负责，后端只提供状态更新接口
2. `timeoutSeconds` 单位为秒，`createdAt`、`viewedAt`、`lastNotifiedAt` 单位为毫秒时间戳
3. 更新超时时间 (`PUT /mentions/{id}/timeout`) 会同时重置 `createdAt` 到当前时间，使倒计时重新开始
4. 打卡间隔 `checkInIntervalSeconds` 值为 0 表示未设置定期打卡
