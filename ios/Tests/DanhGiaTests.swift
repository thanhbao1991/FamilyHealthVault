import XCTest
@testable import FamilyHealth

/// Ép ngôn ngữ, phạm vi, đơn vị cố định cho mọi bài.
class KiemThu: XCTestCase {
    override func setUp() {
        super.setUp()
        Ngon.ep = .vi
        PhamVi.ep = true
        DonVi.ep = false
    }

    override func tearDown() {
        Ngon.ep = nil
        Ngon.vungEp = nil
        PhamVi.ep = nil
        DonVi.ep = nil
        super.tearDown()
    }

    func kq(_ ma: String, _ v: Double?, _ dv: String? = nil, _ thap: Double? = nil, _ cao: Double? = nil, chu: String? = nil, khoang: String? = nil) -> SKKetQua {
        SKKetQua(maChiSo: ma, tenChiSo: SKDanhMuc.theoMa(ma)?.ten ?? ma, giaTri: v, giaTriChu: chu, donVi: dv, thamChieuThap: thap, thamChieuCao: cao,
                 thamChieuChu: khoang, thuTu: 0)
    }

    func ngay(_ s: String) -> Date { SKNgay.doc(s)! }

    func lan(_ n: Date, _ khoiPhat: Date?, _ chanDoan: String?, _ ds: [SKKetQua]) -> SKLanPT {
        SKLanPT(lan: SKLanKham(id: UUID().uuidString, thanhVienId: "a", ngayKham: SKNgay.vietNgay(n), chanDoan: chanDoan,
                               ngayKhoiPhat: khoiPhat.map { SKNgay.vietNgay($0) }, ketQuas: ds),
                ngay: n, ketQuas: ds.map { SKDanhGia.phanTich($0, "Nam") })
    }
}

/// Ca kiểm mang từ bản trước (đã chạy đúng) sang, thêm phần chế độ ngoài Việt Nam.
final class DanhGiaTests: KiemThu {
    func testNhanDienTenTrenPhieu() {
        let ds: [(String, String?, String)] = [
            ("Số lượng tiểu cầu (PLT)", "G/L", "PLT"), ("PLT", "x10^9/L", "PLT"), ("Tiểu cầu", "/mm³", "PLT"), ("Bạch cầu (WBC)", "G/L", "WBC"),
            ("WBC", nil, "WBC"), ("%NEU", "%", "NEU"), ("NEU%", "%", "NEU"), ("NEU#", "G/L", "NEU#"), ("Bạch cầu trung tính", "G/L", "NEU#"),
            ("Bạch cầu trung tính", "%", "NEU"), ("Số lượng bạch cầu lympho", nil, "LYM#"), ("Hồng cầu", "T/L", "RBC"),
            ("Huyết sắc tố (HGB)", "g/L", "HGB"), ("Hb", "g/dL", "HGB"), ("Hematocrit", "%", "HCT"), ("Thể tích khối hồng cầu (HCT)", "%", "HCT"),
            ("MCV", "fL", "MCV"), ("MCHC", "g/L", "MCHC"), ("RDW-CV", "%", "RDW"), ("RDW-SD", "fL", "RDWSD"), ("AST (GOT)", "U/L", "AST"),
            ("SGPT", "U/L", "ALT"), ("Gamma GT", "U/L", "GGT"), ("Bilirubin toàn phần", "µmol/L", "BIL"), ("Bilirubin trực tiếp", "µmol/L", "BILD"),
            ("Urê", "mmol/L", "URE"), ("Creatinin", "µmol/L", "CREA"), ("Acid Uric", "µmol/L", "UA"), ("Glucose", "mmol/L", "GLU"),
            ("Đường huyết lúc đói", "mg/dL", "GLU"), ("HbA1c", "%", "HBA1C"), ("Cholesterol toàn phần", "mmol/L", "CHOL"),
            ("Triglycerid", "mmol/L", "TG"), ("HDL-C", "mmol/L", "HDL"), ("LDL-Cholesterol", "mmol/L", "LDL"), ("CRP định lượng", "mg/L", "CRP"),
            ("HBsAg test nhanh", nil, "HBSAG"), ("Dengue NS1Ag", nil, "NS1"), ("Dengue IgM", nil, "DENGUE_IGM"), ("Dengue IgG", nil, "DENGUE_IGG"),
            // Tên tiếng Anh
            ("White Blood Cell Count", "10^3/uL", "WBC"), ("Platelet Count", "K/uL", "PLT"), ("Hemoglobin", "g/dL", "HGB"), ("Hemoglobin A1c", "%", "HBA1C"),
            ("Neutrophils (Absolute)", "x10E3/uL", "NEU#"), ("Lymphs", "%", "LYM"), ("LDL Cholesterol Calc", "mg/dL", "LDL"), ("Cholesterol, Total", "mg/dL", "CHOL"),
            ("ALT (SGPT)", "IU/L", "ALT"), ("Creatinine", "mg/dL", "CREA"), ("Uric Acid", "mg/dL", "UA"),
        ]
        for (ten, dv, ma) in ds { XCTAssertEqual(SKDanhMuc.nhanDien(ten, dv, nguCanhDengue: false)?.ma, ma, ten) }
    }

