# E-commerce Analytics Database (PostgreSQL)

This project simulates a small online shop with customers, products, orders, payments, shipments, and reviews — plus ready-made analytics queries (revenue, AOV, cohorts, churn risk).

## Features
- Normalized schema with 7+ tables and FK constraints
- ~200 customers, ~500 products, ~2,000 orders (seeded)
- 10 analytics queries (SQL): monthly revenue (MoM), top products, AOV, LTV, cohorts, churn
- Trigger keeps order.total_amount consistent
- Indexes for faster analytics

---

## Getting Started

### 1) Create database & load schema
```bash
createdb ecommerce
psql -d ecommerce -f schema.sql