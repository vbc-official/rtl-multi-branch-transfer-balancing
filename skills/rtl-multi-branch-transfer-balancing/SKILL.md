---
name: rtl-multi-branch-transfer-balancing
description: >-
  Kích hoạt khi: Chuỗi bán lẻ có từ 2 chi nhánh trở lên gặp tình trạng chi nhánh A hết hàng bán chạy trong khi chi nhánh B tồn kho ế ẩm cùng mã đó. Xây dựng cơ chế phân bổ hàng từ kho tổng (DC) về các chi nhánh và điều chuyển ngang giữa các cửa hàng (Inter-store Transfer) dựa trên sức bán thực tế (DOH), giúp giảm tồn kho chết ở điểm này và hết hàng ở điểm khác. Đầu ra: Bảng tính phân tích DOH và gợi ý lệnh bổ sung/điều chuyển cân bằng tồn kho tự động.
---

# Điều chuyển tồn kho cân bằng giữa kho tổng và các chi nhánh

> **Nhóm chuyên môn:** Bán lẻ, POS, Kho vận & Chuỗi cung ứng | **Repository:** `vbc-official/rtl-multi-branch-transfer-balancing`

## 1. Khi nào kích hoạt
- Chuỗi bán lẻ có từ 2 chi nhánh trở lên gặp tình trạng chi nhánh A hết hàng bán chạy trong khi chi nhánh B tồn kho ế ẩm cùng mã đó.
- Kho tổng phân bổ hàng mới về các cửa hàng theo kiểu chia đều (cào bằng) thay vì dựa trên sức bán và dung tích kệ.
- Quá trình điều chuyển nội bộ thường xuyên bị mất dấu hàng đang đi đường (In-transit) hoặc thiếu chứng từ vận chuyển khi gặp kiểm tra thị trường.

## 2. Căn cứ pháp lý & Chuẩn nghiệp vụ
- Nghị định 123/2020/NĐ-CP và Nghị định 70/2025/NĐ-CP (Điều 13 về sử dụng Phiếu xuất kho kiêm vận chuyển nội bộ khi điều chuyển hàng giữa các đơn vị phụ thuộc/chi nhánh).
- Nguyên tắc Quản trị Tồn kho Đa điểm (Multi-Echelon Inventory Optimization - MEIO) và cân bằng Số ngày tồn kho (Days on Hand - DOH).
- Quy định kiểm soát giao nhận hàng hóa nội bộ (2-Step Transfer: Xuất chuyển kho -> Hàng đang đi đường -> Nhập chuyển kho).

## 3. Dữ liệu đầu vào cần thu thập
| Thông tin cần có | Mô tả & Yêu cầu cụ thể |
| :--- | :--- |
| **Tồn kho & Sức bán từng điểm** | Tồn kho hiện tại (SOH) và tốc độ bán trung bình ngày (ADS) của từng SKU tại Kho tổng và từng Chi nhánh. |
| **Thông số vận hành chi nhánh** | Lead Time vận chuyển từ Kho tổng đến từng chi nhánh, lịch xe chạy cố định và sức chứa tối đa của kệ/kho cửa hàng. |
| **Chi phí điều chuyển** | Cước phí vận chuyển nội bộ giữa các cửa hàng (để cân nhắc điều chuyển ngang có hiệu quả kinh tế hay không). |
| **Thông tin pháp lý chi nhánh** | Mã số thuế/địa chỉ chi nhánh hạch toán phụ thuộc hay độc lập để xuất đúng loại chứng từ (PXK nội bộ hay Hóa đơn GTGT). |

## 4. Quy trình thực hiện từng bước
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

## 5. Công thức & Quy tắc kiểm soát
- Số ngày tồn kho (DOH) = Tồn kho khả dụng tại chi nhánh / Tốc độ bán trung bình ngày (ADS) tại chi nhánh đó.
- Lượng hàng cần bổ sung (Replenishment Qty) = MAX(0, (Target_DOH * ADS) - (Tồn tại chi nhánh + Hàng đang điều chuyển về)).
- Quy tắc Chứng từ vận chuyển nội bộ: Mọi lô hàng di chuyển giữa các kho/chi nhánh khác địa chỉ bắt buộc phải có Phiếu xuất kho kiêm vận chuyển nội bộ (đối với đơn vị phụ thuộc) hoặc Hóa đơn GTGT (đối với đơn vị độc lập) để xuất trình khi Quản lý thị trường kiểm tra.

## 6. Lỗi thường gặp & Checklist nghiệm thu
### Lỗi thực tế cần tránh
- [!] Dùng thao tác 'Xuất hủy/Điều chỉnh giảm' ở kho này và 'Điều chỉnh tăng' ở kho kia thay vì dùng Phiếu chuyển kho 2 bước, gây mất kiểm soát hàng đang đi đường.
- [!] Điều chuyển ngang những món hàng giá trị thấp giữa 2 chi nhánh cách xa nhau (ví dụ Hà Nội - TP.HCM) khiến tiền ship cao hơn cả tiền lãi.
- [!] Vận chuyển hàng liên tỉnh giữa các chi nhánh mà không có Phiếu xuất kho kiêm vận chuyển nội bộ dẫn đến bị Quản lý thị trường tạm giữ hàng xử phạt.

### Checklist đầu ra bắt buộc
- [ ] Bảng tính phân tích DOH và gợi ý lệnh bổ sung/điều chuyển cân bằng tồn kho tự động.
- [ ] Quy trình SOP Điều chuyển kho 2 bước (Transfer Out - In-transit - Transfer In) và xử lý sai lệch.
- [ ] Hướng dẫn xuất chứng từ đi đường đúng quy định thuế/quản lý thị trường (PXK kiêm VCNB vs Hóa đơn).
- [ ] Báo cáo theo dõi tuổi phiếu điều chuyển đang đi đường (In-transit Aging Report).
