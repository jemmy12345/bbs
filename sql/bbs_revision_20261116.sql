-- ----------------------------
-- 11-13 之后的数据库修订脚本（2026-11-16）
-- 用途：把 11-13 版本的 bbsdb（66 张表）对齐到清理后的结构（sql/bbsdb.sql，31 张表）
-- 依据：逐表对比 sql/bbsdb_backup_copy.sql（11-13 版）与 sql/bbsdb.sql 的建表语句
--
-- 注意：
--   1) 执行后不可恢复，请先备份（命令见文末）。
--   2) 可重复执行：表、字段、索引、数据已不存在时直接跳过，不会报错。
--   3) 请先更新并重启后端，再执行本脚本。
--   4) 第四部分只改配置数据（菜单、字典、参数），不涉及帖子、评论等业务数据；
--      不需要的话可以整段跳过。
--   5) 匿名积分合并仍用 sql/anonymize_point_records.sql，本脚本不包含。
-- ----------------------------
USE bbsdb;

SET FOREIGN_KEY_CHECKS = 0;

DROP PROCEDURE IF EXISTS tmp_drop_column;
DROP PROCEDURE IF EXISTS tmp_drop_index;

DELIMITER $$

-- 字段存在才删除
CREATE PROCEDURE tmp_drop_column(IN p_table VARCHAR(64), IN p_column VARCHAR(64))
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.columns
             WHERE table_schema = DATABASE() AND table_name = p_table AND column_name = p_column) THEN
    SET @ddl = CONCAT('ALTER TABLE `', p_table, '` DROP COLUMN `', p_column, '`');
    PREPARE stmt FROM @ddl;
    EXECUTE stmt;
    DEALLOCATE PREPARE stmt;
  END IF;
END$$

-- 索引存在才删除
CREATE PROCEDURE tmp_drop_index(IN p_table VARCHAR(64), IN p_index VARCHAR(64))
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.statistics
             WHERE table_schema = DATABASE() AND table_name = p_table AND index_name = p_index) THEN
    SET @ddl = CONCAT('ALTER TABLE `', p_table, '` DROP INDEX `', p_index, '`');
    PREPARE stmt FROM @ddl;
    EXECUTE stmt;
    DEALLOCATE PREPARE stmt;
  END IF;
END$$

DELIMITER ;

-- ============================================================
-- 一、删除字段 / 索引
-- ============================================================

-- 帖子：分类、摘要、精华（category_id 不删会导致发帖报 Field 'category_id' doesn't have a default value）
CALL tmp_drop_index('bbs_post', 'idx_category_id');
CALL tmp_drop_column('bbs_post', 'category_id');
CALL tmp_drop_column('bbs_post', 'summary');
CALL tmp_drop_column('bbs_post', 'is_essence');
-- 注意：bbs_post.audit_reason 是保留字段，不要删

-- 创意提案：立项时间
CALL tmp_drop_column('bbs_idea_proposal', 'project_time');

-- 问答：回答的父回答、点赞数
CALL tmp_drop_column('bbs_qa_answer', 'parent_answer_id');
CALL tmp_drop_column('bbs_qa_answer', 'like_count');

-- 问答：可见范围、审核
CALL tmp_drop_index('bbs_qa_question', 'idx_audit_status');
CALL tmp_drop_column('bbs_qa_question', 'visibility_scope');
CALL tmp_drop_column('bbs_qa_question', 'visibility_extra');
CALL tmp_drop_column('bbs_qa_question', 'audit_status');
CALL tmp_drop_column('bbs_qa_question', 'audit_reason');

-- 角色：数据范围、菜单/部门树联动
CALL tmp_drop_column('sys_role', 'data_scope');
CALL tmp_drop_column('sys_role', 'menu_check_strictly');
CALL tmp_drop_column('sys_role', 'dept_check_strictly');

-- 用户：用户类型
CALL tmp_drop_column('sys_user', 'user_type');

DROP PROCEDURE IF EXISTS tmp_drop_column;
DROP PROCEDURE IF EXISTS tmp_drop_index;

-- ============================================================
-- 二、删除与论文范围无关的表（共 35 张）
-- ============================================================

-- 帖子分类
DROP TABLE IF EXISTS bbs_category;

-- 在线征集：投票、话题活动、需求单、征集
DROP TABLE IF EXISTS bbs_collect_activity;
DROP TABLE IF EXISTS bbs_collect_demand_ticket;
DROP TABLE IF EXISTS bbs_collect_participation;
DROP TABLE IF EXISTS bbs_collect_survey_question;
DROP TABLE IF EXISTS bbs_collect_survey_response;
DROP TABLE IF EXISTS bbs_collect_topic_content;
DROP TABLE IF EXISTS bbs_demand_form;
DROP TABLE IF EXISTS bbs_demand_submission;
DROP TABLE IF EXISTS bbs_topic_activity;
DROP TABLE IF EXISTS bbs_topic_activity_join;
DROP TABLE IF EXISTS bbs_vote;
DROP TABLE IF EXISTS bbs_vote_option;
DROP TABLE IF EXISTS bbs_vote_record;

