"""Danh mục văn bản pháp luật chính thống (nguồn Công báo Chính phủ: congbao.chinhphu.vn)
phủ đủ 10 lĩnh vực người dùng yêu cầu.

Mỗi mục gắn cố định `congbao_id` và `number` để đảm bảo tải đúng văn bản gốc,
kèm ghi chú tình trạng hiệu lực và quan hệ sửa đổi/bổ sung.
"""
from __future__ import annotations

from dataclasses import dataclass, field

DOMAINS: list[dict[str, str]] = [
    {"id": "giao_thong", "name": "Luật giao thông", "icon": "🚗"},
    {"id": "dat_dai_nha_o", "name": "Luật đất đai, nhà ở", "icon": "🏠"},
    {"id": "hinh_su", "name": "Luật hình sự", "icon": "⚖️"},
    {"id": "dan_su", "name": "Luật dân sự", "icon": "📑"},
    {"id": "lao_dong", "name": "Luật lao động", "icon": "💼"},
    {"id": "hon_nhan_gia_dinh", "name": "Luật hôn nhân và gia đình", "icon": "👨‍👩‍👧"},
    {"id": "thue_kinh_doanh", "name": "Thuế và kinh doanh", "icon": "💰"},
    {"id": "doanh_nghiep", "name": "Luật doanh nghiệp", "icon": "🏢"},
    {"id": "xu_phat_hanh_chinh", "name": "Xử phạt vi phạm hành chính", "icon": "📋"},
    {"id": "an_ninh_mang", "name": "An ninh mạng và lừa đảo trực tuyến", "icon": "🔐"},
]


@dataclass(frozen=True)
class CatalogEntry:
    id: str                         # khóa nội bộ ổn định, vd: nd-168-2024
    congbao_id: int                 # id_van_ban trên congbao.chinhphu.vn
    number: str                     # số ký hiệu chuẩn
    title: str                      # tên hiển thị chuẩn
    doc_type: str                   # Bộ luật / Luật / Văn bản hợp nhất / Nghị định
    domains: tuple[str, ...]
    effect_note: str
    amended_by: tuple[str, ...] = field(default_factory=tuple)
    is_active: bool = True


