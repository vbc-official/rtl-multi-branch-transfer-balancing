# Điều chuyển tồn kho cân bằng giữa kho tổng và các chi nhánh

> **Nhóm chuyên môn:** Bán lẻ, POS, Kho vận & Chuỗi cung ứng | **Kho độc lập:** `vbc-official/rtl-multi-branch-transfer-balancing` | **Giấy phép:** MIT

Xây dựng cơ chế phân bổ hàng từ kho tổng (DC) về các chi nhánh và điều chuyển ngang giữa các cửa hàng (Inter-store Transfer) dựa trên sức bán thực tế (DOH), giúp giảm tồn kho chết ở điểm này và hết hàng ở điểm khác.

---

## 1. Chức năng cốt lõi của Skill

Skill này giúp AI Agent và người dùng thực hiện trọn vẹn nghiệp vụ **Điều chuyển tồn kho cân bằng giữa kho tổng và các chi nhánh** theo quy trình chuẩn hóa:
1. **Kiểm tra & thu thập đủ đầu vào bắt buộc:** Tự động rà soát 4 trường dữ liệu đầu vào trước khi xử lý.
2. **Thực thi theo quy trình 5 bước chuẩn:** Dẫn dắt từng bước từ phân tích điều kiện, áp dụng căn cứ pháp lý đến hoàn thiện hồ sơ/kết quả đầu ra.
3. **Kiểm soát rủi ro & nghiệm thu:** Áp dụng các quy tắc kiểm soát bắt buộc, cảnh báo lỗi thường gặp và xuất checklist nghiệm thu 4 điểm.

## 2. Khi nào kích hoạt & Câu lệnh gọi mẫu

- Chuỗi bán lẻ có từ 2 chi nhánh trở lên gặp tình trạng chi nhánh A hết hàng bán chạy trong khi chi nhánh B tồn kho ế ẩm cùng mã đó.
- Kho tổng phân bổ hàng mới về các cửa hàng theo kiểu chia đều (cào bằng) thay vì dựa trên sức bán và dung tích kệ.
- Quá trình điều chuyển nội bộ thường xuyên bị mất dấu hàng đang đi đường (In-transit) hoặc thiếu chứng từ vận chuyển khi gặp kiểm tra thị trường.

**Ví dụ câu lệnh gọi AI Agent (Prompt mẫu):**
- *"Áp dụng skill `rtl-multi-branch-transfer-balancing` để thực hiện: Điều chuyển tồn kho cân bằng giữa kho tổng và các chi nhánh."*
- *"Kiểm tra dữ liệu đầu vào và lập checklist nghiệm thu cho nghiệp vụ Điều chuyển tồn kho cân bằng giữa kho tổng và các chi nhánh."*
- *"Hướng dẫn chi tiết từng bước và cảnh báo lỗi thường gặp khi làm Điều chuyển tồn kho cân bằng giữa kho tổng và các chi nhánh."*

## 3. Căn cứ pháp lý & Chuẩn nghiệp vụ

- Nghị định 123/2020/NĐ-CP và Nghị định 70/2025/NĐ-CP (Điều 13 về sử dụng Phiếu xuất kho kiêm vận chuyển nội bộ khi điều chuyển hàng giữa các đơn vị phụ thuộc/chi nhánh).
- Nguyên tắc Quản trị Tồn kho Đa điểm (Multi-Echelon Inventory Optimization - MEIO) và cân bằng Số ngày tồn kho (Days on Hand - DOH).
- Quy định kiểm soát giao nhận hàng hóa nội bộ (2-Step Transfer: Xuất chuyển kho -> Hàng đang đi đường -> Nhập chuyển kho).

## 4. Dữ liệu đầu vào cần chuẩn bị

