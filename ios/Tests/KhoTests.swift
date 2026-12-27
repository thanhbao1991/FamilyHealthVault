import UIKit
import XCTest
@testable import FamilyHealth

final class KhoTests: KiemThu {
    private var thuMuc: [URL] = []

    override func tearDown() {
        thuMuc.forEach { try? FileManager.default.removeItem(at: $0) }
        super.tearDown()
    }

    private func kho() -> SKKho {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("kho-" + UUID().uuidString)
        thuMuc.append(u)
        return SKKho(goc: u)
    }

    private func dong(_ ten: String, _ chu: String, _ dv: String?, _ khoang: String?) -> SKKetQua {
        SKKetQua(maChiSo: "", tenChiSo: ten, giaTriChu: chu, donVi: dv, thamChieuChu: khoang, thuTu: 0)
    }

    private func hom(_ them: Int = 0) -> String { SKNgay.vietNgay(SKNgay.cong(Date(), them)) }

    private func nguoi(_ k: SKKho, _ ten: String = "Nguyễn Văn Bố") async throws -> String {
        let tv = try await k.luuThanhVien(SKThanhVien(hoTen: ten, gioiTinh: "Nam")).get()
        return try XCTUnwrap(tv.id)
    }

    private func kham(_ k: SKKho, _ tv: String, _ truoc: Int, _ ds: [SKKetQua]) async throws -> SKLanKham {
        try await k.luuLanKham(SKLanKham(thanhVienId: tv, ngayKham: hom(-truoc), ketQuas: ds)).get()
    }

    private func hong<X>(_ r: Result<X, SKLoi>, _ dongMa: UInt = #line) { if case .success = r { XCTFail("Đáng lẽ phải báo lỗi", line: dongMa) } }

    func testThanhVien() async throws {
        let k = kho()
        let id = try await nguoi(k)
        var tv = SKThanhVien(id: id, hoTen: "Bố", tenGoi: "Bố", namSinh: 1988)
        tv = try await k.luuThanhVien(tv).get()
        XCTAssertEqual(tv.tenGoi, "Bố")
        hong(await k.luuThanhVien(SKThanhVien(hoTen: "  ")))
        hong(await k.luuThanhVien(SKThanhVien(hoTen: "X", namSinh: 1800)))
        let so = try await k.thanhViens().get().count
        XCTAssertEqual(so, 1)
    }

    func testLanKhamSoVoiLanTruocVaDocLaiTuDia() async throws {
        let k = kho()
        let tv = try await nguoi(k)
        _ = try await kham(k, tv, 2, [dong("Số lượng tiểu cầu (PLT)", "180.000", "/mm³", "150.000 - 400.000"), dong("Hematocrit", "41", "%", "40 - 50")])
        let l2 = try await kham(k, tv, 0, [dong("PLT", "90", "G/L", "150 - 400"), dong("HCT", "47,5", "%", "40 - 50"), dong("Ferritin", "350", "ng/mL", "30 - 400")])
        let plt = try XCTUnwrap(l2.ketQuas.first { $0.maChiSo == "PLT" })
        XCTAssertEqual(plt.giaTri, 90)
        XCTAssertNil(plt.giaTriChu)
        XCTAssertEqual(plt.giaTriTruoc ?? 0, 180, accuracy: 1e-6)
        XCTAssertEqual(plt.phanTramThayDoi, -50)
        XCTAssertEqual(plt.xuHuong, "xau-di")
        XCTAssertEqual(plt.mucDo, 3)
        XCTAssertEqual(l2.ketQuas.first { $0.tenChiSo == "Ferritin" }?.daNhanDien, false)

        // Mở lại app: kho mới đọc từ đĩa phải ra y hệt.
        let k2 = SKKho(goc: k.goc)
        let ds = try await k2.lanKhams(tv).get()
        XCTAssertEqual(ds.map(\.id).first, l2.id)
        XCTAssertEqual(ds.first?.soBatThuong, 1)
        let xh = try await k2.xuHuong(tv).get()
        XCTAssertEqual(xh.first?.maChiSo, "PLT")
        XCTAssertEqual(xh.first?.diem.count, 2)
        XCTAssertEqual(xh.first?.xuHuong, "xau-di")
    }

    func testSuaLanKhamThayToanBoKetQua() async throws {
        let k = kho()
        let tv = try await nguoi(k)
        let khac = try await nguoi(k, "Con")
        var l = try await kham(k, tv, 0, [dong("Glucose", "5,2", "mmol/L", "3.9 - 6.4")])
        l.ketQuas = [dong("Glucose", "7,1", "mmol/L", "3.9 - 6.4")]
        let s = try await k.luuLanKham(l).get()
        XCTAssertEqual(s.ketQuas.map(\.giaTri), [7.1])
        l.thanhVienId = khac
        hong(await k.luuLanKham(l))
        hong(await k.luuLanKham(SKLanKham(thanhVienId: tv, ngayKham: hom(), ngayKhoiPhat: hom(1), ketQuas: [])))
    }

    func testTepVaXoa() async throws {
        let k = kho()
        let tv = try await nguoi(k)
        let l = try await kham(k, tv, 0, [dong("CRP", "12", "mg/L", "< 5")])
        let id = try XCTUnwrap(l.id)
        hong(await k.themTep(lanKhamId: id, du: Data([1]), mime: "text/plain", tenTep: "a.txt"))
        let anh = UIGraphicsImageRenderer(size: CGSize(width: 900, height: 1200)).image { UIColor.red.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 900, height: 1200)) }
        let du = try XCTUnwrap(anh.jpegData(compressionQuality: 0.8))
        let t = try await k.themTep(lanKhamId: id, du: du, mime: "image/jpeg", tenTep: "a.jpg").get()
        let goc = await k.taiTep(t.id, nho: false)
        let nho = await k.taiTep(t.id, nho: true)
        XCTAssertNotNil(goc)
        XCTAssertLessThan(nho?.count ?? .max, goc?.count ?? 0)
        var th = SKThuoc(thanhVienId: tv, lanKhamId: id, tenThuoc: "Augmentin 625", gioUong: [], ngayBatDau: hom(), nhacUong: false)
        th = try await k.luuThuoc(th).get()
        XCTAssertEqual(th.hoatChat, "amoxicillin, acid clavulanic")
        _ = try await k.xoaLanKham(id).get()
        let conTep = await k.taiTep(t.id, nho: false)
        XCTAssertNil(conTep)
        let tu = try await k.tuThuoc(tv).get()
        XCTAssertNil(tu.thuocs.first?.lanKhamId ?? nil)

