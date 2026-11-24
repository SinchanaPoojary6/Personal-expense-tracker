package com.app.report.service;

import com.app.report.dto.*;
import com.app.report.repository.ReportRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.cache.annotation.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.*;

@Service @RequiredArgsConstructor @Slf4j
public class ReportService {
    private final ReportRepository reportRepository;

    @Transactional(readOnly = true)
    @Cacheable(value = "report", key = "#userId + ':' + #year + ':' + #month")
    public MonthlyReportResponse getMonthlySummary(UUID userId, int month, int year) {
        Object[] totals = reportRepository.getTotals(userId, month, year);
        BigDecimal totalIncome  = totals[0] != null ? new BigDecimal(totals[0].toString()) : BigDecimal.ZERO;
        BigDecimal totalExpense = totals[1] != null ? new BigDecimal(totals[1].toString()) : BigDecimal.ZERO;

        List<CategorySummary> breakdown = reportRepository.getCategoryBreakdown(userId, month, year)
                .stream().map(row -> new CategorySummary(
                        (String) row[0],
                        new BigDecimal(row[1].toString()),
                        new BigDecimal(row[2].toString()),
                        ((Number) row[3]).longValue()))
                .toList();

        return new MonthlyReportResponse(userId, month, year, totalIncome, totalExpense,
                totalIncome.subtract(totalExpense), breakdown, Instant.now());
    }

    @Transactional(readOnly = true)
    @CachePut(value = "report", key = "#userId + ':' + #year + ':' + #month")
    public MonthlyReportResponse generateAndCache(UUID userId, int month, int year) {
        log.info("Regenerating report cache: userId={} {}/{}", userId, month, year);
        return getMonthlySummary(userId, month, year);
    }
}
