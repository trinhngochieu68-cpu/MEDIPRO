# MEDIPRO

Ứng dụng Flutter dùng API Node.js và MySQL để lưu tài khoản bệnh nhân, hồ sơ, chuyên khoa, bác sĩ, lịch hẹn và nhật ký thao tác.

## Chạy trên Android Emulator

Cần Flutter SDK theo `pubspec.yaml`, Node.js 24 trở lên và MySQL 8.0.29 trở lên. Backend dùng thư viện MySQL2. [Tài liệu MySQL2](https://sidorares.github.io/node-mysql2/docs/documentation/promise-wrapper)

Từ thư mục dự án, cài thư viện backend lần đầu rồi chạy lệnh khởi động chung.

```powershell
npm --prefix backend ci
powershell -ExecutionPolicy Bypass -File backend/start-local.ps1 -WithApps
```

Lệnh bật API nếu cần và mở hai tab để đăng nhập đồng thời với hai tài khoản nhân viên. Mặc định, tab quản trị dùng `http://127.0.0.1:8080/staff/` và tab bác sĩ dùng `http://localhost:8080/staff/`. Lệnh dùng Android Emulator đang chạy hoặc mở máy ảo đầu tiên trong Android Studio Device Manager, sau đó chạy ứng dụng bệnh nhân bằng Flutter. Hãy tạo ít nhất một máy ảo trong Device Manager trước khi chạy lần đầu.

Giữ terminal mở khi sử dụng. Nhấn `q` trong terminal để thoát phiên Flutter và dừng API nếu API được phiên này khởi động. Để chạy riêng API và mở ứng dụng thủ công từ Android Studio, bỏ `-WithApps` khỏi lệnh trên. Bản debug mặc định gọi `http://10.0.2.2:8080` để truy cập backend trên máy phát triển. [Tài liệu mạng Android Emulator](https://developer.android.com/studio/run/emulator-networking-address)

Kiểm tra API đang chạy bằng `Invoke-RestMethod http://127.0.0.1:8080/health`. Có thể đổi địa chỉ API trong Flutter bằng `--dart-define=CLINIC_API_URL=<url>`. Bản release yêu cầu URL HTTPS.

## Quên mật khẩu bệnh nhân

Trên màn hình đăng nhập, chọn **Quên mật khẩu?**, nhập email đã đăng ký, rồi nhập mã 6 chữ số và mật khẩu mới. Mã hết hạn sau 10 phút và được dùng một lần. Sau khi đổi mật khẩu, các phiên đăng nhập cũ của tài khoản sẽ hết hiệu lực.

Để bật gửi email, điền `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS` và `SMTP_FROM` trong `backend/.env` theo thông tin của dịch vụ gửi thư. Dùng địa chỉ gửi đã được dịch vụ SMTP cho phép. Cổng 587 dùng STARTTLS và cổng 465 dùng TLS ngay khi kết nối. [Tài liệu cấu hình SMTP](https://nodemailer.com/smtp)

Nếu tệp chưa có `PASSWORD_RESET_SECRET`, tạo một khóa bằng lệnh sau rồi lưu kết quả vào biến đó trong `backend/.env`. Giữ khóa trong cấu hình backend và dùng cùng khóa nếu chạy nhiều phiên bản API.

```powershell
node -e "console.log(require('node:crypto').randomBytes(32).toString('hex'))"
```

Khởi động lại API sau khi cập nhật cấu hình. Backend tự tạo bảng lưu mã khi khởi động.

## Cổng quản trị và bác sĩ

Khởi động backend rồi mở [cổng nhân viên trên máy tính](http://127.0.0.1:8080/staff/). Cổng web và ứng dụng bệnh nhân dùng chung MySQL. Danh mục **Khoa/phòng** cũng là danh mục **Chuyên khoa** bệnh nhân dùng khi tìm bác sĩ.

Cổng nhân viên dùng React. Lệnh `npm --prefix backend ci` tự dựng bản web. Sau khi sửa mã React, chạy `npm --prefix backend run build:web` rồi tải lại trang.

Tải lại cổng nhân viên sẽ kết thúc phiên web hiện tại và đưa người dùng về màn hình đăng nhập. Ứng dụng bệnh nhân mở màn hình đăng nhập khi khởi động lại.

- **Quản trị viên** thêm hoặc sửa bác sĩ và quản lý khoa/phòng. Có thể tạo hồ sơ bác sĩ mà vẫn để trống email và mật khẩu. Để cấp tài khoản ngay hoặc qua mục **Sửa** sau này, nhập cả email và mật khẩu. **Khóa tài khoản** kết thúc phiên đăng nhập của bác sĩ và giữ nguyên hồ sơ, lịch hẹn và khả năng đặt lịch của bệnh nhân. **Mở khóa** cho phép bác sĩ đăng nhập lại bằng tài khoản cũ. Để xóa khoa/phòng, chuyển các bác sĩ đang hoạt động sang khoa/phòng khác trước.
- **Bác sĩ** chỉ xem lịch được đặt cho mình. Lịch vừa xác nhận xuất hiện trong **Danh sách khám bệnh**, xếp theo ngày và giờ hẹn từ sớm đến muộn. **Lập bệnh án** dùng được trước ngày hẹn và trong ngày hẹn theo giờ Việt Nam. Từ giờ hẹn đến hết ngày hẹn, bác sĩ có thể chọn **Không đến khám** để chuyển lịch sang **Đã hủy**. Sau ngày hẹn, hệ thống tự hủy các lịch còn chưa khám. Lưu bệnh án chuyển lịch sang **Đã khám**. Bệnh án đã lưu có thể mở lại bằng **Lịch hẹn → Xem bệnh án**.
- **Tài khoản bệnh nhân** nằm trong mục **Quản lý bệnh nhân** của cổng admin. Admin có thể tìm theo tên, email hoặc số điện thoại, xem hồ sơ và xóa vĩnh viễn tài khoản. Bệnh nhân tự sửa hồ sơ trong **Thông tin cá nhân → Chỉnh sửa thông tin** hoặc tự xóa tài khoản bằng mật khẩu hiện tại. Khi xóa, hệ thống kết thúc các phiên đăng nhập, hủy lịch chưa khám sắp tới, xóa nội dung bệnh án và gỡ thông tin nhận dạng khỏi lịch sử khám.

Khi thêm hoặc sửa hồ sơ trong **Quản lý bác sĩ**, quản trị viên chọn vị trí **Bác sĩ**, **Y tá** hoặc **Điều dưỡng**. Vị trí hiển thị trong danh sách của quản trị viên và trong danh sách bác sĩ của bệnh nhân. Màn hình **Chọn bác sĩ** cập nhật mỗi lần mở và chỉ liệt kê người có vị trí **Bác sĩ** đã được cấp tài khoản.

Trong mục **Bệnh án** trên thanh điều hướng, bệnh nhân xem lịch sử khám, mở bệnh án của mình, gửi đánh giá từ 1 đến 5 sao cho từng buổi đã khám và xem lại điểm đã gửi. Danh sách bác sĩ hiển thị điểm đánh giá trung bình. Khi xóa tài khoản bệnh nhân, các đánh giá của tài khoản đó được gỡ khỏi điểm trung bình.

Tạo admin cho một cơ sở dữ liệu mới bằng lệnh dưới đây. Lệnh tạo mật khẩu ngẫu nhiên và hiển thị một lần. Thêm `--reset` để cấp mật khẩu mới và kết thúc các phiên đăng nhập cũ của admin đó.

```powershell
node --env-file=backend/.env backend/create-admin.mjs admin@medipro.local
```

Mặc định cổng nghe trên địa chỉ nội bộ của máy chạy backend. Khi triển khai cho các máy khác trong phòng khám, đặt cổng sau HTTPS và cấu hình `CLINIC_SECURE_COOKIES=1`.

## Kết nối MySQL

Máy phát triển đã có một MySQL dành riêng cho dự án tại `127.0.0.1:3307`, dùng cơ sở dữ liệu `medipro` và tài khoản `clinic_app`. Thông tin kết nối nằm trong `backend/.env`, được Git bỏ qua. Để xem dữ liệu trên MySQL Workbench, dùng host, cổng và tài khoản này. Mật khẩu trong URL dùng mã hóa URL, ví dụ `%21` biểu diễn ký tự `!`.

Trên máy khác, tạo cơ sở dữ liệu `medipro` với bộ ký tự `utf8mb4` và tạo tài khoản dành cho ứng dụng có quyền `SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES, TRIGGER` trên cơ sở dữ liệu đó. Sao chép `backend/.env.example` thành `backend/.env` rồi cập nhật `MYSQL_URL`. Với kết nối dùng TLS, cấu hình `MYSQL_CA_FILE`. Nếu dùng xác thực RSA trên máy cục bộ, cấu hình `MYSQL_SERVER_PUBLIC_KEY` trỏ tới khóa công khai của đúng máy chủ. Khởi động API bằng `node --env-file=backend/.env backend/server.mjs`.

## Nhập dữ liệu SQLite và kiểm thử

Dữ liệu cũ từ `backend/data/clinic.sqlite` đã được nhập vào MySQL trên máy này. Tệp gốc được giữ để đối chiếu. Để nhập tệp SQLite khác trên một máy khác, dùng cơ sở dữ liệu MySQL trống và chạy lệnh dưới đây trước khi khởi động API lần đầu. Có thể thêm đường dẫn tệp SQLite làm đối số cuối.

```powershell
node --env-file=backend/.env backend/import-sqlite.mjs
```

Lịch hẹn dùng giờ Việt Nam. Khi cần tải lại dữ liệu từ máy chủ, kéo Trang chủ xuống.

Kiểm thử tích hợp cần `MYSQL_TEST_URL` trỏ đến máy chủ MySQL dùng để kiểm thử với quyền tạo và xóa cơ sở dữ liệu kiểm thử riêng. Máy này lưu cấu hình đó trong `backend/data/mysql-admin.env`.

```powershell
node --env-file-if-exists=backend/data/mysql-admin.env --test backend/*.test.mjs
flutter test
```
