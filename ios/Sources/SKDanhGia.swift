import Foundation

/// Mức: 0 chưa đánh giá, 1 bình thường, 2 theo dõi, 3 cần lưu ý, 4 bất thường rõ.
/// Ngoài Việt Nam (PhamVi.nhanXet tắt) chỉ còn 0, 1 (trong khoảng in trên phiếu) và 2 (ngoài khoảng in trên phiếu).
struct SKPhanTich {
    let goc: SKKetQua
    let dn: SKDinhNghia?
    var giaTri: Double?
    var dinhTinh: String?
    /// Hệ số nhân về đơn vị chuẩn (chỉ số tự thêm = 1); nil = đơn vị lạ.
    var heSo: Double?
    var thap: Double?
    var cao: Double?
    var macDinh = false
    var mucDo = 0
    var giaiThich = ""
    /// Lệch khỏi khoảng tham chiếu theo tỉ lệ so với ngưỡng (0 = trong khoảng / không có khoảng).
    var khoangCach = 0.0

    var giaTriChuan: Double? {
        guard let giaTri, let heSo else { return nil }
        return giaTri * heSo
    }

    var ma: String { goc.maChiSo }
    var tenHien: String { dn.map { SKDanhGia.tenHien($0, goc.tenChiSo) } ?? goc.tenChiSo }
    var tenNgan: String { dn?.tenNgan ?? goc.tenChiSo }
}

/// Một lần khám kèm kết quả đã phân tích.
struct SKLanPT {
    let lan: SKLanKham
    let ngay: Date
    let ketQuas: [SKPhanTich]

    var ngayBenh: Int? { SKDanhGia.ngayBenh(ngay, SKNgay.doc(lan.ngayKhoiPhat)) }
}

/// Luật đối chiếu chỉ số — thuần tính toán. App CHỈ giúp theo dõi, không chẩn đoán: mọi câu dẫn về "hỏi bác sĩ".
enum SKDanhGia {
    private static let saiSo = 1e-9

    static func ngayBenh(_ ngayKham: Date, _ khoiPhat: Date?) -> Int? {
        guard let khoiPhat else { return nil }
        return max(1, SKNgay.soNgay(tu: khoiPhat, den: ngayKham) + 1)
    }

    static func khoangCach(_ v: Double, _ thap: Double?, _ cao: Double?) -> Double {
        if let cao, v > cao + saiSo { return (v - cao) / max(abs(cao), 0.0001) }
        if let thap, v < thap - saiSo { return (thap - v) / max(abs(thap), 0.0001) }
        return 0
    }

    private static func phanTram(_ tiLe: Double) -> String { String(Int((tiLe * 100).rounded())) + "%" }

    /// Tên lưu là tên chuẩn (Việt hoặc Anh) thì hiện theo ngôn ngữ đang dùng; người dùng tự đặt tên khác thì giữ nguyên.
    static func tenHien(_ d: SKDinhNghia, _ luu: String) -> String { luu == d.vi || luu == d.en || luu.isEmpty ? d.ten : luu }

    // MARK: Một kết quả

