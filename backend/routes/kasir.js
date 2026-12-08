const express = require('express');
const pool = require('../db');
const authRequired = require('../middleware/auth');
const kasirRequired = require('../middleware/kasir');

const router = express.Router();
router.use(authRequired, kasirRequired);

const HOLD_MINUTES = 15; // batas waktu pembayaran (sama dengan reservasi dan pesanan)

// Pending yang melewati batas waktu dibatalkan dulu, supaya status yang tampil akurat
async function expireStale() {
  for (const table of ['reservations', 'orders']) {
    await pool.query(
      `UPDATE ${table} SET status = 'cancelled'
       WHERE status = 'pending'
         AND created_at < LOCALTIMESTAMP - INTERVAL '${HOLD_MINUTES} minutes'`
    );
  }
}

// Gabungan reservasi meja dan pesanan datang langsung dalam satu bentuk yang sama
const BASE = `
  WITH all_orders AS (
    SELECT 'reservation'::text AS kind, r.id, r.booking_code AS code, r.status,
           r.total_amount, r.created_at, r.notes,
           u.full_name AS customer_name, u.phone AS customer_phone,
           t.name AS table_name, t.area, r.guest_count,
           to_char(r.reservation_date, 'YYYY-MM-DD') AS reservation_date,
           to_char(r.reservation_time, 'HH24:MI') AS reservation_time,
           r.reservation_date AS day
    FROM reservations r
    JOIN users u ON u.id = r.user_id
    JOIN restaurant_tables t ON t.id = r.table_id
    UNION ALL
    SELECT 'order', o.id, o.order_code, o.status,
           o.total_amount, o.created_at, o.notes,
           u.full_name, u.phone,
           o.table_label, NULL, NULL, NULL, NULL,
           o.created_at::date
    FROM orders o
    JOIN users u ON u.id = o.user_id
  )
  SELECT a.kind, a.id, a.code, a.status, a.total_amount, a.notes,
         a.customer_name, a.customer_phone, a.table_name, a.area, a.guest_count,
         a.reservation_date, a.reservation_time,
         COALESCE(a.reservation_time, to_char(a.created_at, 'HH24:MI')) AS time_label,
         to_char(a.created_at, 'HH24:MI') AS created_time,
         to_char(a.created_at, 'YYYY-MM-DD') AS created_date,
         p.method AS payment_method, p.status AS payment_status,
         to_char(p.paid_at, 'HH24:MI') AS paid_time,
         CASE WHEN a.status = 'pending'
              THEN GREATEST(0, EXTRACT(EPOCH FROM (a.created_at + INTERVAL '${HOLD_MINUTES} minutes' - LOCALTIMESTAMP))::int)
         END AS expires_in
  FROM all_orders a
  LEFT JOIN LATERAL (
    SELECT method, status, paid_at FROM payments
    WHERE (a.kind = 'reservation' AND reservation_id = a.id)
       OR (a.kind = 'order' AND order_id = a.id)
    ORDER BY id DESC LIMIT 1
  ) p ON TRUE
`;

function normalize(row) {
  return { ...row, total_amount: Number(row.total_amount) };
}

// GET /api/kasir/dashboard?date=today|all|YYYY-MM-DD
// today = reservasi untuk hari ini + pesanan datang langsung yang dibuat hari ini
router.get('/dashboard', async (req, res) => {
  try {
    const q = (req.query.date || 'today').toString();
    let day = null;
    if (q === 'today') {
      const r = await pool.query("SELECT to_char(CURRENT_DATE, 'YYYY-MM-DD') AS d");
      day = r.rows[0].d;
    } else if (q !== 'all') {
      if (!/^\d{4}-\d{2}-\d{2}$/.test(q)) {
        return res.status(400).json({ message: 'date harus today, all, atau YYYY-MM-DD' });
      }
      day = q;
    }

    await expireStale();
    const result = await pool.query(
      `${BASE}
       WHERE ($1::date IS NULL OR a.day = $1::date)
       ORDER BY (a.status = 'pending') DESC, a.created_at DESC`,
      [day]
    );
    const orders = result.rows.map(normalize);

    const paid = orders.filter((o) => o.status === 'paid');
    const summary = {
      total: orders.length,
      pending: orders.filter((o) => o.status === 'pending').length,
      paid: paid.length,
      cancelled: orders.filter((o) => o.status === 'cancelled').length,
      reservations: orders.filter((o) => o.kind === 'reservation').length,
      walk_ins: orders.filter((o) => o.kind === 'order').length,
      revenue: paid.reduce((sum, o) => sum + o.total_amount, 0),
    };
    res.json({ date: day, summary, orders });
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

// GET /api/kasir/orders/:kind/:id   (kind = reservation | order)
router.get('/orders/:kind/:id', async (req, res) => {
  const { kind } = req.params;
  const id = parseInt(req.params.id, 10);
  if (!['reservation', 'order'].includes(kind) || !id) {
    return res.status(400).json({ message: 'kind harus reservation atau order, id harus angka' });
  }
  try {
    await expireStale();
    const head = await pool.query(
      `SELECT * FROM (${BASE}) x WHERE x.kind = $1 AND x.id = $2`,
      [kind, id]
    );
    if (head.rows.length === 0) return res.status(404).json({ message: 'Data tidak ditemukan' });

    const itemsSql = kind === 'reservation'
      ? `SELECT m.name, i.quantity, i.price, i.note FROM reservation_items i
         JOIN menu_items m ON m.id = i.menu_item_id WHERE i.reservation_id = $1 ORDER BY i.id`
      : `SELECT m.name, i.quantity, i.price, i.note FROM order_items i
         JOIN menu_items m ON m.id = i.menu_item_id WHERE i.order_id = $1 ORDER BY i.id`;
    const items = (await pool.query(itemsSql, [id])).rows.map((i) => ({
      name: i.name, quantity: i.quantity, price: Number(i.price), note: i.note,
    }));

    const order = normalize(head.rows[0]);
    const subtotal = items.reduce((s, i) => s + i.price * i.quantity, 0);
    res.json({
      order,
      items,
      subtotal,
      fee: Math.max(0, order.total_amount - subtotal),
    });
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

module.exports = router;
