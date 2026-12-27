import CommonCrypto
import CryptoKit
import Foundation

struct SKGoiSaoLuu {
    var duLieu: SKDuLieu
    var teps: [String: Data]
}

/// Tệp sao lưu .fhfolder: khoá bằng mật khẩu người dùng đặt (PBKDF2-SHA256 → AES-256-GCM, đều của iOS). Quên mật khẩu là
/// không ai mở được, kể cả người làm app.
enum SKSaoLuu {
    static let duoi = "fhfolder"
    private static let dau = Data("FHF1".utf8)
    private static let soVong: UInt32 = 210_000

    // MARK: Khoá

    private static func khoa(_ matKhau: String, _ muoi: Data, _ vong: UInt32) -> SymmetricKey? {
        let mk = Array(matKhau.precomposedStringWithCanonicalMapping.utf8)
        var ra = [UInt8](repeating: 0, count: 32)
        let ma = muoi.withUnsafeBytes { m in
            mk.withUnsafeBufferPointer { p in
                p.baseAddress!.withMemoryRebound(to: CChar.self, capacity: mk.count) { c in
                    CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), c, mk.count, m.bindMemory(to: UInt8.self).baseAddress, muoi.count,
                                         CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), vong, &ra, 32)
                }
            }
        }
        return ma == kCCSuccess ? SymmetricKey(data: Data(ra)) : nil
    }

    static func dongGoi(_ goi: SKGoiSaoLuu, matKhau: String) throws -> Data {
        guard !matKhau.isEmpty else { throw SKLoi(thongBao: T("Đặt mật khẩu cho tệp sao lưu.", "Set a password for the backup file.")) }
        var ruot = Data()
        func them(_ d: Data) {
            ruot.append(so(UInt32(d.count)))
            ruot.append(d)
        }
        them(try JSONEncoder().encode(goi.duLieu))
        ruot.append(so(UInt32(goi.teps.count)))
        for (ten, d) in goi.teps {
            them(Data(ten.utf8))
            them(d)
        }
        let muoi = Data((0..<16).map { _ in UInt8.random(in: 0...255) })
        guard let k = khoa(matKhau, muoi, soVong), let kin = try AES.GCM.seal(ruot, using: k).combined else {
            throw SKLoi(thongBao: T("Chưa tạo được tệp sao lưu.", "Could not create the backup file."))
        }
        return dau + muoi + so(soVong) + kin
    }

    static func moGoi(_ du: Data, matKhau: String) throws -> SKGoiSaoLuu {
        let hong = SKLoi(thongBao: T("Tệp này không phải bản sao lưu của app hoặc đã hỏng.", "This is not a backup from this app, or it is damaged."))
        let du = Data(du)
        guard du.count > 24 + 28, du.prefix(4) == dau else { throw hong }
        let vong = docSo(du, 20)
        guard (10_000...2_000_000).contains(vong), !matKhau.isEmpty, let k = khoa(matKhau, du.subdata(in: 4..<20), vong) else { throw hong }
        guard let hop = try? AES.GCM.SealedBox(combined: du.subdata(in: 24..<du.count)), let ruot = try? AES.GCM.open(hop, using: k) else {
            throw SKLoi(thongBao: T("Sai mật khẩu, hoặc tệp đã hỏng.", "Wrong password, or the file is damaged."))
        }
        var i = 0
        func lay() throws -> Data {
            guard i + 4 <= ruot.count else { throw hong }
            let n = Int(docSo(ruot, i))
            guard i + 4 + n <= ruot.count else { throw hong }
            defer { i += 4 + n }
            return ruot.subdata(in: (i + 4)..<(i + 4 + n))
        }
        guard let dl = try? JSONDecoder().decode(SKDuLieu.self, from: lay()), i + 4 <= ruot.count else { throw hong }
        let soTep = docSo(ruot, i)
        i += 4
        var teps: [String: Data] = [:]
        for _ in 0..<soTep {
            let ten = String(decoding: try lay(), as: UTF8.self)
            teps[ten] = try lay()
        }
        return SKGoiSaoLuu(duLieu: dl, teps: teps)
    }

    private static func so(_ v: UInt32) -> Data { Data([UInt8(v >> 24), UInt8(v >> 16 & 255), UInt8(v >> 8 & 255), UInt8(v & 255)]) }

    private static func docSo(_ d: Data, _ i: Int) -> UInt32 {
        d.subdata(in: i..<(i + 4)).reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
    }

    // MARK: Gộp hai bản (vợ chồng gửi cho nhau)

    /// Bản ghi trùng mã: lấy bản sửa sau. Thứ đã xoá ở một bên thì vẫn xoá. Hai bên tự thêm cùng một người (cùng tên, năm sinh
    /// không trái nhau) thì nhập làm một.
    static func gop(_ a: SKDuLieu, _ b: SKDuLieu) -> SKDuLieu {
        var b = b
        for tv in b.thanhViens {
            guard let id = tv.id, !a.thanhViens.contains(where: { $0.id == id }) else { continue }
            let ten = SKDanhMuc.chuanHoaTen(tv.hoTen)
            guard let trung = a.thanhViens.first(where: { x in
                SKDanhMuc.chuanHoaTen(x.hoTen) == ten && (x.namSinh == nil || tv.namSinh == nil || x.namSinh == tv.namSinh)
                    && !b.thanhViens.contains { $0.id == x.id }
            }), let moi = trung.id else { continue }
            for i in b.thanhViens.indices where b.thanhViens[i].id == id { b.thanhViens[i].id = moi }
            for i in b.lanKhams.indices where b.lanKhams[i].thanhVienId == id { b.lanKhams[i].thanhVienId = moi }
            for i in b.thuocs.indices where b.thuocs[i].thanhVienId == id { b.thuocs[i].thanhVienId = moi }
            for i in b.nhatKys.indices where b.nhatKys[i].thanhVienId == id { b.nhatKys[i].thanhVienId = moi }
            for i in b.muiTiems.indices where b.muiTiems[i].thanhVienId == id { b.muiTiems[i].thanhVienId = moi }
        }
        let daXoa = a.daXoa.merging(b.daXoa) { max($0, $1) }
        func tron<X: SKBanGhi>(_ x: [X], _ y: [X]) -> [X] {
            var ra = x
            for v in y {
                if let i = ra.firstIndex(where: { $0.id == v.id }) {
                    if (v.suaLuc ?? 0) > (ra[i].suaLuc ?? 0) { ra[i] = v }
                } else {
                    ra.append(v)
                }
            }
            return ra.filter { v in v.id.map { (daXoa[$0] ?? -1) < (v.suaLuc ?? 0) } ?? false }
        }
        var kq = SKDuLieu()
        kq.daXoa = daXoa
        kq.thanhViens = tron(a.thanhViens, b.thanhViens)
        let con = Set(kq.thanhViens.compactMap(\.id))
        kq.lanKhams = tron(a.lanKhams, b.lanKhams).filter { con.contains($0.thanhVienId) }
        kq.thuocs = tron(a.thuocs, b.thuocs).filter { con.contains($0.thanhVienId) }
        kq.nhatKys = tron(a.nhatKys, b.nhatKys).filter { con.contains($0.thanhVienId) }
        kq.muiTiems = tron(a.muiTiems, b.muiTiems).filter { con.contains($0.thanhVienId) }
        return kq
    }
}