    func testKhongKhopNham() {
        for ten in ["Nước tiểu - Glucose", "Glucose niệu", "Hồng cầu lưới", "Bilirubin gián tiếp", "Tỉ lệ LDL/HDL", "Non-HDL cholesterol", "Vitamin D",
                    "Glucose, Urine", "BUN", "VLDL Cholesterol Cal", "eGFR", "Reticulocyte count", "IgM"] {
            XCTAssertNil(SKDanhMuc.nhanDien(ten, nil, nguCanhDengue: false), ten)
        }
        XCTAssertEqual(SKDanhMuc.nhanDien("IgM", nil, nguCanhDengue: true)?.ma, "DENGUE_IGM")
        XCTAssertEqual(SKDanhMuc.nhanDien("Kháng thể IgG", nil, nguCanhDengue: true)?.ma, "DENGUE_IGG")
        XCTAssertNil(SKDanhMuc.nhanDien("PCT", "ng/mL", nguCanhDengue: false))
        XCTAssertEqual(SKDanhMuc.nhanDien("PCT", "%", nguCanhDengue: false)?.ma, "PCT")
        XCTAssertEqual(SKDanhMuc.maTuDo("Vitamin D"), SKDanhMuc.maTuDo("VITAMIN  D"))
        XCTAssertTrue(SKDanhMuc.laMaTuDo(SKDanhMuc.maTuDo("Ferritin")))
    }

    func testDonViVaSo() {
        for (a, b) in [("x10^9/L", "10^9/l"), ("10⁹/L", "10^9/l"), ("x10³/µL", "10^3/ul"), ("/mm³", "/mm3"), ("U/L (37°C)", "u/l"), ("µmol/L", "umol/l"),
                       ("10E9/L", "10^9/l")] {
            XCTAssertEqual(SKDanhMuc.chuanHoaDonVi(a), b)
        }
        let so: [(String, Bool, Double)] = [("4,52", false, 4.52), ("4.52", false, 4.52), ("250.000", true, 250_000), ("250,000", true, 250_000),
                                            ("1.234,5", false, 1234.5), ("1,234.5", false, 1234.5), ("12", false, 12), ("150.5", true, 150.5)]
        for (a, u, v) in so { XCTAssertEqual(SKDanhMuc.docSoChuoi(a, u) ?? -1, v, accuracy: 1e-9, a) }
        XCTAssertEqual(SKDanhMuc.docKetQua("Âm tính", false).dinhTinh, SKDanhMuc.amTinh)
        XCTAssertEqual(SKDanhMuc.docKetQua("Không phát hiện", false).dinhTinh, SKDanhMuc.amTinh)
        XCTAssertEqual(SKDanhMuc.docKetQua("Non-reactive", false).dinhTinh, SKDanhMuc.amTinh)
        XCTAssertEqual(SKDanhMuc.docKetQua("Dương tính (+)", false).dinhTinh, SKDanhMuc.duongTinh)
        XCTAssertEqual(SKDanhMuc.docKetQua("POSITIVE", false).dinhTinh, SKDanhMuc.duongTinh)
        let d = SKDanhMuc.docKetQua("< 5", false)
        XCTAssertEqual(d.so, 5)
        XCTAssertNil(d.dinhTinh)
        XCTAssertEqual(d.dau, "<")
    }

