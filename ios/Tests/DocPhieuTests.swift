import UIKit
import XCTest
@testable import FamilyHealth

final class DocPhieuTests: KiemThu {
    private func dong(_ h: String) -> [String?] {
        guard let d = SKDocPhieu.docDong(h) else { return [] }
        return [d.ten, d.ketQua, d.donVi, d.thamChieu]
    }

    func testDongTiengViet() {
        XCTAssertEqual(dong("1. Số lượng tiểu cầu (PLT)  85  G/L  150 - 400"), ["Số lượng tiểu cầu (PLT)", "85", "G/L", "150 - 400"])
        XCTAssertEqual(dong("Bạch cầu (WBC)  5,6  10^9/L  4,0 - 10,0  H"), ["Bạch cầu (WBC)", "5,6", "10^9/L", "4,0 - 10,0"])
        XCTAssertEqual(dong("Glucose  7,2 H  3.9 - 6.4  mmol/L"), ["Glucose", "7,2", "mmol/L", "3.9 - 6.4"])
        XCTAssertEqual(dong("Cholesterol toàn phần  5,9  < 5,2  mmol/L"), ["Cholesterol toàn phần", "5,9", "mmol/L", "< 5,2"])
        XCTAssertEqual(dong("Dengue NS1Ag  Dương tính  Âm tính"), ["Dengue NS1Ag", "Dương tính", nil, "Âm tính"])
        XCTAssertEqual(dong("Huyết sắc tố  142  g/L  Nam: 130-170; Nữ: 120-150").first, "Huyết sắc tố")
        XCTAssertEqual(dong("Huyết sắc tố  142  g/L  Nam: 130-170; Nữ: 120-150")[1], "142")
    }

    func testDongTiengAnh() {
        XCTAssertEqual(dong("WBC  5.6  x10E3/uL  3.4-10.8"), ["WBC", "5.6", "x10E3/uL", "3.4-10.8"])
        XCTAssertEqual(dong("Hemoglobin A1c  6.1 High  %  4.8 - 5.6"), ["Hemoglobin A1c", "6.1", "%", "4.8 - 5.6"])
        XCTAssertEqual(dong("LDL Cholesterol  131  mg/dL  <100"), ["LDL Cholesterol", "131", "mg/dL", "<100"])
        XCTAssertEqual(dong("25-OH Vitamin D  30.2  ng/mL  30.0 - 100.0"), ["25-OH Vitamin D", "30.2", "ng/mL", "30.0 - 100.0"])
        XCTAssertEqual(dong("CA 19-9  12  U/mL  < 37"), ["CA19-9", "12", "U/mL", "< 37"])
        XCTAssertEqual(dong("Vitamin B12  420  pg/mL  232-1245"), ["Vitamin B12", "420", "pg/mL", "232-1245"])
        XCTAssertEqual(dong("CRP  <0.6  mg/L  < 5"), ["CRP", "<0.6", "mg/L", "< 5"])
        XCTAssertEqual(dong("Glucose  126  mg/dL  70 - 99  H"), ["Glucose", "126", "mg/dL", "70 - 99"])
        XCTAssertEqual(dong("Potassium  3.1  L  3.5 - 5.1  mmol/L"), ["Potassium", "3.1", "mmol/L", "3.5 - 5.1"])
        // Dấu gạch bị máy đọc nuốt mất (gặp thật với "U/L").
        XCTAssertEqual(dong("ALT (SGPT)  31  UL  <40"), ["ALT (SGPT)", "31", "U/L", "<40"])
        XCTAssertEqual(dong("Glucose  126  mgdL  70 - 99"), ["Glucose", "126", "mg/dL", "70 - 99"])
        XCTAssertEqual(dong("MCV  88  fL  80 - 100"), ["MCV", "88", "fL", "80 - 100"])
    }

    func testBoQuaPhanDauPhieu() {
        for h in ["Ngày sinh: 12/03/1988", "Địa chỉ: 25 Lê Lợi", "Điện thoại: 0262 3123456", "Age: 38", "Patient ID: 884213", "Trang 1/2", "KẾT QUẢ XÉT NGHIỆM",
                  "Page 1 of 2", "Date collected: 12/24/2026"] {
            XCTAssertTrue(dong(h).isEmpty, h)
        }
    }

