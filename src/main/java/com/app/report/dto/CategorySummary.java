package com.app.report.dto;
import java.math.BigDecimal;
public record CategorySummary(String category, BigDecimal totalExpense,
        BigDecimal totalIncome, long transactionCount) {}
