#!/usr/bin/env python3
"""Python runner and input validator for rtl-multi-branch-transfer-balancing."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "220",
  "slug": "rtl-multi-branch-transfer-balancing",
  "title": "Điều chuyển tồn kho cân bằng giữa kho tổng và các chi nhánh",
  "description": "Xây dựng cơ chế phân bổ hàng từ kho tổng (DC) về các chi nhánh và điều chuyển ngang giữa các cửa hàng (Inter-store Transfer) dựa trên sức bán thực tế (DOH), giúp giảm tồn kho chết ở điểm này và hết hàng ở điểm khác.",
  "category": "Bán lẻ, POS, Kho vận & Chuỗi cung ứng",
  "language": "vi",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Tồn kho & Sức bán từng điểm",
      "detail": "Tồn kho hiện tại (SOH) và tốc độ bán trung bình ngày (ADS) của từng SKU tại Kho tổng và từng Chi nhánh."
    },
    {
      "field": "Thông số vận hành chi nhánh",
      "detail": "Lead Time vận chuyển từ Kho tổng đến từng chi nhánh, lịch xe chạy cố định và sức chứa tối đa của kệ/kho cửa hàng."
    },
    {
      "field": "Chi phí điều chuyển",
      "detail": "Cước phí vận chuyển nội bộ giữa các cửa hàng (để cân nhắc điều chuyển ngang có hiệu quả kinh tế hay không)."
    },
    {
      "field": "Thông tin pháp lý chi nhánh",
      "detail": "Mã số thuế/địa chỉ chi nhánh hạch toán phụ thuộc hay độc lập để xuất đúng loại chứng từ (PXK nội bộ hay Hóa đơn GTGT)."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Tính Số ngày tồn kho (DOH) của từng SKU tại mỗi chi nhánh",
      "actions": [
        "Tính Tốc độ bán trung bình ngày (ADS) và Số ngày tồn kho hiện tại (DOH = Tồn hiện tại / ADS) cho từng SKU ở mỗi cửa hàng.",
        "Phân loại 3 trạng thái: Thiếu hàng (DOH < Min DOH, ví dụ < 7 ngày), Cân bằng (7-30 ngày), và Dư thừa (DOH > Max DOH, ví dụ > 45 ngày hoặc tồn không bán được trong 30 ngày)."
      ]
    },
    {
      "stepTitle": "Ưu tiên điều chuyển từ Kho tổng (DC Replenishment)",
      "actions": [
        "Lập lệnh điều chuyển từ Kho tổng về các chi nhánh đang có DOH < Min DOH; tính lượng châm hàng = (Target DOH * ADS) - Tồn hiện tại - Hàng đang đi đường, làm tròn theo quy cách thùng/lốc.",
        "Nếu Kho tổng không đủ hàng cho tất cả, phân bổ theo tỷ trọng sức bán (Fair Share Allocation) ưu tiên chi nhánh có biên lợi nhuận hoặc tốc độ bán cao hơn."
      ]
    },
    {
      "stepTitle": "Kích hoạt điều chuyển ngang giữa các chi nhánh (Inter-store Transfer)",
      "actions": [
        "Khi Kho tổng hết hàng hoặc chi nhánh có hàng bán chậm/lẻ size (Broken Sizes), tìm cặp ghép nối: Chi nhánh Dư thừa (Sender) -> Chi nhánh Thiếu hàng (Receiver) trong cùng khu vực địa lý.",
        "Kiểm tra hiệu quả kinh tế trước khi duyệt lệnh: Lợi nhuận gộp kỳ vọng từ việc bán số hàng đó phải lớn hơn ít nhất 3 lần chi phí vận chuyển điều chuyển ngang."
      ]
    },
    {
      "stepTitle": "Thực hiện xuất - nhập chuyển kho 2 bước và xuất chứng từ đi đường",
      "actions": [
        "Cửa hàng/Kho xuất tạo Phiếu chuyển kho đi (Transfer Out), đóng gói niêm phong và phát hành Phiếu xuất kho kiêm vận chuyển nội bộ (nếu chi nhánh phụ thuộc) hoặc Hóa đơn GTGT (nếu hạch toán độc lập) kẹp theo hàng đi đường.",
        "Cửa hàng nhận kiểm đếm thực tế và bấm Xác nhận nhập kho (Transfer In) trên phần mềm; hệ thống tự động treo hàng ở trạng thái 'Đang đi đường (In-transit)' trong thời gian vận chuyển."
      ]
    },
    {
      "stepTitle": "Giám sát hàng đi đường (In-transit Aging)",
      "actions": [
        "Theo dõi báo cáo các phiếu chuyển kho ở trạng thái 'Đang đi đường' quá thời gian Lead Time chuẩn (ví dụ > 3 ngày) để xử lý thất lạc hoặc quên bấm nhận hàng.",
        "Định kỳ cuối tháng đối chiếu khóa sổ 100% các phiếu điều chuyển nội bộ trước khi kiểm kê."
      ]
    }
  ],
  "rules": [
    "Số ngày tồn kho (DOH) = Tồn kho khả dụng tại chi nhánh / Tốc độ bán trung bình ngày (ADS) tại chi nhánh đó.",
    "Lượng hàng cần bổ sung (Replenishment Qty) = MAX(0, (Target_DOH * ADS) - (Tồn tại chi nhánh + Hàng đang điều chuyển về)).",
    "Quy tắc Chứng từ vận chuyển nội bộ: Mọi lô hàng di chuyển giữa các kho/chi nhánh khác địa chỉ bắt buộc phải có Phiếu xuất kho kiêm vận chuyển nội bộ (đối với đơn vị phụ thuộc) hoặc Hóa đơn GTGT (đối với đơn vị độc lập) để xuất trình khi Quản lý thị trường kiểm tra."
  ],
  "pitfalls": [
    "Dùng thao tác 'Xuất hủy/Điều chỉnh giảm' ở kho này và 'Điều chỉnh tăng' ở kho kia thay vì dùng Phiếu chuyển kho 2 bước, gây mất kiểm soát hàng đang đi đường.",
    "Điều chuyển ngang những món hàng giá trị thấp giữa 2 chi nhánh cách xa nhau (ví dụ Hà Nội - TP.HCM) khiến tiền ship cao hơn cả tiền lãi.",
    "Vận chuyển hàng liên tỉnh giữa các chi nhánh mà không có Phiếu xuất kho kiêm vận chuyển nội bộ dẫn đến bị Quản lý thị trường tạm giữ hàng xử phạt."
  ],
  "checklist": [
    "Bảng tính phân tích DOH và gợi ý lệnh bổ sung/điều chuyển cân bằng tồn kho tự động.",
    "Quy trình SOP Điều chuyển kho 2 bước (Transfer Out - In-transit - Transfer In) và xử lý sai lệch.",
    "Hướng dẫn xuất chứng từ đi đường đúng quy định thuế/quản lý thị trường (PXK kiêm VCNB vs Hóa đơn).",
    "Báo cáo theo dõi tuổi phiếu điều chuyển đang đi đường (In-transit Aging Report)."
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