| Trường dữ liệu | Mô tả & Yêu cầu cụ thể |
| :--- | :--- |
| **Tồn kho & Sức bán từng điểm** | Tồn kho hiện tại (SOH) và tốc độ bán trung bình ngày (ADS) của từng SKU tại Kho tổng và từng Chi nhánh. |
| **Thông số vận hành chi nhánh** | Lead Time vận chuyển từ Kho tổng đến từng chi nhánh, lịch xe chạy cố định và sức chứa tối đa của kệ/kho cửa hàng. |
| **Chi phí điều chuyển** | Cước phí vận chuyển nội bộ giữa các cửa hàng (để cân nhắc điều chuyển ngang có hiệu quả kinh tế hay không). |
| **Thông tin pháp lý chi nhánh** | Mã số thuế/địa chỉ chi nhánh hạch toán phụ thuộc hay độc lập để xuất đúng loại chứng từ (PXK nội bộ hay Hóa đơn GTGT). |

**Mẫu JSON đầu vào (`input.json`):**
```json
{
  "Tồn kho & Sức bán từng điểm": "<Tồn kho hiện tại (SOH) và tốc độ bán trung bình >",
  "Thông số vận hành chi nhánh": "<Lead Time vận chuyển từ Kho tổng đến từng chi nh>",
  "Chi phí điều chuyển": "<Cước phí vận chuyển nội bộ giữa các cửa hàng (để>",
  "Thông tin pháp lý chi nhánh": "<Mã số thuế/địa chỉ chi nhánh hạch toán phụ thuộc>"
}
```

## 5. Quy trình thực hiện chi tiết từng bước

### Bước 1: Tính Số ngày tồn kho (DOH) của từng SKU tại mỗi chi nhánh
  - Tính Tốc độ bán trung bình ngày (ADS) và Số ngày tồn kho hiện tại (DOH = Tồn hiện tại / ADS) cho từng SKU ở mỗi cửa hàng.
  - Phân loại 3 trạng thái: Thiếu hàng (DOH < Min DOH, ví dụ < 7 ngày), Cân bằng (7-30 ngày), và Dư thừa (DOH > Max DOH, ví dụ > 45 ngày hoặc tồn không bán được trong 30 ngày).

### Bước 2: Ưu tiên điều chuyển từ Kho tổng (DC Replenishment)
  - Lập lệnh điều chuyển từ Kho tổng về các chi nhánh đang có DOH < Min DOH; tính lượng châm hàng = (Target DOH * ADS) - Tồn hiện tại - Hàng đang đi đường, làm tròn theo quy cách thùng/lốc.
  - Nếu Kho tổng không đủ hàng cho tất cả, phân bổ theo tỷ trọng sức bán (Fair Share Allocation) ưu tiên chi nhánh có biên lợi nhuận hoặc tốc độ bán cao hơn.

### Bước 3: Kích hoạt điều chuyển ngang giữa các chi nhánh (Inter-store Transfer)
  - Khi Kho tổng hết hàng hoặc chi nhánh có hàng bán chậm/lẻ size (Broken Sizes), tìm cặp ghép nối: Chi nhánh Dư thừa (Sender) -> Chi nhánh Thiếu hàng (Receiver) trong cùng khu vực địa lý.
  - Kiểm tra hiệu quả kinh tế trước khi duyệt lệnh: Lợi nhuận gộp kỳ vọng từ việc bán số hàng đó phải lớn hơn ít nhất 3 lần chi phí vận chuyển điều chuyển ngang.

### Bước 4: Thực hiện xuất - nhập chuyển kho 2 bước và xuất chứng từ đi đường
  - Cửa hàng/Kho xuất tạo Phiếu chuyển kho đi (Transfer Out), đóng gói niêm phong và phát hành Phiếu xuất kho kiêm vận chuyển nội bộ (nếu chi nhánh phụ thuộc) hoặc Hóa đơn GTGT (nếu hạch toán độc lập) kẹp theo hàng đi đường.
  - Cửa hàng nhận kiểm đếm thực tế và bấm Xác nhận nhập kho (Transfer In) trên phần mềm; hệ thống tự động treo hàng ở trạng thái 'Đang đi đường (In-transit)' trong thời gian vận chuyển.

