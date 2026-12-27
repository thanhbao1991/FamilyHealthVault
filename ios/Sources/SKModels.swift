import Foundation

// Model dùng chung cho cả lưu trữ lẫn màn hình. Ngày giữ dạng chuỗi "yyyy-MM-ddTHH:mm:ss" theo giờ treo tường của người dùng
// (không kèm múi giờ): đi nước khác thì ngày khám, giờ uống thuốc vẫn đọc đúng như lúc ghi.
// Trường "tính lại" (đếm, mức độ, so lần trước…) luôn được động cơ tính khi đọc, không lưu.

/// Bản ghi lưu trong máy: có mã và lúc sửa cuối để gộp hai bản sao lưu.
protocol SKBanGhi: Codable {
    var id: String? { get set }
    var suaLuc: Double? { get set }
}

struct SKThanhVien: SKBanGhi, Identifiable, Hashable {
    var id: String?
    var hoTen: String
    var tenGoi: String?
    var namSinh: Int?
    var gioiTinh: String?
    var nhomMau: String?
    var chieuCaoCm: Double?
    var canNangKg: Double?
    var diUng: String?
    var benhNen: String?
    var ghiChu: String?
    var lienHeTen: String?
    var lienHeSdt: String?
    var thuTu: Int?
    var suaLuc: Double?
    /// Gợi ý bổ sung hồ sơ đã từ chối (xem `SKGoiYHoSo.id`).
    var boQua: [String]?
    // tính lại
    var soLanKham: Int?
    var lanKhamGanNhat: String?
    var ngayTaiKhamToi: String?

    var tenHienThi: String { tenGoi?.skNil ?? hoTen }

    var tuoi: Int? {
        guard let namSinh else { return nil }
        return SKNgay.lich.component(.year, from: Date()) - namSinh
    }

    /// Giới tính lưu cố định "Nam"/"Nữ", hiện theo ngôn ngữ.
    var gioiTinhHien: String? {
        switch gioiTinh {
        case "Nam": return T("Nam", "Male")
        case "Nữ": return T("Nữ", "Female")
        default: return nil
        }
    }

    /// "38 tuổi · Nữ".
    var moTaNgan: String {
        [tuoi.map { T("\($0) tuổi", "Age \($0)") }, gioiTinhHien].compactMap { $0 }.joined(separator: " · ")
    }
}

struct SKLanKhamTomTat: Identifiable, Hashable {
    let id: String
    let thanhVienId: String
    let ngayKham: String
    let coSoYTe: String?
    let bacSi: String?
    let chanDoan: String?
    let ngayBenh: Int?
    let ngayTaiKham: String?
    let soChiSo: Int
    let soBatThuong: Int
    let mucDoCaoNhat: Int
    let soTep: Int
}

struct SKLanKham: SKBanGhi {
    var id: String?
    var thanhVienId: String
    var ngayKham: String
    var coSoYTe: String?
    var bacSi: String?
    var chanDoan: String?
    var ngayKhoiPhat: String?
    var ngayTaiKham: String?
    var ghiChu: String?
    var ketQuas: [SKKetQua]
    var ngayBenh: Int?
    var teps: [SKTep]?
    var taoLuc: Double?
    var suaLuc: Double?
}

struct SKKetQua: Codable, Hashable {
    var id: String?
    var maChiSo: String
    var tenChiSo: String
    var tenTrenPhieu: String?
    var giaTri: Double?
    var giaTriChu: String?
    var donVi: String?
    var thamChieuThap: Double?
    var thamChieuCao: Double?
    var thamChieuChu: String?
    var thuTu: Int
    // tính lại
    var daNhanDien: Bool?
    var nhom: String?
    var mucDo: Int?
    var giaiThich: String?
    var thamChieuThapDung: Double?
    var thamChieuCaoDung: Double?
    var thamChieuMacDinh: Bool?
    var giaTriTruoc: Double?
    var ngayTruoc: String?
    var chenhLech: Double?
    var phanTramThayDoi: Double?
    var xuHuong: String?

