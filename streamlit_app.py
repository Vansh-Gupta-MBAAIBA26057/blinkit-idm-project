import sqlite3
import os
import random
from datetime import datetime, timedelta

import altair as alt
import pandas as pd
import streamlit as st
import streamlit.components.v1 as components

# =========================================================
# Page Config & Clean, Cohesive Styling
# =========================================================
st.set_page_config(
    page_title="Blinkit DBMS & Live SQL Analytics",
    page_icon="⚡",
    layout="wide",
    initial_sidebar_state="expanded",
)

st.markdown("""
<style>
  /* Tighten overall Streamlit padding so content breathes cleanly */
  .block-container {
    padding-top: 1.4rem;
    padding-bottom: 2rem;
    padding-left: 2rem;
    padding-right: 2rem;
    max-width: 100%;
  }
  .hero-box {
    background: linear-gradient(135deg, rgba(248, 203, 70, 0.22), rgba(12, 131, 31, 0.12));
    border: 1px solid rgba(12, 131, 31, 0.22);
    border-radius: 12px;
    padding: 0.95rem 1.25rem;
    margin-bottom: 1rem;
    display: flex;
    align-items: center;
    justify-content: space-between;
    flex-wrap: wrap;
    gap: 0.5rem;
  }
  .blinkit-pill {
    display: inline-block;
    background: #F8CB46;
    color: #111;
    font-weight: 900;
    padding: 0.18rem 0.55rem;
    border-radius: 6px;
    font-size: 0.9rem;
    margin-right: 0.45rem;
  }
  .blinkit-pill span { color: #0C831F; }
  /* Clean sidebar navigation buttons */
  section[data-testid="stSidebar"] div.stButton > button {
    width: 100%;
    text-align: left;
    justify-content: flex-start;
    padding: 0.65rem 0.9rem;
    font-size: 0.93rem;
    font-weight: 600;
    border-radius: 10px;
    margin-bottom: 0.2rem;
  }
  /* Make embedded iframe look borderless and native */
  iframe {
    border: none !important;
    border-radius: 12px !important;
    width: 100% !important;
    background: transparent !important;
  }
</style>
""", unsafe_allow_html=True)

