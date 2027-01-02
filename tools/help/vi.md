# Trợ giúp Stackvane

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
- **{{Can't update}}** liệt kê các mục Stackvane không thể cập nhật, lý do nằm ở cột **{{Status}}**.
- Bấm tiêu đề cột (**{{Name}}**, **{{Source}}**, **{{Version}}** hoặc **{{Status}}**) để sắp xếp theo cột đó. Bấm lần nữa để đảo thứ tự.
- **{{Export List…}}** trong menu **{{Sort and filter}}** lưu danh sách đang xem thành tệp CSV để mở bằng Numbers hoặc Excel.

## Cập nhật
- Bản cập nhật chạy bên trong Stackvane với thanh tiến trình.
- Khi cần mật khẩu, Stackvane hỏi trong cửa sổ riêng. Mật khẩu chỉ được lưu nếu bạn chọn **{{Save in Keychain}}**.
- Một số ứng dụng phải thoát trước khi cập nhật. Stackvane sẽ hỏi bạn trước.
- Bấm chuột phải vào một mục và chọn **{{Skip Version %@}}** để không được nhắc về phiên bản đó nữa.
- Chọn **{{Never Show Updates}}** để ẩn mọi bản cập nhật của một mục. Hoàn tác trong {{Settings}} › **{{Skipped Versions}}**.
- Nhấp chuột phải vào một bản cập nhật và chọn **{{What's New}}** để xem thay đổi trước khi cập nhật. Mục này chỉ hiện khi Stackvane biết trang đó.

## Cài đặt và gỡ bỏ
- Nhấp **+** ở đầu cửa sổ chính (hoặc nhấn **⌘N**) để mở **{{Install Software}}**, rồi nhập tên hoặc dán địa chỉ GitHub để cài đặt bằng Homebrew.
- Nếu Homebrew không có, hãy dùng **{{Look for the author's own tap}}**. Nguồn được hiển thị trước khi cài đặt và chỉ mục đó được tin cậy.
- Bật **{{Also search the App Store}}** để hiển thị cả kết quả từ App Store. Khi đó nội dung tìm kiếm được gửi đến Apple. Ứng dụng miễn phí được cài đặt tại đây; ứng dụng trả phí mở trong App Store. Cần công cụ miễn phí mas.
- **{{More from the author of Stackvane}}** ở thanh bên liệt kê các ứng dụng khác của tác giả. Nếu máy Mac chưa có Homebrew, Stackvane sẽ đề nghị tải trình cài đặt chính thức.
- Để dùng trong Terminal, hãy bật **{{Use the “stackvane” command in Terminal}}** trong {{Settings}} › {{General}}, rồi gõ `stackvane help`.
- Bấm biểu tượng thùng rác ở cuối hàng (hoặc bấm chuột phải, chọn **{{Uninstall…}}**) để gỡ cài đặt. Ứng dụng được liệt kê cùng các tệp nó để lại; những mục đã chọn sẽ vào Thùng rác. Mục mà ứng dụng khác có thể dùng sẽ không được chọn sẵn. Dữ liệu iCloud và tài liệu của bạn không bị động đến. Không thể gỡ các mục Homebrew mà gói khác vẫn cần.
- Mỗi tệp đều cho biết vì sao được xem là của ứng dụng. Dữ liệu có thể chỉ có trên máy Mac này, như tin nhắn, dấu trang hoặc máy ảo, được liệt kê nhưng không được chọn sẵn. Sau khi gỡ cài đặt, hãy bấm **{{Put Back}}** trong cùng cửa sổ hoặc trong **{{Update History}}** để khôi phục tệp cho đến khi bạn làm trống Thùng rác. Ứng dụng do Homebrew xóa phải được cài đặt lại.

## Bản cập nhật lấy từ đâu
- **Trình quản lý gói**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts và tiện ích mở rộng VS Code. Ứng dụng từ Setapp, pip, Nix và conda chỉ được liệt kê và để công cụ riêng của chúng xử lý.
- **Ứng dụng tải từ web**: nguồn cập nhật của chính ứng dụng (Sparkle hoặc Electron), máy chủ của nhà phát triển, công thức cộng đồng OpenUpdater (đồng bộ mỗi ngày một lần), quy tắc Installomator và dữ liệu Homebrew Cask.
- **Ứng dụng tự làm** trong thư mục bạn chọn ở {{Settings}} › {{Sources}} › {{Self-made apps folder}}: được so với thư mục mã nguồn và các bản phát hành trên GitHub, Gitee, Codeberg, GitLab và các trang tương tự, rồi biên dịch lại từ mã nguồn.
- Nguồn chưa có gì được cài sẽ tắt, và tự bật khi có mục xuất hiện.

## Cài đặt
- **{{Style}}**: chín giao diện cho cửa sổ Stackvane. **{{Native}}** (mặc định) theo chế độ sáng hoặc tối và màu nhấn của Mac, giống Finder.
- **{{General}}**: ngôn ngữ, mở khi đăng nhập và trình hướng dẫn quyền.
- **{{Update Checks}}**: tần suất kiểm tra, kiểm tra khi mở, thông báo, tự cài bản cập nhật nhỏ cho công cụ lập trình (mặc định tắt), gói phụ thuộc của Homebrew và đồng bộ công thức cộng đồng.
- **{{Sources}}**: tắt một nguồn để ẩn nó khỏi danh sách, số bản cập nhật và đèn.
- **{{Update History}}**: đã cập nhật gì và khi nào.

## Quyền
- Trình hướng dẫn quyền mở ra lần đầu bạn chạy Stackvane. Sau này mở từ **{{Settings}} › {{General}} › {{Permissions…}}**.
- **{{App Management}}** cho phép Stackvane thay thế ứng dụng khi cập nhật. **{{Automation}}** cho phép thoát ứng dụng trước khi cập nhật. **{{Notifications}}** báo cho bạn khi có bản cập nhật mới.
- **{{Full Disk Access}}**: {{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- Mỗi nút mở đúng trang trong Cài đặt hệ thống. Khi quyền đã bật sẽ hiện **{{Enabled}}** màu xanh lá.

## Mẹo
- Nếu bạn đã đăng nhập GitHub CLI (`gh`), Stackvane dùng đăng nhập đó khi kiểm tra GitHub, nhờ vậy kiểm tra được nhiều lần hơn mỗi giờ.
- Gặp sự cố? Dùng **{{Settings}} › {{Help & Support}} › {{Report a Problem…}}**.