    static func phanTich(_ kq: SKKetQua, _ gioiTinh: String?) -> SKPhanTich {
        let d = SKDanhMuc.theoMa(kq.maChiSo)
        let uuTien = SKDanhMuc.uuTienHangNghin(d, kq.donVi)
        var v = kq.giaTri
        var dinhTinh: String?
        if let chu = kq.giaTriChu?.skNil {
            let doc = SKDanhMuc.docKetQua(chu, uuTien)
            dinhTinh = doc.dinhTinh
            v = v ?? doc.so
        }
        if dinhTinh != nil || d?.dinhTinh == true { return phanTichDinhTinh(kq, d, dinhTinh, uuTien) }

        var ra = SKPhanTich(goc: kq, dn: d)
        guard let v else {
            ra.giaiThich = T("Chưa có giá trị", "No value")
            return ra
        }
        ra.giaTri = v
        ra.heSo = d.map { SKDanhMuc.heSoVeChuan($0, v, kq.donVi) } ?? 1
        ra.thap = kq.thamChieuThap
        ra.cao = kq.thamChieuCao
        if ra.thap == nil && ra.cao == nil, let chu = kq.thamChieuChu?.skNil {
            (ra.thap, ra.cao) = SKDanhMuc.docThamChieu(chu, gioiTinh, uuTien)
        }
        if PhamVi.nhanXet, ra.thap == nil, ra.cao == nil, let d, let h = ra.heSo, h > 0 {
            let (t0, c0) = SKDanhMuc.thamChieuMacDinh(d, gioiTinh)
            ra.thap = t0.map { $0 / h }
            ra.cao = c0.map { $0 / h }
            ra.macDinh = ra.thap != nil || ra.cao != nil
        }
        let kc = khoangCach(v, ra.thap, ra.cao)
        ra.khoangCach = kc
        if ra.thap == nil && ra.cao == nil {
            ra.giaiThich = T("Chưa có khoảng tham chiếu", "No reference range")
            return ra
        }
        let caoHon = ra.cao.map { v > $0 } ?? false
        guard PhamVi.nhanXet else {
            ra.mucDo = kc == 0 ? 1 : 2
            ra.giaiThich = kc == 0 ? T("Trong khoảng in trên phiếu", "Within the range printed on the report")
                : caoHon ? T("Cao hơn khoảng in trên phiếu", "Above the range printed on the report")
                : T("Thấp hơn khoảng in trên phiếu", "Below the range printed on the report")
            return ra
        }
        if kc == 0 {
            ra.mucDo = 1
            ra.giaiThich = T("Trong khoảng tham chiếu", "Within the reference range")
        } else {
            let ngTheoDoi = d?.nguongTheoDoi ?? 0.10
            let ngRo = d?.nguongRo ?? 0.50
            ra.mucDo = kc <= ngTheoDoi + saiSo ? 2 : kc <= ngRo + saiSo ? 3 : 4
            ra.giaiThich = caoHon ? T("Cao hơn ngưỡng trên \(phanTram(kc))", "\(phanTram(kc)) above the upper limit")
                : T("Thấp hơn ngưỡng dưới \(phanTram(kc))", "\(phanTram(kc)) below the lower limit")
        }
        // Ngưỡng riêng theo đơn vị chuẩn — nặng hơn mức tính theo tỉ lệ.
        if let d, let c = ra.giaTriChuan {
            if d.ma == "PLT" && c < 50 {
                ra.mucDo = 4
                ra.giaiThich = T("Tiểu cầu dưới 50 G/L", "Platelets below 50 G/L")
            } else if (d.ma == "AST" || d.ma == "ALT") && c >= 400 {
                ra.mucDo = 4
                ra.giaiThich = T("Từ 400 U/L trở lên", "400 U/L or higher")
            } else if d.ma == "GLU" && c < 3.0 {
                ra.mucDo = 4
                ra.giaiThich = T("Đường huyết dưới 3,0 mmol/L", "Glucose below 3.0 mmol/L")
            }
        }
        if ra.macDinh {
            ra.giaiThich += T(" · khoảng mặc định người lớn (phiếu không ghi)", " · default adult range (none printed)")
        }
        return ra
    }

    private static func phanTichDinhTinh(_ kq: SKKetQua, _ d: SKDinhNghia?, _ dinhTinh: String?, _ uuTien: Bool) -> SKPhanTich {
        var ra = SKPhanTich(goc: kq, dn: d)
        ra.dinhTinh = dinhTinh
        guard let dinhTinh else {
            ra.giaiThich = T("Chưa đọc được kết quả định tính", "Result not recognized")
            return ra
        }
        let duong = dinhTinh == SKDanhMuc.duongTinh
        if PhamVi.nhanXet {
            ra.mucDo = duong ? (d?.mucDuongTinh ?? 3) : 1
            ra.giaiThich = duong ? giaiThichDuongTinh(d) : T("Âm tính", "Negative")
        } else {
            ra.giaiThich = duong ? T("Dương tính", "Positive") : T("Âm tính", "Negative")
            if let trenPhieu = SKDanhMuc.docKetQua(kq.thamChieuChu, uuTien).dinhTinh { ra.mucDo = trenPhieu == dinhTinh ? 1 : 2 }
        }
        return ra
    }

    private static func giaiThichDuongTinh(_ d: SKDinhNghia?) -> String {
        switch d?.ma {
        case "NS1":
            return T("Dương tính — thường gặp ở những ngày đầu nhiễm virus Dengue", "Positive — common in the first days of a dengue infection")
        case "DENGUE_IGM":
            return T("Dương tính — gợi ý đang/mới nhiễm Dengue", "Positive — suggests a current or recent dengue infection")
        case "DENGUE_IGG":
            return T("Dương tính — có thể đã từng nhiễm; nếu kèm NS1/IgM dương tính là nhiễm lần sau, cần theo dõi sát hơn",
                     "Positive — may be a past infection; with a positive NS1/IgM it is a repeat infection and needs closer follow-up")
        case "HBSAG":
            return T("Dương tính — hỏi bác sĩ chuyên khoa về viêm gan B", "Positive — ask a specialist about hepatitis B")
        default:
            return T("Dương tính", "Positive")
        }
    }