    /// Chữ hiện ở ô kết quả: giữ nguyên chữ in trên phiếu nếu có ("Âm tính", "< 5"), không thì số.
    var chuKetQua: String { giaTriChu?.skNil ?? SKSo.chu(giaTri) }

    /// "150 – 400", "≤ 5,2", "≥ 1" — khoảng đang dùng để đối chiếu.
    var chuThamChieu: String? {
        thamChieuChu?.skNil ?? SKSo.khoang(thamChieuThapDung ?? thamChieuThap, thamChieuCaoDung ?? thamChieuCao)
    }
}

struct SKTep: Codable, Identifiable, Hashable {
    let id: String
    let tenTep: String
    let loaiNoiDung: String
    let kichThuoc: Int
    let ngayTao: String

    var laPdf: Bool { loaiNoiDung.lowercased().contains("pdf") }
}

struct SKPhieuDoc {
    var ngayKham: String?
    var coSoYTe: String?
    var bacSi: String?
    var chanDoan: String?
    var hoTenTrenPhieu: String?
    var ketQuas: [SKKetQua]
    var ghiChu: [String]
    var nguoi = SKNguoiTrenPhieu()
}

struct SKDiem: Hashable {
    let lanKhamId: String
    let ngay: String
    let giaTri: Double
    let mucDo: Int
    let ngayBenh: Int?
}

struct SKXuHuong: Identifiable, Hashable {
    let maChiSo: String
    let tenChiSo: String
    let tenNgan: String
    let nhom: String?
    let donVi: String?
    let thamChieuThap: Double?
    let thamChieuCao: Double?
    let xuHuong: String
    let mucDoMoiNhat: Int
    let quanTrong: Bool
    let diem: [SKDiem]

    var id: String { maChiSo }
    var xuHuongTen: String { SK.tenXuHuong(xuHuong) }
}

struct SKCanhBao: Hashable {
    let mucDo: Int
    let tieuDe: String
    let noiDung: String
}

struct SKDongTomTat: Hashable {
    let maChiSo: String
    let tenChiSo: String
    let noiDung: String
    let mucDo: Int
    let xuHuong: String?
    var thuTu: Int? = nil
}

struct SKTomTat {
    let tongQuan: String
    let mucDoTongQuan: Int
    let lanKhamMoiNhat: String?
    let ngayBenh: Int?
    let nghiSotXuatHuyet: Bool
    let canhBao: [SKCanhBao]
    let dong: [SKDongTomTat]
    let cauHoiBacSi: [String]
}

struct SKThuoc: SKBanGhi, Identifiable, Hashable {
    var id: String?
    var thanhVienId: String
    var lanKhamId: String?
    var tenThuoc: String
    var hoatChat: String?
    var hamLuong: String?
    var lieuDung: String?
    var gioUong: [String]
    var ngayBatDau: String
    var ngayKetThuc: String?
    var nhacUong: Bool
    var ghiChu: String?
    var suaLuc: Double?
    // tính lại
    var dangDung: Bool?
    var nhomThuoc: [String]?
}

struct SKCanhBaoThuoc: Hashable {
    let mucDo: Int
    let tieuDe: String
    let noiDung: String
    let thuocIds: [String]
}

struct SKTuThuoc {
    let thuocs: [SKThuoc]
    let canhBao: [SKCanhBaoThuoc]
}

struct SKHoatChatGoiY: Hashable {
    let hoatChat: String
    let nhomThuoc: [String]
}

struct SKNhatKy: SKBanGhi, Identifiable, Hashable {
    var id: String?
    var thanhVienId: String
    var thoiGian: String
    var nhietDo: Double?
    var canNangKg: Double?
    var nhipTim: Int?
    var huyetApTamThu: Int?
    var huyetApTamTruong: Int?
    var spO2: Int?
    var nuocTieu: String?
    var phatBan = false
    var phuTayChan = false
    var xuatHuyet = false
    var dauBung = false
    var nonNhieu = false
    var luDu = false
    var khoTho = false
    var trieuChungKhac: String?
    var ghiChu: String?
    var suaLuc: Double?
    // tính lại
    var mucDo: Int?
    var canhBao: [String]?
}