# =========================================================
# In-Memory SQLite Database (12 Normalized Tables, 3NF)
# =========================================================
@st.cache_resource
def init_db():
    conn = sqlite3.connect(":memory:", check_same_thread=False)
    conn.execute("PRAGMA foreign_keys = ON;")
    cur = conn.cursor()

    cur.executescript("""
    CREATE TABLE delivery_zones (
      zone_id INTEGER PRIMARY KEY AUTOINCREMENT,
      zone_name TEXT NOT NULL UNIQUE,
      city TEXT NOT NULL
    );

    CREATE TABLE dark_stores (
      store_id INTEGER PRIMARY KEY AUTOINCREMENT,
      zone_id INTEGER NOT NULL,
      store_name TEXT NOT NULL,
      capacity_skus INTEGER NOT NULL CHECK (capacity_skus > 0),
      FOREIGN KEY (zone_id) REFERENCES delivery_zones(zone_id)
    );

    CREATE TABLE customers (
      customer_id INTEGER PRIMARY KEY AUTOINCREMENT,
      full_name TEXT NOT NULL,
      phone TEXT NOT NULL UNIQUE,
      zone_id INTEGER NOT NULL,
      created_at TEXT NOT NULL,
      FOREIGN KEY (zone_id) REFERENCES delivery_zones(zone_id)
    );

    CREATE TABLE categories (
      category_id INTEGER PRIMARY KEY AUTOINCREMENT,
      category_name TEXT NOT NULL UNIQUE
    );

    CREATE TABLE products (
      product_id INTEGER PRIMARY KEY AUTOINCREMENT,
      category_id INTEGER NOT NULL,
      sku_code TEXT NOT NULL UNIQUE,
      product_name TEXT NOT NULL,
      current_price REAL NOT NULL CHECK (current_price > 0),
      FOREIGN KEY (category_id) REFERENCES categories(category_id)
    );

    CREATE TABLE store_inventory (
      store_id INTEGER NOT NULL,
      product_id INTEGER NOT NULL,
      stock_qty INTEGER NOT NULL CHECK (stock_qty >= 0),
      reorder_level INTEGER NOT NULL DEFAULT 15 CHECK (reorder_level >= 0),
      PRIMARY KEY (store_id, product_id),
      FOREIGN KEY (store_id) REFERENCES dark_stores(store_id),
      FOREIGN KEY (product_id) REFERENCES products(product_id)
    );

    CREATE TABLE suppliers (
      supplier_id INTEGER PRIMARY KEY AUTOINCREMENT,
      supplier_name TEXT NOT NULL,
      contact_email TEXT UNIQUE
    );

    CREATE TABLE replenishment_orders (
      replen_id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL,
      supplier_id INTEGER NOT NULL,
      product_id INTEGER NOT NULL,
      qty_received INTEGER NOT NULL CHECK (qty_received > 0),
      received_date TEXT NOT NULL,
      FOREIGN KEY (store_id) REFERENCES dark_stores(store_id),
      FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id),
      FOREIGN KEY (product_id) REFERENCES products(product_id)
    );

    CREATE TABLE orders (
      order_id INTEGER PRIMARY KEY AUTOINCREMENT,
      customer_id INTEGER NOT NULL,
      store_id INTEGER NOT NULL,
      order_ts TEXT NOT NULL,
      status TEXT NOT NULL CHECK (status IN ('Placed','Packing','Out for Delivery','Delivered','Cancelled')),
      total_amount REAL NOT NULL CHECK (total_amount >= 0),
      FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
      FOREIGN KEY (store_id) REFERENCES dark_stores(store_id)
    );

    CREATE TABLE order_items (
      order_id INTEGER NOT NULL,
      product_id INTEGER NOT NULL,
      qty INTEGER NOT NULL CHECK (qty > 0),
      unit_price_at_order REAL NOT NULL CHECK (unit_price_at_order > 0),
      PRIMARY KEY (order_id, product_id),
      FOREIGN KEY (order_id) REFERENCES orders(order_id),
      FOREIGN KEY (product_id) REFERENCES products(product_id)
    );

    CREATE TABLE delivery_partners (
      partner_id INTEGER PRIMARY KEY AUTOINCREMENT,
      partner_name TEXT NOT NULL,
      vehicle_type TEXT NOT NULL CHECK (vehicle_type IN ('EV Bike','Petrol Bike','Cycle')),
      is_active INTEGER NOT NULL DEFAULT 1
    );

    CREATE TABLE deliveries (
      delivery_id INTEGER PRIMARY KEY AUTOINCREMENT,
      order_id INTEGER NOT NULL UNIQUE,
      partner_id INTEGER NOT NULL,
      dispatched_at TEXT NOT NULL,
      picked_up_at TEXT NOT NULL,
      delivered_at TEXT,
      rider_rating INTEGER CHECK (rider_rating IS NULL OR (rider_rating BETWEEN 1 AND 5)),
      FOREIGN KEY (order_id) REFERENCES orders(order_id),
      FOREIGN KEY (partner_id) REFERENCES delivery_partners(partner_id)
    );
    """)

    random.seed(42)

    zones = [
        ("Indiranagar", "Bengaluru"),
        ("Koramangala", "Bengaluru"),
        ("Saket", "Delhi"),
        ("Andheri West", "Mumbai"),
    ]
    cur.executemany("INSERT INTO delivery_zones (zone_name, city) VALUES (?, ?)", zones)

    stores = [
        (1, "Blinkit DS-Indiranagar", 3200),
        (2, "Blinkit DS-Koramangala", 3800),
        (3, "Blinkit DS-Saket", 4000),
        (4, "Blinkit DS-Andheri", 3500),
    ]
    cur.executemany("INSERT INTO dark_stores (zone_id, store_name, capacity_skus) VALUES (?, ?, ?)", stores)

    categories = [
        ("Dairy & Eggs",),
        ("Fruits & Veg",),
        ("Snacks & Beverages",),
        ("Personal Care",),
        ("Household",),
    ]
    cur.executemany("INSERT INTO categories (category_name) VALUES (?)", categories)

    products = [
        (1, "SKU-MLK-1L", "Full Cream Milk 1L", 68.00),
        (1, "SKU-EGG-12", "Farm Fresh Eggs (12 pcs)", 95.00),
        (1, "SKU-CRD-400", "Fresh Curd 400g", 42.00),
        (2, "SKU-BNN-6", "Robusta Bananas (6 pcs)", 45.00),
        (2, "SKU-TOM-500", "Hybrid Tomatoes 500g", 32.00),
        (2, "SKU-ONN-1K", "Nashik Onions 1kg", 48.00),
        (3, "SKU-CHP-90", "Salted Potato Chips 90g", 30.00),
        (3, "SKU-COL-750", "Cola Soft Drink 750ml", 45.00),
        (3, "SKU-COF-100", "Instant Coffee 100g", 240.00),
        (4, "SKU-SHP-180", "Herbal Shampoo 180ml", 185.00),
        (4, "SKU-SOP-3", "Bath Soap Pack (3 pcs)", 120.00),
        (5, "SKU-DET-1K", "Liquid Detergent 1L", 265.00),
    ]
    cur.executemany(
        "INSERT INTO products (category_id, sku_code, product_name, current_price) VALUES (?, ?, ?, ?)",
        products,
    )

    inv_rows = []
    for s_id in range(1, 5):
        for p_id in range(1, 13):
            reorder = 20 if p_id <= 6 else 12
            if (s_id == 1 and p_id in (1, 4)) or (s_id == 2 and p_id in (1, 5)) or (s_id == 3 and p_id == 8):
                qty = random.randint(2, reorder - 3)
            else:
                qty = random.randint(reorder + 5, 90)
            inv_rows.append((s_id, p_id, qty, reorder))
    cur.executemany("INSERT INTO store_inventory VALUES (?, ?, ?, ?)", inv_rows)

    suppliers = [
        ("Amul Dairy Distributors", "orders@amuldist.example"),
        ("FreshFarms AgriCo", "supply@freshfarms.example"),
        ("Metro FMCG Wholesale", "bulk@metrofmcg.example"),
        ("CleanCare Essentials", "vendor@cleancare.example"),
    ]
    cur.executemany("INSERT INTO suppliers (supplier_name, contact_email) VALUES (?, ?)", suppliers)

    replen_rows = []
    base_date = datetime(2026, 1, 15)
    for _ in range(28):
        s_id = random.randint(1, 4)
        p_id = random.randint(1, 12)
        sup_id = random.randint(1, 4)
        qty = random.randint(40, 180)
        dt = (base_date + timedelta(days=random.randint(0, 90))).strftime("%Y-%m-%d")
        replen_rows.append((s_id, sup_id, p_id, qty, dt))
    cur.executemany(
        "INSERT INTO replenishment_orders (store_id, supplier_id, product_id, qty_received, received_date) VALUES (?, ?, ?, ?, ?)",
        replen_rows,
    )

    names = [
        "Aarav Sharma", "Diya Nair", "Kabir Mehta", "Ananya Verma", "Rohan Iyer",
        "Sneha Kulkarni", "Vikram Singh", "Priya Patel", "Arjun Reddy", "Meera Joshi",
        "Siddharth Rao", "Neha Kapoor", "Karan Malhotra", "Ishita Das", "Devansh Jain",
        "Ritika Bose", "Aditya Chauhan", "Tanvi Deshmukh", "Nikhil Gupta", "Pooja Menon",
    ]
    cust_rows = []
    for i, nm in enumerate(names):
        cust_rows.append((nm, f"98765432{i:02d}", (i % 4) + 1, f"2026-0{(i % 3) + 1}-{(i % 20) + 1:02d}"))
    cur.executemany(
        "INSERT INTO customers (full_name, phone, zone_id, created_at) VALUES (?, ?, ?, ?)",
        cust_rows,
    )

    partners = [
        ("Rajesh Kumar", "EV Bike", 1),
        ("Suresh Yadav", "Petrol Bike", 1),
        ("Imran Khan", "EV Bike", 1),
        ("Mahesh Verma", "Cycle", 1),
        ("Deepak Tiwari", "EV Bike", 1),
        ("Santosh Naik", "Petrol Bike", 1),
        ("Ajay Sharma", "EV Bike", 0),
        ("Ramesh Pillai", "Petrol Bike", 1),
    ]
    cur.executemany(
        "INSERT INTO delivery_partners (partner_name, vehicle_type, is_active) VALUES (?, ?, ?)",
        partners,
    )

    price_map = {idx + 1: row[3] for idx, row in enumerate(products)}
    order_start = datetime(2026, 1, 20, 8, 0, 0)
    statuses = ["Delivered"] * 44 + ["Cancelled"] * 10 + ["Out for Delivery"] * 3 + ["Packing"] * 3
    random.shuffle(statuses)

    for order_idx in range(1, 61):
        c_id = random.randint(1, 18)
        s_id = random.randint(1, 4)
        o_dt = order_start + timedelta(days=random.randint(0, 95), minutes=random.randint(0, 720))
        st_val = statuses[order_idx - 1]

        chosen_prods = random.sample(range(1, 12), k=random.randint(1, 4))
        items = []
        total = 0.0
        for p_id in chosen_prods:
            qty = random.randint(1, 3)
            u_price = price_map[p_id]
            total += qty * u_price
            items.append((order_idx, p_id, qty, u_price))

        cur.execute(
            "INSERT INTO orders (order_id, customer_id, store_id, order_ts, status, total_amount) VALUES (?, ?, ?, ?, ?, ?)",
            (order_idx, c_id, s_id, o_dt.strftime("%Y-%m-%d %H:%M:%S"), st_val, round(total, 2)),
        )
        cur.executemany("INSERT INTO order_items VALUES (?, ?, ?, ?)", items)

        if st_val != "Cancelled":
            p_id_rider = random.randint(1, 8)
            dispatched = o_dt + timedelta(minutes=random.randint(1, 3))
            pickup_wait = random.randint(1, 6)
            picked_up = dispatched + timedelta(minutes=pickup_wait)
            if st_val == "Delivered":
                transit = random.randint(3, 11)
                delivered = picked_up + timedelta(minutes=transit)
                rating = random.choice([3, 4, 4, 5, 5, 5])
                del_str = delivered.strftime("%Y-%m-%d %H:%M:%S")
            else:
                del_str = None
                rating = None
            cur.execute(
                "INSERT INTO deliveries (order_id, partner_id, dispatched_at, picked_up_at, delivered_at, rider_rating) VALUES (?, ?, ?, ?, ?, ?)",
                (
                    order_idx,
                    p_id_rider,
                    dispatched.strftime("%Y-%m-%d %H:%M:%S"),
                    picked_up.strftime("%Y-%m-%d %H:%M:%S"),
                    del_str,
                    rating,
                ),
            )

    conn.commit()
    return conn