    func testKhoangThamChieu() {
        func k(_ s: String, _ g: String? = nil, _ u: Bool = false) -> [Double?] { let r = SKDanhMuc.docThamChieu(s, g, u); return [r.0, r.1] }
        XCTAssertEqual(k("150 - 400"), [150, 400])
        XCTAssertEqual(k("4,0 – 10,0"), [4, 10])
        XCTAssertEqual(k("< 5.2"), [nil, 5.2])
        XCTAssertEqual(k("> 1,0"), [1, nil])
        XCTAssertEqual(k("Nam: 130-170; Nữ: 120-150", "Nữ"), [120, 150])
        XCTAssertEqual(k("Nam: 130-170; Nữ: 120-150", "Nam"), [130, 170])
        XCTAssertEqual(k("Male: 13.5-17.5 Female: 12.0-15.5", "Nữ"), [12, 15.5])
        XCTAssertEqual(k("Nam: 130-170; Nữ: 120-150"), [120, 170])
        XCTAssertEqual(k("150.000 - 400.000", nil, true), [150_000, 400_000])
    }

    func testQuyDoiDonVi() {
        let plt = SKDanhMuc.theoMa("PLT")!
        XCTAssertEqual(SKDanhMuc.heSoVeChuan(plt, 250_000, "/mm³"), 0.001)
        XCTAssertEqual(SKDanhMuc.heSoVeChuan(plt, 250, "x10^9/L"), 1)
        XCTAssertEqual(SKDanhMuc.heSoVeChuan(plt, 250_000, nil), 0.001)
        XCTAssertNil(SKDanhMuc.heSoVeChuan(plt, 250, "lạ/L"))
        XCTAssertEqual(SKDanhMuc.heSoVeChuan(SKDanhMuc.theoMa("GLU")!, 100, "mg/dL"), 0.0555)
    }

    func testMucDanhGia() {
        func m(_ k: SKKetQua, _ g: String? = nil) -> Int { SKDanhGia.phanTich(k, g).mucDo }
        XCTAssertEqual(m(kq("PLT", 250, "G/L", 150, 400)), 1)
        XCTAssertEqual(m(kq("PLT", 140, "G/L", 150, 400)), 2)
        XCTAssertEqual(m(kq("PLT", 100, "G/L", 150, 400)), 3)
        XCTAssertEqual(m(kq("PLT", 45, "G/L", 150, 400)), 4)
        XCTAssertEqual(m(kq("HGB", 125, "g/L"), "Nam"), 2)
        XCTAssertEqual(m(kq("HGB", 125, "g/L"), "Nữ"), 1)
        XCTAssertTrue(SKDanhGia.phanTich(kq("HGB", 125, "g/L"), "Nam").macDinh)
        let p = SKDanhGia.phanTich(kq("PLT", 120_000, "/mm³", khoang: "150.000 - 400.000"), nil)
        XCTAssertEqual(p.thap, 150_000)
        XCTAssertEqual(p.giaTriChuan ?? 0, 120, accuracy: 1e-9)
        XCTAssertEqual(p.mucDo, 3)
        XCTAssertEqual(m(kq("GLU", 2.8, "mmol/L", 3.9, 6.4)), 4)
        XCTAssertEqual(m(kq("AST", 450, "U/L", 0, 40)), 4)
        XCTAssertEqual(m(kq("ALT", 70, "U/L", 0, 40)), 3)
        XCTAssertEqual(m(kq("NS1", nil, chu: "Dương tính")), 3)
        XCTAssertEqual(m(kq("DENGUE_IGG", nil, chu: "Positive")), 2)
        XCTAssertEqual(m(kq("HBSAG", nil, chu: "Âm tính")), 1)
        XCTAssertEqual(m(kq(SKDanhMuc.maTuDo("Ferritin"), 80, "ng/mL")), 0)
    }