    func testCaPhieu() {
        let p = SKDocPhieu.phanTich([
            "BỆNH VIỆN ĐA KHOA MẪU", "KẾT QUẢ XÉT NGHIỆM", "Họ tên: Nguyễn Văn A  Năm sinh: 1990  Giới: Nam", "Chẩn đoán: Theo dõi SXH",
            "Ngày 24 tháng 12 năm 2026", "Tên xét nghiệm  Kết quả  Đơn vị  Tham chiếu", "Số lượng tiểu cầu (PLT)  85  G/L  150 - 400",
            "HCT  0,46  L/L  0,40 - 0,50", "WBC  3.2  G/L  4 - 10", "NS1Ag  Dương tính  Âm tính", "IgM  Âm tính", "Ferritin  350  ng/mL  30 - 400",
            "PLT  86  G/L  150 - 400",
        ])
        XCTAssertEqual(p.hoTen, "Nguyễn Văn A")
        XCTAssertEqual(p.chanDoan, "Theo dõi SXH")
        XCTAssertEqual(p.coSoYTe, "BỆNH VIỆN ĐA KHOA MẪU")
        let k = SKDocPhieu.chuyenDoi(p, gioiTinh: nil)
        XCTAssertEqual(k.ngayKham, "2026-12-24T00:00:00")
        XCTAssertEqual(k.ketQuas.map(\.maChiSo), ["PLT", "HCT", "WBC", "NS1", "DENGUE_IGM", SKDanhMuc.maTuDo("Ferritin")])
        XCTAssertEqual(k.ketQuas[0].giaTri, 85)
        XCTAssertEqual(k.ketQuas[0].thamChieuThap, 150)
        XCTAssertEqual(k.ketQuas[1].giaTri, 0.46)
        XCTAssertNil(k.ketQuas[3].giaTri)
        XCTAssertEqual(k.ketQuas[3].giaTriChu, "Dương tính")
        XCTAssertEqual(k.ketQuas[5].daNhanDien, false)
        XCTAssertTrue(k.ghiChu.contains { $0.hasPrefix("1 chỉ số chưa có trong danh mục") })
    }

    func testTimNgay() {
        let hom = ngay("2026-12-27")
        func t(_ s: String) -> String? { SKDocPhieu.timNgay(s, homNay: hom).map { String(SKNgay.vietNgay($0).prefix(10)) } }
        XCTAssertEqual(t("Ngày lấy mẫu: 04/12/2026 08:15"), "2026-12-04")
        XCTAssertEqual(t("2026-12-24"), "2026-12-24")
        XCTAssertEqual(t("Collected: Dec 24, 2026"), "2026-12-24")
        XCTAssertEqual(t("24 Dec 2026"), "2026-12-24")
        XCTAssertNil(t("28/12/2026"))   // tương lai
        Ngon.ep = .en
        Ngon.vungEp = "US"
        XCTAssertEqual(t("12/04/2026"), "2026-12-04")
        Ngon.vungEp = "GB"
        XCTAssertEqual(t("12/04/2026"), "2026-04-12")
    }

    /// Vẽ một tờ phiếu rồi cho máy đọc thật (Vision). Máy ảo có khi không chạy được bộ nhận chữ → khi đó bỏ qua và nói rõ.
    func testDocAnhThat() async throws {
        let hang: [[String]] = [
            ["Test", "Result", "Unit", "Reference"], ["WBC", "5.6", "10^9/L", "4.0 - 10.0"], ["Hemoglobin", "142", "g/L", "130 - 170"],
            ["Platelets", "252", "10^9/L", "150 - 400"], ["Glucose", "7.2", "mmol/L", "3.9 - 6.4"], ["ALT (SGPT)", "31", "U/L", "< 40"],
            ["Ferritin", "350", "ng/mL", "30 - 400"],
        ]
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let anh = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 1100), format: f).image { c in
            UIColor.white.setFill()
            c.fill(CGRect(x: 0, y: 0, width: 1600, height: 1100))
            let chu: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 38), .foregroundColor: UIColor.black]
            ("SAMPLE HOSPITAL" as NSString).draw(at: CGPoint(x: 80, y: 60), withAttributes: chu)
            ("Patient name: Daniel Sample" as NSString).draw(at: CGPoint(x: 80, y: 130), withAttributes: chu)
            for (i, h) in hang.enumerated() {
                for (j, o) in h.enumerated() { (o as NSString).draw(at: CGPoint(x: [80, 640, 900, 1200][j], y: 260 + i * 100), withAttributes: chu) }
            }
        }
        let mau = await SKDocPhieu.nhanChu(anh.cgImage!)
        print("VISION đọc được \(mau.count) mẩu:", SKDocPhieu.ghepHang(mau))
        try XCTSkipIf(mau.isEmpty, "Máy ảo này không chạy được bộ nhận chữ — bài đọc ảnh thật CHƯA được kiểm")
        guard case .success(let k) = await SKDocPhieu.doc([anh.jpegData(compressionQuality: 0.8)!], gioiTinh: "Nam") else { return XCTFail("không đọc được") }
        XCTAssertEqual(k.ketQuas.map(\.maChiSo), ["WBC", "HGB", "PLT", "GLU", "ALT", SKDanhMuc.maTuDo("Ferritin")])
        XCTAssertEqual(k.ketQuas.map(\.giaTri), [5.6, 142, 252, 7.2, 31, 350])
        XCTAssertEqual(k.ketQuas[4].donVi, "U/L")
        XCTAssertEqual(k.ketQuas[0].thamChieuCao, 10)
        XCTAssertEqual(k.hoTenTrenPhieu, "Daniel Sample")
    }
}
