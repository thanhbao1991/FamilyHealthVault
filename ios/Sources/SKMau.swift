import Foundation

/// Dữ liệu mẫu để xem thử app (người và số liệu bịa). Chỉ tạo được khi sổ còn trống.
extension SKKho {
    func taoMau() {
        guard case .success(let ds) = thanhViens(), ds.isEmpty else { return }
        func ngay(_ truoc: Int, _ gio: Int = 0) -> String {
            let d = SKNgay.cong(Date(), -truoc)
            return SKNgay.viet(SKNgay.lich.date(bySettingHour: gio, minute: 0, second: 0, of: d) ?? d)
        }
        func them(_ ten: String, _ goi: String, _ nam: Int, _ gioi: String, _ mau: String, _ cao: Double, _ can: Double, _ diUng: String?, _ benhNen: String?) -> String? {
            var tv = SKThanhVien(id: nil, hoTen: ten)
            tv.tenGoi = goi
            tv.namSinh = SKNgay.lich.component(.year, from: Date()) - nam
            tv.gioiTinh = gioi
            tv.nhomMau = mau
            tv.chieuCaoCm = cao
            tv.canNangKg = can
            tv.diUng = diUng
            tv.benhNen = benhNen
            tv.lienHeTen = T("Chị Lan (mẫu)", "Alex (sample)")
            guard case .success(let v) = luuThanhVien(tv) else { return nil }
            return v.id
        }
        guard let me = them(T("Nguyễn Thị Mẫu", "Emma Sample"), T("Mẹ", "Mom"), 38, "Nữ", "O+", 160, 56, T("Penicillin", "Penicillin"), nil),
              let bo = them(T("Trần Văn Mẫu", "Daniel Sample"), T("Bố", "Dad"), 41, "Nam", "A+", 172, 71, nil, T("Mỡ máu cao", "High cholesterol")),
              them(T("Trần Bé Mẫu", "Mia Sample"), T("Bé Na", "Mia"), 7, "Nữ", "O+", 122, 23, nil, nil) != nil else { return }

        /// Phiếu in khoảng của phòng xét nghiệm: đủ cả hai chế độ (có và không có nhận xét).
        func kq(_ ma: String, _ v: Double, _ dv: String, _ khoang: String) -> SKKetQua {
            SKKetQua(id: nil, maChiSo: ma, tenChiSo: SKDanhMuc.theoMa(ma)?.ten ?? ma, tenTrenPhieu: nil, giaTri: v, giaTriChu: nil, donVi: dv,
                     thamChieuThap: nil, thamChieuCao: nil, thamChieuChu: khoang, thuTu: 0)
        }
        func kham(_ tv: String, _ truoc: Int, _ chanDoan: String, _ ds: [SKKetQua], taiKham: Int? = nil) {
            _ = luuLanKham(SKLanKham(id: nil, thanhVienId: tv, ngayKham: ngay(truoc), coSoYTe: T("Phòng khám Mẫu", "Sample Clinic"),
                                     bacSi: T("BS. Mẫu", "Dr. Sample"), chanDoan: chanDoan, ngayKhoiPhat: nil, ngayTaiKham: taiKham.map { ngay(-$0, 8) },
                                     ghiChu: nil, ketQuas: ds))
        }
        let dinhKy = T("Khám sức khoẻ định kỳ", "Routine check-up")
        let lanBo: [(Int, Double, Double, Double, Double, Double, Double)] = [(420, 6.4, 4.3, 2.4, 1.1, 48.0, 6.0), (300, 6.0, 4.0, 2.1, 1.1, 44, 5.9), (180, 5.6, 3.6, 1.8, 1.2, 38, 5.7), (20, 5.1, 3.2, 1.5, 1.3, 31, 5.5)]
        for (i, x) in lanBo.enumerated() {
            kham(bo, x.0, dinhKy, [
                kq("CHOL", x.1, "mmol/L", "< 5.2"), kq("LDL", x.2, "mmol/L", "< 3.4"), kq("TG", x.3, "mmol/L", "< 1.7"), kq("HDL", x.4, "mmol/L", "> 1.0"),
                kq("ALT", x.5, "U/L", "< 40"), kq("HBA1C", x.6, "%", "4.0 - 5.6"), kq("GLU", 5.6 - Double(i) * 0.1, "mmol/L", "3.9 - 6.4"),
                kq("CREA", 84 + Double(i), "µmol/L", "62 - 106"),
            ], taiKham: i == 3 ? 12 : nil)
        }
        let lanMe: [(Int, Double, Double, Double)] = [(400, 108, 33, 10), (210, 114, 35, 18), (35, 123, 37.5, 32)]
        for (i, x) in lanMe.enumerated() {
            kham(me, x.0, i == 0 ? T("Thiếu máu nhẹ", "Mild anemia") : dinhKy, [
                kq("WBC", 6.8 + Double(i) * 0.3, "G/L", "4.0 - 10.0"), kq("HGB", x.1, "g/L", "120 - 150"), kq("HCT", x.2, "%", "36 - 46"),
                kq("PLT", 252 + Double(i) * 6, "G/L", "150 - 400"), kq("GLU", 5.0, "mmol/L", "3.9 - 6.4"),
                kq("", x.3, "ng/mL", "13 - 150").datTen("Ferritin"),
            ], taiKham: i == 2 ? 25 : nil)
        }
        func thuoc(_ tv: String, _ ten: String, _ ham: String, _ lieu: String, _ gio: [String], _ truoc: Int) {
            _ = luuThuoc(SKThuoc(id: nil, thanhVienId: tv, lanKhamId: nil, tenThuoc: ten, hoatChat: nil, hamLuong: ham, lieuDung: lieu, gioUong: gio,
                                 ngayBatDau: ngay(truoc), ngayKetThuc: nil, nhacUong: false, ghiChu: nil))
        }
        thuoc(bo, "Atorvastatin", "10 mg", T("1 viên mỗi tối", "1 tablet every evening"), ["21:00"], 300)
        thuoc(me, T("Sắt + acid folic", "Iron + folic acid"), "60 mg", T("1 viên, sau ăn sáng", "1 tablet after breakfast"), ["07:00"], 210)
        let huyetAp: [(Int, Int, Int, Double)] = [(30, 134, 86, 73.5), (23, 131, 85, 73.1), (16, 129, 84, 72.4), (9, 126, 82, 71.8), (2, 123, 80, 71.2)]
        for (tr, thu, truong, can) in huyetAp {
            var n = SKNhatKy(id: nil, thanhVienId: bo, thoiGian: ngay(tr, 7))
            n.huyetApTamThu = thu
            n.huyetApTamTruong = truong
            n.canNangKg = can
            n.nhipTim = 70 + tr % 5
            _ = luuNhatKy(n)
        }
        let tiem: [(String, String, String, Int, Int)] = [(bo, T("Vắc xin cúm", "Flu vaccine"), T("Cúm mùa", "Seasonal flu"), 60, 305), (me, T("Vắc xin HPV", "HPV vaccine"), "HPV", 90, 92)]
        for (tv, vx, phong, tr, hen) in tiem {
            _ = luuMuiTiem(SKMuiTiem(id: nil, thanhVienId: tv, tenVacXin: vx, phongBenh: phong, muiThu: 1, ngayTiem: ngay(tr), soLo: nil, hangSanXuat: nil,
                                     noiTiem: T("Trạm y tế Mẫu", "Sample Health Center"), ngayHenMuiSau: ngay(-hen), nhacHen: true, ghiChu: nil))
        }
    }
}

private extension SKKetQua {
    func datTen(_ ten: String) -> SKKetQua {
        var v = self
        v.tenChiSo = ten
        return v
    }
}
