# Kiến trúc hệ thống OpenSchola

Cập nhật: 29/12/2026. Dành cho người mới vào dự án và người sửa phần chung của ba repo.

Đọc xong, bạn biết hệ thống gồm những phần nào, một request đi tới service nào, và mỗi service đọc được dữ liệu nào. Phần hạ tầng nằm trong repo này; `api`, `app`, `admin`, `cms` nằm ở hai repo còn lại.

## Cách đọc hình

| Ký hiệu | Ý nghĩa |
| --- | --- |
| Thẻ vạch xanh dương | Phần mềm của dự án, trên thiết bị hoặc trên VPS |
| Thẻ vạch xanh ngọc | Nơi lưu dữ liệu |
| Thẻ vạch xám, viền liền | Cổng vào, chạy trên VPS |
| Thẻ vạch xám, viền đứt | Nằm ngoài VPS |
| Khung nền nhạt, viền đứt | Nhóm các phần có cùng vai trò |
| Khung viền đậm | Ranh giới của VPS |
| Mũi tên liền | Gọi trực tiếp, từ bên gọi tới bên được gọi |
| Mũi tên đứt | Chạy nền hoặc theo lịch |
| Nhãn vàng | Chưa chốt |
| Ghi "dự kiến" | Đã chốt cách làm, chưa viết code |

Mũi tên chạm viền khung áp dụng cho mọi phần bên trong khung. Tên viết thường như `api`, `s3` là tên service thật trong Docker Compose.

## Trang 1: toàn hệ thống

Khi học sinh mở app hoặc khách đọc tin, request đi qua những đâu?

![Toàn hệ thống: thiết bị người dùng đi qua Cloudflare vào cloudflared trên VPS, tới cms, web, api rồi tới postgres và s3](previews/system-architecture-toan-he-thong.drawio.png)

*Hình 1. Trang "1. Toàn hệ thống".*

**Trang của `app` và `admin` nằm trên Cloudflare.** Hai phần này là file tĩnh, không chứa dữ liệu học sinh. Chỉ `/api` và `www` đi vào VPS.

**VPS không mở cổng.** `cloudflared` tự nối ra Cloudflare, nên người ngoài chỉ vào được qua Cloudflare. Đổi lại, Cloudflare nhìn thấy dữ liệu đi qua, trừ điểm số vì app đã mã hóa điểm trước khi gửi.

**Mỗi phần có lý do để tách.** `cms` tách khỏi `api` để lỗi ở trang công khai không mở đường vào dữ liệu lớp. `app` và `admin` tách khỏi `api` để sửa giao diện không phải deploy lại backend; vì vậy API phải tương thích ngược.

**`api` hỏi `cms` khi tìm đề thi công khai.** Học sinh tìm trong app thì thấy cả đề thi đã đăng trên trang công khai. `api` gọi thẳng `cms` trong mạng Docker, không đi vòng qua Cloudflare. Phần này là dự kiến, chưa viết code.

**Thông báo đẩy có thể thất lạc.** Học sinh luôn xem được mọi thay đổi trong app, kể cả khi không nhận thông báo.

## Trang 2: đường đi của request

Cùng một `api` nhận request từ hai host. Host nào được Access bảo vệ, host nào không?

![Đường đi của request: ba host www, app, admin chia theo path, phần nào qua Cloudflare Access và tới service nào](previews/system-architecture-duong-di-request.drawio.png)

*Hình 2. Trang "2. Đường đi của request".*

**Access chỉ chặn theo host và path.** Host `app` không qua Access nhưng cũng tới `api`. Người ngoài có thể gọi `/api/v1/admin` qua host này, nên `api` phải tự kiểm tra JWT của Access, rồi mới kiểm tra role.

**Ảnh công khai nằm dưới `/_emdash`.** EmDash gửi ảnh từ `/_emdash/api/media/file/`. Đường này phải được miễn Access, phần còn lại của `/_emdash` thì không.

Access được cấu hình trên trang của Cloudflare, xem [hướng dẫn](../../cloudflare.md#access). Luật chia host và path nằm trong repo và được smoke test kiểm tra.

## Trang 3: dữ liệu và sao lưu

Nếu `cms` bị chiếm quyền, kẻ tấn công đọc được gì?

![Dữ liệu và sao lưu: cms chỉ tới schola_cms và cms-media, api chỉ tới schola_api và class-files, và hỏi cms khi tìm đề thi công khai; hai database được xuất trước, thư mục tệp được chụp sau](previews/system-architecture-du-lieu-va-sao-luu.drawio.png)

*Hình 3. Trang "3. Dữ liệu và sao lưu".*

**Mỗi bên một tài khoản.** `cms` không có mật khẩu của `schola_api` và key của `class-files`, nên chỉ đọc được bài viết và ảnh của trang công khai.

**`api` cũng không đọc database của `cms`.** Khi tìm đề thi công khai, `api` gửi câu tìm sang `cms`. `cms` tự tìm không dấu và chỉ trả bài đã đăng, nên bản nháp không lọt sang app. Hai bên đổi cấu trúc database của mình mà không làm hỏng bên kia.

**Xuất database trước, chụp tệp sau.** Mỗi dòng trong database khi đó đều có tệp đi kèm. Làm ngược lại thì tệp vừa tải lên có thể có trong database mà không có trong bản sao lưu.

**Dữ liệu đã xóa không được quay lại.** Sau khi khôi phục, phải thực hiện lại các yêu cầu xóa đã nhận kể từ lúc tạo bản sao lưu.

Phần sao lưu chưa xây. Nơi lưu, lịch và thời hạn giữ chưa chốt.

## Nguồn

- Sơ đồ sửa được: [system-architecture.drawio](system-architecture.drawio)
- Trang 1 và 3: [`compose.postgres.yml`](../../../stacks/compose.postgres.yml), [`compose.s3.yml`](../../../stacks/compose.s3.yml), [kiến trúc hạ tầng](../../architecture.md)
- Trang 2: [`compose.cloudflared.yml`](../../../stacks/compose.cloudflared.yml), [Cloudflare](../../cloudflare.md)
- Quyết định về kiến trúc và stack: [issue #3](https://github.com/sciencelab-ltd/schola-portal-infra/issues/3), nối tiếp [issue #2](https://github.com/sciencelab-ltd/schola-portal-infra/issues/2#issuecomment-8179043860)
- Icon: Fluent UI System Icons của Microsoft, giấy phép MIT, xem [fluent.LICENSE.txt](fluent.LICENSE.txt)
