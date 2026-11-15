-- 删除“帖子分类”功能：bbs_category 表，以及 bbs_post.category_id 字段（含索引 idx_category_id）
-- 原因：发帖时分类被固定写入 1，其余分类下没有帖子，且分类帖子数记录不准确。
-- 注意：
--   1) 执行后不可恢复，请先备份。
--   2) 只能执行一次；字段或索引已不存在时会报 1091 错误并中止。
--   3) 请先更新并重启后端，再执行本脚本，或在停服窗口内执行。
USE bbsdb;

ALTER TABLE bbs_post
  DROP INDEX idx_category_id,
  DROP COLUMN category_id;

DROP TABLE IF EXISTS bbs_category;
