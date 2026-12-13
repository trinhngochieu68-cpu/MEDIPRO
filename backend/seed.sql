INSERT INTO specialties (id, name) VALUES
  (1, 'Tim mạch'), (2, 'Da liễu'), (3, 'Nhi khoa'), (4, 'Thần kinh');

INSERT INTO doctors (id, specialty_id, full_name, degree, experience, hospital, rating) VALUES
  (1, 1, 'Nguyễn Hoàng Minh', 'Tiến sĩ', '15 năm kinh nghiệm', 'Bệnh viện MEDIPRO', 4.9),
  (2, 2, 'Trần Thị Thu Hà', 'Thạc sĩ', '10 năm kinh nghiệm', 'Bệnh viện MEDIPRO', 4.8),
  (3, 3, 'Phạm Đức Anh', 'Bác sĩ chuyên khoa I', '8 năm kinh nghiệm', 'Bệnh viện MEDIPRO', 4.7),
  (4, 4, 'Lê Minh Tuấn', 'Tiến sĩ', '12 năm kinh nghiệm', 'Bệnh viện MEDIPRO', 4.9),
  (5, 1, 'Đỗ Ngọc Lan', 'Thạc sĩ', '7 năm kinh nghiệm', 'Bệnh viện MEDIPRO', 4.6);
