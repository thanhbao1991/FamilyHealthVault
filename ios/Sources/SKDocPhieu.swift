import Foundation
import UIKit
import Vision

/// Một mẩu chữ máy đọc được, toạ độ 0…1 (gốc trên-trái), đã nắn nghiêng.
struct SKMauChu {
    let chu: String
    let x: Double
    let y: Double
    let cao: Double
}

/// Bản chép thô từ tờ phiếu, chưa khớp danh mục.
struct SKPhieuTho: Equatable {
    struct Dong: Equatable {
        var ten: String
        var ketQua: String
        var donVi: String?
        var thamChieu: String?
    }

    var ngayKham: Date?
    var coSoYTe: String?
    var bacSi: String?
    var chanDoan: String?
    var hoTen: String?
    var nguoi = SKNguoiTrenPhieu()
    var dong: [Dong] = []
}

/// Đọc phiếu xét nghiệm NGAY TRÊN MÁY bằng bộ nhận chữ của iOS — ảnh không gửi đi đâu.
enum SKDocPhieu {
    static let trangToiDa = 10

    static func doc(_ anh: [Data], gioiTinh: String?) async -> Result<SKPhieuDoc, SKLoi> {
        var hang: [String] = []
        for du in anh.prefix(trangToiDa) {
            guard let cg = UIImage(data: du)?.cgImage else { continue }
            hang += ghepHang(await nhanChu(cg))
        }
        guard !hang.isEmpty else {
            return .failure(SKLoi(thongBao: T("Không thấy chữ nào trong ảnh — thử chụp thẳng, đủ sáng, rõ chữ.",
                                              "No text was found — try a straight, well-lit, sharp photo.")))
        }
        let kq = chuyenDoi(phanTich(hang), gioiTinh: gioiTinh)
        guard !kq.ketQuas.isEmpty else {
            return .failure(SKLoi(thongBao: T("Không thấy dòng kết quả nào trong ảnh — thử chụp thẳng, đủ sáng, hoặc nhập tay.",
                                              "No test results were found — try a straight, well-lit photo, or enter them by hand.")))
        }
        return .success(kq)
    }

    // MARK: Nhận chữ

    static func nhanChu(_ cg: CGImage) async -> [SKMauChu] {
        await withCheckedContinuation { (xong: CheckedContinuation<[SKMauChu], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let yc = VNRecognizeTextRequest()
                yc.recognitionLevel = .accurate
                yc.usesLanguageCorrection = false   // sửa chính tả hay làm hỏng mã viết tắt và số
                let co = (try? yc.supportedRecognitionLanguages()) ?? []
                let viet = co.first { $0.hasPrefix("vi") }
                // Máy chưa đọc được tiếng Việt thì đọc như tiếng Anh: mất dấu nhưng khớp tên chỉ số vốn đã bỏ dấu.
                yc.recognitionLanguages = Ngon.laViet ? [viet, "en-US"].compactMap { $0 } : ["en-US", viet].compactMap { $0 }
                try? VNImageRequestHandler(cgImage: cg, orientation: .up).perform([yc])
                let kq = yc.results ?? []
                let tiLe = Double(cg.height) / Double(max(cg.width, 1))
                // Độ nghiêng trung vị của các dòng dài → nắn lại trước khi ghép hàng.
                let doc = kq.filter { $0.boundingBox.width > 0.12 }
                    .map { Double($0.topRight.y - $0.topLeft.y) * tiLe / max(Double($0.topRight.x - $0.topLeft.x), 0.001) }.sorted()
                let nghieng = doc.isEmpty ? 0 : doc[doc.count / 2]
                xong.resume(returning: kq.compactMap { o in
                    guard let c = o.topCandidates(1).first?.string.skNil else { return nil }
                    let b = o.boundingBox
                    return SKMauChu(chu: c, x: Double(b.minX), y: 1 - Double(b.midY) + Double(b.midX) * nghieng / tiLe, cao: Double(b.height))
                })
            }
        }
    }