struct SKMuiTiem: SKBanGhi, Identifiable, Hashable {
    var id: String?
    var thanhVienId: String
    var tenVacXin: String
    var phongBenh: String?
    var muiThu: Int?
    var ngayTiem: String
    var soLo: String?
    var hangSanXuat: String?
    var noiTiem: String?
    var ngayHenMuiSau: String?
    var nhacHen: Bool
    var ghiChu: String?
    var suaLuc: Double?
}

struct SKNhacHen: Identifiable, Hashable {
    let loai: String
    let id: String
    let thanhVienId: String
    let tenThanhVien: String
    let thoiGian: String?
    let tieuDe: String
    let noiDung: String?
    var gioUong: [String] = []
    var ngayKetThuc: String?
}

struct SKChiSo: Identifiable, Hashable {
    let ma: String
    let ten: String
    let tenNgan: String
    let nhom: String
    let donVi: String?
    let dinhTinh: Bool
    let thamChieuThap: Double?
    let thamChieuCao: Double?

    var id: String { ma }
}

struct SKLoi: Error, Equatable {
    let thongBao: String
}

// MARK: - Ngày giờ

enum SKNgay {
    static var lich: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        c.locale = Ngon.locale
        return c
    }

    private static let khoa = NSLock()
    private static var nho: [String: DateFormatter] = [:]

    private static func bo(_ ten: String, _ dat: (DateFormatter) -> Void) -> DateFormatter {
        let ma = "\(ten)|\(Ngon.locale.identifier)|\(TimeZone.autoupdatingCurrent.identifier)"
        khoa.lock()
        defer { khoa.unlock() }
        if let f = nho[ma] { return f }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: TimeZone.autoupdatingCurrent.identifier) ?? .current
        f.locale = Ngon.locale
        dat(f)
        nho[ma] = f
        return f
    }

    private static func luu(_ mau: String) -> DateFormatter {
        bo("luu:" + mau) {
            $0.locale = Locale(identifier: "en_US_POSIX")
            $0.dateFormat = mau
            $0.isLenient = true   // giờ rơi vào khoảng đổi giờ mùa hè vẫn đọc được
        }
    }

    static func doc(_ s: String?) -> Date? {
        guard let s, s.count >= 10 else { return nil }
        if s.count >= 19, let d = luu("yyyy-MM-dd'T'HH:mm:ss").date(from: String(s.prefix(19))) { return d }
        return luu("yyyy-MM-dd").date(from: String(s.prefix(10)))
    }

    static func viet(_ d: Date) -> String { luu("yyyy-MM-dd'T'HH:mm:ss").string(from: d) }

    /// Chỉ phần ngày (00:00).
    static func vietNgay(_ d: Date) -> String { luu("yyyy-MM-dd").string(from: d) + "T00:00:00" }

    /// "27/12/2026" (Việt) — "27 Dec 2026" / "Dec 27, 2026" (Anh, theo vùng máy).
    static func chuNgay(_ d: Date) -> String {
        bo("ngay") { if Ngon.laViet { $0.dateFormat = "dd/MM/yyyy" } else { $0.dateStyle = .medium } }.string(from: d)
    }

    static func chuNgay(_ s: String?) -> String { doc(s).map { chuNgay($0) } ?? "" }

    static func chuNgayNgan(_ d: Date) -> String {
        bo("ngan") { if Ngon.laViet { $0.dateFormat = "dd/MM" } else { $0.setLocalizedDateFormatFromTemplate("dMMM") } }.string(from: d)
    }

    static func chuNgayNgan(_ s: String?) -> String { doc(s).map { chuNgayNgan($0) } ?? "" }

    static func chuGio(_ d: Date) -> String {
        bo("gio") { if Ngon.laViet { $0.dateFormat = "HH:mm" } else { $0.dateStyle = .none; $0.timeStyle = .short } }.string(from: d)
    }

    static func chuGio(_ s: String?) -> String { doc(s).map { chuGio($0) } ?? "" }

    /// Giờ uống lưu "07:00" → hiện theo vùng máy ("7:00 AM" ở Mỹ).
    static func chuGioUong(_ g: String) -> String { doc("2026-01-01T\(g):00").map { chuGio($0) } ?? g }

    /// "Hôm nay", "Ngày mai", "Thứ Hai 30/12", "12/01/2027".
    static func chuGan(_ s: String?) -> String {
        guard let d = doc(s) else { return "" }
        switch soNgay(tu: Date(), den: d) {
        case 0: return T("Hôm nay", "Today")
        case 1: return T("Ngày mai", "Tomorrow")
        case -1: return T("Hôm qua", "Yesterday")
        case 2...6: return bo("thu") { $0.dateFormat = "EEEE" }.string(from: d).skVietHoaDau + T(" ", ", ") + chuNgayNgan(d)
        default: return chuNgay(d)
        }
    }

    /// Số ngày theo lịch từ `tu` tới `den` (âm = đã qua).
    static func soNgay(tu: Date, den: Date) -> Int {
        let c = lich
        return c.dateComponents([.day], from: c.startOfDay(for: tu), to: c.startOfDay(for: den)).day ?? 0
    }

    static func conMayNgay(_ s: String?) -> Int? { doc(s).map { soNgay(tu: Date(), den: $0) } }

    static func cong(_ d: Date, _ soNgay: Int) -> Date { lich.date(byAdding: .day, value: soNgay, to: d) ?? d }
}