conn = init_db()

# =========================================================
# Helper: Cleanly Prepare Embedded HTML (Removes Double Chrome)
# =========================================================
EMBED_PATCH = """
<style>
  /* Remove outer margins & double scrollbars when embedded inside Streamlit */
  html, body {
    margin: 0 !important;
    padding: 0 !important;
    overflow-x: hidden !important;
  }
  /* Hide standalone top header/navbar/footer if present so there's no website-in-website look */
  header.site-header, nav.top-nav, .topbar, .navbar, footer.site-footer {
    display: none !important;
  }
  /* Make inner containers span seamlessly */
  .container, .main-content, main {
    max-width: 100% !important;
    padding-top: 0.75rem !important;
    padding-left: 0.75rem !important;
    padding-right: 0.75rem !important;
    margin: 0 !important;
    box-shadow: none !important;
  }
</style>
"""

def load_clean_html(path: str) -> str:
    with open(path, "r", encoding="utf-8") as f:
        raw = f.read()
    if "</head>" in raw:
        return raw.replace("</head>", f"{EMBED_PATCH}\n</head>", 1)
    return EMBED_PATCH + raw

# =========================================================
# Prebuilt Analytical SQL Queries (SQLite-compatible)
# =========================================================
QUERIES = {
    "1. Low-Stock Alert per Dark Store (INNER JOIN)": {
        "insight": "Flags SKUs at or below their reorder level so store managers can trigger replenishment before stockouts hit.",
        "sql": """SELECT ds.store_name, p.product_name, si.stock_qty, si.reorder_level
FROM store_inventory si
INNER JOIN dark_stores ds ON si.store_id = ds.store_id
INNER JOIN products p ON si.product_id = p.product_id
WHERE si.stock_qty <= si.reorder_level
ORDER BY si.stock_qty ASC;""",
    },
    "2. Inactive Customers with Zero Orders (LEFT JOIN Anti-Join)": {
        "insight": "Identifies newly registered customers who have never placed an order — ideal targets for win-back coupons.",
        "sql": """SELECT c.customer_id, c.full_name, c.zone_id, c.created_at
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;""",
    },
    "3. Store Revenue & Cancellation Rate (GROUP BY + CASE)": {
        "insight": "Compares each dark store's net delivered revenue against its order cancellation percentage.",
        "sql": """SELECT ds.store_name,
  COUNT(o.order_id) AS total_orders,
  ROUND(SUM(CASE WHEN o.status = 'Delivered' THEN o.total_amount ELSE 0 END), 2) AS net_revenue,
  ROUND(100.0 * SUM(CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END) / COUNT(*), 2) AS cancel_pct
FROM dark_stores ds
JOIN orders o ON ds.store_id = o.store_id
GROUP BY ds.store_name
ORDER BY net_revenue DESC;""",
    },
    "4. 10-Minute SLA Breach Attribution (Time-Diff)": {
        "insight": "Separates store pickup wait time from last-mile rider transit time for every order exceeding the 10-minute SLA.",
        "sql": """SELECT d.delivery_id, ds.store_name,
  ROUND((julianday(d.picked_up_at) - julianday(d.dispatched_at)) * 1440, 1) AS pickup_wait_mins,
  ROUND((julianday(d.delivered_at) - julianday(d.picked_up_at)) * 1440, 1) AS transit_mins,
  ROUND((julianday(d.delivered_at) - julianday(d.dispatched_at)) * 1440, 1) AS total_mins
FROM deliveries d
JOIN orders o ON d.order_id = o.order_id
JOIN dark_stores ds ON o.store_id = ds.store_id
WHERE d.delivered_at IS NOT NULL
  AND (julianday(d.delivered_at) - julianday(d.dispatched_at)) * 1440 > 10
ORDER BY total_mins DESC;""",
    },
    "5. Top-Performing Delivery Partners (GROUP BY + HAVING)": {
        "insight": "Ranks active riders with at least 1 completed delivery by average customer rating and trip volume.",
        "sql": """SELECT dp.partner_name, dp.vehicle_type,
  COUNT(d.delivery_id) AS trips,
  ROUND(AVG(d.rider_rating), 2) AS avg_rating
FROM delivery_partners dp
JOIN deliveries d ON dp.partner_id = d.partner_id
WHERE d.delivered_at IS NOT NULL
GROUP BY dp.partner_id, dp.partner_name, dp.vehicle_type
HAVING COUNT(d.delivery_id) >= 1
ORDER BY avg_rating DESC, trips DESC;""",
    },
    "6. Unified Stakeholder Directory (UNION)": {
        "insight": "Combines distinct Customers and Suppliers into a single operational contact directory.",
        "sql": """SELECT full_name AS name, 'Customer' AS role FROM customers
UNION
SELECT supplier_name AS name, 'Supplier' AS role FROM suppliers
ORDER BY role, name;""",
    },
    "7. Category Revenue Contribution (Multi-Table JOIN)": {
        "insight": "Reveals which product categories drive delivered gross order value.",
        "sql": """SELECT c.category_name,
  SUM(oi.qty) AS units_sold,
  ROUND(SUM(oi.qty * oi.unit_price_at_order), 2) AS category_revenue
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
JOIN categories c ON p.category_id = c.category_id
JOIN orders o ON oi.order_id = o.order_id
WHERE o.status = 'Delivered'
GROUP BY c.category_name
ORDER BY category_revenue DESC;""",
    },
    "8. Dead-Stock Candidates — Never Ordered (Subquery)": {
        "insight": "Highlights SKUs sitting in inventory with zero customer orders, freeing shelf space for high-velocity items.",
        "sql": """SELECT product_id, sku_code, product_name, current_price
FROM products
WHERE product_id NOT IN (SELECT DISTINCT product_id FROM order_items);""",
    },
    "9. Monthly Order Volume Trend (strftime)": {
        "insight": "Tracks monthly order growth and gross order value to guide dark store capacity planning.",
        "sql": """SELECT strftime('%Y-%m', order_ts) AS order_month,
  COUNT(*) AS total_orders,
  ROUND(SUM(total_amount), 2) AS gross_value
FROM orders
GROUP BY order_month
ORDER BY order_month;""",
    },
    "10. Supplier Replenishment Volume": {
        "insight": "Measures vendor dependency per dark store by total units restocked.",
        "sql": """SELECT s.supplier_name, ds.store_name, SUM(r.qty_received) AS total_units
FROM replenishment_orders r
JOIN suppliers s ON r.supplier_id = s.supplier_id
JOIN dark_stores ds ON r.store_id = ds.store_id
GROUP BY s.supplier_name, ds.store_name
ORDER BY total_units DESC;""",
    },
}