    // MARK: So với lần trước

    struct SoSanh {
        let giaTriTruoc: Double
        let chenhLech: Double
        let phanTram: Double?
        let xuHuong: String
    }

    static func soVoiTruoc(_ nay: SKPhanTich, _ truoc: SKPhanTich) -> SoSanh? {
        guard let vNay = nay.giaTri, let vTruoc = truoc.giaTri else { return nil }
        let quyVe: Double
        if SKDanhMuc.chuanHoaDonVi(nay.goc.donVi) == SKDanhMuc.chuanHoaDonVi(truoc.goc.donVi) {
            quyVe = vTruoc
        } else if let hNay = nay.heSo, hNay > 0, let hTruoc = truoc.heSo, nay.dn != nil {
            quyVe = vTruoc * hTruoc / hNay
        } else {
            return nil
        }
        let chenh = vNay - quyVe
        let pt: Double? = quyVe != 0 ? (chenh / abs(quyVe) * 1000).rounded() / 10 : nil
        let gan = pt.map { abs($0) < 5 } ?? false
        var xh: String
        if !PhamVi.nhanXet {
            xh = huong(quyVe, vNay)
        } else if nay.thap == nil && nay.cao == nil {
            xh = gan ? "on-dinh" : "thay-doi"
        } else {
            let kcTruoc = khoangCach(quyVe, nay.thap, nay.cao)
            if nay.khoangCach == 0 && kcTruoc == 0 {
                xh = gan ? "on-dinh" : "thay-doi"
            } else if nay.khoangCach < kcTruoc - 0.02 {
                xh = "cai-thien"
            } else if nay.khoangCach > kcTruoc + 0.02 {
                xh = "xau-di"
            } else {
                xh = "on-dinh"
            }
        }
        return SoSanh(giaTriTruoc: quyVe, chenhLech: chenh, phanTram: pt, xuHuong: xh)
    }

    // MARK: Xu hướng một chuỗi

    /// Chỉ nói số tăng/giảm, không nói tốt/xấu (dùng ngoài Việt Nam).
    static func huong(_ truoc: Double, _ nay: Double) -> String {
        if abs(nay - truoc) <= max(abs(truoc) * 0.005, saiSo) { return "bang" }
        return nay > truoc ? "tang" : "giam"
    }

    static func xuHuongChuoi(_ kc: [Double]) -> String {
        guard kc.count > 1 else { return "mot-lan" }
        let cua = Array(kc.suffix(3))
        if cua.allSatisfy({ $0 == 0 }) { return "on-dinh" }
        if cua.count == 2 {
            let d = cua[1] - cua[0]
            return d > 0.02 ? "xau-di" : d < -0.02 ? "cai-thien" : "dao-dong"
        }
        let d1 = cua[1] - cua[0]
        let d2 = cua[2] - cua[1]
        if d1 > 0.02 && d2 > 0.02 { return "xau-di" }
        if d1 < -0.02 && d2 < -0.02 { return "cai-thien" }
        let tong = cua[2] - cua[0]
        if tong > 0.05 && d2 >= 0 { return "xau-di" }
        if tong < -0.05 && d2 <= 0 { return "cai-thien" }
        return "dao-dong"
    }

    static func xuHuong(_ chuoi: [SKPhanTich]) -> String {
        if PhamVi.nhanXet { return xuHuongChuoi(chuoi.map(\.khoangCach)) }
        let gt = chuoi.compactMap(\.giaTriChuan)
        guard gt.count > 1 else { return "mot-lan" }
        return huong(gt[gt.count - 2], gt[gt.count - 1])
    }

    // MARK: Ngữ cảnh sốt xuất huyết (chỉ ở Việt Nam)

    static func chanDoanSotXuatHuyet(_ chanDoan: String?) -> Bool {
        let n = SKDanhMuc.chuanHoaTen(chanDoan)
        let tu = SKDanhMuc.tachTu(n)
        return n.contains("sot xuat huyet") || n.contains("dengue") || tu.contains("sxh") || tu.contains("sxhd")
    }

