import XCTest
@testable import FamilyHealth

final class BoSungHoSoTests: KiemThu {
    private func doc(_ hang: String...) -> SKNguoiTrenPhieu { SKDocPhieu.phanTich(hang).nguoi }

    func testNamSinhTuoiGioi() {
        XCTAssertEqual(doc("Họ tên: Nguyễn Văn A  Năm sinh: 1990  Giới: Nam"), SKNguoiTrenPhieu(namSinh: 1990, gioiTinh: "Nam"))
        XCTAssertEqual(doc("Giới tính: Nam  Năm sinh: 1965"), SKNguoiTrenPhieu(namSinh: 1965, gioiTinh: "Nam"))
        XCTAssertEqual(doc("Ngày sinh: 12/03/1988  Giới tính: Nữ"), SKNguoiTrenPhieu(namSinh: 1988, gioiTinh: "Nữ"))
        XCTAssertEqual(doc("Tuổi: 36  Phái: Nữ"), SKNguoiTrenPhieu(tuoi: 36, gioiTinh: "Nữ"))
        XCTAssertEqual(doc("Name: Jane Doe  DOB: Dec 24, 1988  Sex: F"), SKNguoiTrenPhieu(namSinh: 1988, gioiTinh: "Nữ"))
        XCTAssertEqual(doc("Sex/Age: M / 38"), SKNguoiTrenPhieu(gioiTinh: "Nam"))
        XCTAssertEqual(doc("Age/Sex: 38 / Female"), SKNguoiTrenPhieu(tuoi: 38, gioiTinh: "Nữ"))
        // Ô bỏ trống hoặc chưa đánh dấu thì không đoán.
        XCTAssertEqual(doc("Ngày sinh:  Ngày khám: 24/12/2026"), SKNguoiTrenPhieu())
        XCTAssertEqual(doc("Giới tính: Nam / Nữ"), SKNguoiTrenPhieu())
        XCTAssertEqual(doc("Giới tính:  Năm sinh: 1990"), SKNguoiTrenPhieu(namSinh: 1990))
        XCTAssertEqual(doc("Tuổi: 8 tháng"), SKNguoiTrenPhieu())
    }

    func testNhomMau() {
        for (h, m) in [("Nhóm máu: O+", "O+"), ("Nhóm máu ABO  A", "A"), ("Nhóm máu: AB  Rh(D): Dương tính", "AB+"), ("Nhóm máu: O - Rh: (+)", "O+"),
                       ("Nhóm máu: 0 (Rh-)", "O-"), ("Blood type: B Positive", "B+"), ("ABO/Rh  A Negative", "A-"), ("Nhóm máu hệ ABO: O  Yếu tố Rh +", "O+"),
                       ("Nhóm máu: A-  Ngày lấy mẫu", "A-")] {
            XCTAssertEqual(doc(h).nhomMau, m, h)
        }
        XCTAssertEqual(doc("Nhóm máu ABO  B", "Rh (D)  Dương tính").nhomMau, "B+")
        for h in ["Nhóm máu:", "WBC  5.6  10^9/L  4.0 - 10.0  H", "HBsAg  Âm tính"] { XCTAssertNil(doc(h).nhomMau, h) }
    }

    func testChieuCaoCanNangDiUng() {
        let p = doc("Chiều cao: 165 cm  Cân nặng: 60,5 kg  BMI: 22.2")
        XCTAssertEqual(p.chieuCaoCm, 165)
        XCTAssertEqual(p.canNangKg, 60.5)
        XCTAssertEqual(doc("Chiều cao: 1m65").chieuCaoCm, 165)
        XCTAssertEqual(doc("Chiều cao: 1,58 m").chieuCaoCm, 158)
        XCTAssertEqual(doc("Height: 5'10\"  Weight: 180 lbs").chieuCaoCm ?? 0, 177.8, accuracy: 0.1)
        XCTAssertEqual(doc("Height: 5'10\"  Weight: 180 lbs").canNangKg ?? 0, 81.6, accuracy: 0.1)
        XCTAssertNil(doc("Weight: 180").canNangKg, "Không ghi đơn vị thì không đoán")
        XCTAssertNil(doc("Cân nặng: 3500 g").canNangKg)
        XCTAssertEqual(doc("Dị ứng: Penicillin").diUng, "Penicillin")
        for h in ["Dị ứng: Không", "Tiền sử dị ứng: chưa ghi nhận", "Allergies: NKDA", "Allergies: None known", "Dị ứng:"] { XCTAssertNil(doc(h).diUng, h) }
    }