# =========================================================
# Unified Sidebar Navigation
# =========================================================
PAGES = [
    ("📊 Executive Dashboard", "dashboard"),
    ("🧭 Architecture & Docs", "showcase"),
    ("⚡ Live SQL Query Runner", "runner"),
    ("🗄️ Table Browser", "browser"),
    ("🧪 Custom SQL Sandbox", "sandbox"),
]

if "active_page" not in st.session_state:
    st.session_state.active_page = "dashboard"

with st.sidebar:
    st.markdown("""
    <div style="margin-bottom:0.8rem;">
      <span class="blinkit-pill">blink<span>it</span></span>
      <span style="font-weight:700; font-size:0.95rem;">IDM Capstone</span>
    </div>
    """, unsafe_allow_html=True)
    for label, key in PAGES:
        btn_type = "primary" if st.session_state.active_page == key else "secondary"
        if st.button(label, key=f"nav_{key}", type=btn_type, use_container_width=True):
            st.session_state.active_page = key
            st.rerun()

    st.markdown("---")
    st.caption("MBA Year 1 — DBMS Capstone")
    st.caption("12 Tables (3NF) • 60 Seeded Orders")

page = st.session_state.active_page

# Show the compact hero bar on native Streamlit pages (skip on full-bleed HTML view)
if page != "showcase":
    st.markdown("""
    <div class="hero-box">
      <div>
        <span class="blinkit-pill">blink<span>it</span></span>
        <strong style="font-size:1.1rem;">Dark Store Inventory, Order Fulfilment &amp; Operational Analytics</strong>
      </div>
      <div style="font-size:0.85rem; opacity:0.8;">
        Unified DBMS App • Live SQLite • 12 Normalized Tables
      </div>
    </div>
    """, unsafe_allow_html=True)