    /// Có bằng chứng trong 21 ngày: NS1/IgM dương tính hoặc chẩn đoán ghi sốt xuất huyết.
    static func nghiSotXuatHuyet(_ lans: [SKLanPT], _ homNay: Date) -> Bool {
        guard PhamVi.nhanXet else { return false }
        return lans.contains { l in
            SKNgay.soNgay(tu: l.ngay, den: homNay) <= 21
                && (chanDoanSotXuatHuyet(l.lan.chanDoan)
                    || l.ketQuas.contains { ($0.ma == "NS1" || $0.ma == "DENGUE_IGM") && $0.dinhTinh == SKDanhMuc.duongTinh })
        }
    }

    private static func chuoiChuan(_ lans: [SKLanPT], _ ma: String) -> [Double] {
        lans.flatMap { l in l.ketQuas.filter { $0.ma == ma }.compactMap(\.giaTriChuan) }
    }

    /// Theo hướng dẫn chẩn đoán, điều trị sốt xuất huyết Dengue của Bộ Y tế. `lans` đã sắp theo ngày tăng dần.
    static func canhBaoSotXuatHuyet(_ lans: [SKLanPT], _ homNay: Date) -> [SKCanhBao] {
        guard let cuoi = lans.last else { return [] }
        var ds: [SKCanhBao] = []
        let dot = lans.filter { SKNgay.soNgay(tu: $0.ngay, den: cuoi.ngay) <= 21 }
        let hct = chuoiChuan(dot, "HCT")
        let plt = chuoiChuan(dot, "PLT")
        var hctTang = 0.0
        if hct.count >= 2, let dau = hct.first, let nay = hct.last, dau > 0 {
            hctTang = (nay - dau) / dau
            if hctTang >= 0.20 - saiSo {
                ds.append(SKCanhBao(
                    mucDo: 4,
                    tieuDe: T("HCT tăng \(phanTram(hctTang)) so với lần đầu (\(SKSo.chu(dau))% → \(SKSo.chu(nay))%)",
                              "HCT up \(phanTram(hctTang)) from the first test (\(SKSo.chu(dau))% → \(SKSo.chu(nay))%)"),
                    noiDung: T("HCT tăng nhiều là dấu hiệu máu cô đặc (thoát huyết tương). Báo bác sĩ ngay, nhất là khi tiểu cầu cũng giảm.",
                               "A large HCT rise can mean plasma leakage. Tell your doctor right away, especially if platelets are falling too.")))
            }
        }
        var pltGiamNhanh = false
        if plt.count >= 2 {
            let truoc = plt[plt.count - 2]
            let nay = plt[plt.count - 1]
            pltGiamNhanh = nay < truoc && ((truoc > 0 && (truoc - nay) / truoc >= 0.20 - saiSo) || nay < 100)
        }
        if hctTang >= 0.10 - saiSo && pltGiamNhanh {
            ds.append(SKCanhBao(
                mucDo: 4, tieuDe: T("HCT tăng kèm tiểu cầu giảm nhanh", "HCT rising while platelets fall quickly"),
                noiDung: T("Đây là một dấu hiệu cảnh báo của sốt xuất huyết theo hướng dẫn của Bộ Y tế — cần bác sĩ khám lại ngay.",
                           "This is a dengue warning sign in the Vietnam Ministry of Health guideline — see a doctor right away.")))
        }
        if let nay = plt.last {
            let so = SKSo.chu(nay)
            if nay < 20 {
                ds.append(SKCanhBao(mucDo: 4, tieuDe: T("Tiểu cầu rất thấp (\(so) G/L)", "Very low platelets (\(so) G/L)"),
                                    noiDung: T("Nguy cơ xuất huyết cao. Liên hệ bác sĩ/cơ sở y tế ngay.", "High bleeding risk. Contact a doctor now.")))
            } else if nay < 50 {
                ds.append(SKCanhBao(
                    mucDo: 4, tieuDe: T("Tiểu cầu dưới 50 G/L (\(so))", "Platelets below 50 G/L (\(so))"),
                    noiDung: T("Cần bác sĩ đánh giá ngay. Tránh va chạm, không tiêm bắp, không tự dùng thuốc giảm đau kháng viêm.",
                               "Needs a doctor's review now. Avoid knocks and muscle injections; do not self-medicate with anti-inflammatory painkillers.")))
            } else if nay < 100 {
                ds.append(SKCanhBao(mucDo: 3, tieuDe: T("Tiểu cầu dưới 100 G/L (\(so))", "Platelets below 100 G/L (\(so))"),
                                    noiDung: T("Theo dõi sát, xét nghiệm lại đúng hẹn của bác sĩ.", "Watch closely and repeat the test when your doctor asks.")))
            }
        }
        let ketQuaGan: [SKPhanTich] = dot.flatMap(\.ketQuas).filter { $0.ma == "AST" || $0.ma == "ALT" }
        let menGan: Double = ketQuaGan.compactMap(\.giaTriChuan).max() ?? 0
        if menGan >= 1000 {
            ds.append(SKCanhBao(mucDo: 4, tieuDe: T("Men gan tăng rất cao (\(SKSo.chu(menGan)) U/L)", "Very high liver enzymes (\(SKSo.chu(menGan)) U/L)"),
                                noiDung: T("Cần bác sĩ đánh giá ngay. Hỏi bác sĩ trước khi dùng thuốc hạ sốt.",
                                           "Needs a doctor's review now. Ask before taking any fever medicine.")))
        } else if menGan >= 400 {
            ds.append(SKCanhBao(mucDo: 4, tieuDe: T("Men gan tăng cao (\(SKSo.chu(menGan)) U/L)", "High liver enzymes (\(SKSo.chu(menGan)) U/L)"),
                                noiDung: T("Men gan từ 400 U/L là mức cần bác sĩ đánh giá. Hỏi bác sĩ về liều thuốc hạ sốt.",
                                           "400 U/L or more needs a doctor's review. Ask about fever-medicine doses.")))
        }
        let khoiPhat: Date? = dot.compactMap { SKNgay.doc($0.lan.ngayKhoiPhat) }.last
        if let nb = ngayBenh(homNay, khoiPhat), nb >= 3, nb <= 7 {
            let tieuDe = T("Hôm nay là ngày thứ \(nb) của bệnh", "Today is day \(nb) of the illness")
            ds.append(SKCanhBao(
                mucDo: 3, tieuDe: tieuDe,
                noiDung: T("Giai đoạn nguy hiểm của sốt xuất huyết thường từ ngày 3 đến ngày 7, có thể xảy ra ngay cả khi đã hết sốt. Theo dõi sát dấu hiệu cảnh báo, uống đủ nước.",
                           "The critical phase of dengue is usually days 3 to 7 and can start even after the fever is gone. Watch for warning signs and drink enough fluids.")))
        }
        return ds
    }

