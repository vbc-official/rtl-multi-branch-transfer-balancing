import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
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
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
