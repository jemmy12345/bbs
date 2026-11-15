package com.ruoyi.system.mapper;

import com.ruoyi.system.domain.BbsPointRecord;
import org.apache.ibatis.annotations.Param;

import java.util.List;

/**
 * Points record mapper.
 */
public interface BbsPointRecordMapper
{
    int insertIgnore(BbsPointRecord record);

    /** 匿名积分按天累计写入（同一账号、类型、日期只保留一条流水） */
    int upsertDaily(BbsPointRecord record);

    List<BbsPointRecord> selectUserPointRecords(@Param("userId") String userId);
}
