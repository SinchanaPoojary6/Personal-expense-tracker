package com.app.report.dto;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.*;
public record MonthlyReportResponse(UUID userId, int month, int year,
        BigDecimal totalIncome, BigDecimal totalExpense, BigDecimal netSavings,
        List<CategorySummary> categoryBreakdown, Instant generatedAt) {}