        _ = try await k.xoaThanhVien(tv).get()
        let goi = try await k.layGoi().get()
        XCTAssertTrue(goi.duLieu.thanhViens.isEmpty && goi.duLieu.lanKhams.isEmpty && goi.duLieu.thuocs.isEmpty)
    }

    func testThuocVaNhatKyKiemDuLieu() async throws {
        let k = kho()
        let tv = try await nguoi(k)
        func t(_ ten: String, _ gio: [String] = [], nhac: Bool = false, het: String? = nil) -> SKThuoc {
            SKThuoc(thanhVienId: tv, tenThuoc: ten, gioUong: gio, ngayBatDau: hom(), ngayKetThuc: het, nhacUong: nhac)
        }
        hong(await k.luuThuoc(t("")))
        hong(await k.luuThuoc(t("A", ["25:00"])))
        hong(await k.luuThuoc(t("A", nhac: true)))
        hong(await k.luuThuoc(t("A", het: hom(-1))))
        let g = try await k.luuThuoc(t("Gofen 400", ["8h", "20:00", "08:00"], nhac: true)).get()
        XCTAssertEqual(g.gioUong, ["08:00", "20:00"])
        XCTAssertEqual(g.hoatChat, "ibuprofen")
        for (a, b) in [("7:00", "07:00"), ("7h", "07:00"), ("19h30", "19:30"), ("21.15", "21:15"), ("24:00", nil), ("abc", nil)] as [(String, String?)] {
            XCTAssertEqual(SKKho.chuanGio(a), b, a)
        }
        var n = SKNhatKy(thanhVienId: tv, thoiGian: SKNgay.viet(Date()))
        hong(await k.luuNhatKy(n))
        n.nhietDo = 50
        hong(await k.luuNhatKy(n))
        n.nhietDo = 39
        n.dauBung = true
        n.nuocTieu = "it"
        let kq = try await k.luuNhatKy(n).get()
        XCTAssertEqual(kq.mucDo, 4)
        let tt = try await k.tomTat(tv).get()
        XCTAssertEqual(tt.canhBao.first?.tieuDe, "Nhật ký có dấu hiệu cảnh báo")
    }

    func testNhacHen() async throws {
        let k = kho()
        let tv = try await nguoi(k)
        _ = try await k.luuLanKham(SKLanKham(thanhVienId: tv, ngayKham: hom(-2), ngayTaiKham: hom(3), ketQuas: [])).get()
        let l2 = try await k.luuLanKham(SKLanKham(thanhVienId: tv, ngayKham: hom(), coSoYTe: "BV Tỉnh", ngayTaiKham: hom(7), ketQuas: [])).get()
        func tiem(_ ten: String, _ mui: Int, _ truoc: Int, _ hen: Int?) -> SKMuiTiem {
            SKMuiTiem(thanhVienId: tv, tenVacXin: ten, muiThu: mui, ngayTiem: hom(-truoc), ngayHenMuiSau: hen.map { hom($0) }, nhacHen: hen != nil)
        }
        let gan = try await k.luuMuiTiem(tiem("Viêm gan B", 1, 30, 5)).get()
        _ = try await k.luuMuiTiem(tiem("Dại", 1, 7, 1)).get()
        _ = try await k.luuMuiTiem(tiem("dại", 2, 0, nil)).get()
        hong(await k.luuMuiTiem(tiem("Cúm", 1, 0, 0)))
        _ = try await k.luuThuoc(SKThuoc(thanhVienId: tv, tenThuoc: "Augmentin", gioUong: ["07:00", "19:00"], ngayBatDau: hom(), ngayKetThuc: hom(5), nhacUong: true)).get()
        _ = try await k.luuThuoc(SKThuoc(thanhVienId: tv, tenThuoc: "Cũ", gioUong: ["07:00"], ngayBatDau: hom(-10), ngayKetThuc: hom(-1), nhacUong: true)).get()
        _ = try await k.luuThuoc(SKThuoc(thanhVienId: tv, tenThuoc: "Vitamin C", gioUong: ["08:00"], ngayBatDau: hom(), nhacUong: false)).get()
        let ds = try await k.nhacHen().get()
        XCTAssertEqual(ds.map(\.loai).sorted(), ["tai-kham", "thuoc", "tiem"])
        XCTAssertEqual(ds.first { $0.loai == "tai-kham" }?.id, l2.id)
        XCTAssertEqual(ds.first { $0.loai == "tiem" }?.id, gan.id)
        XCTAssertEqual(ds.last?.loai, "thuoc")
        XCTAssertEqual(ds.last?.gioUong, ["07:00", "19:00"])
    }

    func testSaoLuuMatKhauVaGop() async throws {
        let a = kho()
        let b = kho()
        let tvA = try await nguoi(a, "Trần Thị Mẹ")
        let l = try await kham(a, tvA, 1, [dong("Glucose", "5", "mmol/L", "3.9 - 6.4")])
        let du = try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: 300, height: 300)).image { UIColor.blue.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 300, height: 300)) }.jpegData(compressionQuality: 0.8))
        let tep = try await a.themTep(lanKhamId: l.id!, du: du, mime: "image/jpeg", tenTep: "a.jpg").get()
        let goi = try await a.layGoi().get()
        let gop = try SKSaoLuu.dongGoi(goi, matKhau: "Mật khẩu 1")
        XCTAssertNil(gop.range(of: Data("Glucose".utf8)), "Tệp sao lưu phải mã hoá")
        XCTAssertThrowsError(try SKSaoLuu.moGoi(gop, matKhau: "sai"))
        XCTAssertThrowsError(try SKSaoLuu.moGoi(Data([1, 2, 3]), matKhau: "Mật khẩu 1"))

        // Máy kia đã tự có cùng một người (gõ khác hoa thường) + một lần khám riêng.
        let tvB = try await nguoi(b, "TRẦN THỊ MẸ")
        _ = try await kham(b, tvB, 5, [dong("Glucose", "6", "mmol/L", "3.9 - 6.4")])
        let mo = try SKSaoLuu.moGoi(gop, matKhau: "Mật khẩu 1")
        let moi = try await b.nhanGoi(mo, gop: true).get()
        XCTAssertEqual(moi, 1)
        let nguoiB = try await b.thanhViens().get()
        XCTAssertEqual(nguoiB.map(\.id), [tvB])
        let khamB = try await b.lanKhams(tvB).get()
        XCTAssertEqual(khamB.count, 2)
        let anhB = await b.taiTep(tep.id, nho: false)
        XCTAssertNotNil(anhB)
        // Gộp lại lần nữa không nhân đôi.
        let lai = try await b.nhanGoi(mo, gop: true).get()
        XCTAssertEqual(lai, 0)
        // Xoá ở máy này thì gộp bản cũ không làm sống lại.
        _ = try await b.xoaLanKham(l.id!).get()
        _ = try await b.nhanGoi(mo, gop: true).get()
        let con = try await b.lanKhams(tvB).get().count
        XCTAssertEqual(con, 1)
        // Thay toàn bộ.
        _ = try await b.nhanGoi(mo, gop: false).get()
        let thay = try await b.thanhViens().get()
        XCTAssertEqual(thay.map(\.id), [tvA])
        _ = try await b.xoaTatCa().get()
        let trong = try await b.thanhViens().get()
        XCTAssertTrue(trong.isEmpty)
    }

    /// Tệp chính hỏng thì lấy bản phòng; cả hai hỏng thì báo lỗi và không ghi đè.
    func testTepHong() async throws {
        let k = kho()
        let tv = try await nguoi(k)
        _ = try await SKKho(goc: k.goc).thanhViens().get()   // lần mở sau tạo bản phòng
        let chinh = k.goc.appendingPathComponent("so.json")
        try Data("hỏng".utf8).write(to: chinh)
        let lai = try await SKKho(goc: k.goc).thanhViens().get()
        XCTAssertEqual(lai.map(\.id), [tv])
        try Data("hỏng".utf8).write(to: k.goc.appendingPathComponent("so.truoc.json"))
        let k3 = SKKho(goc: k.goc)
        hong(await k3.luuThanhVien(SKThanhVien(hoTen: "Mới")))
        XCTAssertEqual(try Data(contentsOf: chinh), Data("hỏng".utf8))
    }

    func testMauVaBaoCao() async throws {
        for (n, v) in [(SKNgonNgu.vi, true), (.en, false)] {
            Ngon.ep = n
            PhamVi.ep = v
            let k = kho()
            await k.taoMau()
            let ds = try await k.thanhViens().get()
            XCTAssertEqual(ds.count, 3)
            XCTAssertEqual(ds.map(\.soLanKham), [3, 4, 0])
            let tt = try await k.tomTat(ds[1].id!).get()
            XCTAssertEqual(tt.tongQuan, v ? "Ổn định" : "Within printed ranges")
        }
    }

    func testTaoKetQua() {
        XCTAssertNil(SKKho.taoKetQua(SKKetQua(maChiSo: "", tenChiSo: "Glucose", thuTu: 0), nguCanhDengue: false))
        XCTAssertNil(SKKho.taoKetQua(SKKetQua(maChiSo: "", tenChiSo: "", giaTri: 5, thuTu: 0), nguCanhDengue: false))
        let k = SKKho.taoKetQua(SKKetQua(maChiSo: "", tenChiSo: "glucose", giaTriChu: "< 5,5", donVi: "mmol/L", thuTu: 0), nguCanhDengue: false)
        XCTAssertEqual(k?.maChiSo, "GLU")
        XCTAssertEqual(k?.giaTri, 5.5)
        XCTAssertEqual(k?.giaTriChu, "< 5,5")
    }
}
