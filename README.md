# batsg-worktool

Đây là tập hợp các tool tôi sử dụng trong công việc.

## Danh sách tool

| Tool | Mô tả |
|---|---|
| [slack-redmine](src/slack-redmine/) | Slack app: tạo ticket Redmine từ một message trong Slack (message shortcut → modal → tạo issue → reply link ticket vào thread). |
| [slack-ai-access](src/slack-ai-access/) | Hướng dẫn tạo Slack app internal + manifest, lấy user token để AI đọc tin nhắn Slack qua Web API (sau này thêm bot token để ghi). |
| [tar-backup](src/tar-backup/) | Script backup thư mục có rất nhiều file nhỏ sang máy khác qua SSH: chia thành từng phần, gửi bằng luồng `tar` song song, chạy tiếp được khi bị ngắt. |
