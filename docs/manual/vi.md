# Hướng dẫn sử dụng Stackvane

*[All languages · 所有語言](README.md)*

## Cài đặt

1. Tải `Stackvane.dmg` từ [Releases](https://github.com/jackie30O7/Stackvane/releases/latest), mở ra và kéo **Stackvane** vào lối tắt Applications.
2. Stackvane chưa được Apple công chứng (ký bằng chứng chỉ tự ký), nên macOS chặn ở lần mở đầu. Mở một lần, rồi vào **Cài đặt hệ thống → Quyền riêng tư & Bảo mật** và bấm **Vẫn mở**.
3. Trình hướng dẫn quyền mở ở giữa màn hình. Làm lần lượt từ trên xuống.

Stackvane nằm trên thanh menu. Ứng dụng liệt kê mọi ứng dụng và gói trên máy Mac kèm nguồn, phiên bản và nhà phát triển, kiểm tra bản cập nhật và cài đặt giúp bạn.

## Đèn trên thanh menu
- **Xanh lá**: mọi thứ đã mới nhất. **Đỏ**: có bản cập nhật. **Xanh lơ**: đang cập nhật. **Rỗng**: đang kiểm tra, hoặc chưa kiểm tra.
- Bấm vào đèn để mở bảng.

## Bảng trên thanh menu
- Liệt kê mọi thứ có bản cập nhật. Cứ gõ để tìm kiếm.
- **↑ ↓** chọn mục, **Return** hoặc **bấm đúp** để cập nhật, **bấm chuột phải** để xem thêm thao tác, **⌘F** chuyển tới ô tìm kiếm.
- **Esc** bỏ chọn; nhấn lần nữa để đóng bảng.
- Bản cập nhật bắt đầu từ đây hiển thị tiến trình ngay trong bảng, không mở cửa sổ chính.

## Cửa sổ chính
- Thanh bên lọc theo nhóm hoặc nguồn. Có thể bấm vào các thẻ phía trên (bản cập nhật, cập nhật lớn, v.v.) để xem các mục của chúng.
- **⌘F**, **↑ ↓**, **Return**, **bấm đúp** và **bấm chuột phải** hoạt động như trong bảng. **Esc** bỏ chọn, sau đó xóa tìm kiếm.
- Giữ **⌘** hoặc **⇧** rồi nhấp để chọn nhiều mục; nhấn **Return** hoặc nút ở góc trên bên phải để chỉ cập nhật các mục đó.
- **Không cập nhật được** liệt kê các mục Stackvane không thể cập nhật, lý do nằm ở cột **Trạng thái**.
- Bấm tiêu đề cột (**Tên**, **Nguồn**, **Phiên bản** hoặc **Trạng thái**) để sắp xếp theo cột đó. Bấm lần nữa để đảo thứ tự.
- **Xuất danh sách…** trong menu **Sắp xếp và lọc** lưu danh sách đang xem thành tệp CSV để mở bằng Numbers hoặc Excel.

## Cập nhật
- Bản cập nhật chạy bên trong Stackvane với thanh tiến trình.
- Khi cần mật khẩu, Stackvane hỏi trong cửa sổ riêng. Mật khẩu chỉ được lưu nếu bạn chọn **Lưu vào Chuỗi khóa**.
- Một số ứng dụng phải thoát trước khi cập nhật. Stackvane sẽ hỏi bạn trước.
- Bấm chuột phải vào một mục và chọn **Bỏ qua phiên bản …** để không được nhắc về phiên bản đó nữa.
- Chọn **Không bao giờ hiện bản cập nhật** để ẩn mọi bản cập nhật của một mục. Hoàn tác trong Cài đặt › **Phiên bản đã bỏ qua**.
- Nhấp chuột phải vào một bản cập nhật và chọn **Có gì mới** để xem thay đổi trước khi cập nhật. Mục này chỉ hiện khi Stackvane biết trang đó.

## Cài đặt và gỡ bỏ
- Nhấp **+** ở đầu cửa sổ chính (hoặc nhấn **⌘N**) để mở **Cài đặt phần mềm**, rồi nhập tên hoặc dán địa chỉ GitHub để cài đặt bằng Homebrew.
- Nếu Homebrew không có, hãy dùng **Tìm tap riêng của tác giả**. Nguồn được hiển thị trước khi cài đặt và chỉ mục đó được tin cậy.
- Bật **Tìm cả trong App Store** để hiển thị cả kết quả từ App Store. Khi đó nội dung tìm kiếm được gửi đến Apple. Ứng dụng miễn phí được cài đặt tại đây; ứng dụng trả phí mở trong App Store. Cần công cụ miễn phí mas.
- **Ứng dụng khác của tác giả Stackvane** ở thanh bên liệt kê các ứng dụng khác của tác giả. Nếu máy Mac chưa có Homebrew, Stackvane sẽ đề nghị tải trình cài đặt chính thức.
- Để dùng trong Terminal, hãy bật **Dùng lệnh “stackvane” trong Terminal** trong Cài đặt › Cài đặt chung, rồi gõ `stackvane help`.
- Bấm biểu tượng thùng rác ở cuối hàng (hoặc bấm chuột phải, chọn **Gỡ cài đặt…**) để gỡ cài đặt. Ứng dụng được liệt kê cùng các tệp nó để lại; những mục đã chọn sẽ vào Thùng rác. Mục mà ứng dụng khác có thể dùng sẽ không được chọn sẵn. Dữ liệu iCloud và tài liệu của bạn không bị động đến. Không thể gỡ các mục Homebrew mà gói khác vẫn cần.
- Mỗi tệp đều cho biết vì sao được xem là của ứng dụng. Dữ liệu có thể chỉ có trên máy Mac này, như tin nhắn, dấu trang hoặc máy ảo, được liệt kê nhưng không được chọn sẵn. Sau khi gỡ cài đặt, hãy bấm **Đặt lại** trong cùng cửa sổ hoặc trong **Lịch sử cập nhật** để khôi phục tệp cho đến khi bạn làm trống Thùng rác. Ứng dụng do Homebrew xóa phải được cài đặt lại.

## Bản cập nhật lấy từ đâu
- **Trình quản lý gói**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts và tiện ích mở rộng VS Code. Ứng dụng từ Setapp, pip, Nix và conda chỉ được liệt kê và để công cụ riêng của chúng xử lý.
- **Ứng dụng tải từ web**: nguồn cập nhật của chính ứng dụng (Sparkle hoặc Electron), máy chủ của nhà phát triển, công thức cộng đồng OpenUpdater (đồng bộ mỗi ngày một lần), quy tắc Installomator và dữ liệu Homebrew Cask.
- **Ứng dụng tự làm** trong thư mục bạn chọn ở Cài đặt › Nguồn › Thư mục ứng dụng tự làm: được so với thư mục mã nguồn và các bản phát hành trên GitHub, Gitee, Codeberg, GitLab và các trang tương tự, rồi biên dịch lại từ mã nguồn.
- Nguồn chưa có gì được cài sẽ tắt, và tự bật khi có mục xuất hiện.

## Cài đặt
- **Phong cách**: chín giao diện cho cửa sổ Stackvane. **Mặc định** (mặc định) theo chế độ sáng hoặc tối và màu nhấn của Mac, giống Finder.
- **Cài đặt chung**: ngôn ngữ, mở khi đăng nhập và trình hướng dẫn quyền.
- **Kiểm tra cập nhật**: tần suất kiểm tra, kiểm tra khi mở, thông báo, tự cài bản cập nhật nhỏ cho công cụ lập trình (mặc định tắt), gói phụ thuộc của Homebrew và đồng bộ công thức cộng đồng.
- **Nguồn**: tắt một nguồn để ẩn nó khỏi danh sách, số bản cập nhật và đèn.
- **Lịch sử cập nhật**: đã cập nhật gì và khi nào.

## Quyền
- Trình hướng dẫn quyền mở ra lần đầu bạn chạy Stackvane. Sau này mở từ **Cài đặt › Cài đặt chung › Quyền…**.
- **Quản lý ứng dụng** cho phép Stackvane thay thế ứng dụng khi cập nhật. **Tự động hóa** cho phép thoát ứng dụng trước khi cập nhật. **Thông báo** báo cho bạn khi có bản cập nhật mới.
- **Truy cập toàn bộ ổ đĩa**: Cần để xóa mọi thứ ứng dụng để lại. Nếu không có quyền này, macOS không cho chạm vào dữ liệu của ứng dụng khác.
- Mỗi nút mở đúng trang trong Cài đặt hệ thống. Khi quyền đã bật sẽ hiện **Đã bật** màu xanh lá.

## Mẹo
- Nếu bạn đã đăng nhập GitHub CLI (`gh`), Stackvane dùng đăng nhập đó khi kiểm tra GitHub, nhờ vậy kiểm tra được nhiều lần hơn mỗi giờ.
- Gặp sự cố? Dùng **Cài đặt › Trợ giúp & hỗ trợ › Báo cáo sự cố…**.