    func testChiHoiMucConThieu() {
        let hom = ngay("2026-12-28")
        let p = SKNguoiTrenPhieu(namSinh: 1960, gioiTinh: "Nam", abo: "O", rh: "+", chieuCaoCm: 165, canNangKg: 60, diUng: "Penicillin")
        func muc(_ tv: SKThanhVien, _ ngay: Date) -> [SKGoiYHoSo.Muc] { SKGoiYHoSo.tim(tv: tv, nguoi: p, ngay: ngay, homNay: hom).map(\.muc) }
        XCTAssertEqual(muc(SKThanhVien(hoTen: "Bố"), hom), [.namSinh, .gioiTinh, .nhomMau, .chieuCao, .canNang, .diUng])
        XCTAssertEqual(muc(SKThanhVien(hoTen: "Bố"), ngay("2024-01-05")), [.namSinh, .gioiTinh, .nhomMau, .diUng], "Phiếu cũ: không lấy chiều cao, cân nặng")
        let du = SKThanhVien(hoTen: "Bố", namSinh: 1961, gioiTinh: "Nam", nhomMau: "O", chieuCaoCm: 170, canNangKg: 70, diUng: "Tôm")
        XCTAssertEqual(muc(du, hom), [.nhomMau], "O → O+; mục đã có thì không đụng")
        let tuoi = SKGoiYHoSo.tim(tv: SKThanhVien(hoTen: "Bố"), nguoi: SKNguoiTrenPhieu(tuoi: 36), ngay: hom, homNay: hom)
        XCTAssertEqual(tuoi.first?.giaTri, "1990")
        XCTAssertNotNil(tuoi.first?.phu)
    }

    func testBenhNenTuChanDoan() {
        func ma(_ c: String, _ co: String? = nil) -> [String] { SKGoiYHoSo.benhMan(c, daCo: co).map(\.ma) }
        XCTAssertEqual(ma("Tăng huyết áp vô căn, đái tháo đường típ 2"), ["tha", "dtd"])
        XCTAssertEqual(ma("Tăng huyết áp; rối loạn chuyển hoá lipid", "Cao huyết áp"), ["lipid"])
        XCTAssertEqual(ma("Type 2 diabetes, asthma"), ["dtd", "hen"])
        XCTAssertTrue(ma("Bệnh gút", "Gút").isEmpty)
        for c in ["Theo dõi tăng huyết áp", "Tiền đái tháo đường", "Đái tháo đường thai kỳ", "Khám sức khoẻ định kỳ", "Viêm họng cấp", "Mẹ bị tiểu đường", "Rule out asthma"] {
            XCTAssertTrue(ma(c).isEmpty, c)
        }
    }

    func testGhiVaKhongHoiLai() async throws {
        let k = SKKho(goc: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        var tv = try await k.luuThanhVien(SKThanhVien(hoTen: "Bố", benhNen: "Gút")).get()
        let p = SKNguoiTrenPhieu(namSinh: 1960, gioiTinh: "Nam", canNangKg: 60)
        let ds = SKGoiYHoSo.tim(tv: tv, nguoi: p, chanDoan: "Tăng huyết áp")
        XCTAssertEqual(ds.map(\.muc), [.namSinh, .gioiTinh, .canNang, .benhNen])
        tv = try await k.luuThanhVien(SKGoiYHoSo.ghi(ds, chon: ["gioiTinh:Nam", "benhNen:tha"], vao: tv)).get()
        XCTAssertEqual(tv.gioiTinh, "Nam")
        XCTAssertEqual(tv.benhNen, "Gút, Tăng huyết áp")
        XCTAssertNil(tv.namSinh)
        XCTAssertNil(tv.canNangKg)
        XCTAssertTrue(SKGoiYHoSo.tim(tv: tv, nguoi: p, chanDoan: "Tăng huyết áp").isEmpty, "Đã từ chối thì không hỏi lại")
        // Đọc nhầm năm sinh rồi từ chối: lần sau đọc ra năm khác vẫn hỏi; cân nặng khác thì thôi.
        XCTAssertEqual(SKGoiYHoSo.tim(tv: tv, nguoi: SKNguoiTrenPhieu(namSinh: 1961, canNangKg: 61)).map(\.muc), [.namSinh])
    }

    func testPhieuNuKhiHoSoChuaCoGioiTinh() {
        let p = SKDocPhieu.phanTich(["Giới tính: Nữ", "Huyết sắc tố  125  g/L  Nam: 130-170; Nữ: 120-150"])
        XCTAssertEqual(SKDocPhieu.chuyenDoi(p, gioiTinh: nil).ketQuas.first?.thamChieuThap, 120)
        XCTAssertEqual(SKDocPhieu.chuyenDoi(p, gioiTinh: "Nam").ketQuas.first?.thamChieuThap, 130)
    }
}
