package com.app.report.repository;

import com.app.transaction.domain.Transaction;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import java.util.*;

public interface ReportRepository extends JpaRepository<Transaction, UUID> {

    @Query(value = """
        SELECT category_code,
            COALESCE(SUM(CASE WHEN type='EXPENSE' THEN amount ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN type='INCOME'  THEN amount ELSE 0 END), 0),
            COUNT(*)
        FROM txn.transactions
        WHERE user_id = :userId AND deleted_at IS NULL
          AND EXTRACT(MONTH FROM transaction_date) = :month
          AND EXTRACT(YEAR  FROM transaction_date) = :year
        GROUP BY category_code ORDER BY 2 DESC
        """, nativeQuery = true)
    List<Object[]> getCategoryBreakdown(@Param("userId") UUID userId,
            @Param("month") int month, @Param("year") int year);

    @Query(value = """
        SELECT
            COALESCE(SUM(CASE WHEN type='INCOME'  THEN amount ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN type='EXPENSE' THEN amount ELSE 0 END), 0),
            COUNT(*)
        FROM txn.transactions
        WHERE user_id = :userId AND deleted_at IS NULL
          AND EXTRACT(MONTH FROM transaction_date) = :month
          AND EXTRACT(YEAR  FROM transaction_date) = :year
        """, nativeQuery = true)
    Object[] getTotals(@Param("userId") UUID userId,
            @Param("month") int month, @Param("year") int year);
}
