package com.app.report.controller;

import com.app.report.dto.MonthlyReportResponse;
import com.app.report.service.ReportService;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import java.util.UUID;

@RestController @RequestMapping("/api/reports") @RequiredArgsConstructor
public class ReportController {
    private final ReportService reportService;

    @GetMapping("/monthly")
    public MonthlyReportResponse monthly(@AuthenticationPrincipal UUID userId,
            @RequestParam int month, @RequestParam int year) {
        return reportService.getMonthlySummary(userId, month, year);
    }
}
