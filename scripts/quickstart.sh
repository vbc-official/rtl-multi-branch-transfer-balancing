#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="220"
SKILL_SLUG="rtl-multi-branch-transfer-balancing"
REPO_URL="https://github.com/vbc-official/rtl-multi-branch-transfer-balancing.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Tồn kho & Sức bán từng điểm" "Tồn kho hiện tại (SOH) và tốc độ bán trung bình ngày (ADS) của từng SKU tại Kho tổng và từng Chi nhánh."
  printf '  - %s: %s\n' "Thông số vận hành chi nhánh" "Lead Time vận chuyển từ Kho tổng đến từng chi nhánh, lịch xe chạy cố định và sức chứa tối đa của kệ/kho cửa hàng."
  printf '  - %s: %s\n' "Chi phí điều chuyển" "Cước phí vận chuyển nội bộ giữa các cửa hàng (để cân nhắc điều chuyển ngang có hiệu quả kinh tế hay không)."
  printf '  - %s: %s\n' "Thông tin pháp lý chi nhánh" "Mã số thuế/địa chỉ chi nhánh hạch toán phụ thuộc hay độc lập để xuất đúng loại chứng từ (PXK nội bộ hay Hóa đơn GTGT)."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Bảng tính phân tích DOH và gợi ý lệnh bổ sung/điều chuyển cân bằng tồn kho tự động."
  printf '%s\n' "2. [ ] Quy trình SOP Điều chuyển kho 2 bước (Transfer Out - In-transit - Transfer In) và xử lý sai lệch."
  printf '%s\n' "3. [ ] Hướng dẫn xuất chứng từ đi đường đúng quy định thuế/quản lý thị trường (PXK kiêm VCNB vs Hóa đơn)."
  printf '%s\n' "4. [ ] Báo cáo theo dõi tuổi phiếu điều chuyển đang đi đường (In-transit Aging Report)."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
