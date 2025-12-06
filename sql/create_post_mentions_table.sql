-- ============================================================================
-- 心家 (HearHome) - 打卡提醒功能数据库初始化脚本
-- 说明：
-- 1) 创建 post_mentions 表及索引
-- 2) 确保 spaces 表存在 checkInIntervalSeconds 字段
-- 脚本设计为幂等，多次执行不会报错
-- ============================================================================

-- 1. 创建 post_mentions 表（包含索引）
CREATE TABLE IF NOT EXISTS post_mentions (
    id INT AUTO_INCREMENT PRIMARY KEY COMMENT '主键ID',
    postId INT NOT NULL COMMENT '动态ID，关联 space_posts',
    mentionedUserId INT NOT NULL COMMENT '被提醒用户ID',
    mentionerUserId INT NOT NULL COMMENT '发起提醒的用户ID',
    timeoutSeconds BIGINT NOT NULL COMMENT '超时时间（秒）',
    createdAt BIGINT NOT NULL COMMENT '创建时间（毫秒）',
    viewedAt BIGINT DEFAULT NULL COMMENT '响应时间（毫秒）',
    lastNotifiedAt BIGINT DEFAULT NULL COMMENT '最后一次提醒时间（毫秒）',
    status VARCHAR(20) NOT NULL DEFAULT 'pending' COMMENT 'pending/viewed/ignored/expired',
    INDEX idx_post_mentions_post (postId),
    INDEX idx_post_mentions_mentioned_user (mentionedUserId),
    INDEX idx_post_mentions_mentioner (mentionerUserId),
    INDEX idx_post_mentions_status (status),
    INDEX idx_post_mentions_user_status (mentionedUserId, status)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci COMMENT = '动态@提醒记录表';

-- 2. 确保 spaces 表存在 checkInIntervalSeconds 字段（使用存储过程做幂等检查）
DELIMITER / /

CREATE PROCEDURE IF NOT EXISTS add_checkin_interval_column()
BEGIN
    DECLARE column_exists INT DEFAULT 0;
    SELECT COUNT(*) INTO column_exists
    FROM INFORMATION_SCHEMA.COLUMNS 
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'spaces'
      AND COLUMN_NAME = 'checkInIntervalSeconds';

    IF column_exists = 0 THEN
        ALTER TABLE spaces ADD COLUMN checkInIntervalSeconds BIGINT NOT NULL DEFAULT 0 COMMENT '打卡间隔时间（秒），0表示未设置';
    END IF;
END //

DELIMITER;

CALL add_checkin_interval_column ();

DROP PROCEDURE IF EXISTS add_checkin_interval_column;

-- 3. （可选）为已存在的 post_mentions 表补充缺失索引（避免重复报错，使用条件添加）
DELIMITER / /

CREATE PROCEDURE IF NOT EXISTS add_post_mentions_indexes()
BEGIN
    IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'post_mentions' AND INDEX_NAME = 'idx_post_mentions_mentioner') THEN
        ALTER TABLE post_mentions ADD INDEX idx_post_mentions_mentioner (mentionerUserId);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'post_mentions' AND INDEX_NAME = 'idx_post_mentions_user_status') THEN
        ALTER TABLE post_mentions ADD INDEX idx_post_mentions_user_status (mentionedUserId, status);
    END IF;
END //

DELIMITER;

CALL add_post_mentions_indexes ();

DROP PROCEDURE IF EXISTS add_post_mentions_indexes;

-- 4. 示例查询（参考）
-- 获取用户待处理提醒：
--   SELECT * FROM post_mentions WHERE mentionedUserId = ? AND status = 'pending';
-- 获取空间内用户未读提醒数：
--   SELECT COUNT(*) FROM post_mentions pm JOIN space_posts sp ON pm.postId = sp.id
--   WHERE pm.mentionedUserId = ? AND sp.spaceId = ? AND pm.status = 'pending';