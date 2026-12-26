<div align="center">

# ⚡ blinkit — Dark Store Inventory, Order Fulfilment & Operational Analytics

**MBA Year 1 • IDM (DBMS & SQL) Capstone Project**

[![Live Showcase](https://img.shields.io/badge/Live%20Showcase-GitHub%20Pages-0C831F?style=for-the-badge&logo=githubpages&logoColor=white)](https://vansh-gupta-mbaaiba26057.github.io/blinkit-idm-project/)
[![Streamlit App](https://img.shields.io/badge/Live%20SQL-Streamlit%20App-FF4B4B?style=for-the-badge&logo=streamlit&logoColor=white)]([https://share.streamlit.io/](https://blinkit-idm-project-idm.streamlit.app/))
[![Database](https://img.shields.io/badge/Database-MySQL%208.0%20%7C%20SQLite-4479A1?style=for-the-badge&logo=mysql&logoColor=white)](#mysql-implementation)
[![Normalization](https://img.shields.io/badge/Schema-12%20Tables%20%E2%80%A2%203NF-F8CB46?style=for-the-badge&logoColor=black)](#schema-overview)

*A normalized relational database and interactive analytics suite designed to track hyperlocal SKU stock, end-to-end order fulfillment, and 10-minute delivery SLAs.*

</div>

---

## 📌 Problem Statement

> Blinkit’s hyperlocal dark stores face real-time inventory mismatches, stockouts, and rider dispatch bottlenecks, causing order cancellations and missed 10-minute delivery SLAs. This project designs a normalized relational database to track SKU stock, order fulfillment, and rider efficiency, enabling managers to optimize replenishment and minimize turnaround times.

---

## ✨ Key Features

- **🌐 Interactive Project Showcase (`index.html`)** — Responsive web app hosted on GitHub Pages featuring a Light/Dark mode toggle, searchable business rules, interactive SVG Data Flow Diagrams (Levels 0, 1, and 2), a clickable 12-table Crow's Foot ERD, a step-by-step Normalization explorer (`UNF → 1NF → 2NF → 3NF`), and copy-ready SQL.
- **📊 Live SQL Analytics Dashboard (`streamlit_app.py`)** — Streamlit + SQLite companion app with an executive KPI dashboard (Altair charts with clean horizontal labels), a live runner for all 10 managerial SQL queries, a 12-table browser, and a read-only custom SQL sandbox.
- **🗄️ Production-Ready MySQL Script (`blinkit_dbms.sql`)** — Complete DDL & DML script with 12 normalized tables, native constraints, 60 seeded orders with analytical edge cases, a View (`vw_low_stock_alerts`), a Trigger (`trg_deduct_inventory_after_order_item`), a Stored Procedure (`sp_store_sla_summary`), and 12 MySQL-native analytical queries.
- **📐 Executable Diagrams (`draw.io` XML)** — Editable source files for DFD Levels 0, 1, and 2, plus the complete 12-table Crow's Foot ERD.

---

## 🗂️ Repository Structure

```text
blinkit-idm-project/
├── index.html                  # Interactive GitHub Pages showcase (DFDs, ERD, Normalization, SQL)
├── streamlit_app.py            # Live Streamlit + SQLite analytics dashboard & query sandbox
├── requirements.txt            # Python dependencies for Streamlit Cloud deployment
├── blinkit_dbms.sql            # Full MySQL DDL, seed data, view, trigger, procedure & 12 queries
├── dfd_level_0.xml             # draw.io executable Context Diagram (Level 0 DFD)
├── dfd_level_1.xml             # draw.io executable Level 1 DFD (5 sub-processes)
├── dfd_level_2.xml             # draw.io executable Level 2 DFD (Process 2.0 explosion)
├── blinkit_erd_12_tables.xml   # draw.io executable 12-table Crow's Foot ERD (3NF)
└── README.md                   # Project documentation
```

---

## 🧩 Schema Overview (12 Normalized Tables — 3NF)

| Category | Tables | Purpose |
| :--- | :--- | :--- |
| **Master Entities** | `delivery_zones`, `dark_stores`, `customers`, `products`, `suppliers`, `delivery_partners` | Core reference profiles, hyperlocal zone mapping, SKU catalog, vendors, and riders. |
| **Lookup** | `categories` | Product classification for category-level revenue and margin tracking. |
| **Associative (Bridge)** | `store_inventory`, `order_items` | Resolve M:N relationships (`dark_stores ↔ products` and `orders ↔ products`). |
| **Transactions** | `orders`, `deliveries`, `replenishment_orders` | Order headers, last-mile SLA timestamps (`dispatched_at`, `picked_up_at`, `delivered_at`), and vendor restocks. |

> **Intentional Denormalization Note:** `order_items.unit_price_at_order` stores a snapshot of the product's price at checkout so historical invoices remain accurate even if `products.current_price` changes later.

---

## 📈 Analytical Coverage (12 Managerial SQL Queries)

- **Inventory & Replenishment:** Low-stock SKU alerts per dark store, dead-stock candidates (never ordered), supplier replenishment volume.
- **Customer & Revenue Insights:** Inactive customers with zero orders (`LEFT JOIN` anti-join), store net revenue vs. cancellation rate (`CASE`), category revenue contribution, monthly order trend.
- **SLA & Rider Efficiency:** 10-minute SLA breach attribution (`TIMESTAMPDIFF` separating pickup wait vs. transit time), top-performing delivery partners (`GROUP BY` + `HAVING`).
- **SQL Toolkit Coverage:** `INNER JOIN`, `LEFT JOIN` anti-join, self-join, `UNION`, subqueries (`NOT IN`), `CASE`, `DATE_FORMAT`, `TIMESTAMPDIFF`, View, Trigger, and Stored Procedure.

---

## 🚀 Quick Start

### 1. View the Interactive Showcase
Open the live GitHub Pages site directly:
👉 **[vansh-gupta-mbaaiba26057.github.io/blinkit-idm-project](https://vansh-gupta-mbaaiba26057.github.io/blinkit-idm-project/)**

### 2. Run in MySQL Workbench
1. Open **MySQL Workbench** and connect to your local MySQL server.
2. Select **File → Open SQL Script…** and choose `blinkit_dbms.sql`.
3. Click **⚡ Execute** to create the `blinkit_dbms` database, load all seed rows, build the View/Trigger/Procedure, and run all 12 queries.

### 3. Run the Streamlit Dashboard Locally
```bash
pip install -r requirements.txt
streamlit run streamlit_app.py
```

### 4. Edit Diagrams in draw.io
Go to **[app.diagrams.net](https://app.diagrams.net)** → **File → Open from → Device**, then select any of the `.xml` files (`dfd_level_0.xml`, `dfd_level_1.xml`, `dfd_level_2.xml`, or `blinkit_erd_12_tables.xml`).

---

## 👥 Group Roster

| # | Student Name | Roll Number | Contribution |
| :-: | :--- | :--- | :--- |
| 1 | *Kiran Jonliya* | *MBAAIBA26028* | *DFD, ERD & Normalization* |
| 2 | *Dhananshu Acharya* | *MBAAIBA26017* | *MySQL DDL/DML & Triggers* |
| 3 | *Vansh Gupta* | *MBAAIBA26057* | *Analytical SQL & Streamlit Dashboard* |

---

<div align="center">
  <sub>Built for MBA Year 1 — Information & Database Management (IDM) Capstone • Blinkit Quick-Commerce Case Study</sub>
</div>
