<#
.SYNOPSIS
PowerShell runner for standalone skill repository rtl-multi-branch-transfer-balancing.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal', 'Playbook')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/rtl-multi-branch-transfer-balancing'
)

$ErrorActionPreference = 'Stop'
$SkillId = '220'
$SkillSlug = 'rtl-multi-branch-transfer-balancing'
$RepoUrl = 'https://github.com/vbc-official/rtl-multi-branch-transfer-balancing.git'

$RequiredInputs = @(
    @{ Field = 'Tồn kho & Sức bán từng điểm'; Detail = 'Tồn kho hiện tại (SOH) và tốc độ bán trung bình ngày (ADS) của từng SKU tại Kho tổng và từng Chi nhánh.' },
    @{ Field = 'Thông số vận hành chi nhánh'; Detail = 'Lead Time vận chuyển từ Kho tổng đến từng chi nhánh, lịch xe chạy cố định và sức chứa tối đa của kệ/kho cửa hàng.' },
    @{ Field = 'Chi phí điều chuyển'; Detail = 'Cước phí vận chuyển nội bộ giữa các cửa hàng (để cân nhắc điều chuyển ngang có hiệu quả kinh tế hay không).' },
    @{ Field = 'Thông tin pháp lý chi nhánh'; Detail = 'Mã số thuế/địa chỉ chi nhánh hạch toán phụ thuộc hay độc lập để xuất đúng loại chứng từ (PXK nội bộ hay Hóa đơn GTGT).' }
)
$Checklist = @(
    'Bảng tính phân tích DOH và gợi ý lệnh bổ sung/điều chuyển cân bằng tồn kho tự động.',
    'Quy trình SOP Điều chuyển kho 2 bước (Transfer Out - In-transit - Transfer In) và xử lý sai lệch.',
    'Hướng dẫn xuất chứng từ đi đường đúng quy định thuế/quản lý thị trường (PXK kiêm VCNB vs Hóa đơn).',
    'Báo cáo theo dõi tuổi phiếu điều chuyển đang đi đường (In-transit Aging Report).'
)

$WorkflowSteps = @(
    @{ Step = 'Tính Số ngày tồn kho (DOH) của từng SKU tại mỗi chi nhánh'; Actions = @('Tính Tốc độ bán trung bình ngày (ADS) và Số ngày tồn kho hiện tại (DOH = Tồn hiện tại / ADS) cho từng SKU ở mỗi cửa hàng.', 'Phân loại 3 trạng thái: Thiếu hàng (DOH < Min DOH, ví dụ < 7 ngày), Cân bằng (7-30 ngày), và Dư thừa (DOH > Max DOH, ví dụ > 45 ngày hoặc tồn không bán được trong 30 ngày).') },
    @{ Step = 'Ưu tiên điều chuyển từ Kho tổng (DC Replenishment)'; Actions = @('Lập lệnh điều chuyển từ Kho tổng về các chi nhánh đang có DOH < Min DOH; tính lượng châm hàng = (Target DOH * ADS) - Tồn hiện tại - Hàng đang đi đường, làm tròn theo quy cách thùng/lốc.', 'Nếu Kho tổng không đủ hàng cho tất cả, phân bổ theo tỷ trọng sức bán (Fair Share Allocation) ưu tiên chi nhánh có biên lợi nhuận hoặc tốc độ bán cao hơn.') },
    @{ Step = 'Kích hoạt điều chuyển ngang giữa các chi nhánh (Inter-store Transfer)'; Actions = @('Khi Kho tổng hết hàng hoặc chi nhánh có hàng bán chậm/lẻ size (Broken Sizes), tìm cặp ghép nối: Chi nhánh Dư thừa (Sender) -> Chi nhánh Thiếu hàng (Receiver) trong cùng khu vực địa lý.', 'Kiểm tra hiệu quả kinh tế trước khi duyệt lệnh: Lợi nhuận gộp kỳ vọng từ việc bán số hàng đó phải lớn hơn ít nhất 3 lần chi phí vận chuyển điều chuyển ngang.') },
    @{ Step = 'Thực hiện xuất - nhập chuyển kho 2 bước và xuất chứng từ đi đường'; Actions = @('Cửa hàng/Kho xuất tạo Phiếu chuyển kho đi (Transfer Out), đóng gói niêm phong và phát hành Phiếu xuất kho kiêm vận chuyển nội bộ (nếu chi nhánh phụ thuộc) hoặc Hóa đơn GTGT (nếu hạch toán độc lập) kẹp theo hàng đi đường.', 'Cửa hàng nhận kiểm đếm thực tế và bấm Xác nhận nhập kho (Transfer In) trên phần mềm; hệ thống tự động treo hàng ở trạng thái ''Đang đi đường (In-transit)'' trong thời gian vận chuyển.') },
    @{ Step = 'Giám sát hàng đi đường (In-transit Aging)'; Actions = @('Theo dõi báo cáo các phiếu chuyển kho ở trạng thái ''Đang đi đường'' quá thời gian Lead Time chuẩn (ví dụ > 3 ngày) để xử lý thất lạc hoặc quên bấm nhận hàng.', 'Định kỳ cuối tháng đối chiếu khóa sổ 100% các phiếu điều chuyển nội bộ trước khi kiểm kê.') }
)
$Rules = @(
    'Số ngày tồn kho (DOH) = Tồn kho khả dụng tại chi nhánh / Tốc độ bán trung bình ngày (ADS) tại chi nhánh đó.',
    'Lượng hàng cần bổ sung (Replenishment Qty) = MAX(0, (Target_DOH * ADS) - (Tồn tại chi nhánh + Hàng đang điều chuyển về)).',
    'Quy tắc Chứng từ vận chuyển nội bộ: Mọi lô hàng di chuyển giữa các kho/chi nhánh khác địa chỉ bắt buộc phải có Phiếu xuất kho kiêm vận chuyển nội bộ (đối với đơn vị phụ thuộc) hoặc Hóa đơn GTGT (đối với đơn vị độc lập) để xuất trình khi Quản lý thị trường kiểm tra.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Điều chuyển tồn kho cân bằng giữa kho tổng và các chi nhánh'
            Category = 'Bán lẻ, POS, Kho vận & Chuỗi cung ứng'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Playbook' {
        Write-Output "Playbook for $SkillSlug ($SkillId)"
        for ($i = 0; $i -lt $WorkflowSteps.Count; $i++) {
            Write-Output ("{0}. {1}" -f ($i + 1), $WorkflowSteps[$i].Step)
            foreach ($act in $WorkflowSteps[$i].Actions) { Write-Output "   - $act" }
        }
        Write-Output "Rules:"
        foreach ($r in $Rules) { Write-Output "  * $r" }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
