--Dream Homes NYC: Analytical Procedures

-- 1. Which of the 5 NYC offices generated the highest net profit 
--     this year after employee base pay and monthly operating expenses?
WITH office_revenue AS (
    SELECT e.office_id,
           SUM(t.gross_commission * (1 - a.commission_percent)) AS retained_commission
    FROM employees e
    JOIN agents a       ON e.employee_id = a.employee_id
    JOIN listings l     ON a.employee_id = l.employee_id
    JOIN offers o       ON l.listing_id = o.listing_id
    JOIN transactions t ON o.offer_id = t.offer_id
    WHERE EXTRACT(YEAR FROM t.close_date) = 2026
    GROUP BY e.office_id
),
office_payroll AS (
    SELECT office_id,
           SUM(annual_base_pay) AS total_base_pay
    FROM employees
    WHERE EXTRACT(YEAR FROM hire_date) <= 2026
      AND (termination_date IS NULL OR EXTRACT(YEAR FROM termination_date) >= 2026)
    GROUP BY office_id
),
office_op_cost AS (
    SELECT office_id,
           SUM(amount) AS total_op_expense
    FROM office_expenses
    WHERE EXTRACT(YEAR FROM expense_month) = 2026
    GROUP BY office_id
)
SELECT ofc.office_name,
       ROUND(COALESCE(r.retained_commission, 0), 2) AS retained_commission,
       p.total_base_pay,
       c.total_op_expense,
       ROUND(COALESCE(r.retained_commission, 0) - p.total_base_pay - c.total_op_expense, 2) AS net_profit
FROM offices ofc
LEFT JOIN office_revenue r ON ofc.office_id = r.office_id
LEFT JOIN office_payroll p ON ofc.office_id = p.office_id
LEFT JOIN office_op_cost c ON ofc.office_id = c.office_id
ORDER BY net_profit DESC;

-- 2. Ranking popular neighborhoods year over year
WITH yearly_sales AS (
    SELECT EXTRACT(YEAR FROM t.close_date)::int AS sale_year,
           n.neighborhood_id,
           n.neighborhood_name,
           n.city,
           COUNT(t.transaction_id) AS total_sales,
           ROUND(AVG(t.final_price), 2) AS avg_sale_price
    FROM transactions t
    JOIN offers o        ON t.offer_id = o.offer_id
    JOIN listings l      ON o.listing_id = l.listing_id
    JOIN properties p    ON l.property_id = p.property_id
    JOIN neighborhoods n ON p.neighborhood_id = n.neighborhood_id
    WHERE t.lease_start IS NULL              -- sales only
      AND t.close_date <= CURRENT_DATE       -- skip future or mistyped dates
    GROUP BY sale_year, n.neighborhood_id, n.neighborhood_name, n.city
),
ranked AS (
    SELECT *,
           DENSE_RANK() OVER (PARTITION BY sale_year
                              ORDER BY total_sales DESC, avg_sale_price DESC) AS current_rank
    FROM yearly_sales
)
SELECT sale_year,
       neighborhood_name,
       city,
       total_sales,
       avg_sale_price,
       current_rank,
       LAG(current_rank) OVER (PARTITION BY neighborhood_id ORDER BY sale_year) AS prev_year_rank
FROM ranked
ORDER BY sale_year DESC, current_rank;

--3. Based on past expenses, 
--     what offices will need to expand their budget in 2027 based on YoY CAGR?
WITH yearly AS (
    SELECT office_id,
           SUM(CASE WHEN EXTRACT(YEAR FROM expense_month) = 2021 THEN amount END) AS cost_2021,
           SUM(CASE WHEN EXTRACT(YEAR FROM expense_month) = 2026 THEN amount END) AS cost_2026
    FROM office_expenses
    GROUP BY office_id
)
SELECT o.office_name,
       y.cost_2021,
       y.cost_2026,
       ROUND((POWER(y.cost_2026 / y.cost_2021, 1.0 / 5) - 1) * 100, 2) AS cagr_pct,
       ROUND(y.cost_2026 * POWER(y.cost_2026 / y.cost_2021, 1.0 / 5), 2) AS projected_2027_cost,
       CASE WHEN y.cost_2026 > y.cost_2021 THEN 'Expand budget' ELSE 'Hold budget' END AS recommendation
FROM yearly y
JOIN offices o ON o.office_id = y.office_id
ORDER BY cagr_pct DESC;

-- 4. Which buyers/renters are interested in neighborhoods with zero active listings?
SELECT c.client_id,
       c.first_name,
       c.last_name,
       n.neighborhood_name,
       cni.interest_type
FROM client_neighborhood_interests cni
JOIN clients c       ON cni.client_id = c.client_id
JOIN neighborhoods n ON cni.neighborhood_id = n.neighborhood_id
WHERE NOT EXISTS (
    SELECT 1
    FROM properties p
    JOIN listings l ON p.property_id = l.property_id
    WHERE p.neighborhood_id = cni.neighborhood_id
      AND l.status = 'Active'
)
ORDER BY n.neighborhood_name, c.last_name;

-- 5. Which agents run open houses with the lowest average time from 
-- 		open house to offer ratios?
SELECT e.first_name,
       e.last_name,
       COUNT(o.offer_id) AS offers,
       ROUND(AVG(o.offer_date - DATE(oh.start_time)), 1) AS avg_days_to_offer