    // MARK: Tóm tắt

    static func tomTat(_ lans: [SKLanPT], _ nhatKyGanDay: [SKNhatKy], _ homNay: Date) -> SKTomTat {
        guard PhamVi.nhanXet else { return tomTatGhiChep(lans, homNay) }
        let moiNhat = lans.last { !$0.ketQuas.isEmpty }
        let ganDay: [SKLanPT] = lans.filter { SKNgay.soNgay(tu: $0.ngay, den: homNay) <= 21 }
        let khoiPhat: Date? = ganDay.compactMap { SKNgay.doc($0.lan.ngayKhoiPhat) }.last
        let nb = ngayBenh(homNay, khoiPhat)
        let nghi = nghiSotXuatHuyet(lans, homNay)
        var canhBao: [SKCanhBao] = []

        // Dấu hiệu cảnh báo ghi trong nhật ký 3 ngày gần đây — đứng đầu.
        var dauHieu: [String] = []
        for d in nhatKyGanDay.flatMap({ dauHieuCanhBao($0) }) where !dauHieu.contains(d) { dauHieu.append(d) }
        if !dauHieu.isEmpty {
            let ke = dauHieu.joined(separator: ", ")
            canhBao.append(SKCanhBao(
                mucDo: 4, tieuDe: T("Nhật ký có dấu hiệu cảnh báo", "Warning signs in the diary"),
                noiDung: T("\(ke). Đưa người bệnh đến cơ sở y tế ngay.", "\(ke). Take the person to a medical facility now.")))
        }
        if nghi { canhBao += canhBaoSotXuatHuyet(lans, homNay) }

        guard let moiNhat else {
            return SKTomTat(tongQuan: T("Chưa có xét nghiệm", "No lab results yet"), mucDoTongQuan: 0, lanKhamMoiNhat: lans.last?.lan.ngayKham,
                            ngayBenh: nb, nghiSotXuatHuyet: nghi, canhBao: canhBao, dong: [],
                            cauHoiBacSi: cauHoi(nghi: nghi, ngayBenh: nb, dong: [], coXetNghiem: false))
        }
        let batThuongRo = moiNhat.ketQuas.filter { $0.mucDo == 4 }
        if !nghi && !batThuongRo.isEmpty {
            let ke = batThuongRo.map(\.tenNgan).joined(separator: ", ")
            canhBao.append(SKCanhBao(
                mucDo: 3, tieuDe: T("\(batThuongRo.count) chỉ số bất thường rõ rệt ở lần gần nhất", "\(batThuongRo.count) clearly abnormal in the latest test"),
                noiDung: T("\(ke). Mang kết quả đến hỏi bác sĩ.", "\(ke). Show the results to your doctor.")))
        }

        var dongXH: [(kq: SKPhanTich, xh: String)] = []
        var dong: [SKDongTomTat] = []
        for (i, k) in moiNhat.ketQuas.enumerated() {
            let chuoi = lans.flatMap { l in l.ketQuas.filter { $0.ma == k.ma && $0.giaTriChuan != nil } }
            let xh = xuHuong(chuoi)
            if k.dn?.quanTrong != true && k.mucDo <= 1 { continue }
            dongXH.append((k, xh))
            dong.append(SKDongTomTat(maChiSo: k.ma, tenChiSo: k.tenHien, noiDung: noiDungDong(k, chuoi, xh), mucDo: k.mucDo, xuHuong: xh, thuTu: i))
        }
        dong.sort { a, b in
            if a.mucDo != b.mucDo { return a.mucDo > b.mucDo }
            return (SKDanhMuc.theoMa(a.maChiSo)?.thuTu ?? 9999, a.thuTu ?? 0) < (SKDanhMuc.theoMa(b.maChiSo)?.thuTu ?? 9999, b.thuTu ?? 0)
        }

        let batThuong = dongXH.filter { $0.kq.mucDo >= 2 }
        let tongQuan: String
        let muc: Int
        if batThuong.contains(where: { $0.xh == "xau-di" }) || canhBao.contains(where: { $0.mucDo == 4 }) {
            (tongQuan, muc) = (T("Đang xấu đi", "Getting worse"), 4)
        } else if batThuong.isEmpty {
            (tongQuan, muc) = (T("Ổn định", "Stable"), 1)
        } else if batThuong.contains(where: { $0.xh == "cai-thien" }),
                  batThuong.allSatisfy({ ["cai-thien", "mot-lan", "on-dinh"].contains($0.xh) }) {
            (tongQuan, muc) = (T("Đang cải thiện", "Improving"), 2)
        } else {
            (tongQuan, muc) = (T("Dao động", "Mixed"), (batThuong.map(\.kq.mucDo).max() ?? 0) >= 3 ? 3 : 2)
        }
        return SKTomTat(tongQuan: tongQuan, mucDoTongQuan: muc, lanKhamMoiNhat: lans.last?.lan.ngayKham, ngayBenh: nb, nghiSotXuatHuyet: nghi,
                        canhBao: canhBao.filter { $0.mucDo == 4 } + canhBao.filter { $0.mucDo != 4 }, dong: Array(dong.prefix(10)),
                        cauHoiBacSi: cauHoi(nghi: nghi, ngayBenh: nb, dong: dongXH, coXetNghiem: true))
    }