    func testSoVoiTruocVaXuHuong() {
        let a = SKDanhGia.phanTich(kq("PLT", 180_000, "/mm³", 150_000, 400_000), nil)
        let b = SKDanhGia.phanTich(kq("PLT", 90, "G/L", 150, 400), nil)
        let s = SKDanhGia.soVoiTruoc(b, a)
        XCTAssertEqual(s?.giaTriTruoc ?? 0, 180, accuracy: 1e-9)
        XCTAssertEqual(s?.phanTram, -50)
        XCTAssertEqual(s?.xuHuong, "xau-di")
        let c = SKDanhGia.phanTich(kq("ALT", 120, "U/L", 0, 40), nil)
        XCTAssertEqual(SKDanhGia.soVoiTruoc(SKDanhGia.phanTich(kq("ALT", 45, "U/L", 0, 40), nil), c)?.xuHuong, "cai-thien")
        let ds: [([Double], String)] = [([0.5, 0.3, 0.1], "cai-thien"), ([0, 0.2, 0.5], "xau-di"), ([0.3, 0.1, 0.3], "dao-dong"), ([0, 0, 0], "on-dinh"),
                                        ([0.2], "mot-lan"), ([0, 0.4], "xau-di")]
        for (k, x) in ds { XCTAssertEqual(SKDanhGia.xuHuongChuoi(k), x, "\(k)") }
    }

    func testSotXuatHuyet() {
        let n = ngay("2026-12-20")
        let sau = SKNgay.cong(n, 3)
        let ds = [lan(n, n, nil, [kq("NS1", nil, chu: "Dương tính"), kq("HCT", 40, "%", 40, 50), kq("PLT", 180, "G/L", 150, 400)]),
                  lan(sau, n, nil, [kq("HCT", 49, "%", 40, 50), kq("PLT", 85, "G/L", 150, 400)])]
        XCTAssertTrue(SKDanhGia.nghiSotXuatHuyet(ds, sau))
        let cb = SKDanhGia.canhBaoSotXuatHuyet(ds, sau).map(\.tieuDe)
        XCTAssertTrue(cb.contains { $0.hasPrefix("HCT tăng 23%") })
        XCTAssertTrue(cb.contains("HCT tăng kèm tiểu cầu giảm nhanh"))
        XCTAssertTrue(cb.contains { $0.hasPrefix("Tiểu cầu dưới 100") })
        XCTAssertTrue(cb.contains("Hôm nay là ngày thứ 4 của bệnh"))
        XCTAssertTrue(SKDanhGia.nghiSotXuatHuyet([lan(n, nil, "Sốt xuất huyết Dengue N3", [])], n))
        XCTAssertTrue(SKDanhGia.nghiSotXuatHuyet([lan(n, nil, "TD SXH", [])], n))
        XCTAssertFalse(SKDanhGia.nghiSotXuatHuyet([lan(n, nil, "Viêm họng", [])], n))
        XCTAssertFalse(SKDanhGia.nghiSotXuatHuyet([lan(n, nil, "Sốt xuất huyết", [])], SKNgay.cong(n, 30)))
    }