    /// Ghép các mẩu chữ cùng độ cao thành từng hàng, trái sang phải; các mẩu cách nhau hai dấu cách.
    static func ghepHang(_ ds: [SKMauChu]) -> [String] {
        var hang: [(y: Double, cao: Double, mau: [SKMauChu])] = []
        for m in ds.sorted(by: { $0.y < $1.y }) {
            if let i = hang.indices.last, abs(m.y - hang[i].y) < 0.55 * min(m.cao, hang[i].cao) {
                hang[i].mau.append(m)
                let n = Double(hang[i].mau.count)
                hang[i].y += (m.y - hang[i].y) / n
                hang[i].cao += (m.cao - hang[i].cao) / n
            } else {
                hang.append((m.y, m.cao, [m]))
            }
        }
        return hang.map { $0.mau.sorted { $0.x < $1.x }.map(\.chu).joined(separator: "  ") }
    }

    // MARK: Chữ → dòng kết quả

    private static let so = #"\d+(?:[.,]\d+)*"#

    /// Hàng chứa các từ này là phần đầu/cuối phiếu, không phải kết quả.
    private static let tuDauPhieu = [
        "ngay", "date", "tuoi", "age", "nam sinh", "dob", "birth", "dia chi", "address", "dien thoai", "phone", "tel", "fax", "hotline",
        "ma so", "ma bn", "ma benh nhan", "patient id", "mrn", "sid", "pid", "barcode", "bhyt", "trang", "page", "giuong", "phong kham",
        "so phieu", "so ho so", "accession", "specimen", "collected", "reported", "received", "website", "www", "email", "bac si", "doctor",
        "physician", "thoi gian", "gio lay", "gio in", "zip",
    ]

    static func phanTich(_ hang: [String]) -> SKPhieuTho {
        var kq = SKPhieuTho()
        for (i, h) in hang.enumerated() {
            docDauPhieu(h, i, &kq)
            docNguoi(h, i, &kq.nguoi)
            if let d = docDong(h) { kq.dong.append(d) }
        }
        return kq
    }

