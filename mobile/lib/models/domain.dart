import 'json_utils.dart';

/// Lĩnh vực pháp luật (GET /api/domains).
class LegalDomain {
  final String id;
  final String name;
  final String icon;
  final int documentCount;

  const LegalDomain({
    required this.id,
    required this.name,
    this.icon = '📘',
    this.documentCount = 0,
  });

  factory LegalDomain.fromJson(Map<String, dynamic> json) {
    final id = asString(json['id']);
    final fallback = kFallbackDomains.where((d) => d.id == id).firstOrNull;
    return LegalDomain(
      id: id,
      name: asStringOrNull(json['name']) ?? fallback?.name ?? id,
      icon: asStringOrNull(json['icon']) ?? fallback?.icon ?? '📘',
      documentCount: asInt(json['document_count']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'document_count': documentCount,
      };
}

/// Danh sách tĩnh dùng khi không gọi được API (khớp id trong API.md).
const List<LegalDomain> kFallbackDomains = [
  LegalDomain(id: 'giao_thong', name: 'Luật giao thông', icon: '🚗'),
  LegalDomain(id: 'dat_dai_nha_o', name: 'Đất đai – Nhà ở', icon: '🏠'),
  LegalDomain(id: 'hinh_su', name: 'Hình sự', icon: '⚖️'),
  LegalDomain(id: 'dan_su', name: 'Dân sự', icon: '🤝'),
  LegalDomain(id: 'lao_dong', name: 'Lao động', icon: '👷'),
  LegalDomain(
      id: 'hon_nhan_gia_dinh', name: 'Hôn nhân và gia đình', icon: '👨‍👩‍👧'),
  LegalDomain(id: 'thue_kinh_doanh', name: 'Thuế – Kinh doanh', icon: '💰'),
  LegalDomain(id: 'doanh_nghiep', name: 'Doanh nghiệp', icon: '🏢'),
  LegalDomain(
      id: 'xu_phat_hanh_chinh', name: 'Xử phạt hành chính', icon: '📋'),
  LegalDomain(id: 'an_ninh_mang', name: 'An ninh mạng', icon: '🛡️'),
];

/// Câu hỏi gợi ý theo lĩnh vực.
const Map<String, List<String>> kExampleQuestions = {
  'giao_thong': [
    'Đi xe máy vượt đèn đỏ bị phạt bao nhiêu?',
    'Không đội mũ bảo hiểm khi đi xe máy bị xử phạt thế nào?',
    'Uống rượu bia rồi lái ô tô bị phạt ra sao?',
  ],
  'dat_dai_nha_o': [
    'Điều kiện để được cấp Giấy chứng nhận quyền sử dụng đất là gì?',
    'Mua bán nhà ở có bắt buộc công chứng không?',
    'Hàng xóm lấn chiếm đất thì giải quyết thế nào?',
  ],
  'hinh_su': [
    'Tội trộm cắp tài sản bị xử lý như thế nào?',
    'Độ tuổi chịu trách nhiệm hình sự là bao nhiêu?',
    'Cố ý gây thương tích bị truy cứu trách nhiệm hình sự khi nào?',
  ],
  'dan_su': [
    'Cho vay tiền không có giấy tờ có đòi lại được không?',
    'Thời hiệu khởi kiện tranh chấp hợp đồng là bao lâu?',
    'Người để lại di chúc cần đáp ứng điều kiện gì?',
  ],
  'lao_dong': [
    'Công ty chậm trả lương thì người lao động có quyền gì?',
    'Người lao động được nghỉ phép năm bao nhiêu ngày?',
    'Đơn phương chấm dứt hợp đồng lao động cần báo trước bao lâu?',
  ],
  'hon_nhan_gia_dinh': [
    'Điều kiện kết hôn theo pháp luật là gì?',
    'Ly hôn thì quyền nuôi con được giải quyết thế nào?',
    'Tài sản riêng của vợ, chồng gồm những gì?',
  ],
  'thue_kinh_doanh': [
    'Hộ kinh doanh có phải nộp thuế thu nhập cá nhân không?',
    'Mức giảm trừ gia cảnh khi tính thuế TNCN là bao nhiêu?',
    'Bán hàng online có phải đăng ký kinh doanh không?',
  ],
  'doanh_nghiep': [
    'Thủ tục thành lập công ty TNHH một thành viên như thế nào?',
    'Ai không được quyền thành lập doanh nghiệp?',
    'Vốn điều lệ phải góp trong thời hạn bao lâu?',
  ],
  'xu_phat_hanh_chinh': [
    'Thời hiệu xử phạt vi phạm hành chính là bao lâu?',
    'Thời hạn nộp tiền phạt vi phạm hành chính là bao nhiêu ngày?',
    'Có được khiếu nại quyết định xử phạt hành chính không?',
  ],
  'an_ninh_mang': [
    'Đăng tin sai sự thật trên mạng xã hội bị xử lý thế nào?',
    'Doanh nghiệp phải lưu trữ dữ liệu người dùng tại Việt Nam không?',
    'Hành vi nào bị nghiêm cấm về an ninh mạng?',
  ],
};

const List<String> kGeneralExampleQuestions = [
  'Đi xe máy vượt đèn đỏ bị phạt bao nhiêu?',
  'Công ty chậm trả lương thì người lao động có quyền gì?',
  'Điều kiện kết hôn theo pháp luật là gì?',
];

List<String> exampleQuestionsFor(String? domainId) {
  if (domainId == null) return kGeneralExampleQuestions;
  return kExampleQuestions[domainId] ?? kGeneralExampleQuestions;
}
