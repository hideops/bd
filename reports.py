queries = [
    """
    SELECT *
    FROM catalog
    WHERE quantity<10
    ORDER BY quantity
    """,
    """
    SELECT c.id,c.name,count(o.id) orders
    FROM customers c
    LEFT JOIN orders o ON o.customer_id=c.id AND o.status='paid'
    GROUP BY c.id
    HAVING count(o.id)<2
    ORDER BY orders,c.id
    """,
    """
    SELECT *
    FROM products p
    WHERE NOT EXISTS(SELECT 1
    FROM order_items i
    WHERE i.product_id=p.id)
    """,
    """
    SELECT *
    FROM order_totals
    WHERE status='new'
    ORDER BY id
    """,
    """
    SELECT *
    FROM sales_daily
    ORDER BY day
    """,
    """
    SELECT o.id,d.address
    FROM orders o
    JOIN deliveries d ON d.order_id=o.id
    WHERE o.status='paid' AND d.status='pending'
    """,
    """
    WITH sales AS (SELECT p.category_id,p.id,p.name,sum(i.quantity*i.price) revenue
    FROM products p
    JOIN order_items i ON i.product_id=p.id
    JOIN orders o ON o.id=i.order_id
    WHERE o.status='paid'
    GROUP BY p.id), ranked AS (SELECT *,rank() OVER(PARTITION BY category_id
    ORDER BY revenue DESC) position
    FROM sales) SELECT *
    FROM ranked
    WHERE position<=3
    """,
    """
    WITH monthly AS (SELECT date_trunc('month',o.created_at) AS month,sum(t.total) revenue
    FROM orders o
    JOIN order_totals t USING(id)
    WHERE o.status='paid'
    GROUP BY 1), changes AS (SELECT *,lag(revenue) OVER(ORDER BY month) previous
    FROM monthly) SELECT *,revenue-previous difference
    FROM changes
    ORDER BY month
    """,
]