CATALOG: list[CatalogEntry] = [
    # 1. Giao thông
    CatalogEntry(
        id="nd-168-2024",
        congbao_id=43733,
        number="168/2024/NĐ-CP",
        title="Nghị định quy định xử phạt vi phạm hành chính về trật tự, an toàn giao thông trong lĩnh vực giao thông đường bộ; trừ điểm, phục hồi điểm giấy phép lái xe",
        doc_type="Nghị định",
        domains=("giao_thong", "xu_phat_hanh_chinh"),
        effect_note="Có hiệu lực từ 01/01/2025; đã được sửa đổi, bổ sung một số điều bởi Nghị định 238/2026/NĐ-CP.",
        amended_by=("238/2026/NĐ-CP",),
    ),
    CatalogEntry(
        id="nd-238-2026",
        congbao_id=469913,
        number="238/2026/NĐ-CP",
        title="Nghị định sửa đổi, bổ sung một số điều của Nghị định số 168/2024/NĐ-CP về xử phạt vi phạm hành chính trật tự, an toàn giao thông đường bộ",
        doc_type="Nghị định",
        domains=("giao_thong", "xu_phat_hanh_chinh"),
        effect_note="Có hiệu lực từ 15/08/2026 (sửa đổi, bổ sung Nghị định 168/2024/NĐ-CP).",
    ),
    CatalogEntry(
        id="luat-ttatgtdb-2024",
        congbao_id=42555,
        number="36/2024/QH15",
        title="Luật Trật tự, an toàn giao thông đường bộ",
        doc_type="Luật",
        domains=("giao_thong",),
        effect_note="Có hiệu lực từ 01/01/2025 (một số quy định từ 01/01/2026).",
    ),
    CatalogEntry(
        id="vbhn-luat-duong-bo-2026",
        congbao_id=469134,
        number="49/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Đường bộ",
        doc_type="Văn bản hợp nhất",
        domains=("giao_thong",),
        effect_note="Văn bản hợp nhất do Văn phòng Quốc hội ban hành ngày 17/03/2026.",
    ),

    CatalogEntry(
        id="vbhn-blhh-2025",
        congbao_id=46009,
        number="101/VBHN-VPQH",
        title="Văn bản hợp nhất Bộ luật Hàng hải Việt Nam",
        doc_type="Văn bản hợp nhất",
        domains=("giao_thong", "thue_kinh_doanh"),
        effect_note="Văn bản hợp nhất Bộ luật Hàng hải Việt Nam do Văn phòng Quốc hội ban hành ngày 26/08/2025 (1 trong 6 Bộ luật gốc hiện hành).",
    ),

    # 2. Đất đai, nhà ở
    CatalogEntry(
        id="vbhn-luat-dat-dai-2026",
        congbao_id=469129,
        number="44/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Đất đai",
        doc_type="Văn bản hợp nhất",
        domains=("dat_dai_nha_o",),
        effect_note="Đang có hiệu lực đến hết 30/06/2027 (VBHN ban hành 16/03/2026); sẽ được thay thế bởi Luật Đất đai số 47/2026/QH16 (hiệu lực từ 01/07/2027).",
    ),
    CatalogEntry(
        id="vbhn-luat-nha-o-2025",
        congbao_id=46136,
        number="132/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Nhà ở",
        doc_type="Văn bản hợp nhất",
        domains=("dat_dai_nha_o",),
        effect_note="Đang có hiệu lực đến hết 30/06/2027 (VBHN ban hành 29/08/2025); sẽ được thay thế bởi Luật Nhà ở năm 2026 (hiệu lực từ 01/07/2027).",
    ),
    CatalogEntry(
        id="vbhn-luat-kdbds-2025",
        congbao_id=44399,
        number="06/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Kinh doanh bất động sản",
        doc_type="Văn bản hợp nhất",
        domains=("dat_dai_nha_o", "thue_kinh_doanh"),
        effect_note="Đang có hiệu lực đến hết 30/06/2027 (VBHN ban hành 21/02/2025); sẽ được thay thế bởi Luật Kinh doanh bất động sản năm 2026 (hiệu lực từ 01/07/2027).",
    ),

    # 3. Hình sự (kiêm tố tụng hình sự & tội phạm công nghệ cao)
    CatalogEntry(
        id="vbhn-blhs-2025",
        congbao_id=46165,
        number="135/VBHN-VPQH",
        title="Văn bản hợp nhất Bộ luật Hình sự",
        doc_type="Văn bản hợp nhất",
        domains=("hinh_su", "an_ninh_mang"),
        effect_note="Đang có hiệu lực đến hết 28/02/2027 (VBHN ban hành 05/09/2025); sẽ được thay thế bởi Bộ luật Hình sự 2026 từ 01/03/2027 (một số quy định có lợi như bỏ tử hình 6 tội danh áp dụng ngay từ ngày công bố 11/12/2026).",
    ),
    CatalogEntry(
        id="vbhn-bltths-2025",
        congbao_id=46029,
        number="104/VBHN-VPQH",
        title="Văn bản hợp nhất Bộ luật Tố tụng hình sự",
        doc_type="Văn bản hợp nhất",
        domains=("hinh_su",),
        effect_note="Đang có hiệu lực đến hết 28/02/2027 (VBHN ban hành 27/08/2025); sẽ được thay thế bởi Bộ luật Tố tụng hình sự 2026 (hiệu lực từ 01/03/2027).",
    ),

    # 4. Dân sự & Tố tụng dân sự
    CatalogEntry(
        id="blds-2015",
        congbao_id=18397,
        number="91/2015/QH13",
        title="Bộ luật Dân sự năm 2015",
        doc_type="Bộ luật",
        domains=("dan_su",),
        effect_note="Có hiệu lực từ 01/01/2017 (1 trong 6 Bộ luật gốc hiện hành; bản PDF Công báo Chính phủ có lớp văn bản gốc).",
    ),
    CatalogEntry(
        id="vbhn-blttds-2026",
        congbao_id=468974,
        number="21/VBHN-VPQH",
        title="Văn bản hợp nhất Bộ luật Tố tụng dân sự",
        doc_type="Văn bản hợp nhất",
        domains=("dan_su",),
        effect_note="Văn bản hợp nhất Bộ luật Tố tụng dân sự do Văn phòng Quốc hội ban hành ngày 12/02/2026 (1 trong 6 Bộ luật gốc hiện hành).",
    ),

    # 5. Lao động
    CatalogEntry(
        id="vbhn-blld-2025",
        congbao_id=46084,
        number="125/VBHN-VPQH",
        title="Văn bản hợp nhất Bộ luật Lao động",
        doc_type="Văn bản hợp nhất",
        domains=("lao_dong",),
        effect_note="Đang có hiệu lực (VBHN ban hành 27/08/2025); sẽ được sửa đổi, bổ sung một số điều bởi Luật số 52/2026/QH16 (bổ sung 2 ngày nghỉ lễ 27/7 và 24/11 hưởng nguyên lương, hiệu lực từ 01/03/2027).",
    ),
    CatalogEntry(
        id="vbhn-luat-bhxh-2025",
        congbao_id=45848,
        number="58/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Bảo hiểm xã hội",
        doc_type="Văn bản hợp nhất",
        domains=("lao_dong",),
        effect_note="Đang có hiệu lực (VBHN ban hành 15/08/2025); sẽ được sửa đổi, bổ sung một số điều bởi Luật số 53/2026/QH16 (hiệu lực từ 01/03/2027).",
    ),

    # 6. Hôn nhân, gia đình & Dân số
    CatalogEntry(
        id="vbhn-luat-hngd-2025",
        congbao_id=46059,
        number="121/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Hôn nhân và gia đình",
        doc_type="Văn bản hợp nhất",
        domains=("hon_nhan_gia_dinh",),
        effect_note="Văn bản hợp nhất Luật Hôn nhân và gia đình ban hành ngày 27/08/2025.",
    ),
    CatalogEntry(
        id="luat-dan-so-2025",
        congbao_id=468675,
        number="113/2025/QH15",
        title="Luật Dân số năm 2025",
        doc_type="Luật",
        domains=("hon_nhan_gia_dinh",),
        effect_note="Luật độc lập mới (nâng cấp từ Pháp lệnh Dân số), có hiệu lực từ 01/07/2026.",
    ),

    # 7. Thuế và kinh doanh
    CatalogEntry(
        id="luat-quan-ly-thue-2025",
        congbao_id=468670,
        number="108/2025/QH15",
        title="Luật Quản lý thuế năm 2025",
        doc_type="Luật",
        domains=("thue_kinh_doanh",),
        effect_note="Có hiệu lực từ 01/07/2026.",
    ),
    CatalogEntry(
        id="luat-tncn-2025",
        congbao_id=468671,
        number="109/2025/QH15",
        title="Luật Thuế thu nhập cá nhân năm 2025",
        doc_type="Luật",
        domains=("thue_kinh_doanh",),
        effect_note="Có hiệu lực từ 01/07/2026; đã sửa đổi một số điều bởi Luật 09/2026/QH16 (hiệu lực 24/04/2026) và tiếp tục được sửa đổi tại Kỳ họp thứ 2 QH khóa XVI (tháng 11/2026).",
        amended_by=("09/2026/QH16",),
    ),
    CatalogEntry(
        id="luat-sua-4-luat-thue-2026",
        congbao_id=469536,
        number="09/2026/QH16",
        title="Luật sửa đổi, bổ sung một số điều của Luật Thuế thu nhập cá nhân, Luật Thuế giá trị gia tăng, Luật Thuế thu nhập doanh nghiệp và Luật Thuế tiêu thụ đặc biệt",
        doc_type="Luật",
        domains=("thue_kinh_doanh", "doanh_nghiep"),
        effect_note="Thông qua tại Kỳ họp thứ Nhất QH khóa XVI, có hiệu lực thi hành từ 24/04/2026.",
    ),
    CatalogEntry(
        id="vbhn-luat-gtgt-2026",
        congbao_id=469597,
        number="114/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Thuế giá trị gia tăng",
        doc_type="Văn bản hợp nhất",
        domains=("thue_kinh_doanh",),
        effect_note="Văn bản hợp nhất ban hành ngày 20/05/2026 (đã tích hợp Luật 09/2026/QH16).",
    ),
    CatalogEntry(
        id="vbhn-luat-tndn-2026",
        congbao_id=469596,
        number="113/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Thuế thu nhập doanh nghiệp",
        doc_type="Văn bản hợp nhất",
        domains=("thue_kinh_doanh", "doanh_nghiep"),
        effect_note="Văn bản hợp nhất ban hành ngày 20/05/2026 (đã tích hợp Luật 09/2026/QH16); tiếp tục có nội dung sửa đổi tại Kỳ họp thứ 2 QH khóa XVI (tháng 11/2026).",
    ),
    CatalogEntry(
        id="luat-thuong-mai-dien-tu-2025",
        congbao_id=468683,
        number="122/2025/QH15",
        title="Luật Thương mại điện tử năm 2025",
        doc_type="Luật",
        domains=("thue_kinh_doanh", "an_ninh_mang"),
        effect_note="Luật độc lập mới ban hành ngày 10/12/2025, có hiệu lực từ 01/07/2026.",
    ),
    CatalogEntry(
        id="vbhn-xpvhc-thue-2024",
        congbao_id=41042,
        number="03/VBHN-BTC",
        title="Văn bản hợp nhất Nghị định quy định xử phạt vi phạm hành chính về thuế, hóa đơn",
        doc_type="Văn bản hợp nhất",
        domains=("thue_kinh_doanh", "xu_phat_hanh_chinh"),
        effect_note="Văn bản hợp nhất Nghị định 125/2020/NĐ-CP và các văn bản sửa đổi (ban hành 04/01/2024).",
    ),

    # 8. Doanh nghiệp
    CatalogEntry(
        id="vbhn-luat-doanh-nghiep-2025",
        congbao_id=45865,
        number="67/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Doanh nghiệp",
        doc_type="Văn bản hợp nhất",
        domains=("doanh_nghiep", "thue_kinh_doanh"),
        effect_note="Văn bản hợp nhất Luật Doanh nghiệp do Văn phòng Quốc hội ban hành ngày 15/08/2025.",
    ),
    CatalogEntry(
        id="luat-dau-tu-2025",
        congbao_id=468703,
        number="143/2025/QH15",
        title="Luật Đầu tư năm 2025",
        doc_type="Luật",
        domains=("doanh_nghiep", "thue_kinh_doanh"),
        effect_note="Có hiệu lực từ 01/03/2026; tiếp tục có nội dung sửa đổi, bổ sung tại Kỳ họp thứ 2 QH khóa XVI (tháng 11/2026).",
    ),

    # 9. Xử phạt vi phạm hành chính
    CatalogEntry(
        id="vbhn-luat-xlvphc-2025",
        congbao_id=45857,
        number="63/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Xử lý vi phạm hành chính",
        doc_type="Văn bản hợp nhất",
        domains=("xu_phat_hanh_chinh",),
        effect_note="Đang có hiệu lực đến hết 31/12/2027 (VBHN ban hành 15/08/2025); sẽ được thay thế bởi Luật Xử lý vi phạm hành chính năm 2026 (hiệu lực từ 01/01/2028).",
    ),
    CatalogEntry(
        id="nd-282-2025",
        congbao_id=46543,
        number="282/2025/NĐ-CP",
        title="Nghị định quy định xử phạt vi phạm hành chính trong lĩnh vực an ninh, trật tự, an toàn xã hội; phòng, chống tệ nạn xã hội; phòng, chống bạo lực gia đình",
        doc_type="Nghị định",
        domains=("xu_phat_hanh_chinh", "hon_nhan_gia_dinh"),
        effect_note="Ban hành ngày 30/10/2025 (thay thế Nghị định 144/2021/NĐ-CP).",
    ),

    # 10. An ninh mạng, chuyển đổi số & trí tuệ nhân tạo
    CatalogEntry(
        id="luat-an-ninh-mang-2025",
        congbao_id=468678,
        number="116/2025/QH15",
        title="Luật An ninh mạng năm 2025",
        doc_type="Luật",
        domains=("an_ninh_mang",),
        effect_note="Có hiệu lực từ 01/07/2026 (bên cạnh đó Luật An ninh dữ liệu 2026 sẽ có hiệu lực từ 01/07/2027).",
    ),
    CatalogEntry(
        id="luat-tri-tue-nhan-tao-2025",
        congbao_id=468694,
        number="134/2025/QH15",
        title="Luật Trí tuệ nhân tạo năm 2025",
        doc_type="Luật",
        domains=("an_ninh_mang", "doanh_nghiep"),
        effect_note="Luật độc lập mới ban hành ngày 10/12/2025, có hiệu lực từ 01/03/2026.",
    ),
    CatalogEntry(
        id="luat-chuyen-doi-so-2025",
        congbao_id=468708,
        number="148/2025/QH15",
        title="Luật Chuyển đổi số năm 2025",
        doc_type="Luật",
        domains=("an_ninh_mang",),
        effect_note="Luật độc lập mới ban hành ngày 11/12/2025, có hiệu lực từ 01/07/2026.",
    ),
    CatalogEntry(
        id="luat-bvdlcn-2025",
        congbao_id=45578,
        number="91/2025/QH15",
        title="Luật Bảo vệ dữ liệu cá nhân năm 2025",
        doc_type="Luật",
        domains=("an_ninh_mang",),
        effect_note="Ban hành ngày 26/06/2025 (Bộ luật Hình sự 2026 hiệu lực 01/03/2027 bổ sung thêm tội danh xâm phạm dữ liệu cá nhân).",
    ),
    CatalogEntry(
        id="vbhn-luat-gddt-2026",
        congbao_id=469121,
        number="36/VBHN-VPQH",
        title="Văn bản hợp nhất Luật Giao dịch điện tử",
        doc_type="Văn bản hợp nhất",
        domains=("an_ninh_mang", "thue_kinh_doanh"),
        effect_note="Văn bản hợp nhất ban hành ngày 13/03/2026.",
    ),
    CatalogEntry(
        id="nd-15-2020",
        congbao_id=30682,
        number="15/2020/NĐ-CP",
        title="Nghị định quy định xử phạt vi phạm hành chính trong lĩnh vực bưu chính, viễn thông, tần số vô tuyến điện, công nghệ thông tin và giao dịch điện tử",
        doc_type="Nghị định",
        domains=("an_ninh_mang", "xu_phat_hanh_chinh"),
        effect_note="Đã được sửa đổi, bổ sung một số điều bởi Nghị định 14/2022/NĐ-CP.",
        amended_by=("14/2022/NĐ-CP",),
    ),
    CatalogEntry(
        id="nd-14-2022",
        congbao_id=36772,
        number="14/2022/NĐ-CP",
        title="Nghị định sửa đổi, bổ sung một số điều của Nghị định số 15/2020/NĐ-CP và Nghị định số 119/2020/NĐ-CP",
        doc_type="Nghị định",
        domains=("an_ninh_mang", "xu_phat_hanh_chinh"),
        effect_note="Có hiệu lực từ 27/01/2022 (sửa đổi, bổ sung Nghị định 15/2020/NĐ-CP).",
    ),
]

