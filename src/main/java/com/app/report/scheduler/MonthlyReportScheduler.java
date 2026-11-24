package com.app.report.scheduler;

import com.app.report.service.ReportService;
import com.app.user.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import java.time.YearMonth;

@Component @RequiredArgsConstructor @Slf4j
public class MonthlyReportScheduler {
    private final ReportService reportService;
    private final UserRepository userRepository;

    @Scheduled(cron = "0 0 2 1 * ?", zone = "UTC")
    public void generateMonthlyReports() {
        YearMonth last = YearMonth.now().minusMonths(1);
        log.info("Monthly report job started: period={}", last);
        userRepository.findAllActiveIds().forEach(userId -> {
            try { reportService.generateAndCache(userId, last.getMonthValue(), last.getYear()); }
            catch (Exception e) { log.error("Report failed for userId={}", userId, e); }
        });
        log.info("Monthly report job complete: period={}", last);
    }
}