    /// "1. WBC  5.6  10^9/L  4.0 - 10.0  H" → tên, kết quả, đơn vị, khoảng. nil = không phải hàng kết quả.
    static func docDong(_ hang: String) -> SKPhieuTho.Dong? {
        var s = hang.replacingOccurrences(of: "\t", with: "  ").replacingOccurrences(of: "|", with: "  ")
        for (a, b) in [("—", "-"), ("–", "-"), ("−", "-"), ("＜", "<"), ("＞", ">")] { s = s.replacingOccurrences(of: a, with: b) }
        s = SKRx.thay(#"(?i)\bCA[\s-]+(125|15[.-]3|19[.-]9|72[.-]4)\b"#, trong: s, bang: "CA$1")   // số nằm trong tên, không phải kết quả
        s = SKRx.thay(#"(?i)\bx\s+10(?=[\^*eE⁰-⁹³])"#, trong: s, bang: "x10")
        s = SKRx.thay(#"(?<=[0-9A-Za-zµμ³])\s*/\s*(?=(?:L|l|uL|µL|μL|mcL|dL|dl|mL|ml|mm3|mm³|h|HPF)\b)"#, trong: s, bang: "/")
        // Máy đọc hay bỏ dấu mũ của 10⁹/L: "109/L", "10°/L", "x109/L".
        s = SKRx.thay(#"(?i)\bx?10(?:\^|\*)?\s?(3|6|9|12)/(L|uL|µL|μL|mcL|mm3|mm³)\b"#, trong: s, bang: "10^$1/$2")
        s = SKRx.thay(#"(?i)\bx?10[°º]/L\b"#, trong: s, bang: "10^9/L")
        // Máy đọc hay nuốt dấu gạch của đơn vị ngay sau kết quả: "31  UL", "126 mgdL", "7.2 mmolL".
        s = SKRx.thay(#"(?<=\d)(\s{0,4})(mIU|IU|U|mg|g|µg|μg|ug|mcg|ng|pg|mmol|µmol|μmol|umol|nmol|pmol|G|T)[I1l]?(dL|mL|L)(?=\s|$)"#, trong: s, bang: "$1$2/$3")
        s = SKRx.thay(#"^\s*(?:\d{1,3}[.)]\s+|\d{1,2}\s{1,}(?=[A-Za-zÀ-ỹĐđ%#]))"#, trong: s, bang: "")

        guard let (ten, sauTen) = tachTen(s), ten.filter(\.isLetter).count >= 2 else { return nil }
        let tenChuan = " " + SKDanhMuc.chuanHoaTen(ten) + " "
        let laChiSo = SKDanhMuc.nhanDien(ten, nil, nguCanhDengue: true) != nil
        if !laChiSo && tuDauPhieu.contains(where: { tenChuan.contains(" \($0) ") }) { return nil }

        // Khoảng tham chiếu lấy ra trước để số của nó không bị nhầm là kết quả.
        var con = sauTen
        let thamChieu = tachKhoang(&con)
        var ketQua: String?
        var donVi: String?
        for t in con.split(whereSeparator: \.isWhitespace).map(String.init) {
            let gon = t.trimmingCharacters(in: CharacterSet(charactersIn: "()[];:"))
            if ketQua == nil, let m = SKRx.tim("^([<>≤≥]=?)?(" + so + #")([HL*↑↓]*)$"#, trong: gon).first {
                ketQua = m[1] + m[2]
            } else if donVi == nil, let dv = nhanDonVi(gon) {
                donVi = dv
            } else if ketQua == nil, donVi == nil, let m = SKRx.tim("^([<>≤≥]=?)?(" + so + ")([%a-zA-Zµμ/].*)$", trong: gon).first, let dv = nhanDonVi(m[3]) {
                ketQua = m[1] + m[2]   // "5.6G/L", "41%" dính liền
                donVi = dv
            }
        }
        if ketQua == nil, let m = SKRx.tim(#"([<>≤≥]=?)\s+("# + so + ")", trong: con).first { ketQua = m[1] + m[2] }
        if let dt = tachDinhTinh(con), ketQua == nil || SKDanhMuc.nhanDien(ten, nil, nguCanhDengue: true)?.dinhTinh == true { ketQua = dt }
        guard let ketQua else { return nil }
        // Chỉ số lạ phải có đơn vị, khoảng tham chiếu hoặc kết quả định tính mới tin là hàng kết quả.
        if !laChiSo && donVi == nil && thamChieu == nil && SKDanhMuc.docKetQua(ketQua, false).dinhTinh == nil { return nil }
        return SKPhieuTho.Dong(ten: ten, ketQua: ketQua, donVi: donVi, thamChieu: thamChieu)
    }

    /// Tên = mọi chữ trước giá trị đầu tiên (số đứng riêng, "<5", hoặc âm/dương tính).
    private static func tachTen(_ s: String) -> (String, String)? {
        let mau = #"(?:^|\s)(?:[<>≤≥]=?\s*)?[(\[]?\d+(?:[.,]\d+)*(?:[HL*↑↓]+)?(?=$|\s|\)|\]|%|-|(?:g|G|T|K|M|U|IU|m|f|p|u|µ|μ)[A-Za-z]*/|fL|pg)"#
        let dinhTinh = #"(?i)(?:^|\s)(?:âm tính|am tinh|dương tính|duong tinh|negative|positive|non[- ]?reactive|reactive|not detected|detected|không phát hiện|khong phat hien|\(\s*[-+]{1,4}\s*\)|\+{1,4}(?=\s|$))"#
        var cat: String.Index?
        for m in [mau, dinhTinh] {
            // Số đứng trước khi có đủ chữ ("25-OH Vitamin D") thuộc về tên → tìm tiếp.
            var tu = s.startIndex
            while tu < s.endIndex, let r = s.range(of: m, options: .regularExpression, range: tu..<s.endIndex) {
                if s[..<r.lowerBound].filter(\.isLetter).count >= 2 {
                    if cat.map({ r.lowerBound < $0 }) ?? true { cat = r.lowerBound }
                    break
                }
                tu = r.upperBound > r.lowerBound ? r.upperBound : s.index(after: r.lowerBound)
            }
        }
        guard let cat else { return nil }
        var ten = String(s[..<cat])
        ten = SKRx.thay(#"[\s:.\-*]+$"#, trong: ten, bang: "")
        ten = SKRx.thay(#"\s{2,}"#, trong: ten, bang: " ").trimmingCharacters(in: .whitespaces)
        return ten.isEmpty ? nil : (ten, String(s[cat...]))
    }

    private static func tachKhoang(_ s: inout String) -> String? {
        let mau = [
            #"(?i)[(\[]?\s*\b(?:nam|male|men|m)\b\s*[:(]?\s*\d[^A-Za-zÀ-ỹ]*\b(?:nữ|nu|female|women|f)\b\s*[:(]?\s*\d+(?:[.,]\d+)*(?:\s*-\s*\d+(?:[.,]\d+)*)?\s*[)\]]?"#,
            #"[(\[]?\s*"# + so + #"\s*(?:-|~|\bto\b|đến|den)\s*"# + so + #"\s*[)\]]?"#,
        ]
        for m in mau {
            if let r = s.range(of: m, options: .regularExpression) {
                let k = String(s[r]).trimmingCharacters(in: CharacterSet(charactersIn: " ()[]"))
                s.replaceSubrange(r, with: "  ")   // giữ chỗ cách, kẻo cờ "H" dính vào đơn vị
                return k
            }
        }
        // "< 5.2" là khoảng khi phía trước đã có một số làm kết quả.
        let motPhia = #"[(\[]?\s*(?:<=|>=|≤|≥|<|>)\s*"# + so + #"\s*[)\]]?"#
        if let r = cuoiCung(motPhia, s),
           SKRx.khop(#"\d|(?i:tính|tinh|positive|negative)"#, String(s[..<r.lowerBound])) {
            let k = String(s[r]).trimmingCharacters(in: CharacterSet(charactersIn: " ()[]"))
            s.replaceSubrange(r, with: "  ")   // giữ chỗ cách, kẻo cờ "H" dính vào đơn vị
            return k
        }
        // Hai kết quả định tính trên một hàng: cái sau là khoảng ("Dương tính  Âm tính").
        let dt = #"(?i)(?:âm tính|am tinh|negative|non[- ]?reactive|not detected|không phát hiện|khong phat hien)\s*$"#
        if let r = s.range(of: dt, options: .regularExpression), tachDinhTinh(String(s[..<r.lowerBound])) != nil {
            let k = String(s[r]).trimmingCharacters(in: .whitespaces)
            s.replaceSubrange(r, with: "  ")   // giữ chỗ cách, kẻo cờ "H" dính vào đơn vị
            return k
        }
        return nil
    }

    /// `.backwards` không dùng chung được với biểu thức chính quy → tự tìm lần khớp cuối.
    private static func cuoiCung(_ mau: String, _ s: String) -> Range<String.Index>? {
        var cuoi: Range<String.Index>?
        var tu = s.startIndex
        while tu < s.endIndex, let r = s.range(of: mau, options: .regularExpression, range: tu..<s.endIndex) {
            cuoi = r
            tu = r.upperBound > r.lowerBound ? r.upperBound : s.index(after: r.lowerBound)
        }
        return cuoi
    }

    private static func tachDinhTinh(_ s: String) -> String? {
        let mau = #"(?i)(âm tính|am tinh|dương tính|duong tinh|negative|positive|non[- ]?reactive|reactive|not detected|detected|không phát hiện|khong phat hien|\(\s*[-+]{1,4}\s*\)|\+{1,4}(?=\s|$))"#
        return SKRx.tim(mau, trong: s).first?[1].skNil
    }

    private static let donViLe: Set<String> = ["%", "fl", "pg", "s", "sec", "giay", "inr", "mm", "ph", "iu", "ui"]

    /// Trả đơn vị gọn nếu mẩu chữ trông như đơn vị đo.
    static func nhanDonVi(_ t: String) -> String? {
        guard t.count <= 20, !SKRx.khop("^" + so + "$", t) else { return nil }
        let n = SKDanhMuc.chuanHoaDonVi(t)
        if donViLe.contains(n) { return t }
        if SKRx.khop(#"^(10\^\d+|[a-zµ]{0,8}|\d*)/(l|ul|dl|ml|mm3|h|hr|min|kg|hpf|nl|pl|mol|mmol|g)(/.*)?$"#, n), n.count >= 2 { return t }
        return nil
    }

    // MARK: Phần đầu phiếu

    private static func docDauPhieu(_ h: String, _ i: Int, _ kq: inout SKPhieuTho) {
        let n = " " + SKDanhMuc.chuanHoaTen(h) + " "
        if kq.ngayKham == nil, !SKRx.khop(" (nam sinh|ngay sinh|sinh ngay|dob|birth|date of birth) ", n), let d = timNgay(h) { kq.ngayKham = d }
        if i < 12, kq.coSoYTe == nil,
           SKRx.khop(" (benh vien|phong kham|trung tam y te|trung tam xet nghiem|hospital|clinic|medical center|medical centre|laboratory|laboratories|labs|diagnostics) ", n) {
            kq.coSoYTe = h.components(separatedBy: "  ").first { SKRx.khop("(benh vien|phong kham|trung tam|hospital|clinic|medical|laborator|labs|diagnostics)", SKDanhMuc.chuanHoaTen($0)) }?.skCat(200)
        }
        if kq.hoTen == nil { kq.hoTen = sau(h, #"(?i)(?:họ\s*(?:và)?\s*tên(?:\s*(?:bn|người bệnh|bệnh nhân))?|ho\s*(?:va)?\s*ten|tên bệnh nhân|patient(?:\s*name)?|(?:^|\s{2})name)\s*[:.]\s*"#) }
        if kq.bacSi == nil { kq.bacSi = sau(h, #"(?i)(?:bác sĩ(?:\s*(?:chỉ định|điều trị))?|bac si(?:\s*(?:chi dinh|dieu tri))?|bs\.?\s*chỉ định|(?:ordering|referring)?\s*(?:doctor|physician|provider))\s*[:.]\s*"#) }
        if kq.chanDoan == nil { kq.chanDoan = sau(h, #"(?i)(?:chẩn đoán|chan doan|diagnosis)\s*[:.]\s*"#) }
    }

    /// Chữ đứng sau nhãn, dừng ở mẩu kế tiếp (hai dấu cách).
    static func sau(_ h: String, _ nhan: String) -> String? {
        guard let r = h.range(of: nhan, options: .regularExpression) else { return nil }
        let con = h[r.upperBound...].components(separatedBy: "  ").first { $0.skNil != nil }
        guard let c = con?.skCat(120), c.contains(where: \.isLetter) else { return nil }
        return c
    }

    /// "24/12/2026", "2026-12-24", "ngày 24 tháng 12 năm 2026", "Dec 24, 2026". Bỏ ngày tương lai và quá cũ.
    static func timNgay(_ s: String, homNay: Date = Date()) -> Date? {
        func dung(_ n: Int, _ t: Int, _ d: Int) -> Date? {
            guard (1...12).contains(t), (1...31).contains(d) else { return nil }
            let ngay = SKNgay.doc(String(format: "%04d-%02d-%02d", n < 100 ? 2000 + n : n, t, d))
            guard let ngay, SKNgay.soNgay(tu: ngay, den: homNay) >= 0, SKNgay.soNgay(tu: ngay, den: homNay) < 366 * 40 else { return nil }
            return ngay
        }
        if let m = SKRx.tim(#"\b(20\d{2}|19\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b"#, trong: s).first, let a = Int(m[1]), let b = Int(m[2]), let c = Int(m[3]) {
            return dung(a, b, c)
        }
        if let m = SKRx.tim(#"\b(\d{1,2})[-/.](\d{1,2})[-/.](20\d{2}|\d{2})\b"#, trong: s).first, let a = Int(m[1]), let b = Int(m[2]), let n = Int(m[3]) {
            let thangTruoc = b > 12 || (a <= 12 && !Ngon.laViet && Ngon.locale.identifier.hasSuffix("_US"))
            return thangTruoc ? dung(n, a, b) : dung(n, b, a)
        }
        let kd = SKDanhMuc.boDau(s).lowercased()
        if let m = SKRx.tim(#"ngay\s*(\d{1,2})\s*thang\s*(\d{1,2})\s*nam\s*(\d{4})"#, trong: kd).first, let d = Int(m[1]), let t = Int(m[2]), let n = Int(m[3]) {
            return dung(n, t, d)
        }
        let thang = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        let mauThang = "(" + thang.joined(separator: "|") + ")[a-z]*"
        if let m = SKRx.tim(#"\b"# + mauThang + #"\.?\s+(\d{1,2}),?\s+(\d{4})\b"#, trong: kd).first, let t = thang.firstIndex(of: m[1]), let d = Int(m[2]), let n = Int(m[3]) {
            return dung(n, t + 1, d)
        }
        if let m = SKRx.tim(#"\b(\d{1,2})[\s-]"# + mauThang + #"[\s-]+(\d{4})\b"#, trong: kd).first, let d = Int(m[1]), let t = thang.firstIndex(of: m[2]), let n = Int(m[3]) {
            return dung(n, t + 1, d)
        }
        return nil
    }

    // MARK: Khớp danh mục

    static func chuyenDoi(_ p: SKPhieuTho, gioiTinh: String?) -> SKPhieuDoc {
        let nguCanh = SKDanhGia.chanDoanSotXuatHuyet(p.chanDoan) || p.dong.contains { d in
            let n = SKDanhMuc.chuanHoaTen(d.ten)
            return n.contains("ns1") || n.contains("dengue") || n.contains("sot xuat huyet")
        }
        var kq = SKPhieuDoc(ngayKham: p.ngayKham.map { SKNgay.vietNgay($0) }, coSoYTe: p.coSoYTe, bacSi: p.bacSi, chanDoan: p.chanDoan,
                            hoTenTrenPhieu: p.hoTen, ketQuas: [], ghiChu: [], nguoi: p.nguoi)
        let gioiTinh = gioiTinh ?? p.nguoi.gioiTinh   // hồ sơ chưa có giới tính thì theo phiếu để chọn đúng khoảng nam/nữ
        var daCo: Set<String> = []
        var chuaNhanDien = 0
        for d in p.dong {
            guard let ten = d.ten.skNil, let chu = d.ketQua.skNil else { continue }
            let dn = SKDanhMuc.nhanDien(ten, d.donVi, nguCanhDengue: nguCanh)
            let ma = dn?.ma ?? SKDanhMuc.maTuDo(ten)
            guard daCo.insert(ma).inserted else { continue }   // trang chồng nhau: giữ dòng đầu
            let uuTien = SKDanhMuc.uuTienHangNghin(dn, d.donVi)
            let doc = SKDanhMuc.docKetQua(chu, uuTien)
            let (thap, cao) = SKDanhMuc.docThamChieu(d.thamChieu, gioiTinh, uuTien)
            if dn == nil { chuaNhanDien += 1 }
            let giuChu = doc.dinhTinh != nil || doc.dau != nil || doc.so == nil
            kq.ketQuas.append(SKKetQua(
                id: nil, maChiSo: ma, tenChiSo: dn?.ten ?? ten, tenTrenPhieu: ten, giaTri: doc.dinhTinh == nil ? doc.so : nil,
                giaTriChu: giuChu ? chu.skCat(100) : nil, donVi: d.donVi?.skCat(30), thamChieuThap: thap, thamChieuCao: cao,
                thamChieuChu: d.thamChieu?.skCat(100), thuTu: kq.ketQuas.count, daNhanDien: dn != nil, nhom: (dn?.nhom ?? .khac).ten))
        }
        if chuaNhanDien > 0 {
            kq.ghiChu.append(T("\(chuaNhanDien) chỉ số chưa có trong danh mục — vẫn lưu và theo dõi được, kiểm tra lại tên.",
                               "Not in the built-in list: \(skDem(chuaNhanDien, "result")). You can still save and track them; check the names."))
        }
        if !kq.ketQuas.isEmpty {
            kq.ghiChu.append(T("Máy có thể đọc nhầm — so từng dòng với phiếu gốc trước khi lưu.",
                               "Scanning can make mistakes — check every line against the paper before saving."))
        }
        return kq
    }
}