-- 点踩、用户关注、标签关注、帖子跟进记录
DROP TABLE IF EXISTS bbs_dislike;
DROP TABLE IF EXISTS bbs_follow;
DROP TABLE IF EXISTS bbs_tag_follow;
DROP TABLE IF EXISTS bbs_post_followup_record;

-- 若依定时任务（quartz）
DROP TABLE IF EXISTS qrtz_blob_triggers;
DROP TABLE IF EXISTS qrtz_calendars;
DROP TABLE IF EXISTS qrtz_cron_triggers;
DROP TABLE IF EXISTS qrtz_fired_triggers;
DROP TABLE IF EXISTS qrtz_job_details;
DROP TABLE IF EXISTS qrtz_locks;
DROP TABLE IF EXISTS qrtz_paused_trigger_grps;
DROP TABLE IF EXISTS qrtz_scheduler_state;
DROP TABLE IF EXISTS qrtz_simple_triggers;
DROP TABLE IF EXISTS qrtz_simprop_triggers;
DROP TABLE IF EXISTS qrtz_triggers;
DROP TABLE IF EXISTS sys_job;
DROP TABLE IF EXISTS sys_job_log;

-- 岗位、角色菜单/部门关联
DROP TABLE IF EXISTS sys_post;
DROP TABLE IF EXISTS sys_user_post;
DROP TABLE IF EXISTS sys_role_dept;
DROP TABLE IF EXISTS sys_role_menu;

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- 三、可选：清理配置数据（可整段跳过）
-- ============================================================

-- 定时任务字典（sys_job_status、sys_job_group）
DELETE FROM sys_dict_data WHERE dict_code IN (8, 9, 10, 11);
DELETE FROM sys_dict_type WHERE dict_id IN (4, 5);

-- 注册开关参数（注册功能已删除）
DELETE FROM sys_config WHERE config_id = 5;

-- 已删除功能对应的菜单：
--   2 系统监控、3 系统工具、4 官网、104 岗位管理、
--   109~117 在线用户/定时任务/数据监控/服务监控/缓存监控/缓存列表/表单构建/代码生成/系统接口、
--   1020~1024 岗位按钮、1046~1060 在线用户/定时任务/缓存等按钮
DELETE FROM sys_menu WHERE menu_id IN (2, 3, 4, 104,
                                       109, 110, 111, 112, 113, 114, 115, 116, 117,
                                       1020, 1021, 1022, 1023, 1024,
                                       1046, 1047, 1048, 1049, 1050, 1051, 1052, 1053, 1054, 1055,
                                       1056, 1057, 1058, 1059, 1060);

-- ============================================================
-- 四、校验（期望值见注释）
-- ============================================================

-- 剩余表数量：31
SELECT COUNT(*) AS table_count
FROM information_schema.tables
WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE';

-- 仍然存在的待删字段：0 行（bbs_post.audit_reason 不在检查范围内）
SELECT table_name, column_name
FROM information_schema.columns
WHERE table_schema = DATABASE()
  AND ((table_name = 'bbs_post' AND column_name IN ('category_id', 'summary', 'is_essence'))
    OR (table_name = 'bbs_idea_proposal' AND column_name = 'project_time')
    OR (table_name = 'bbs_qa_answer' AND column_name IN ('parent_answer_id', 'like_count'))
    OR (table_name = 'bbs_qa_question' AND column_name IN ('visibility_scope', 'visibility_extra', 'audit_status', 'audit_reason'))
    OR (table_name = 'sys_role' AND column_name IN ('data_scope', 'menu_check_strictly', 'dept_check_strictly'))
    OR (table_name = 'sys_user' AND column_name = 'user_type'));

-- 业务数据应保持不变，执行前后对比
SELECT (SELECT COUNT(*) FROM bbs_post)      AS posts,
       (SELECT COUNT(*) FROM bbs_comment)   AS comments,
       (SELECT COUNT(*) FROM bbs_like)      AS likes,
       (SELECT COUNT(*) FROM bbs_collect)   AS collects,
       (SELECT COUNT(*) FROM bbs_notification) AS notifications;

-- ----------------------------
-- 执行命令（在 smart-bbs 目录下）：
--   先备份：
--     docker exec smart-bbs-mysql-1 sh -c 'mysqldump -uroot -p"$MYSQL_ROOT_PASSWORD" --single-transaction bbsdb' > ~/Documents/bbsdb_before_revision_20261116.sql
--   再执行：
--     docker exec -i smart-bbs-mysql-1 sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD"' < sql/bbs_revision_20261116.sql
-- ----------------------------
