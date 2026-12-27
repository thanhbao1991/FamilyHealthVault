import Foundation

// Ba thứ quyết định cách app nói chuyện với từng người dùng: ngôn ngữ (Việt/Anh), phạm vi nhận xét (chỉ bật ở Việt Nam)
// và hệ đơn vị. Mỗi thứ có biến `ep` để test/chụp ảnh ép giá trị cố định.

enum SKNgonNgu: String, CaseIterable, Identifiable {
    case vi, en

    var id: String { rawValue }
    var ten: String { self == .vi ? "Tiếng Việt" : "English" }
}

enum Ngon {
    private static let khoa = "fhv.ngonNgu"
    static var ep: SKNgonNgu? { didSet { nho = nil } }
    private static var nho: SKNgonNgu?

    /// Người dùng tự chọn trong Cài đặt; nil = theo ngôn ngữ máy.
    static var chon: SKNgonNgu? {
        get { UserDefaults.standard.string(forKey: khoa).flatMap { SKNgonNgu(rawValue: $0) } }
        set {
            UserDefaults.standard.set(newValue?.rawValue, forKey: khoa)
            nho = nil
        }
    }

    static var macDinh: SKNgonNgu {
        (Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("vi") ? .vi : .en
    }

    static var la: SKNgonNgu {
        if let nho { return nho }
        let v = ep ?? chon ?? macDinh
        nho = v
        return v
    }

    static var laViet: Bool { la == .vi }

    /// Vùng để viết ngày/số: tiếng Việt luôn theo kiểu Việt Nam, tiếng Anh theo vùng của máy (en_US, en_GB, en_VN…).
    static var locale: Locale {
        if laViet { return Locale(identifier: "vi_VN") }
        return Locale(identifier: "en_" + (vungEp ?? Locale.current.region?.identifier ?? "US"))
    }

    static var vungEp: String?
}

/// Chọn câu theo ngôn ngữ đang dùng. Viết cả hai câu ngay chỗ dùng để trình dịch bắt được chỗ thiếu.
func T(_ vi: @autoclosure () -> String, _ en: @autoclosure () -> String) -> String {
    Ngon.laViet ? vi() : en()
}

/// Phần NHẬN XÉT (khoảng mặc định, mức độ, sốt xuất huyết, trùng thuốc, dấu hiệu đi viện, câu hỏi cho bác sĩ) viết theo
/// hướng dẫn của Bộ Y tế Việt Nam nên chỉ bật khi vùng của máy là Việt Nam. Nơi khác app chỉ ghi chép và đối chiếu với
/// khoảng in trên chính tờ phiếu.
enum PhamVi {
    static var ep: Bool?
    static var nhanXet: Bool { ep ?? (Locale.current.region?.identifier == "VN") }
}

/// Dữ liệu luôn LƯU theo °C, kg, cm; chỉ đổi lúc hiện và lúc nhập.
enum DonVi {
    private static let khoa = "fhv.donVi"
    static var ep: Bool?

    /// "met" | "my" | nil = theo máy.
    static var chon: String? {
        get { UserDefaults.standard.string(forKey: khoa) }
        set { UserDefaults.standard.set(newValue, forKey: khoa) }
    }

    static var my: Bool {
        if let ep { return ep }
        if let c = chon { return c == "my" }
        return Locale.current.measurementSystem == .us
    }

    static var nhiet: String { my ? "°F" : "°C" }
    static var can: String { my ? "lb" : "kg" }
    static var cao: String { my ? "in" : "cm" }

    static func hienNhiet(_ c: Double) -> Double { my ? c * 9 / 5 + 32 : c }
    static func luuNhiet(_ v: Double) -> Double { my ? (v - 32) * 5 / 9 : v }
    static func hienCan(_ kg: Double) -> Double { my ? kg / 0.45359237 : kg }
    static func luuCan(_ v: Double) -> Double { my ? v * 0.45359237 : v }
    static func hienCao(_ cm: Double) -> Double { my ? cm / 2.54 : cm }
    static func luuCao(_ v: Double) -> Double { my ? v * 2.54 : v }

    /// Đưa số đã lưu vào ô sửa.
    static func oNhiet(_ c: Double) -> String { my ? SKSo.chu1(hienNhiet(c)) : SKSo.chuDayDu(c) }
    static func oCan(_ kg: Double) -> String { my ? SKSo.chu1(hienCan(kg)) : SKSo.chuDayDu(kg) }
    static func oCao(_ cm: Double) -> String { my ? SKSo.chu1(hienCao(cm)) : SKSo.chuDayDu(cm) }

    static func chuNhiet(_ c: Double) -> String { SKSo.chu1(hienNhiet(c)) + nhiet }
    static func chuCan(_ kg: Double) -> String { SKSo.chu1(hienCan(kg)) + " " + can }
    static func chuCao(_ cm: Double) -> String { SKSo.chu1(hienCao(cm)) + " " + cao }
}
