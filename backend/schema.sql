CREATE TABLE IF NOT EXISTS clinic_metadata (
  name VARCHAR(64) PRIMARY KEY
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS specialties (
  id INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(100) NOT NULL UNIQUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS doctors (
  id INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  specialty_id INT UNSIGNED NOT NULL,
  full_name VARCHAR(100) NOT NULL,
  position ENUM('doctor', 'nurse', 'nursing_staff') NOT NULL DEFAULT 'doctor',
  degree VARCHAR(100) NOT NULL,
  experience VARCHAR(100) NOT NULL,
  hospital VARCHAR(150) NOT NULL,
  rating DOUBLE NOT NULL CHECK (rating BETWEEN 0 AND 5),
  image VARCHAR(500) NOT NULL DEFAULT '',
  FOREIGN KEY (specialty_id) REFERENCES specialties(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS patients (
  id INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  full_name VARCHAR(100) NOT NULL,
  email VARCHAR(254) COLLATE utf8mb4_0900_as_ci NOT NULL UNIQUE,
  phone VARCHAR(10) NOT NULL,
  password_hash CHAR(161) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  gender VARCHAR(40) NOT NULL DEFAULT '',
  date_of_birth DATE,
  address VARCHAR(250) NOT NULL DEFAULT ''
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS sessions (
  token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  patient_id INT UNSIGNED NOT NULL,
  expires_at BIGINT UNSIGNED NOT NULL,
  INDEX (expires_at),
  FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS patient_password_resets (
  patient_id INT UNSIGNED PRIMARY KEY,
  code_hash BINARY(32) NOT NULL,
  expires_at BIGINT UNSIGNED NOT NULL,
  resend_at BIGINT UNSIGNED NOT NULL,
  failed_attempts TINYINT UNSIGNED NOT NULL DEFAULT 0,
  FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS appointments (
  id INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  patient_id INT UNSIGNED,
  doctor_id INT UNSIGNED NOT NULL,
  exam_date DATE NOT NULL,
  exam_time TIME NOT NULL,
  reason VARCHAR(500) NOT NULL,
  status VARCHAR(50) NOT NULL DEFAULT 'Chờ xác nhận',
  FOREIGN KEY (patient_id) REFERENCES patients(id),
  FOREIGN KEY (doctor_id) REFERENCES doctors(id),
  UNIQUE (doctor_id, exam_date, exam_time),
  UNIQUE (patient_id, exam_date, exam_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS medical_records (
  appointment_id INT UNSIGNED PRIMARY KEY,
  symptoms VARCHAR(800) NOT NULL,
  diagnosis VARCHAR(800) NOT NULL,
  care_plan VARCHAR(1000) NOT NULL,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  FOREIGN KEY (appointment_id) REFERENCES appointments(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS appointment_ratings (
  appointment_id INT UNSIGNED PRIMARY KEY,
  stars TINYINT UNSIGNED NOT NULL CHECK (stars BETWEEN 1 AND 5),
  FOREIGN KEY (appointment_id) REFERENCES appointments(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS activity_log (
  id INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  patient_id INT UNSIGNED NOT NULL,
  action VARCHAR(50) NOT NULL,
  appointment_id INT UNSIGNED,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  FOREIGN KEY (patient_id) REFERENCES patients(id),
  FOREIGN KEY (appointment_id) REFERENCES appointments(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TRIGGER IF NOT EXISTS log_registration AFTER INSERT ON patients FOR EACH ROW
  INSERT INTO activity_log (patient_id, action)
  SELECT NEW.id, 'register' WHERE COALESCE(@clinic_import, 0) = 0;

CREATE TRIGGER IF NOT EXISTS log_profile_update AFTER UPDATE ON patients FOR EACH ROW
  INSERT INTO activity_log (patient_id, action)
  SELECT NEW.id, 'profile_update' WHERE COALESCE(@clinic_import, 0) = 0 AND (
    CAST(OLD.full_name AS BINARY) <> CAST(NEW.full_name AS BINARY) OR
    OLD.phone <> NEW.phone OR CAST(OLD.gender AS BINARY) <> CAST(NEW.gender AS BINARY) OR
    NOT (OLD.date_of_birth <=> NEW.date_of_birth) OR
    CAST(OLD.address AS BINARY) <> CAST(NEW.address AS BINARY)
  );

CREATE TRIGGER IF NOT EXISTS log_booking AFTER INSERT ON appointments FOR EACH ROW
  INSERT INTO activity_log (patient_id, action, appointment_id)
  SELECT NEW.patient_id, 'book', NEW.id WHERE COALESCE(@clinic_import, 0) = 0;

CREATE TRIGGER IF NOT EXISTS log_appointment_update AFTER UPDATE ON appointments FOR EACH ROW
  INSERT INTO activity_log (patient_id, action, appointment_id)
  SELECT NEW.patient_id, 'appointment_update', NEW.id WHERE COALESCE(@clinic_import, 0) = 0;