// MARK: - Số

enum SKSo {
    private static func bo(_ le: Int) -> NumberFormatter {
        let f = NumberFormatter()
        f.locale = Ngon.locale
        f.numberStyle = .decimal
        f.usesGroupingSeparator = false
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = le
        f.roundingMode = .halfUp
        return f
    }

    private static func viet(_ v: Double, _ le: Int) -> String { bo(le).string(from: NSNumber(value: v)) ?? String(v) }

    /// Hiển thị: làm tròn theo độ lớn (≥100: số nguyên, ≥10: 1 lẻ, còn lại 2 lẻ).
    static func chu(_ v: Double?) -> String {
        guard let v else { return "" }
        let a = abs(v)
        return viet(v, a >= 100 ? 0 : (a >= 10 ? 1 : 2))
    }

    /// Luôn tối đa 1 lẻ (nhiệt độ, cân nặng, chiều cao).
    static func chu1(_ v: Double) -> String { viet(v, 1) }

    /// Đủ 4 lẻ — dùng khi đưa số vào ô sửa (không mất chữ số khi lưu lại).
    static func chuDayDu(_ v: Double?) -> String { v.map { viet($0, 4) } ?? "" }

    static func khoang(_ thap: Double?, _ cao: Double?) -> String? {
        switch (thap, cao) {
        case let (t?, c?): return "\(chu(t)) – \(chu(c))"
        case let (t?, nil): return "≥ \(chu(t))"
        case let (nil, c?): return "≤ \(chu(c))"
        default: return nil
        }
    }

    /// Đọc số người dùng gõ ("37,5" hoặc "37.5"); rỗng/sai → nil.
    static func doc(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, let v = Double(t), v.isFinite else { return nil }
        return v
    }

    static func docNguyen(_ s: String) -> Int? { Int(s.trimmingCharacters(in: .whitespaces)) }
}

extension String {
    /// Chuỗi rỗng/toàn khoảng trắng → nil.
    var skNil: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    /// Đứng giữa câu: tiếng Việt viết thường ("thứ hai 30/12"), tiếng Anh giữ nguyên ("Monday, Dec 30").
    var skGiuaCau: String { Ngon.laViet ? lowercased() : self }

    var skVietHoaDau: String { prefix(1).uppercased() + dropFirst() }

    /// Bỏ khoảng trắng thừa, rỗng → nil, cắt tối đa `max` ký tự.
    func skCat(_ max: Int) -> String? { skNil.map { String($0.prefix(max)) } }
}

/// "1 result", "3 results" — số đếm trong câu tiếng Anh.
func skDem(_ n: Int, _ mot: String) -> String { "\(n) \(mot)\(n == 1 ? "" : "s")" }
