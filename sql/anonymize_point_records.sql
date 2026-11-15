-- 匿名积分改为“按天累计”后的存量数据整理，并修正 AI 风控通知里泄露的真实账号。
--
-- 1) 匿名积分流水（biz_type = post_anonymous / comment_anonymous）：
--    同一账号、同一动作、同一天的多条流水合并为一条，积分求和；
--    业务编号改为当天日期（yyyyMMdd），时间改为当天 0 点，备注加“（当日累计）”。
--    合并前后每个账号的匿名积分总和不变，sys_user.bbs_points 不受影响。
-- 2) 匿名帖对应的“AI风控待审核”通知：来源账号、昵称、头像改为匿名写法。
--
-- 注意：
--   1) 执行后不可恢复，请先备份。
--   2) 可重复执行：已合并的数据再次执行结果不变。
--   3) 请先更新并重启后端，再执行本脚本。
USE bbsdb;

START TRANSACTION;

-- ---------- 1. 合并匿名积分流水 ----------
DROP TEMPORARY TABLE IF EXISTS tmp_anon_points;
CREATE TEMPORARY TABLE tmp_anon_points AS
SELECT MIN(record_id)        AS keep_id,
       user_id,
       action_type,
       biz_type,
       DATE(create_time)     AS d,
       SUM(point_change)     AS total_points
FROM bbs_point_record
WHERE biz_type IN ('post_anonymous', 'comment_anonymous')
GROUP BY user_id, action_type, biz_type, DATE(create_time);

-- 先删掉每组里除保留行以外的流水
DELETE FROM bbs_point_record
WHERE biz_type IN ('post_anonymous', 'comment_anonymous')
  AND record_id NOT IN (SELECT keep_id FROM tmp_anon_points);

-- 再改写保留行（update_time 显式赋值，避免被 ON UPDATE 刷新为当前时间）
UPDATE bbs_point_record r
JOIN tmp_anon_points t ON r.record_id = t.keep_id
SET r.point_change = t.total_points,
    r.biz_id       = CAST(DATE_FORMAT(t.d, '%Y%m%d') AS UNSIGNED),
    r.create_time  = t.d,
    r.update_time  = t.d,
    r.remark       = CASE r.biz_type
                       WHEN 'post_anonymous' THEN '发布匿名帖子奖励积分（当日累计）'
                       ELSE '发布匿名评论奖励积分（当日累计）'
                     END;

DROP TEMPORARY TABLE tmp_anon_points;

-- ---------- 2. 修正匿名帖的 AI 风控通知 ----------
UPDATE bbs_notification n
JOIN bbs_post p ON n.target_type = '1' AND n.target_id = p.post_id AND p.is_anonymous = '1'
SET n.from_user_id   = p.user_id,
    n.from_nick_name = '匿名用户',
    n.from_avatar    = ''
WHERE n.title = 'AI风控待审核';

COMMIT;
