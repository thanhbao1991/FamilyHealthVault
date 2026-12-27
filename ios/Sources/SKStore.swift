import SwiftUI
import UIKit

/// Tệp sao lưu người khác gửi, mở bằng app này.
struct SKTepNhan: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

/// Trạng thái chung của app: danh sách thành viên, người đang xem và mọi dữ liệu của người đó.
@MainActor
final class SKStore: ObservableObject {
    let api: SKKho

    @Published var thanhViens: [SKThanhVien] = []
    @Published var chonId: String? {
        didSet { UserDefaults.standard.set(chonId, forKey: "fhv.chon") }
    }
    @Published var tomTat: SKTomTat?
    @Published var lanKhams: [SKLanKhamTomTat] = []
    @Published var xuHuong: [SKXuHuong] = []
    @Published var tuThuoc: SKTuThuoc?
    @Published var nhatKy: [SKNhatKy] = []
    @Published var tiemChung: [SKMuiTiem] = []
    @Published var nhacHen: [SKNhacHen] = []
    @Published var chiSo: [SKChiSo] = []
    @Published var daTaiLanDau = false
    @Published var loi: String?
    @Published var tepNhan: SKTepNhan?

    private let anhCache = NSCache<NSString, NSData>()

    init(kho: SKKho = SKKho()) {
        api = kho
        chonId = UserDefaults.standard.string(forKey: "fhv.chon")
        anhCache.totalCostLimit = 40 * 1024 * 1024
    }

    var dangChon: SKThanhVien? { thanhViens.first { $0.id == chonId } }

    func mau(_ tv: SKThanhVien) -> Color { SK.mauNguoi(thanhViens.firstIndex { $0.id == tv.id } ?? 0) }

    // MARK: Tải

    func taiDau() async {
        await taiThanhVien()
        chiSo = await api.chiSo()
        await taiNguoiDangChon()
        daTaiLanDau = true
        await taiNhacHen()
    }

    func chon(_ id: String?) async {
        guard id != chonId else { return }
        chonId = id
        await taiNguoiDangChon()
    }

    func taiNguoiDangChon() async {
        guard let id = chonId, dangChon != nil else {
            tomTat = nil
            lanKhams = []
            xuHuong = []
            tuThuoc = nil
            nhatKy = []
            tiemChung = []
            return
        }
        let ra = await api.tomTat(id)
        let rb = await api.lanKhams(id)
        let rc = await api.xuHuong(id)
        let rd = await api.tuThuoc(id)
        let re = await api.nhatKy(id, soNgay: 365)
        let rf = await api.tiemChung(id)
        guard id == chonId else { return }   // đã đổi người trong lúc tải
        var loiMoi: String?
        switch ra { case .success(let v): tomTat = v; case .failure(let x): loiMoi = x.thongBao }
        switch rb { case .success(let v): lanKhams = v; case .failure(let x): loiMoi = x.thongBao }
        switch rc { case .success(let v): xuHuong = v; case .failure(let x): loiMoi = x.thongBao }
        switch rd { case .success(let v): tuThuoc = v; case .failure(let x): loiMoi = x.thongBao }
        switch re { case .success(let v): nhatKy = v; case .failure(let x): loiMoi = x.thongBao }
        switch rf { case .success(let v): tiemChung = v; case .failure(let x): loiMoi = x.thongBao }
        loi = loiMoi
    }

    func taiThanhVien() async {
        switch await api.thanhViens() {
        case .success(let ds):
            thanhViens = ds
            if dangChon == nil { chonId = ds.first?.id }
            loi = nil
        case .failure(let e):
            loi = e.thongBao
        }
    }

    func taiNhacHen(vuaSua: Bool = false) async {
        if case .success(let ds) = await api.nhacHen() {
            let cu = Set(nhacHen.map(\.id))
            nhacHen = ds
            await SKNhac.dongBo(ds, hoi: vuaSua && ds.contains { !cu.contains($0.id) })
        }
    }

    /// Sau mỗi lần sửa dữ liệu: tính lại người đang xem + nhắc hẹn.
    func sauKhiSua() async {
        await taiThanhVien()
        await taiNguoiDangChon()
        await taiNhacHen(vuaSua: true)
    }

    // MARK: Thành viên

    /// Trả câu lỗi, nil = thành công.
    func luu(_ tv: SKThanhVien) async -> String? {
        switch await api.luuThanhVien(tv) {
        case .success(let moi):
            if tv.id == nil { chonId = moi.id }
            await sauKhiSua()
            return nil
        case .failure(let e):
            return e.thongBao
        }
    }

    func xoa(thanhVien tv: SKThanhVien) async -> String? {
        guard let id = tv.id else { return nil }
        switch await api.xoaThanhVien(id) {
        case .success:
            if chonId == id { chonId = nil }
            await sauKhiSua()
            return nil
        case .failure(let e):
            return e.thongBao
        }
    }

    func xoaTatCa() async -> String? {
        switch await api.xoaTatCa() {
        case .success:
            anhCache.removeAllObjects()
            chonId = nil
            await sauKhiSua()
            return nil
        case .failure(let e):
            return e.thongBao
        }
    }

    // MARK: Ảnh phiếu

    func anh(_ tepId: String, nho: Bool) async -> UIImage? {
        guard let du = await duLieuTep(tepId, nho: nho) else { return nil }
        return UIImage(data: du)
    }

    func duLieuTep(_ tepId: String, nho: Bool) async -> Data? {
        let khoa = "\(tepId)-\(nho ? 1 : 0)" as NSString
        if let d = anhCache.object(forKey: khoa) { return d as Data }
        guard let d = await api.taiTep(tepId, nho: nho) else { return nil }
        anhCache.setObject(d as NSData, forKey: khoa, cost: d.count)
        return d
    }
}