    /// Bản ghi chép (ngoài Việt Nam): đếm chỉ số ngoài khoảng in trên phiếu, không nhận xét diễn biến, không cảnh báo.
    private static func tomTatGhiChep(_ lans: [SKLanPT], _ homNay: Date) -> SKTomTat {
        guard let moiNhat = lans.last(where: { !$0.ketQuas.isEmpty }) else {
            return SKTomTat(tongQuan: T("Chưa có xét nghiệm", "No lab results yet"), mucDoTongQuan: 0, lanKhamMoiNhat: lans.last?.lan.ngayKham,
                            ngayBenh: nil, nghiSotXuatHuyet: false, canhBao: [], dong: [], cauHoiBacSi: [])
        }
        var dong: [SKDongTomTat] = []
        for (i, k) in moiNhat.ketQuas.enumerated() where k.dn?.quanTrong == true || k.mucDo == 2 {
            let chuoi = lans.flatMap { l in l.ketQuas.filter { $0.ma == k.ma && $0.giaTriChuan != nil } }
            dong.append(SKDongTomTat(maChiSo: k.ma, tenChiSo: k.tenHien, noiDung: noiDungDong(k, chuoi, nil), mucDo: k.mucDo,
                                     xuHuong: xuHuong(chuoi), thuTu: i))
        }
        dong = dong.filter { $0.mucDo == 2 } + dong.filter { $0.mucDo != 2 }
        let ngoai = moiNhat.ketQuas.filter { $0.mucDo == 2 }.count
        let doiChieu = moiNhat.ketQuas.contains { $0.mucDo > 0 }
        let tong = moiNhat.ketQuas.count
        let tongQuan = !doiChieu ? T("\(tong) kết quả đã lưu", "\(skDem(tong, "result")) saved")
            : ngoai == 0 ? T("Trong khoảng in trên phiếu", "Within printed ranges")
            : T("\(ngoai) ngoài khoảng in trên phiếu", "\(ngoai) outside printed range")
        return SKTomTat(tongQuan: tongQuan, mucDoTongQuan: !doiChieu ? 0 : ngoai == 0 ? 1 : 2, lanKhamMoiNhat: lans.last?.lan.ngayKham,
                        ngayBenh: nil, nghiSotXuatHuyet: false, canhBao: [], dong: Array(dong.prefix(10)), cauHoiBacSi: [])
    }

