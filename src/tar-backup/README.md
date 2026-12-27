# tar-backup

Script backup một thư mục có **rất nhiều file nhỏ** (`.git`, `node_modules`, `vendor`...) sang máy khác qua SSH. Thay vì copy từng file một, script chia thư mục thành từng phần, gửi mỗi phần thành một luồng `tar`, và giải nén ngay ở máy đích.

Kết quả thực tế: 770.998 file, 112.834 folder, 62,5 GB qua Wi-Fi mất **1 giờ 43 phút**. Trước đó copy từng file qua Samba chạy ít nhất 8–10 tiếng mới được khoảng 50%. Câu chuyện và số liệu đầy đủ: [blog.md](blog.md).

File trong thư mục này:

- [tar-backup.sh](tar-backup.sh) — script backup.
- [blog.md](blog.md) — bài viết giải thích vì sao copy từng file lại chậm, và cách giải quyết.

## Khi nào nên dùng

| Tình huống | Nên dùng |
|---|---|
| Rất nhiều file nhỏ, copy lần đầu | `tar-backup.sh` |
| Vài file lớn (video, ảnh đĩa, file backup) | Copy bình thường |
| Đã có bản copy, chỉ cập nhật phần thay đổi | `rsync` |

## Yêu cầu

- **Máy nguồn:** Windows với Git Bash, hoặc Linux. Script dùng `find`, `grep` bản GNU nên không chạy được với công cụ có sẵn của macOS.
- **Máy đích:** Linux có SSH server, `tar` và `gzip`.
- **SSH đăng nhập bằng key**, không hỏi mật khẩu. Kiểm tra bằng lệnh sau, phải in ra `OK` mà không hỏi gì:

```bash
ssh -o BatchMode=yes my-server "echo OK"
```

Mới chạy thực tế từ Windows (Git Bash) sang Linux, chưa thử các hệ khác.

## Cách dùng

Trên Windows, chạy các lệnh dưới đây trong Git Bash, từ thư mục `src/tar-backup`.

1. Xem trước danh sách các phần sẽ gửi (không copy gì):

   ```bash
   SRC=/d/my-projects bash tar-backup.sh --list
   ```

2. Chạy backup:

   ```bash
   SRC=/d/my-projects HOST=my-server DEST=projects-backup bash tar-backup.sh
   ```

3. Xem dòng cuối cùng. `Còn lại: 0` là đã xong hết. Nếu có phần `FAIL` hoặc bị ngắt giữa chừng, chạy lại đúng lệnh ở bước 2: script chỉ làm những phần chưa xong.

Chỉ backup một số phần, lọc bằng regex trên danh sách của `--list`:

```bash
SRC=/d/my-projects HOST=my-server DEST=projects-backup bash tar-backup.sh --only 'my-app'
```

Bỏ qua các folder có thể cài lại được:

```bash
SRC=/d/my-projects HOST=my-server DEST=projects-backup EXCLUDE="node_modules .venv" bash tar-backup.sh
```

### Biến môi trường

| Biến | Mặc định | Ý nghĩa |
|---|---|---|
| `SRC` | `/d/my-projects` | Thư mục cần backup |
| `HOST` | `my-server` | Máy đích: tên trong `~/.ssh/config` hoặc `user@host` |
| `DEST` | `projects-backup` | Thư mục đích, tính từ home của user trên máy đích |
| `JOBS` | `4` | Số phần gửi song song |
| `EXCLUDE` | (rỗng) | Tên file/folder cần bỏ qua, cách nhau bằng dấu cách |
| `STATE` | `state` cạnh script | Nơi lưu log và đánh dấu phần đã xong. Nếu đổi thì dùng đường dẫn tuyệt đối |

## Cách hoạt động

```mermaid
flowchart LR
    subgraph src["Máy nguồn"]
        W["Chia SRC<br/>thành từng phần"] --> T["tar | gzip -1<br/>(JOBS phần song song)"]
    end
    subgraph dst["Máy đích"]
        X["tar xz<br/>giải nén vào DEST"]
    end
    T -- "luồng SSH" --> X
    X -- "số mục đã giải nén" --> C["So với số mục đã gửi<br/>khớp → đánh dấu xong"]
```

Quy tắc chia phần:

- Folder có chứa `.git` là một phần.
- Folder không có `.git` thì xét tiếp các folder con, sâu tối đa 3 cấp. Đến cấp 3 thì gom luôn thành một phần.
- File lẻ nằm ngoài các phần trên được gom riêng theo từng folder.

Trong danh sách của `--list`, `D:` là cả một folder, `F:` là các file lẻ nằm ngay trong folder đó.

Không có file nén trung gian nào được tạo ra, nên không tốn thêm ổ cứng ở cả hai máy.

## Lưu ý

- **Ghi đè:** script không xóa gì ở cả hai máy, nhưng file trùng tên trong `DEST` sẽ bị ghi đè. Nên dùng thư mục đích mới.
- **Chạy lại không cập nhật file đã sửa:** phần đã xong sẽ bị bỏ qua, kể cả khi file bên trong đã thay đổi. Muốn copy lại từ đầu, hoặc đổi `SRC`/`HOST`/`DEST`, thì dùng `STATE` khác.
- **Folder rỗng** ở cấp 1–2 không được tạo lại ở máy đích.
- **Kiểm tra kết quả:** script chỉ so số mục (file, folder) của từng phần, không so checksum nội dung. Với dữ liệu quan trọng thì nên kiểm tra thêm.
- **Folder `state` chứa tên file và folder của bạn**, đừng công khai. Vị trí mặc định đã được gitignore trong repo này.