### Bước 5: Giám sát hàng đi đường (In-transit Aging)
  - Theo dõi báo cáo các phiếu chuyển kho ở trạng thái 'Đang đi đường' quá thời gian Lead Time chuẩn (ví dụ > 3 ngày) để xử lý thất lạc hoặc quên bấm nhận hàng.
  - Định kỳ cuối tháng đối chiếu khóa sổ 100% các phiếu điều chuyển nội bộ trước khi kiểm kê.

## 6. Công thức, Định mức & Quy tắc kiểm soát

- Số ngày tồn kho (DOH) = Tồn kho khả dụng tại chi nhánh / Tốc độ bán trung bình ngày (ADS) tại chi nhánh đó.
- Lượng hàng cần bổ sung (Replenishment Qty) = MAX(0, (Target_DOH * ADS) - (Tồn tại chi nhánh + Hàng đang điều chuyển về)).
- Quy tắc Chứng từ vận chuyển nội bộ: Mọi lô hàng di chuyển giữa các kho/chi nhánh khác địa chỉ bắt buộc phải có Phiếu xuất kho kiêm vận chuyển nội bộ (đối với đơn vị phụ thuộc) hoặc Hóa đơn GTGT (đối với đơn vị độc lập) để xuất trình khi Quản lý thị trường kiểm tra.

## 7. Lỗi thường gặp & Checklist nghiệm thu

### Lỗi thực tế cần tránh
- [!] Dùng thao tác 'Xuất hủy/Điều chỉnh giảm' ở kho này và 'Điều chỉnh tăng' ở kho kia thay vì dùng Phiếu chuyển kho 2 bước, gây mất kiểm soát hàng đang đi đường.
- [!] Điều chuyển ngang những món hàng giá trị thấp giữa 2 chi nhánh cách xa nhau (ví dụ Hà Nội - TP.HCM) khiến tiền ship cao hơn cả tiền lãi.
- [!] Vận chuyển hàng liên tỉnh giữa các chi nhánh mà không có Phiếu xuất kho kiêm vận chuyển nội bộ dẫn đến bị Quản lý thị trường tạm giữ hàng xử phạt.

### Checklist đầu ra bắt buộc
- [ ] Bảng tính phân tích DOH và gợi ý lệnh bổ sung/điều chuyển cân bằng tồn kho tự động.
- [ ] Quy trình SOP Điều chuyển kho 2 bước (Transfer Out - In-transit - Transfer In) và xử lý sai lệch.
- [ ] Hướng dẫn xuất chứng từ đi đường đúng quy định thuế/quản lý thị trường (PXK kiêm VCNB vs Hóa đơn).
- [ ] Báo cáo theo dõi tuổi phiếu điều chuyển đang đi đường (In-transit Aging Report).

## 8. Hướng dẫn Cài đặt & Cấu trúc Kho

### Cài đặt trực tiếp vào dự án / công cụ AI
```bash
git clone https://github.com/vbc-official/rtl-multi-branch-transfer-balancing.git
```

- **Antigravity Plugin:** chép thư mục này vào `%USERPROFILE%\.gemini\config\plugins\rtl-multi-branch-transfer-balancing` (Windows) hoặc `~/.gemini/config/plugins/rtl-multi-branch-transfer-balancing` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** chép `skills/rtl-multi-branch-transfer-balancing/` vào `.agents/skills/rtl-multi-branch-transfer-balancing` hoặc `.claude/skills/rtl-multi-branch-transfer-balancing`.

### Cấu trúc tệp trong Repository
```text
rtl-multi-branch-transfer-balancing/
├── SKILL.md                              # Hướng dẫn chuẩn cho AI Agent (YAML + 6 mục)
├── skills/rtl-multi-branch-transfer-balancing/SKILL.md         # Bản tương thích Plugin/Agents
├── plugin.json                           # Metadata Antigravity Plugin
├── README.md                             # Tài liệu hướng dẫn đầy đủ
└── assets/icon.svg
```

## Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