    private static func noiDungDong(_ k: SKPhanTich, _ chuoi: [SKPhanTich], _ xh: String?) -> String {
        guard k.dinhTinh == nil, k.giaTri != nil else { return k.giaiThich }
        let donVi = k.goc.donVi ?? k.dn?.donVi ?? ""
        let h = (k.heSo ?? 0) > 0 ? (k.heSo ?? 1) : 1
        var gt = chuoi.suffix(4).compactMap(\.giaTriChuan).map { SKSo.chu($0 / h) }
        if gt.isEmpty { gt = [SKSo.chu(k.giaTri)] }
        var s = gt.joined(separator: " → ") + (donVi.isEmpty ? "" : " " + donVi)
        guard let xh else { return s }
        if chuoi.count >= 2 {
            s += " — " + SK.tenXuHuong(xh).lowercased()
            if let pt = soVoiTruoc(k, chuoi[chuoi.count - 2])?.phanTram {
                let dau = (pt >= 0 ? "+" : "") + SKSo.chu(pt)
                s += T(" (\(dau)% so với lần trước)", " (\(dau)% vs last time)")
            }
        } else {
            s += " — " + SK.tenMucDo(k.mucDo).lowercased()
        }
        return s
    }

    // MARK: Nhật ký

    static func dauHieuCanhBao(_ n: SKNhatKy) -> [String] {
        var ds: [String] = []
        if n.luDu { ds.append(T("lừ đừ/li bì hoặc vật vã", "drowsy or restless")) }
        if n.dauBung { ds.append(T("đau bụng nhiều", "severe stomach pain")) }
        if n.nonNhieu { ds.append(T("nôn nhiều", "repeated vomiting")) }
        if n.xuatHuyet { ds.append(T("xuất huyết", "bleeding")) }
        if n.khoTho { ds.append(T("khó thở", "trouble breathing")) }
        if n.nuocTieu == "it" { ds.append(T("tiểu ít", "little urine")) }
        return ds
    }

    static func danhGiaNhatKy(_ n: SKNhatKy, _ tuoi: Int?) -> (mucDo: Int, canhBao: [String]) {
        guard PhamVi.nhanXet else { return (0, []) }
        var ds: [String] = []
        var muc = 1
        func them(_ s: String, _ m: Int) {
            ds.append(s)
            muc = max(muc, m)
        }
        for d in dauHieuCanhBao(n) { them(d.prefix(1).uppercased() + d.dropFirst(), 4) }
        if let t = n.nhietDo {
            if t >= 40 - saiSo {
                them(T("Sốt rất cao (từ 40°C)", "Very high fever (40°C / 104°F or more)"), 3)
            } else if t >= 38.5 - saiSo {
                them(T("Sốt cao", "High fever"), 2)
            }
        }
        if let s = n.spO2 {
            if s < 92 { them(T("SpO2 dưới 92%", "SpO2 below 92%"), 4) } else if s < 95 { them(T("SpO2 dưới 95%", "SpO2 below 95%"), 3) }
        }
        let thu = n.huyetApTamThu ?? 0
        let truong = n.huyetApTamTruong ?? 0
        if thu >= 180 || truong >= 120 {
            them(T("Huyết áp rất cao (từ 180/120)", "Very high blood pressure (180/120 or more)"), 4)
        } else if thu >= 140 || truong >= 90 {
            them(T("Huyết áp cao", "High blood pressure"), 2)
        }
        if thu > 0 && thu < 90 { them(T("Huyết áp thấp (tâm thu dưới 90)", "Low blood pressure (systolic below 90)"), 3) }
        if let m = n.nhipTim {
            let nhanh = (tuoi ?? 99) < 12 ? 150 : 120
            if m > nhanh { them(T("Mạch nhanh (trên \(nhanh) lần/phút)", "Fast pulse (above \(nhanh) bpm)"), 3) }
            if m > 0 && m < 50 { them(T("Mạch chậm (dưới 50 lần/phút)", "Slow pulse (below 50 bpm)"), 3) }
        }
        if n.phuTayChan { them(T("Phù tay chân", "Swollen hands or feet"), 2) }
        if n.phatBan { them(T("Phát ban", "Rash"), 2) }
        return (muc, ds)
    }

