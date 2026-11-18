ALTER TABLE users ALTER COLUMN auth_provider TYPE VARCHAR(50);
ALTER TABLE users ALTER COLUMN auth_provider SET DEFAULT 'Login dengan Nomor Telepon';

UPDATE users SET auth_provider = 'Login dengan Nomor Telepon'
  WHERE auth_provider IS NULL OR auth_provider = 'phone';
UPDATE users SET auth_provider = 'Login dengan Google' WHERE auth_provider = 'google';
UPDATE users SET auth_provider = 'Login dengan Facebook' WHERE auth_provider = 'facebook';