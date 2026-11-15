package com.ruoyi.system.service.impl;

import java.util.List;
import java.util.Map;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;

import com.ruoyi.common.utils.StringUtils;
import com.ruoyi.system.domain.BbsPointRecord;
import com.ruoyi.system.mapper.BbsPointRecordMapper;
import com.ruoyi.system.mapper.SysUserMapper;
import com.ruoyi.system.service.IBbsPointService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Forum points service implementation.
 */
@Service
public class BbsPointServiceImpl implements IBbsPointService
{
    private static final int POST_PUBLISH_POINTS = 5;

    private static final int COMMENT_PUBLISH_POINTS = 2;

    @Autowired
    private BbsPointRecordMapper bbsPointRecordMapper;

    @Autowired
    private SysUserMapper sysUserMapper;

    @Override
    @Transactional
    public void awardPostPublishPoints(String userId, Long postId)
    {
        awardPoints(userId, "POST_PUBLISH", "post", postId, POST_PUBLISH_POINTS, "发布帖子奖励积分");
    }

    @Override
    @Transactional
    public void awardCommentPublishPoints(String userId, Long commentId)
    {
        awardPoints(userId, "COMMENT_PUBLISH", "comment", commentId, COMMENT_PUBLISH_POINTS, "发布评论奖励积分");
    }

    @Override
    @Transactional
    public void awardAnonymousPostPublishPoints(String userId)
    {
        awardAnonymousDaily(userId, "POST_PUBLISH", "post_anonymous", POST_PUBLISH_POINTS, "发布匿名帖子奖励积分（当日累计）");
    }

    @Override
    @Transactional
    public void awardAnonymousCommentPublishPoints(String userId)
    {
        awardAnonymousDaily(userId, "COMMENT_PUBLISH", "comment_anonymous", COMMENT_PUBLISH_POINTS, "发布匿名评论奖励积分（当日累计）");
    }

    /**
     * 匿名内容的积分按天累计：同一账号、同一类型每天只保留一条流水，业务编号为当天日期（yyyyMMdd），
     * 时间只记到当天0点，因此流水既不对应具体内容，也无法按时间或次数反推出某一篇匿名内容。
     * 加分时不刷新用户表的更新时间，避免留下精确时间线索。
     */
    private void awardAnonymousDaily(String userId, String actionType, String bizType, Integer points, String remark)
    {
        if (StringUtils.isEmpty(userId) || points == null || points <= 0)
        {
            return;
        }
        BbsPointRecord record = new BbsPointRecord();
        record.setUserId(userId);
        record.setActionType(actionType);
        record.setBizType(bizType);
        record.setBizId(Long.valueOf(LocalDate.now().format(DateTimeFormatter.BASIC_ISO_DATE)));
        record.setPointChange(points);
        record.setRemark(remark);
        record.setDelFlag("0");
        record.setCreateBy(userId);
        record.setUpdateBy(userId);

        if (bbsPointRecordMapper.upsertDaily(record) > 0)
        {
            sysUserMapper.incrementBbsPointsSilently(userId, points);
        }
    }

    @Override
    public List<Map<String, Object>> getTopPointUsers(Integer limit)
    {
        if (limit == null || limit <= 0)
        {
            limit = 5;
        }
        return sysUserMapper.selectTopPointUsers(limit);
    }

    protected void awardPoints(String userId, String actionType, String bizType, Long bizId, Integer points, String remark)
    {
        if (StringUtils.isEmpty(userId) || bizId == null || points == null || points <= 0)
        {
            return;
        }

        BbsPointRecord record = new BbsPointRecord();
        record.setUserId(userId);
        record.setActionType(actionType);
        record.setBizType(bizType);
        record.setBizId(bizId);
        record.setPointChange(points);
        record.setRemark(remark);
        record.setDelFlag("0");
        record.setCreateBy(userId);
        record.setUpdateBy(userId);

        int inserted = bbsPointRecordMapper.insertIgnore(record);
        if (inserted > 0)
        {
            sysUserMapper.incrementBbsPoints(userId, points);
        }
    }
}
