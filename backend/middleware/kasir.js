const pool = require('../db');

// Dipasang SETELAH authRequired. Peran dicek ke basis data pada setiap permintaan,
// sehingga perubahan peran langsung berlaku tanpa menunggu token kedaluwarsa.
module.exports = async function kasirRequired(req, res, next) {
  try {
    const result = await pool.query('SELECT role FROM users WHERE id = $1', [req.user.id]);
    if (!result.rows[0] || result.rows[0].role !== 'kasir') {
      return res.status(403).json({ message: 'Hanya untuk akun kasir' });
    }
    next();
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
};
