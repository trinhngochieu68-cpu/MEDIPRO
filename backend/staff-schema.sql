CREATE TABLE IF NOT EXISTS staff_accounts (
  id INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  role ENUM('admin', 'doctor') NOT NULL,
  doctor_id INT UNSIGNED UNIQUE,
  email VARCHAR(254) COLLATE utf8mb4_0900_as_ci NOT NULL UNIQUE,
  password_hash CHAR(161) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  locked_at DATETIME DEFAULT NULL,
  CHECK ((role = 'admin' AND doctor_id IS NULL) OR (role = 'doctor' AND doctor_id IS NOT NULL)),
  FOREIGN KEY (doctor_id) REFERENCES doctors(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS staff_sessions (
  token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  staff_id INT UNSIGNED NOT NULL,
  expires_at BIGINT UNSIGNED NOT NULL,
  INDEX (expires_at),
  FOREIGN KEY (staff_id) REFERENCES staff_accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS staff_activity (
  id INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  staff_id INT UNSIGNED NOT NULL,
  action VARCHAR(50) NOT NULL,
  target_id INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  FOREIGN KEY (staff_id) REFERENCES staff_accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
