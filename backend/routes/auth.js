const express = require('express');
const jwt = require('jsonwebtoken');
const pool = require('../db');
const authRequired = require('../middleware/auth');

const router = express.Router();

// Ubah 0812... atau +62812... menjadi 62812...
function normalizePhone(phone) {
  let p = String(phone || '').replace(/\D/g, '');
  if (p.startsWith('0')) p = '62' + p.slice(1);
  return p;
}

function validPhone(p) {
  return /^62\d{9,13}$/.test(p);
}

// Buat OTP 6 digit, berlaku 5 menit
async function createOtp(phone) {
  const code = String(Math.floor(100000 + Math.random() * 900000));
  await pool.query('UPDATE otp_codes SET used = TRUE WHERE phone = $1 AND used = FALSE', [phone]);
  await pool.query(
    `INSERT INTO otp_codes (phone, code, expires_at)
     VALUES ($1, $2, NOW() + INTERVAL '5 minutes')`,
    [phone, code]
  );
  console.log(`[OTP] ${phone} -> ${code}`);
  return code;
}

function signToken(user) {
  return jwt.sign({ id: user.id, phone: user.phone }, process.env.JWT_SECRET, { expiresIn: '7d' });
}

// ---------- Login nomor telepon ----------

// 1. Daftar
router.post('/register', async (req, res) => {
  try {
    const full_name = (req.body.full_name || '').trim();
    const phone = normalizePhone(req.body.phone);

    if (!full_name) return res.status(400).json({ message: 'Nama wajib diisi' });
    if (!validPhone(phone)) return res.status(400).json({ message: 'Nomor telepon tidak valid' });

    const existing = await pool.query('SELECT * FROM users WHERE phone = $1', [phone]);
    if (existing.rows.length > 0 && existing.rows[0].is_verified) {
      return res.status(409).json({ message: 'Nomor sudah terdaftar, silakan masuk' });
    }

    if (existing.rows.length > 0) {
      await pool.query('UPDATE users SET full_name = $1 WHERE phone = $2', [full_name, phone]);
    } else {
      await pool.query('INSERT INTO users (full_name, phone) VALUES ($1, $2)', [full_name, phone]);
    }

    const code = await createOtp(phone);
    res.status(201).json({ message: 'OTP dikirim', phone, otp_dev: code });
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

// 2. Verifikasi OTP (dipakai untuk daftar dan masuk)
router.post('/verify-otp', async (req, res) => {
  try {
    const phone = normalizePhone(req.body.phone);
    const code = String(req.body.code || '').trim();

    const otp = await pool.query(
      `SELECT * FROM otp_codes
       WHERE phone = $1 AND code = $2 AND used = FALSE AND expires_at > NOW()
       ORDER BY id DESC LIMIT 1`,
      [phone, code]
    );
    if (otp.rows.length === 0) {
      return res.status(400).json({ message: 'Kode OTP salah atau sudah kedaluwarsa' });
    }

    await pool.query('UPDATE otp_codes SET used = TRUE WHERE id = $1', [otp.rows[0].id]);

    // Cek apakah ini verifikasi pertama (akun baru)
    const before = await pool.query('SELECT is_verified FROM users WHERE phone = $1', [phone]);
    const firstTime = before.rows.length > 0 && !before.rows[0].is_verified;

    const userResult = await pool.query(
      'UPDATE users SET is_verified = TRUE WHERE phone = $1 RETURNING *',
      [phone]
    );
    if (userResult.rows.length === 0) {
      return res.status(404).json({ message: 'User tidak ditemukan' });
    }

    const user = userResult.rows[0];

    if (firstTime) {
      await pool.query(
        'INSERT INTO notifications (user_id, title, message) VALUES ($1, $2, $3)',
        [user.id, 'Selamat datang!', 'Akun Anda sudah aktif. Yuk pilih meja dan reservasi sekarang.']
      );
    }
    await pool.query(
      'INSERT INTO notifications (user_id, title, message) VALUES ($1, $2, $3)',
      [user.id, 'Login berhasil', 'Anda berhasil masuk ke akun Kenneth Resto dari perangkat ini.']
    );

    res.json({ message: 'Verifikasi berhasil', token: signToken(user), user });
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

// 3. Masuk (kirim OTP ke user yang sudah terdaftar)
router.post('/login', async (req, res) => {
  try {
    const phone = normalizePhone(req.body.phone);
    if (!validPhone(phone)) return res.status(400).json({ message: 'Nomor telepon tidak valid' });

    const user = await pool.query('SELECT * FROM users WHERE phone = $1 AND is_verified = TRUE', [phone]);
    if (user.rows.length === 0) {
      return res.status(404).json({ message: 'Nomor belum terdaftar, silakan daftar' });
    }

    const code = await createOtp(phone);
    res.json({ message: 'OTP dikirim', phone, otp_dev: code });
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

// ---------- Login Google dan Facebook ----------

// Verifikasi ID token Google lewat endpoint resmi Google
async function verifyGoogleToken(idToken) {
  if (!process.env.GOOGLE_CLIENT_ID) {
    throw new Error('Login Google belum dikonfigurasi di server');
  }
  const r = await fetch(
    'https://oauth2.googleapis.com/tokeninfo?id_token=' + encodeURIComponent(idToken)
  );
  if (!r.ok) throw new Error('Token Google tidak valid atau sudah kedaluwarsa');
  const info = await r.json();

  if (info.aud !== process.env.GOOGLE_CLIENT_ID) {
    throw new Error('Token Google bukan untuk aplikasi ini');
  }
  if (!['accounts.google.com', 'https://accounts.google.com'].includes(info.iss)) {
    throw new Error('Penerbit token Google tidak valid');
  }
  const verified = info.email_verified === true || info.email_verified === 'true';
  return { id: info.sub, name: info.name, email: verified ? info.email : null };
}

// Verifikasi access token Facebook: pastikan token milik aplikasi ini, lalu ambil profil
async function verifyFacebookToken(accessToken) {
  const appId = process.env.FACEBOOK_APP_ID;
  const appSecret = process.env.FACEBOOK_APP_SECRET;
  if (!appId || !appSecret) {
    throw new Error('Login Facebook belum dikonfigurasi di server');
  }
  const appToken = `${appId}|${appSecret}`;

  const dbg = await fetch(
    'https://graph.facebook.com/debug_token?input_token=' +
      encodeURIComponent(accessToken) +
      '&access_token=' +
      encodeURIComponent(appToken)
  );
  const d = (await dbg.json()).data;
  if (!d || !d.is_valid || String(d.app_id) !== String(appId)) {
    throw new Error('Token Facebook tidak valid');
  }

  const me = await fetch(
    'https://graph.facebook.com/me?fields=id,name,email&access_token=' +
      encodeURIComponent(accessToken)
  );
  const p = await me.json();
  if (!p.id || String(p.id) !== String(d.user_id)) {
    throw new Error('Profil Facebook tidak dapat dibaca');
  }
  return { id: p.id, name: p.name, email: p.email || null };
}

// Cari atau buat akun berdasarkan id penyedia, lalu kembalikan token aplikasi
async function socialSignIn(provider, profile) {
  const col = provider === 'google' ? 'google_id' : 'facebook_id';
  const label = provider === 'google' ? 'Login dengan Google' : 'Login dengan Facebook';
  const found = await pool.query(`SELECT * FROM users WHERE ${col} = $1`, [profile.id]);
  let user = found.rows[0];
  let firstTime = false;

  if (!user) {
    const ins = await pool.query(
      `INSERT INTO users (full_name, email, ${col}, auth_provider, is_verified)
       VALUES ($1, $2, $3, $4, TRUE)
       RETURNING *`,
      [profile.name || 'Pengguna', profile.email, profile.id, label]
    );
    user = ins.rows[0];
    firstTime = true;
  }

  if (firstTime) {
    await pool.query(
      'INSERT INTO notifications (user_id, title, message) VALUES ($1, $2, $3)',
      [user.id, 'Selamat datang!', 'Akun Anda sudah aktif. Yuk pilih meja dan reservasi sekarang.']
    );
  }
  await pool.query(
    'INSERT INTO notifications (user_id, title, message) VALUES ($1, $2, $3)',
    [user.id, 'Login berhasil', 'Anda berhasil masuk ke akun Kenneth Resto dari perangkat ini.']
  );

  return { message: 'Login berhasil', token: signToken(user), user };
}

router.post('/google', async (req, res) => {
  try {
    const idToken = String(req.body.id_token || '');
    if (!idToken) return res.status(400).json({ message: 'id_token wajib diisi' });
    const profile = await verifyGoogleToken(idToken);
    res.json(await socialSignIn('google', profile));
  } catch (err) {
    res.status(401).json({ message: err.message });
  }
});

router.post('/facebook', async (req, res) => {
  try {
    const accessToken = String(req.body.access_token || '');
    if (!accessToken) return res.status(400).json({ message: 'access_token wajib diisi' });
    const profile = await verifyFacebookToken(accessToken);
    res.json(await socialSignIn('facebook', profile));
  } catch (err) {
    res.status(401).json({ message: err.message });
  }
});

// 4. Data user yang sedang login
router.get('/me', authRequired, async (req, res) => {
  try {
    const result = await pool.query('SELECT * FROM users WHERE id = $1', [req.user.id]);
    if (result.rows.length === 0) return res.status(404).json({ message: 'User tidak ditemukan' });
    res.json(result.rows[0]);
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

module.exports = router;