    // MARK: Câu hỏi cho bác sĩ

    private static func cauHoi(nghi: Bool, ngayBenh: Int?, dong: [(kq: SKPhanTich, xh: String)], coXetNghiem: Bool) -> [String] {
        var ds: [String] = []
        if nghi {
            ds.append(ngayBenh.map {
                T("Hôm nay là ngày thứ \($0) của bệnh — khi nào thì qua giai đoạn nguy hiểm?", "Today is day \($0) of the illness — when will the critical phase be over?")
            } ?? T("Đang ở ngày thứ mấy của bệnh, khi nào thì qua giai đoạn nguy hiểm?", "Which day of the illness is this, and when will the critical phase be over?"))
            ds.append(T("Khi nào cần xét nghiệm máu lại?", "When should the blood test be repeated?"))
            ds.append(T("Kết quả tiểu cầu và HCT như vậy có cần nhập viện không?", "With these platelet and HCT results, is a hospital stay needed?"))
            ds.append(T("Ở nhà, dấu hiệu nào thì phải đưa vào viện ngay?", "At home, which signs mean going to hospital right away?"))
            ds.append(T("Mỗi ngày nên uống bao nhiêu nước/oresol?", "How much water or oral rehydration solution per day?"))
            ds.append(T("Hạ sốt bằng thuốc gì, liều bao nhiêu, cách nhau mấy giờ?", "Which fever medicine, what dose, and how many hours apart?"))
        }
        for (k, xh) in dong.filter({ $0.kq.mucDo >= 3 }).prefix(4) {
            if xh == "xau-di" {
                ds.append(T("\(k.tenNgan) đang xấu đi qua các lần xét nghiệm — nguyên nhân có thể là gì, có cần làm thêm xét nghiệm không?",
                            "\(k.tenNgan) has been getting worse — what could be the cause, and are more tests needed?"))
            } else if k.mucDo == 4 {
                ds.append(T("\(k.tenNgan) bất thường rõ rệt — có cần điều trị hay kiểm tra lại không?", "\(k.tenNgan) is clearly abnormal — does it need treatment or a retest?"))
            } else {
                ds.append(T("\(k.tenNgan) ngoài khoảng tham chiếu — có cần điều trị hay kiểm tra lại không?", "\(k.tenNgan) is outside the range — does it need treatment or a retest?"))
            }
        }
        let ma = Set(dong.filter { $0.kq.mucDo >= 2 }.map(\.kq.ma))
        if ma.contains("AST") || ma.contains("ALT") {
            ds.append(T("Men gan đang cao — dùng thuốc hạ sốt/giảm đau có cần giảm liều không, khi nào kiểm tra lại?",
                        "Liver enzymes are high — should painkiller doses be lowered, and when should we retest?"))
        }
        if ma.contains("GLU") || ma.contains("HBA1C") {
            ds.append(T("Đường huyết ngoài ngưỡng — có cần làm thêm HbA1c hoặc khám chuyên khoa nội tiết không?",
                        "Blood sugar is out of range — is an HbA1c test or a specialist visit needed?"))
        }
        if ma.contains("CHOL") || ma.contains("LDL") || ma.contains("TG") {
            ds.append(T("Mỡ máu cao — cần thay đổi ăn uống, vận động thế nào, có cần dùng thuốc không?",
                        "Lipids are high — what diet and exercise changes help, and is medicine needed?"))
        }
        if ma.contains("CREA") || ma.contains("URE") {
            ds.append(T("Chỉ số thận chưa ổn — có cần làm thêm xét nghiệm hay điều chỉnh thuốc đang dùng không?",
                        "Kidney results are out of range — are more tests or medicine changes needed?"))
        }
        if ds.isEmpty && coXetNghiem {
            ds.append(T("Các chỉ số hiện ổn — bao lâu nên kiểm tra sức khoẻ định kỳ một lần?", "Results look fine — how often should routine check-ups be done?"))
        }
        return Array(ds.prefix(8))
    }
}