# =========================================================
# Page 1: Executive Dashboard
# =========================================================
if page == "dashboard":
    kpi_df = pd.read_sql_query("""
        SELECT
          COUNT(*) AS total_orders,
          SUM(CASE WHEN status = 'Delivered' THEN total_amount ELSE 0 END) AS net_revenue,
          ROUND(100.0 * SUM(CASE WHEN status = 'Cancelled' THEN 1 ELSE 0 END) / COUNT(*), 1) AS cancel_rate
        FROM orders;
    """, conn)
    low_stock_df = pd.read_sql_query(
        "SELECT COUNT(*) AS alerts FROM store_inventory WHERE stock_qty <= reorder_level;", conn
    )
    sla_df = pd.read_sql_query("""
        SELECT
          ROUND(AVG((julianday(delivered_at) - julianday(dispatched_at)) * 1440), 1) AS avg_mins,
          ROUND(100.0 * SUM(CASE WHEN (julianday(delivered_at) - julianday(dispatched_at)) * 1440 <= 10 THEN 1 ELSE 0 END) / COUNT(*), 1) AS sla_pct
        FROM deliveries WHERE delivered_at IS NOT NULL;
    """, conn)

    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Total Orders", int(kpi_df["total_orders"][0]))
    c2.metric("Net Delivered Revenue", f"₹{kpi_df['net_revenue'][0]:,.0f}")
    c3.metric("Cancellation Rate", f"{kpi_df['cancel_rate'][0]}%")
    c4.metric("10-Min SLA Compliance", f"{sla_df['sla_pct'][0]}%", f"Avg {sla_df['avg_mins'][0]} min")

    st.warning(f"🚨 **{int(low_stock_df['alerts'][0])} Low-Stock SKU Alerts** currently active across dark stores (`stock_qty <= reorder_level`).")

    col_left, col_right = st.columns(2)
    with col_left:
        st.subheader("Net Revenue by Dark Store")
        rev_store = pd.read_sql_query("""
            SELECT ds.store_name, ROUND(SUM(o.total_amount), 2) AS revenue
            FROM orders o JOIN dark_stores ds ON o.store_id = ds.store_id
            WHERE o.status = 'Delivered'
            GROUP BY ds.store_name ORDER BY revenue DESC;
        """, conn)
        rev_store["short_name"] = rev_store["store_name"].str.replace("Blinkit DS-", "", regex=False)
        chart_store = (
            alt.Chart(rev_store)
            .mark_bar(cornerRadiusTopLeft=5, cornerRadiusTopRight=5, color="#0C831F")
            .encode(
                x=alt.X(
                    "short_name:N",
                    title="Dark Store",
                    sort="-y",
                    axis=alt.Axis(labelAngle=0, labelLimit=140),
                ),
                y=alt.Y("revenue:Q", title="Revenue (₹)"),
                tooltip=["store_name:N", alt.Tooltip("revenue:Q", format=",.2f", title="Revenue (₹)")],
            )
            .properties(height=300)
        )
        st.altair_chart(chart_store, use_container_width=True)

    with col_right:
        st.subheader("Revenue by Product Category")
        rev_cat = pd.read_sql_query("""
            SELECT c.category_name, ROUND(SUM(oi.qty * oi.unit_price_at_order), 2) AS revenue
            FROM order_items oi
            JOIN products p ON oi.product_id = p.product_id
            JOIN categories c ON p.category_id = c.category_id
            JOIN orders o ON oi.order_id = o.order_id
            WHERE o.status = 'Delivered'
            GROUP BY c.category_name ORDER BY revenue DESC;
        """, conn)
        chart_cat = (
            alt.Chart(rev_cat)
            .mark_bar(cornerRadiusTopLeft=5, cornerRadiusTopRight=5, color="#F8CB46")
            .encode(
                x=alt.X(
                    "category_name:N",
                    title="Category",
                    sort="-y",
                    axis=alt.Axis(labelAngle=0, labelLimit=120),
                ),
                y=alt.Y("revenue:Q", title="Revenue (₹)"),
                tooltip=["category_name:N", alt.Tooltip("revenue:Q", format=",.2f", title="Revenue (₹)")],
            )
            .properties(height=300)
        )
        st.altair_chart(chart_cat, use_container_width=True)

    st.subheader("Monthly Order Volume Trend")
    trend = pd.read_sql_query("""
        SELECT strftime('%Y-%m', order_ts) AS order_month, COUNT(*) AS orders
        FROM orders GROUP BY order_month ORDER BY order_month;
    """, conn)
    chart_trend = (
        alt.Chart(trend)
        .mark_line(point=alt.OverlayMarkDef(filled=True, size=80), strokeWidth=3, color="#60A5FA")
        .encode(
            x=alt.X("order_month:N", title="Month", axis=alt.Axis(labelAngle=0)),
            y=alt.Y("orders:Q", title="Orders", scale=alt.Scale(zero=True)),
            tooltip=["order_month:N", "orders:Q"],
        )
        .properties(height=280)
    )
    st.altair_chart(chart_trend, use_container_width=True)