    func testTomTat() {
        let n = ngay("2026-12-20")
        let s2 = SKNgay.cong(n, 2)
        let ds = [lan(n, n, "Sốt xuất huyết", [kq("HCT", 41, "%", 40, 50), kq("PLT", 160, "G/L", 150, 400)]),
                  lan(s2, n, "Sốt xuất huyết", [kq("HCT", 46, "%", 40, 50), kq("PLT", 95, "G/L", 150, 400)])]
        let t = SKDanhGia.tomTat(ds, [], s2)
        XCTAssertTrue(t.nghiSotXuatHuyet)
        XCTAssertEqual(t.ngayBenh, 3)
        XCTAssertEqual(t.tongQuan, "Đang xấu đi")
        XCTAssertTrue(t.dong.contains { $0.maChiSo == "PLT" && $0.noiDung.hasPrefix("160 → 95 G/L") })
        XCTAssertTrue(t.cauHoiBacSi.contains { $0.contains("ngày thứ 3") })
        let tot = SKDanhGia.tomTat([lan(n, nil, nil, [kq("GLU", 5, "mmol/L", 3.9, 6.4)])], [], n)
        XCTAssertEqual(tot.tongQuan, "Ổn định")
        XCTAssertEqual(tot.mucDoTongQuan, 1)
        var nk = SKNhatKy(thanhVienId: "a", thoiGian: "2026-12-20T08:00:00")
        nk.luDu = true
        nk.nuocTieu = "it"
        let cb = SKDanhGia.tomTat([], [nk], n).canhBao.first
        XCTAssertEqual(cb?.tieuDe, "Nhật ký có dấu hiệu cảnh báo")
        XCTAssertTrue(cb?.noiDung.lowercased().contains("tiểu ít") ?? false)
    }

    func testNhatKy() {
        func m(_ tuoi: Int, _ dat: (inout SKNhatKy) -> Void) -> Int {
            var n = SKNhatKy(thanhVienId: "a", thoiGian: "2026-12-20T08:00:00")
            dat(&n)
            return SKDanhGia.danhGiaNhatKy(n, tuoi).mucDo
        }
        XCTAssertEqual(m(30) { $0.xuatHuyet = true }, 4)
        XCTAssertEqual(m(30) { $0.spO2 = 93 }, 3)
        XCTAssertEqual(m(30) { $0.nhietDo = 40.2 }, 3)
        XCTAssertEqual(m(30) { $0.nhietDo = 38.6 }, 2)
        XCTAssertEqual(m(5) { $0.nhietDo = 37; $0.nhipTim = 130 }, 1)
        XCTAssertEqual(m(30) { $0.nhipTim = 130 }, 3)
    }

    /// Ngoài Việt Nam: chỉ trong/ngoài khoảng in trên phiếu; không khoảng mặc định, không cảnh báo, không câu hỏi, không tốt/xấu.
    func testNgoaiVietNamChiDoiChieu() {
        PhamVi.ep = false
        Ngon.ep = .en
        XCTAssertEqual(SKDanhGia.phanTich(kq("PLT", 45, "G/L", 150, 400), nil).mucDo, 2)
        XCTAssertEqual(SKDanhGia.phanTich(kq("PLT", 200, "G/L", 150, 400), nil).mucDo, 1)
        let k = SKDanhGia.phanTich(kq("PLT", 45, "G/L"), nil)
        XCTAssertEqual(k.mucDo, 0)
        XCTAssertFalse(k.macDinh)
        let n = ngay("2026-12-20")
        let s = SKNgay.cong(n, 2)
        let t = SKDanhGia.tomTat([lan(n, n, "Dengue", [kq("PLT", 160, "G/L", 150, 400)]), lan(s, n, "Dengue", [kq("PLT", 40, "G/L", 150, 400), kq("NS1", nil, chu: "Positive")])], [], s)
        XCTAssertFalse(t.nghiSotXuatHuyet)
        XCTAssertTrue(t.canhBao.isEmpty && t.cauHoiBacSi.isEmpty)
        XCTAssertEqual(t.tongQuan, "1 outside printed range")
        XCTAssertTrue(t.dong.first { $0.maChiSo == "PLT" }?.noiDung.hasPrefix("160 → 40 G/L") ?? false)
        for l in ["better", "worse", "abnormal", "improv", "warning"] {
            XCTAssertFalse(t.dong.contains { $0.noiDung.lowercased().contains(l) || SK.tenXuHuong($0.xuHuong ?? "").lowercased().contains(l) }, l)
        }
    }