FROM open_houses oh
JOIN offers o    ON o.open_house_id = oh.open_house_id
JOIN employees e ON e.employee_id = oh.host_agent_id
GROUP BY e.first_name, e.last_name
HAVING COUNT(o.offer_id) >= 3          -- only agents with 3+ offers
ORDER BY avg_days_to_offer
LIMIT 10;

--6. Rank the boroughs based on spread between asking price and final price
WITH latest_price AS (
    SELECT DISTINCT ON (listing_id)
           listing_id,
           asking_price
    FROM listing_price_history
    ORDER BY listing_id, effective_date DESC
)
SELECT n.city AS borough,
       l.listing_type,
       COUNT(t.transaction_id) AS closed_deals,
       ROUND(AVG(lp.asking_price - t.final_price), 2) AS avg_diff,
       ROUND(AVG((lp.asking_price - t.final_price) / lp.asking_price) * 100, 2) AS avg_spread_pct,
       RANK() OVER (PARTITION BY l.listing_type
                    ORDER BY AVG((lp.asking_price - t.final_price) / lp.asking_price) DESC) AS spread_rank
FROM transactions t
JOIN offers o        ON t.offer_id = o.offer_id
JOIN listings l      ON o.listing_id = l.listing_id
JOIN latest_price lp ON l.listing_id = lp.listing_id
JOIN properties p    ON l.property_id = p.property_id
JOIN neighborhoods n ON p.neighborhood_id = n.neighborhood_id
WHERE (l.listing_type = 'Rent') = (t.lease_start IS NOT NULL)
GROUP BY n.city, l.listing_type
ORDER BY l.listing_type, spread_rank;

-- 7. What property types have the shortest time to close?
SELECT p.property_type,
       COUNT(t.transaction_id) AS closed_deals,
       ROUND(AVG(t.close_date - l.list_date), 1) AS avg_days_to_close,
       MIN(t.close_date - l.list_date) AS fastest_close,
       MAX(t.close_date - l.list_date) AS slowest_close
FROM transactions t
JOIN offers o     ON t.offer_id = o.offer_id
JOIN listings l   ON o.listing_id = l.listing_id
JOIN properties p ON l.property_id = p.property_id
WHERE t.close_date <= CURRENT_DATE     -- skip future or mistyped dates
GROUP BY p.property_type
ORDER BY avg_days_to_close;

--8. Are full-time or part-time agents likely to close on a home purchase or rental 
-- 		property?
SELECT e.employment_type,
       CASE WHEN t.lease_start IS NULL THEN 'Sale' ELSE 'Rental' END AS deal_type,
       COUNT(*) AS deals_closed,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY e.employment_type), 1) AS pct_of_group_deals,
       ROUND(AVG(t.gross_commission), 0) AS avg_commission
FROM transactions t
JOIN offers o    ON t.offer_id = o.offer_id
JOIN listings l  ON o.listing_id = l.listing_id
JOIN employees e ON l.employee_id = e.employee_id
GROUP BY e.employment_type, deal_type
ORDER BY e.employment_type, deal_type;

-- 9. What are the top agents on commission and volume by neighborhood?
WITH agent_totals AS (
    SELECT n.neighborhood_id,
           n.neighborhood_name,
           n.city,
           e.first_name || ' ' || e.last_name AS agent_name,
           COUNT(t.transaction_id) AS deal_count,
           SUM(t.final_price) AS total_volume,
           ROUND(SUM(t.gross_commission * a.commission_percent), 2) AS total_agent_commission
    FROM transactions t
    JOIN offers o        ON t.offer_id = o.offer_id
    JOIN listings l      ON o.listing_id = l.listing_id
    JOIN properties p    ON l.property_id = p.property_id
    JOIN neighborhoods n ON p.neighborhood_id = n.neighborhood_id
    JOIN agents a        ON l.employee_id = a.employee_id
    JOIN employees e     ON a.employee_id = e.employee_id
    WHERE t.lease_start IS NULL              -- sales only
    GROUP BY n.neighborhood_id, n.neighborhood_name, n.city, agent_name
)
SELECT neighborhood_name,
       city,
       agent_name,
       deal_count,
       total_volume,
       RANK() OVER (PARTITION BY neighborhood_id ORDER BY total_volume DESC) AS volume_rank,
       total_agent_commission,
       RANK() OVER (PARTITION BY neighborhood_id ORDER BY total_agent_commission DESC) AS commission_rank
FROM agent_totals
ORDER BY neighborhood_name, commission_rank, volume_rank;

-- 10. What are the top 3 expenses per office excluding payroll and rent? 
WITH category_totals AS (
    SELECT office_id,
           expense_type,
           SUM(amount) AS total_spend
    FROM office_expenses
    WHERE LOWER(expense_type) NOT IN ('admin payroll', 'commercial rent')
    GROUP BY office_id, expense_type
),
ranked AS (
    SELECT *,
           DENSE_RANK() OVER (PARTITION BY office_id ORDER BY total_spend DESC) AS spend_rank
    FROM category_totals
)
SELECT o.office_name,
       r.expense_type,
       ROUND(r.total_spend, 2) AS total_spend,
       r.spend_rank
FROM ranked r
JOIN offices o ON r.office_id = o.office_id
WHERE r.spend_rank <= 3
ORDER BY o.office_name, r.spend_rank;