# =========================================================
# Page 2: Architecture & Docs (Seamless Native + Full Diagrams)
# =========================================================
elif page == "showcase":
    tab_native, tab_diagrams = st.tabs(["📐 Schema, Normalization & Business Rules (Native)", "🧭 Interactive Diagrams (DFD & ERD)"])

    with tab_native:
        st.markdown("### 12-Table Normalized Architecture (3NF)")
        c1, c2, c3 = st.columns(3)
        c1.info("**Master & Reference (5)**\n- `delivery_zones`\n- `dark_stores`\n- `categories`\n- `products`\n- `suppliers`")
        c2.info("**Core Entities (3)**\n- `customers`\n- `delivery_partners`\n- `orders`")
        c3.info("**Transactions & Bridges (4)**\n- `store_inventory` (M:N)\n- `order_items` (M:N)\n- `replenishment_orders`\n- `deliveries` (1:0..1)")

        st.markdown("### Normalization Journey (UNF → 1NF → 2NF → 3NF)")
        n1, n2, n3 = st.tabs(["1NF (Atomicity)", "2NF (No Partial Dependencies)", "3NF (No Transitive Dependencies)"])
        with n1:
            st.markdown("""
            - Eliminated repeating item groups inside a single order row.
            - Every column holds a single atomic value (e.g., separate `order_items` rows per SKU).
            - Defined composite primary keys on bridge tables: `(store_id, product_id)` and `(order_id, product_id)`.
            """)
        with n2:
            st.markdown("""
            - Removed partial dependencies from composite keys.
            - Product names, prices, and categories live in `products` / `categories` — not duplicated in `order_items`.
            - `order_items` stores `unit_price_at_order` so historical invoices remain accurate even if current prices change.
            """)
        with n3:
            st.markdown("""
            - Removed transitive dependencies (e.g., `city` depends on `zone_id`, not `store_id` or `customer_id`).
            - Extracted `delivery_zones` and `categories` into dedicated lookup tables.
            - Zero update, insert, or delete anomalies remain across all 12 tables.
            """)

        with st.expander("📋 Key Business Rules & Constraints"):
            st.markdown("""
            - **1-to-Many:** One `delivery_zone` contains one or more `dark_stores` and serves zero or more `customers`.
            - **Many-to-Many (via Bridges):** `dark_stores` ↔ `products` via `store_inventory`; `orders` ↔ `products` via `order_items`.
            - **1-to-0..1:** An `order` has at most one `delivery` record (cancelled orders have zero delivery records).
            - **Data Integrity:** `CHECK` constraints enforce `stock_qty >= 0`, `qty > 0`, `rider_rating BETWEEN 1 AND 5`, and valid timestamp ordering.
            """)

    with tab_diagrams:
        html_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "index.html")
        if os.path.exists(html_path):
            cleaned_html = load_clean_html(html_path)
            components.html(cleaned_html, height=1050, scrolling=True)
        else:
            st.info(
                "To render your interactive SVG DFDs & Crow's Foot ERD here, make sure `index.html` "
                "is in the same root folder as `streamlit_app.py`."
            )