    func testDonViMy() {
        DonVi.ep = true
        Ngon.ep = .en
        Ngon.vungEp = "US"
        XCTAssertEqual(DonVi.chuNhiet(38), "100.4°F")
        XCTAssertEqual(DonVi.chuCan(70), "154.3 lb")
        XCTAssertEqual(DonVi.luuNhiet(DonVi.hienNhiet(38.5)), 38.5, accuracy: 1e-9)
        XCTAssertEqual(DonVi.luuCao(DonVi.hienCao(170)), 170, accuracy: 1e-9)
        XCTAssertEqual(SKNgay.chuNgay("2026-12-24"), "Dec 24, 2026")
    }
}

final class ThuocTests: KiemThu {
    private let hom = SKNgay.doc("2026-12-25")!

    private func thuoc(_ ten: String, _ hoatChat: String? = nil, truoc: Int = 1, het: Int? = nil) -> SKThuoc {
        SKThuoc(id: ten, thanhVienId: "a", tenThuoc: ten, hoatChat: hoatChat, gioUong: [], ngayBatDau: SKNgay.vietNgay(SKNgay.cong(hom, -truoc)),
                ngayKetThuc: het.map { SKNgay.vietNgay(SKNgay.cong(hom, $0)) }, nhacUong: false)
    }

    private func kiem(_ ds: [SKThuoc], diUng: String? = nil, sxh: Bool = false) -> [SKCanhBaoThuoc] {
        SKThuocTuongTac.kiemTra(ds, diUng: diUng, nghiSotXuatHuyet: sxh, tieuCauThap: false, homNay: hom)
    }

    func testDoanHoatChat() {
        for (ten, hc) in [("Panadol Extra 500mg", "paracetamol,cafein"), ("Hapacol 250", "paracetamol"), ("Efferalgan Codeine", "paracetamol,codeine"),
                          ("Alaxan", "paracetamol,ibuprofen"), ("Augmentin 1g", "amoxicillin,acid clavulanic"), ("Xarelto 20mg", "rivaroxaban"),
                          ("Thuốc ho Bảo Thanh", "")] {
            XCTAssertEqual(SKThuocTuongTac.doanHoatChat(ten).joined(separator: ","), hc, ten)
        }
        XCTAssertEqual(SKThuocTuongTac.hoatChatCua(thuoc("Thuốc lạ", "Acetaminophen 500mg + Clorpheniramin")), ["paracetamol", "chlorpheniramine"])
    }

    func testCanhBao() {
        let trung = kiem([thuoc("Panadol"), thuoc("Decolgen")]).first { $0.tieuDe == "Trùng hoạt chất paracetamol" }
        XCTAssertEqual(trung?.mucDo, 4)
        XCTAssertEqual(trung?.thuocIds.sorted(), ["Decolgen", "Panadol"])
        XCTAssertTrue(kiem([thuoc("Panadol", truoc: 10, het: -2), thuoc("Hapacol")]).isEmpty)
        let sxh = kiem([thuoc("Ibuprofen 400"), thuoc("Analgin"), thuoc("Paracetamol 500")], sxh: true).filter { $0.tieuDe.hasPrefix("Đang nghi sốt xuất huyết") }
        XCTAssertEqual(sxh.count, 1)
        XCTAssertEqual(sxh.first?.thuocIds.count, 2)
        let hai = kiem([thuoc("Ibuprofen"), thuoc("Voltaren"), thuoc("Xarelto")]).map(\.tieuDe)
        XCTAssertTrue(hai.contains { $0.hasPrefix("Hai thuốc giảm đau kháng viêm") })
        XCTAssertTrue(hai.contains("Thuốc kháng viêm dùng cùng thuốc chống đông"))
        XCTAssertTrue(kiem([thuoc("Augmentin 625")], diUng: "Dị ứng Penicillin (nổi mề đay)").contains { $0.tieuDe == "Hồ sơ ghi dị ứng liên quan tới Augmentin 625" })
        XCTAssertTrue(kiem([thuoc("Paracetamol")], diUng: "Dị ứng hải sản").isEmpty)
    }
}
