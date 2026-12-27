import Foundation
import UIKit

/// Toàn bộ dữ liệu của app — một tệp JSON trong máy, ảnh phiếu là tệp riêng bên cạnh.
struct SKDuLieu: Codable {
    var phienBan = 1
    var thanhViens: [SKThanhVien] = []
    var lanKhams: [SKLanKham] = []
    var thuocs: [SKThuoc] = []
    var nhatKys: [SKNhatKy] = []
    var muiTiems: [SKMuiTiem] = []
    /// Mã bản ghi đã xoá → lúc xoá, để gộp bản sao lưu cũ không làm sống lại thứ đã xoá.
    var daXoa: [String: Double] = [:]
}

/// "Động cơ" của app: đọc/ghi tệp trong máy và tính mọi thứ màn hình cần. Không có kết nối mạng nào.
/// Tệp được iOS mã hoá khi máy khoá (completeFileProtection) và mặc định KHÔNG vào bản sao lưu iCloud.
actor SKKho {
    static let thuMucChinh: URL = {
        let goc = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return goc.appendingPathComponent("KhoSucKhoe", isDirectory: true)
    }()

    static let khoaVaoSaoLuuMay = "fhv.vaoSaoLuuMay"
    static let tepToiDa = 10 * 1024 * 1024

    nonisolated let goc: URL
    private var dl = SKDuLieu()
    private var daNap = false

    init(goc: URL = SKKho.thuMucChinh) { self.goc = goc }

    private var tepChinh: URL { goc.appendingPathComponent("so.json") }
    private var tepPhong: URL { goc.appendingPathComponent("so.truoc.json") }
    private var thuMucTep: URL { goc.appendingPathComponent("tep", isDirectory: true) }

    // MARK: Nạp + ghi

    /// Trả lỗi nếu có dữ liệu mà không đọc được — khi đó mọi thao tác ghi đều bị chặn để không đè mất dữ liệu cũ.
    private func nap() -> SKLoi? {
        if daNap { return nil }
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: thuMucTep, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
            datSaoLuuMay()
            guard fm.fileExists(atPath: tepChinh.path) else {
                daNap = true
                return nil
            }
            let du = try Data(contentsOf: tepChinh)
            if let v = try? JSONDecoder().decode(SKDuLieu.self, from: du) {
                dl = v
                try? du.write(to: tepPhong, options: [.atomic, .completeFileProtection])
            } else {
                dl = try JSONDecoder().decode(SKDuLieu.self, from: Data(contentsOf: tepPhong))
            }
            daNap = true
            return nil
        } catch {
            return SKLoi(thongBao: T("Chưa đọc được dữ liệu trong máy. Mở khoá iPhone rồi thử lại.",
                                     "Could not read the data on this iPhone. Unlock the phone and try again."))
        }
    }

    private func ghi() -> SKLoi? {
        do {
            let du = try JSONEncoder().encode(dl)
            try du.write(to: tepChinh, options: [.atomic, .completeFileProtection])
            return nil
        } catch {
            return SKLoi(thongBao: T("Chưa lưu được — kiểm tra bộ nhớ trống của máy.", "Could not save — check the free storage on this iPhone."))
        }
    }

    /// Sửa dữ liệu rồi ghi; ghi hỏng thì trả lại như cũ.
    private func sua<X>(_ viec: () -> Result<X, SKLoi>) -> Result<X, SKLoi> {
        if let e = nap() { return .failure(e) }
        let cu = dl
        let kq = viec()
        guard case .success = kq else { return kq }
        if let e = ghi() {
            dl = cu
            return .failure(e)
        }
        return kq
    }

    func datSaoLuuMay() {
        var u = goc
        var v = URLResourceValues()
        v.isExcludedFromBackup = !UserDefaults.standard.bool(forKey: Self.khoaVaoSaoLuuMay)
        try? u.setResourceValues(v)
    }

    private static func luc() -> Double { Date().timeIntervalSince1970 }

    private func loi<X>(_ vi: String, _ en: String) -> Result<X, SKLoi> { .failure(SKLoi(thongBao: T(vi, en))) }
    private func khongThay<X>() -> Result<X, SKLoi> { loi("Không tìm thấy — có thể đã bị xoá.", "Not found — it may have been deleted.") }

    private func thanhVien(_ id: String) -> SKThanhVien? { dl.thanhViens.first { $0.id == id } }

    /// Thêm mới hoặc thay bản ghi cùng mã.
    private func dat<X: SKBanGhi>(_ x: X, vao ds: WritableKeyPath<SKDuLieu, [X]>) {
        if let i = dl[keyPath: ds].firstIndex(where: { $0.id == x.id }) { dl[keyPath: ds][i] = x } else { dl[keyPath: ds].append(x) }
    }

    private func bo<X: SKBanGhi>(_ id: String, khoi ds: WritableKeyPath<SKDuLieu, [X]>) -> Bool {
        guard let i = dl[keyPath: ds].firstIndex(where: { $0.id == id }) else { return false }
        dl[keyPath: ds].remove(at: i)
        dl.daXoa[id] = Self.luc()
        return true
    }

    // MARK: Danh mục + thành viên

    func chiSo() -> [SKChiSo] { SKDanhMuc.danhSachChon() }

    func thanhViens() -> Result<[SKThanhVien], SKLoi> {
        if let e = nap() { return .failure(e) }
        let homNay = SKNgay.vietNgay(Date())
        let theoThuTu = dl.thanhViens.sorted { (a: SKThanhVien, b: SKThanhVien) -> Bool in
            let (x, y) = (a.thuTu ?? 0, b.thuTu ?? 0)
            return x != y ? x < y : (a.suaLuc ?? 0) < (b.suaLuc ?? 0)
        }
        return .success(theoThuTu.map { (tv: SKThanhVien) -> SKThanhVien in
            var v = tv
            let lans = dl.lanKhams.filter { $0.thanhVienId == tv.id }
            v.soLanKham = lans.count
            v.lanKhamGanNhat = lans.map(\.ngayKham).max()
            v.ngayTaiKhamToi = lans.compactMap(\.ngayTaiKham).filter { $0 >= homNay }.min()
            return v
        })
    }

    func luuThanhVien(_ vao: SKThanhVien) -> Result<SKThanhVien, SKLoi> {
        sua {
            guard let hoTen = vao.hoTen.skNil else { return loi("Nhập họ tên.", "Enter a name.") }
            if hoTen.count > 100 { return loi("Họ tên dài quá 100 ký tự.", "The name is longer than 100 characters.") }
            let namNay = SKNgay.lich.component(.year, from: Date())
            if let n = vao.namSinh, n < 1900 || n > namNay { return loi("Năm sinh không hợp lệ.", "The birth year is not valid.") }
            if let c = vao.chieuCaoCm, c <= 0 || c > 300 { return loi("Chiều cao không hợp lệ.", "The height is not valid.") }
            if let c = vao.canNangKg, c <= 0 || c > 500 { return loi("Cân nặng không hợp lệ.", "The weight is not valid.") }
            var tv = vao
            if let id = vao.id {
                guard let cu = thanhVien(id) else { return khongThay() }
                tv.thuTu = cu.thuTu
            } else {
                tv.id = UUID().uuidString
                tv.thuTu = (dl.thanhViens.compactMap(\.thuTu).max() ?? 0) + 1
            }
            tv.hoTen = hoTen
            tv.tenGoi = vao.tenGoi?.skCat(30)
            tv.gioiTinh = ["Nam", "Nữ"].contains(vao.gioiTinh) ? vao.gioiTinh : nil
            tv.nhomMau = vao.nhomMau?.skCat(10)
            tv.diUng = vao.diUng?.skCat(1000)
            tv.benhNen = vao.benhNen?.skCat(1000)
            tv.ghiChu = vao.ghiChu?.skCat(2000)
            tv.lienHeTen = vao.lienHeTen?.skCat(100)
            tv.lienHeSdt = vao.lienHeSdt?.skCat(30)
            tv.soLanKham = nil
            tv.lanKhamGanNhat = nil
            tv.ngayTaiKhamToi = nil
            tv.suaLuc = Self.luc()
            dat(tv, vao: \.thanhViens)
            return .success(tv)
        }
    }

    func xoaThanhVien(_ id: String) -> Result<Bool, SKLoi> {
        let teps = dl.lanKhams.filter { $0.thanhVienId == id }.flatMap { $0.teps ?? [] }
        let kq: Result<Bool, SKLoi> = sua {
            guard bo(id, khoi: \.thanhViens) else { return khongThay() }
            dl.lanKhams.removeAll { $0.thanhVienId == id }
            dl.thuocs.removeAll { $0.thanhVienId == id }
            dl.nhatKys.removeAll { $0.thanhVienId == id }
            dl.muiTiems.removeAll { $0.thanhVienId == id }
            return .success(true)
        }
        if case .success = kq { teps.forEach { xoaTrenDia($0) } }
        return kq
    }

    // MARK: Lần khám

    /// Mọi lần khám của một người, ngày tăng dần, đã phân tích.
    private func napLanKham(_ tvId: String) -> [SKLanPT] {
        let gioi = thanhVien(tvId)?.gioiTinh
        return dl.lanKhams.filter { $0.thanhVienId == tvId }
            .sorted { ($0.ngayKham, $0.taoLuc ?? 0) < ($1.ngayKham, $1.taoLuc ?? 0) }
            .map { l in
                SKLanPT(lan: l, ngay: SKNgay.doc(l.ngayKham) ?? Date(),
                        ketQuas: l.ketQuas.sorted { $0.thuTu < $1.thuTu }.map { SKDanhGia.phanTich($0, gioi) })
            }
    }

    func lanKhams(_ tvId: String) -> Result<[SKLanKhamTomTat], SKLoi> {
        if let e = nap() { return .failure(e) }
        return .success(napLanKham(tvId).reversed().map { l in
            SKLanKhamTomTat(id: l.lan.id ?? "", thanhVienId: tvId, ngayKham: l.lan.ngayKham, coSoYTe: l.lan.coSoYTe, bacSi: l.lan.bacSi,
                            chanDoan: l.lan.chanDoan, ngayBenh: l.ngayBenh, ngayTaiKham: l.lan.ngayTaiKham, soChiSo: l.ketQuas.count,
                            soBatThuong: l.ketQuas.filter { $0.mucDo >= 2 }.count, mucDoCaoNhat: l.ketQuas.map(\.mucDo).max() ?? 0,
                            soTep: l.lan.teps?.count ?? 0)
        })
    }

    func lanKham(_ id: String) -> Result<SKLanKham, SKLoi> {
        if let e = nap() { return .failure(e) }
        guard let luu = dl.lanKhams.first(where: { $0.id == id }) else { return khongThay() }
        let tatCa = napLanKham(luu.thanhVienId)
        guard let viTri = tatCa.firstIndex(where: { $0.lan.id == id }) else { return khongThay() }
        let nay = tatCa[viTri]
        var ra = nay.lan
        ra.ngayBenh = nay.ngayBenh
        ra.teps = luu.teps ?? []
        ra.ketQuas = nay.ketQuas.map { k in
            var v = k.goc
            v.tenChiSo = k.tenHien
            v.daNhanDien = k.dn != nil
            v.nhom = (k.dn?.nhom ?? .khac).ten
            v.mucDo = k.mucDo
            v.giaiThich = k.giaiThich
            v.thamChieuThapDung = k.thap
            v.thamChieuCaoDung = k.cao
            v.thamChieuMacDinh = k.macDinh
            // Lần gần nhất trước đó có cùng chỉ số.
            for l in tatCa[..<viTri].reversed() {
                guard let truoc = l.ketQuas.first(where: { $0.ma == k.ma }) else { continue }
                if let ss = SKDanhGia.soVoiTruoc(k, truoc) {
                    v.giaTriTruoc = ss.giaTriTruoc
                    v.ngayTruoc = l.lan.ngayKham
                    v.chenhLech = ss.chenhLech
                    v.phanTramThayDoi = ss.phanTram
                    v.xuHuong = ss.xuHuong
                }
                break
            }
            return v
        }
        return .success(ra)
    }

    func luuLanKham(_ vao: SKLanKham) -> Result<SKLanKham, SKLoi> {
        let kq: Result<String, SKLoi> = sua {
            guard thanhVien(vao.thanhVienId) != nil else { return khongThay() }
            guard let ngay = SKNgay.doc(vao.ngayKham) else { return loi("Chọn ngày khám.", "Choose the visit date.") }
            if let kp = SKNgay.doc(vao.ngayKhoiPhat), SKNgay.soNgay(tu: ngay, den: kp) > 0 {
                return loi("Ngày bắt đầu bệnh không được sau ngày khám.", "The illness cannot start after the visit date.")
            }
            if vao.ketQuas.count > 200 { return loi("Tối đa 200 chỉ số một lần khám.", "Up to 200 results per visit.") }
            var lk = vao
            if let id = vao.id {
                guard let cu = dl.lanKhams.first(where: { $0.id == id }) else { return khongThay() }
                if cu.thanhVienId != vao.thanhVienId {
                    return loi("Không chuyển lần khám sang người khác được.", "A visit cannot be moved to another person.")
                }
                lk.teps = cu.teps
                lk.taoLuc = cu.taoLuc
            } else {
                lk.id = UUID().uuidString
                lk.teps = []
                lk.taoLuc = Self.luc()
            }
            lk.coSoYTe = vao.coSoYTe?.skCat(200)
            lk.bacSi = vao.bacSi?.skCat(100)
            lk.chanDoan = vao.chanDoan?.skCat(500)
            lk.ghiChu = vao.ghiChu?.skCat(2000)
            lk.ngayBenh = nil
            lk.suaLuc = Self.luc()
            let nguCanh = SKDanhGia.chanDoanSotXuatHuyet(vao.chanDoan) || vao.ketQuas.contains { k in
                let n = SKDanhMuc.chuanHoaTen((k.tenTrenPhieu ?? "") + " " + k.tenChiSo + " " + k.maChiSo)
                return n.contains("ns1") || n.contains("dengue")
            }
            lk.ketQuas = vao.ketQuas.compactMap { Self.taoKetQua($0, nguCanhDengue: nguCanh) }.enumerated().map { i, k in
                var v = k
                v.thuTu = i
                return v
            }
            dat(lk, vao: \.lanKhams)
            return .success(lk.id ?? "")
        }
        switch kq {
        case .success(let id): return lanKham(id)
        case .failure(let e): return .failure(e)
        }
    }

    /// Chuẩn hoá một dòng kết quả: tự nhận diện mã nếu thiếu, tách số khỏi chữ, đọc khoảng tham chiếu dạng chữ. Dòng rỗng → nil.
    static func taoKetQua(_ k: SKKetQua, nguCanhDengue: Bool) -> SKKetQua? {
        var ten = k.tenChiSo.skCat(120) ?? k.tenTrenPhieu?.skCat(120)
        var ma = k.maChiSo.trimmingCharacters(in: .whitespaces)
        var d = SKDanhMuc.theoMa(ma)
        if d == nil && !SKDanhMuc.laMaTuDo(ma) {
            guard let t = ten else { return nil }
            d = SKDanhMuc.nhanDien(t, k.donVi, nguCanhDengue: nguCanhDengue)
            ma = d?.ma ?? SKDanhMuc.maTuDo(t)
        }
        if SKDanhMuc.laMaTuDo(ma) && ma.count <= 2 { return nil }
        ten = ten ?? d?.ten
        guard let ten else { return nil }

        let uuTien = SKDanhMuc.uuTienHangNghin(d, k.donVi)
        var giaTri = k.giaTri
        var chu = k.giaTriChu?.skCat(100)
        if giaTri == nil, let c = chu {
            let doc = SKDanhMuc.docKetQua(c, uuTien)
            if let so = doc.so, doc.dinhTinh == nil {
                giaTri = so
                if doc.dau == nil { chu = nil }
            }
        }
        if giaTri == nil && chu == nil { return nil }
        var thap = k.thamChieuThap
        var cao = k.thamChieuCao
        let khoang = k.thamChieuChu?.skCat(100)
        // Phiếu in hai khoảng Nam/Nữ: để nguyên chữ, lúc xem mới chọn theo giới tính trong hồ sơ.
        if thap == nil && cao == nil, let khoang, !SKRx.khop(#"\b(nu|female|women)\b"#, SKDanhMuc.boDau(khoang).lowercased()) {
            (thap, cao) = SKDanhMuc.docThamChieu(khoang, nil, uuTien)
        }
        return SKKetQua(id: UUID().uuidString, maChiSo: String(ma.prefix(40)), tenChiSo: ten, tenTrenPhieu: k.tenTrenPhieu?.skCat(200),
                        giaTri: giaTri.map { ($0 * 10_000).rounded() / 10_000 }, giaTriChu: chu, donVi: k.donVi?.skCat(30),
                        thamChieuThap: thap, thamChieuCao: cao, thamChieuChu: khoang, thuTu: 0)
    }

    func xoaLanKham(_ id: String) -> Result<Bool, SKLoi> {
        let teps = dl.lanKhams.first { $0.id == id }?.teps ?? []
        let kq: Result<Bool, SKLoi> = sua {
            guard bo(id, khoi: \.lanKhams) else { return khongThay() }
            for i in dl.thuocs.indices where dl.thuocs[i].lanKhamId == id { dl.thuocs[i].lanKhamId = nil }
            return .success(true)
        }
        if case .success = kq { teps.forEach { xoaTrenDia($0) } }
        return kq
    }

    // MARK: Ảnh phiếu

    private func duong(_ id: String, nho: Bool = false) -> URL { thuMucTep.appendingPathComponent(nho ? id + ".nho" : id) }

    private func xoaTrenDia(_ t: SKTep) {
        try? FileManager.default.removeItem(at: duong(t.id))
        try? FileManager.default.removeItem(at: duong(t.id, nho: true))
    }

    func themTep(lanKhamId: String, du: Data, mime: String, tenTep: String) -> Result<SKTep, SKLoi> {
        let laPdf = mime.lowercased().contains("pdf")
        if du.isEmpty { return loi("Tệp rỗng.", "The file is empty.") }
        if !laPdf && !mime.lowercased().hasPrefix("image/") { return loi("Chỉ nhận ảnh hoặc PDF.", "Only photos and PDF files are supported.") }
        if du.count > Self.tepToiDa { return loi("Tệp quá 10 MB.", "The file is larger than 10 MB.") }
        let tep = SKTep(id: UUID().uuidString, tenTep: tenTep.skCat(200) ?? "report.jpg", loaiNoiDung: laPdf ? "application/pdf" : mime,
                        kichThuoc: du.count, ngayTao: SKNgay.viet(Date()))
        let kq: Result<SKTep, SKLoi> = sua {
            guard let i = dl.lanKhams.firstIndex(where: { $0.id == lanKhamId }) else { return khongThay() }
            do {
                try du.write(to: duong(tep.id), options: [.atomic, .completeFileProtection])
            } catch {
                return loi("Chưa lưu được ảnh — kiểm tra bộ nhớ trống của máy.", "Could not save the photo — check the free storage on this iPhone.")
            }
            if !laPdf, let anh = UIImage(data: du), let nho = SKAnh.nen(anh, canhDai: 360, chatLuong: 0.7) {
                try? nho.write(to: duong(tep.id, nho: true), options: [.atomic, .completeFileProtection])
            }
            dl.lanKhams[i].teps = (dl.lanKhams[i].teps ?? []) + [tep]
            dl.lanKhams[i].suaLuc = Self.luc()
            return .success(tep)
        }
        if case .failure = kq { xoaTrenDia(tep) }
        return kq
    }

    /// Tệp gốc hoặc ảnh nhỏ (không có ảnh nhỏ thì trả tệp gốc).
    func taiTep(_ id: String, nho: Bool) -> Data? {
        if nho, let d = try? Data(contentsOf: duong(id, nho: true)) { return d }
        return try? Data(contentsOf: duong(id))
    }

    func xoaTep(_ id: String) -> Result<Bool, SKLoi> {
        var xoa: SKTep?
        let kq: Result<Bool, SKLoi> = sua {
            guard let i = dl.lanKhams.firstIndex(where: { $0.teps?.contains { $0.id == id } == true }) else { return khongThay() }
            xoa = dl.lanKhams[i].teps?.first { $0.id == id }
            dl.lanKhams[i].teps?.removeAll { $0.id == id }
            dl.lanKhams[i].suaLuc = Self.luc()
            return .success(true)
        }
        if case .success = kq, let xoa { xoaTrenDia(xoa) }
        return kq
    }

    /// Đọc chữ trong ảnh phiếu ngay trên máy → bản nháp (chưa lưu).
    func docPhieu(anh: [Data], thanhVienId: String) async -> Result<SKPhieuDoc, SKLoi> {
        await SKDocPhieu.doc(anh, gioiTinh: thanhVien(thanhVienId)?.gioiTinh)
    }

    // MARK: Xu hướng + tóm tắt

    func xuHuong(_ tvId: String) -> Result<[SKXuHuong], SKLoi> {
        if let e = nap() { return .failure(e) }
        return .success(Self.tinhXuHuong(napLanKham(tvId)))
    }

    static func tinhXuHuong(_ lans: [SKLanPT]) -> [SKXuHuong] {
        var thuTuMa: [String] = []
        var theoMa: [String: [(l: SKLanPT, k: SKPhanTich)]] = [:]
        for l in lans {
            for k in l.ketQuas where k.giaTriChuan != nil {
                if theoMa[k.ma] == nil { thuTuMa.append(k.ma) }
                theoMa[k.ma, default: []].append((l, k))
            }
        }
        var ds: [SKXuHuong] = []
        for ma in thuTuMa {
            guard var chuoi = theoMa[ma], let cuoi = chuoi.last?.k else { continue }
            if cuoi.dn == nil {
                // Chỉ số tự thêm: chỉ so các lần CÙNG đơn vị với lần mới nhất.
                let dv = SKDanhMuc.chuanHoaDonVi(cuoi.goc.donVi)
                chuoi = chuoi.filter { SKDanhMuc.chuanHoaDonVi($0.k.goc.donVi) == dv }
            }
            // Vẽ theo đơn vị của lần mới nhất — đúng con số người dùng thấy trên phiếu.
            let h = (cuoi.heSo ?? 0) > 0 ? (cuoi.heSo ?? 1) : 1
            let diem = chuoi.map { x in
                SKDiem(lanKhamId: x.l.lan.id ?? "", ngay: x.l.lan.ngayKham, giaTri: (((x.k.giaTriChuan ?? 0) / h) * 10_000).rounded() / 10_000,
                       mucDo: x.k.mucDo, ngayBenh: x.l.ngayBenh)
            }
            ds.append(SKXuHuong(maChiSo: ma, tenChiSo: cuoi.tenHien, tenNgan: cuoi.tenNgan, nhom: (cuoi.dn?.nhom ?? .khac).ten,
                                donVi: cuoi.goc.donVi?.skNil ?? (h == 1 ? cuoi.dn?.donVi : nil), thamChieuThap: cuoi.thap, thamChieuCao: cuoi.cao,
                                xuHuong: SKDanhGia.xuHuong(chuoi.map(\.k)), mucDoMoiNhat: cuoi.mucDo, quanTrong: cuoi.dn?.quanTrong == true, diem: diem))
        }
        func hang(_ x: SKXuHuong) -> (Int, Int, Int, Int) {
            (x.quanTrong && x.diem.count > 1 ? 0 : 1, x.mucDoMoiNhat >= 2 ? 0 : 1, x.quanTrong ? 0 : 1, SKDanhMuc.theoMa(x.maChiSo)?.thuTu ?? 9999)
        }
        return ds.sorted { a, b in
            let (x, y) = (hang(a), hang(b))
            return x == y ? a.tenChiSo < b.tenChiSo : x < y
        }
    }

    func tomTat(_ tvId: String) -> Result<SKTomTat, SKLoi> {
        if let e = nap() { return .failure(e) }
        let tu = SKNgay.viet(Date().addingTimeInterval(-3 * 86_400))
        return .success(SKDanhGia.tomTat(napLanKham(tvId), dl.nhatKys.filter { $0.thanhVienId == tvId && $0.thoiGian >= tu }, Date()))
    }

    // MARK: Tủ thuốc

    private func sangHien(_ t: SKThuoc) -> SKThuoc {
        var v = t
        v.dangDung = SKThuocTuongTac.dangDung(t, Date())
        v.nhomThuoc = SKThuocTuongTac.nhomCua(SKThuocTuongTac.hoatChatCua(t)).map(\.ten)
        return v
    }

    func tuThuoc(_ tvId: String) -> Result<SKTuThuoc, SKLoi> {
        if let e = nap() { return .failure(e) }
        let homNay = Date()
        let ds = dl.thuocs.filter { $0.thanhVienId == tvId }
            .sorted { $0.ngayBatDau == $1.ngayBatDau ? $0.tenThuoc < $1.tenThuoc : $0.ngayBatDau > $1.ngayBatDau }
        var canhBao: [SKCanhBaoThuoc] = []
        if PhamVi.nhanXet {
            let lans = napLanKham(tvId)
            let plt = lans.filter { SKNgay.soNgay(tu: $0.ngay, den: homNay) <= 14 }
                .flatMap { l in l.ketQuas.filter { $0.ma == "PLT" }.compactMap(\.giaTriChuan) }.last
            canhBao = SKThuocTuongTac.kiemTra(ds, diUng: thanhVien(tvId)?.diUng, nghiSotXuatHuyet: SKDanhGia.nghiSotXuatHuyet(lans, homNay),
                                              tieuCauThap: plt.map { $0 < 100 } ?? false, homNay: homNay)
        }
        let hien = ds.map { sangHien($0) }
        return .success(SKTuThuoc(thuocs: hien.filter { $0.dangDung == true } + hien.filter { $0.dangDung != true }, canhBao: canhBao))
    }

    /// "7:00", "7h", "19h30", "21.15" → "07:00"…; sai → nil.
    static func chuanGio(_ s: String) -> String? {
        let t = s.trimmingCharacters(in: .whitespaces).lowercased()
        guard let m = SKRx.tim(#"^(\d{1,2})(?:[:h.](\d{0,2}))?$"#, trong: t).first, let gio = Int(m[1]), gio < 24 else { return nil }
        let phut = m[2].isEmpty ? 0 : (Int(m[2]) ?? 60)
        return phut < 60 ? String(format: "%02d:%02d", gio, phut) : nil
    }

    func luuThuoc(_ vao: SKThuoc) -> Result<SKThuoc, SKLoi> {
        sua {
            guard thanhVien(vao.thanhVienId) != nil else { return khongThay() }
            guard let ten = vao.tenThuoc.skCat(150) else { return loi("Nhập tên thuốc.", "Enter the medicine name.") }
            var gio: Set<String> = []
            for g in vao.gioUong {
                guard let c = Self.chuanGio(g) else { return loi("Giờ uống \"\(g)\" không hợp lệ (vd 07:00).", "\"\(g)\" is not a valid time (e.g. 07:00).") }
                gio.insert(c)
            }
            if gio.count > 8 { return loi("Tối đa 8 giờ uống một ngày.", "Up to 8 times a day.") }
            if vao.nhacUong && gio.isEmpty { return loi("Bật nhắc uống thì cần ít nhất một giờ uống.", "Add at least one time to get reminders.") }
            if let kt = SKNgay.doc(vao.ngayKetThuc), let bd = SKNgay.doc(vao.ngayBatDau), SKNgay.soNgay(tu: bd, den: kt) < 0 {
                return loi("Ngày kết thúc phải từ ngày bắt đầu trở đi.", "The end date cannot be before the start date.")
            }
            if let lk = vao.lanKhamId, !dl.lanKhams.contains(where: { $0.id == lk && $0.thanhVienId == vao.thanhVienId }) {
                return loi("Lần khám không thuộc người này.", "That visit belongs to another person.")
            }
            var t = vao
            if let id = vao.id {
                guard let cu = dl.thuocs.first(where: { $0.id == id }), cu.thanhVienId == vao.thanhVienId else { return khongThay() }
            } else {
                t.id = UUID().uuidString
            }
            t.tenThuoc = ten
            t.gioUong = gio.sorted()
            t.hoatChat = vao.hoatChat?.skCat(300) ?? SKThuocTuongTac.doanHoatChat(ten).joined(separator: ", ").skCat(300)
            t.hamLuong = vao.hamLuong?.skCat(60)
            t.lieuDung = vao.lieuDung?.skCat(200)
            t.ghiChu = vao.ghiChu?.skCat(2000)
            t.dangDung = nil
            t.nhomThuoc = nil
            t.suaLuc = Self.luc()
            dat(t, vao: \.thuocs)
            return .success(sangHien(t))
        }
    }

    func xoaThuoc(_ id: String) -> Result<Bool, SKLoi> { sua { bo(id, khoi: \.thuocs) ? .success(true) : khongThay() } }

    func goiYHoatChat(_ ten: String) -> [SKHoatChatGoiY] {
        SKThuocTuongTac.doanHoatChat(ten).map { SKHoatChatGoiY(hoatChat: $0, nhomThuoc: SKThuocTuongTac.nhomCua([$0]).map(\.ten)) }
    }

    // MARK: Nhật ký

    private func sangHien(_ n: SKNhatKy) -> SKNhatKy {
        var v = n
        let kq = SKDanhGia.danhGiaNhatKy(n, thanhVien(n.thanhVienId)?.tuoi)
        v.mucDo = kq.mucDo
        v.canhBao = kq.canhBao
        return v
    }

    func nhatKy(_ tvId: String, soNgay: Int) -> Result<[SKNhatKy], SKLoi> {
        if let e = nap() { return .failure(e) }
        let tu = SKNgay.vietNgay(SKNgay.cong(Date(), 1 - soNgay))
        return .success(dl.nhatKys.filter { $0.thanhVienId == tvId && $0.thoiGian >= tu }.sorted { $0.thoiGian > $1.thoiGian }.prefix(500)
            .map { sangHien($0) })
    }

    static func kiemTraNhatKy(_ d: SKNhatKy) -> String? {
        func ngoai<N: Comparable>(_ v: N?, _ thap: N, _ cao: N) -> Bool { v.map { $0 < thap || $0 > cao } ?? false }
        if ngoai(d.nhietDo, 30, 45) { return T("Nhiệt độ phải trong khoảng 30–45 °C.", "Temperature must be 30–45 °C (86–113 °F).") }
        if ngoai(d.canNangKg, 0.2, 500) { return T("Cân nặng không hợp lệ.", "The weight is not valid.") }
        if ngoai(d.nhipTim, 20, 250) { return T("Nhịp tim không hợp lệ.", "The heart rate is not valid.") }
        if ngoai(d.huyetApTamThu, 40, 300) || ngoai(d.huyetApTamTruong, 20, 200) { return T("Huyết áp không hợp lệ.", "The blood pressure is not valid.") }
        if let a = d.huyetApTamThu, let b = d.huyetApTamTruong, b >= a {
            return T("Huyết áp tâm trương phải nhỏ hơn tâm thu.", "Diastolic pressure must be lower than systolic.")
        }
        if ngoai(d.spO2, 50, 100) { return T("SpO2 phải trong khoảng 50–100%.", "SpO2 must be 50–100%.") }
        let coSo = d.nhietDo != nil || d.canNangKg != nil || d.nhipTim != nil || d.huyetApTamThu != nil || d.huyetApTamTruong != nil || d.spO2 != nil
        let coDau = d.phatBan || d.phuTayChan || d.xuatHuyet || d.dauBung || d.nonNhieu || d.luDu || d.khoTho
        let coChu = d.nuocTieu?.skNil != nil || d.trieuChungKhac?.skNil != nil || d.ghiChu?.skNil != nil
        return coSo || coDau || coChu ? nil : T("Nhập ít nhất một thông tin.", "Enter at least one detail.")
    }

    func luuNhatKy(_ vao: SKNhatKy) -> Result<SKNhatKy, SKLoi> {
        sua {
            guard thanhVien(vao.thanhVienId) != nil else { return khongThay() }
            if let e = Self.kiemTraNhatKy(vao) { return .failure(SKLoi(thongBao: e)) }
            let luc = SKNgay.doc(vao.thoiGian) ?? Date()
            if luc > Date().addingTimeInterval(600) { return loi("Thời gian không được ở tương lai.", "The time cannot be in the future.") }
            var n = vao
            if let id = vao.id {
                guard let cu = dl.nhatKys.first(where: { $0.id == id }), cu.thanhVienId == vao.thanhVienId else { return khongThay() }
            } else {
                n.id = UUID().uuidString
            }
            n.thoiGian = SKNgay.viet(luc)
            n.nhietDo = vao.nhietDo.map { ($0 * 100).rounded() / 100 }
            n.canNangKg = vao.canNangKg.map { ($0 * 100).rounded() / 100 }
            n.nuocTieu = ["it", "binh-thuong", "nhieu"].contains(vao.nuocTieu) ? vao.nuocTieu : nil
            n.trieuChungKhac = vao.trieuChungKhac?.skCat(500)
            n.ghiChu = vao.ghiChu?.skCat(2000)
            n.mucDo = nil
            n.canhBao = nil
            n.suaLuc = Self.luc()
            dat(n, vao: \.nhatKys)
            return .success(sangHien(n))
        }
    }

    func xoaNhatKy(_ id: String) -> Result<Bool, SKLoi> { sua { bo(id, khoi: \.nhatKys) ? .success(true) : khongThay() } }

    // MARK: Tiêm chủng

    func tiemChung(_ tvId: String) -> Result<[SKMuiTiem], SKLoi> {
        if let e = nap() { return .failure(e) }
        return .success(dl.muiTiems.filter { $0.thanhVienId == tvId }.sorted { $0.ngayTiem > $1.ngayTiem })
    }

    func luuMuiTiem(_ vao: SKMuiTiem) -> Result<SKMuiTiem, SKLoi> {
        sua {
            guard thanhVien(vao.thanhVienId) != nil else { return khongThay() }
            guard let ten = vao.tenVacXin.skCat(150) else { return loi("Nhập tên vắc xin.", "Enter the vaccine name.") }
            guard let ngay = SKNgay.doc(vao.ngayTiem) else { return loi("Chọn ngày tiêm.", "Choose the date.") }
            if let m = vao.muiThu, !(1...20).contains(m) { return loi("Mũi thứ phải từ 1 đến 20.", "The dose number must be 1 to 20.") }
            if let hen = SKNgay.doc(vao.ngayHenMuiSau), SKNgay.soNgay(tu: ngay, den: hen) <= 0 {
                return loi("Ngày hẹn mũi sau phải sau ngày tiêm.", "The next dose must be after this one.")
            }
            if vao.nhacHen && vao.ngayHenMuiSau == nil { return loi("Bật nhắc hẹn thì cần ngày hẹn mũi sau.", "Set the next dose date to get a reminder.") }
            var m = vao
            if let id = vao.id {
                guard let cu = dl.muiTiems.first(where: { $0.id == id }), cu.thanhVienId == vao.thanhVienId else { return khongThay() }
            } else {
                m.id = UUID().uuidString
            }
            m.tenVacXin = ten
            m.phongBenh = vao.phongBenh?.skCat(150)
            m.soLo = vao.soLo?.skCat(60)
            m.hangSanXuat = vao.hangSanXuat?.skCat(100)
            m.noiTiem = vao.noiTiem?.skCat(200)
            m.ghiChu = vao.ghiChu?.skCat(2000)
            m.suaLuc = Self.luc()
            dat(m, vao: \.muiTiems)
            return .success(m)
        }
    }

    func xoaMuiTiem(_ id: String) -> Result<Bool, SKLoi> { sua { bo(id, khoi: \.muiTiems) ? .success(true) : khongThay() } }

    // MARK: Nhắc hẹn

    func nhacHen() -> Result<[SKNhacHen], SKLoi> {
        if let e = nap() { return .failure(e) }
        let homNay = SKNgay.vietNgay(Date())
        var hen: [SKNhacHen] = []
        var thuoc: [SKNhacHen] = []
        for tv in dl.thanhViens {
            guard let tvId = tv.id else { continue }
            let ten = tv.tenHienThi

            // Tái khám: bỏ hẹn đã đi khám lại (có lần khám sau lần hẹn và không muộn hơn ngày hẹn).
            let lans = dl.lanKhams.filter { $0.thanhVienId == tvId }
            for l in lans {
                guard let id = l.id, let tk = l.ngayTaiKham, tk >= homNay else { continue }
                if lans.contains(where: { $0.id != id && $0.ngayKham.prefix(10) > l.ngayKham.prefix(10) && $0.ngayKham.prefix(10) <= tk.prefix(10) }) { continue }
                hen.append(SKNhacHen(loai: "tai-kham", id: id, thanhVienId: tvId, tenThanhVien: ten, thoiGian: tk,
                                     tieuDe: T("Tái khám — \(ten)", "Follow-up — \(ten)"), noiDung: noi([l.coSoYTe, l.chanDoan])))
            }

            // Hẹn tiêm: bỏ hẹn đã có mũi sau cùng vắc xin.
            let muis = dl.muiTiems.filter { $0.thanhVienId == tvId }
            for m in muis where m.nhacHen {
                guard let id = m.id, let ngay = m.ngayHenMuiSau, ngay >= homNay else { continue }
                let vx = SKDanhMuc.chuanHoaTen(m.tenVacXin)
                if muis.contains(where: { $0.id != id && $0.ngayTiem > m.ngayTiem && SKDanhMuc.chuanHoaTen($0.tenVacXin) == vx }) { continue }
                let mui = m.muiThu.map { T(" mũi \($0 + 1)", " dose \($0 + 1)") } ?? ""
                hen.append(SKNhacHen(loai: "tiem", id: id, thanhVienId: tvId, tenThanhVien: ten, thoiGian: ngay,
                                     tieuDe: T("Hẹn tiêm \(m.tenVacXin)\(mui) — \(ten)", "\(m.tenVacXin)\(mui) — \(ten)"), noiDung: m.phongBenh))
            }

            // Thuốc đang/sắp dùng có bật nhắc; thoiGian = ngày bắt đầu.
            for t in dl.thuocs where t.thanhVienId == tvId && t.nhacUong && !t.gioUong.isEmpty {
                guard let id = t.id, t.ngayKetThuc.map({ $0 >= homNay }) ?? true else { continue }
                thuoc.append(SKNhacHen(loai: "thuoc", id: id, thanhVienId: tvId, tenThanhVien: ten, thoiGian: t.ngayBatDau,
                                       tieuDe: T("\(ten): uống \(t.tenThuoc)", "\(ten): take \(t.tenThuoc)"), noiDung: noi([t.hamLuong, t.lieuDung]),
                                       gioUong: t.gioUong, ngayKetThuc: t.ngayKetThuc))
            }
        }
        return .success(hen.sorted { ($0.thoiGian ?? "") < ($1.thoiGian ?? "") } + thuoc.sorted { ($0.thoiGian ?? "") < ($1.thoiGian ?? "") })
    }

    private func noi(_ ds: [String?]) -> String? { ds.compactMap { $0?.skNil }.joined(separator: " · ").skNil }

    // MARK: Sao lưu, khôi phục, xoá sạch

    /// Dữ liệu + mọi ảnh phiếu để đóng gói sao lưu.
    func layGoi() -> Result<SKGoiSaoLuu, SKLoi> {
        if let e = nap() { return .failure(e) }
        var teps: [String: Data] = [:]
        for t in dl.lanKhams.flatMap({ $0.teps ?? [] }) {
            for (ten, u) in [(t.id, duong(t.id)), (t.id + ".nho", duong(t.id, nho: true))] {
                if let d = try? Data(contentsOf: u) { teps[ten] = d }
            }
        }
        return .success(SKGoiSaoLuu(duLieu: dl, teps: teps))
    }

    /// `gop` = giữ dữ liệu đang có và thêm phần mới; không gộp = thay toàn bộ.
    func nhanGoi(_ goi: SKGoiSaoLuu, gop: Bool) -> Result<Int, SKLoi> {
        let tepCu = Set(dl.lanKhams.flatMap { $0.teps ?? [] })
        let kq: Result<Int, SKLoi> = sua {
            let truoc = Set(dl.lanKhams.compactMap(\.id))
            let moi = gop ? SKSaoLuu.gop(dl, goi.duLieu) : goi.duLieu
            let can = Set(moi.lanKhams.flatMap { $0.teps ?? [] }.map(\.id))
            do {
                for (ten, d) in goi.teps where can.contains(ten.replacingOccurrences(of: ".nho", with: "")) {
                    // Tên tệp lấy từ gói sao lưu: chỉ nhận đúng dạng mã, không cho đường dẫn lạ.
                    guard SKRx.khop(#"^[0-9A-Fa-f-]{36}(\.nho)?$"#, ten) else { continue }
                    try d.write(to: thuMucTep.appendingPathComponent(ten), options: [.atomic, .completeFileProtection])
                }
            } catch {
                return loi("Chưa đủ bộ nhớ để khôi phục ảnh.", "Not enough storage to restore the photos.")
            }
            dl = moi
            return .success(moi.lanKhams.compactMap(\.id).filter { !truoc.contains($0) }.count)
        }
        if case .success = kq {
            let con = Set(dl.lanKhams.flatMap { $0.teps ?? [] })
            tepCu.subtracting(con).forEach { xoaTrenDia($0) }
        }
        return kq
    }

    func xoaTatCa() -> Result<Bool, SKLoi> {
        do {
            if FileManager.default.fileExists(atPath: goc.path) { try FileManager.default.removeItem(at: goc) }
        } catch {
            return loi("Chưa xoá được — thử lại.", "Could not erase — try again.")
        }
        dl = SKDuLieu()
        daNap = false
        if let e = nap() { return .failure(e) }
        return .success(true)
    }
}