# =========================================================
# Page 3: Live SQL Query Runner (All 10 Managerial Queries)
# =========================================================
elif page == "runner":
    st.subheader("Run Any of the 10 Managerial SQL Queries Live")
    choice = st.selectbox("Select a business question:", list(QUERIES.keys()))
    q = QUERIES[choice]
    st.info(f"**Managerial Insight:** {q['insight']}")
    st.code(q["sql"], language="sql")

    if st.button("▶ Execute Query", type="primary"):
        df = pd.read_sql_query(q["sql"], conn)
        st.success(f"Returned {len(df)} rows.")
        st.dataframe(df, use_container_width=True)

# =========================================================
# Page 4: Table Browser (All 12 Tables)
# =========================================================
elif page == "browser":
    st.subheader("Inspect the 12 Normalized 3NF Tables")
    tables = pd.read_sql_query(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name;",
        conn,
    )["name"].tolist()
    selected = st.selectbox("Choose a table:", tables)
    df = pd.read_sql_query(f"SELECT * FROM {selected};", conn)
    st.caption(f"Showing all **{len(df)} rows** from `{selected}`")
    st.dataframe(df, use_container_width=True)

# =========================================================
# Page 5: Custom SQL Sandbox
# =========================================================
elif page == "sandbox":
    st.subheader("Write & Execute Your Own Read-Only SQL")
    default_sql = "SELECT status, COUNT(*) AS order_count, ROUND(AVG(total_amount), 2) AS avg_basket\nFROM orders\nGROUP BY status\nORDER BY order_count DESC;"
    user_sql = st.text_area("SQL Query (SELECT only):", value=default_sql, height=150)

    if st.button("▶ Run Custom SQL", type="primary"):
        cleaned = user_sql.strip().lower()
        if not cleaned.startswith(("select", "with")):
            st.error("Only read-only SELECT / WITH queries are allowed in the public sandbox.")
        else:
            try:
                res = pd.read_sql_query(user_sql, conn)
                st.success(f"Query succeeded — {len(res)} rows returned.")
                st.dataframe(res, use_container_width=True)
            except Exception as e:
                st.error(f"SQL Error: {e}")
