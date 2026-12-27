import SwiftUI
import PhotosUI
import UIKit
import VisionKit

/// Luồng "Thêm lần khám": chọn nguồn (máy quét tài liệu / ảnh có sẵn / nhập tay) → máy đọc chữ → mở form duyệt.
/// Dùng chung cho tab Tổng quan và Hồ sơ qua modifier .skLuongQuet(_:).
@MainActor
final class SKLuongQuet: ObservableObject {
    @Published var hoiNguon = false
    @Published var moMayQuet = false
    @Published var moChupAnh = false
    @Published var moThuVien = false
    @Published var chonAnh: [PhotosPickerItem] = []
    @Published var dangDoc = false
    @Published var loi: String?
    @Published var nhap: SKNhapLanKham?
    var anhChoNhapTay: [Data] = []

    func batDau() { hoiNguon = true }

    func moCamera() {
        if VNDocumentCameraViewController.isSupported {
            moMayQuet = true
        } else if UIImagePickerController.isSourceTypeAvailable(.camera) {
            moChupAnh = true
        } else {
            loi = T("Máy này không mở được camera — chọn ảnh có sẵn.", "The camera is not available — choose a photo instead.")
        }
    }

    func nhapTay(_ store: SKStore, anh: [Data] = []) {
        guard let tvId = store.dangChon?.id else {
            loi = T("Thêm thành viên trước đã.", "Add a person first.")
            return
        }
        var n = SKNhapLanKham(thanhVienId: tvId)
        n.anh = anh
        nhap = n
    }

    func doc(_ anh: [UIImage], store: SKStore) async {
        dangDoc = true
        let du = anh.prefix(SKDocPhieu.trangToiDa).compactMap { SKAnh.nen($0) }
        await docDuLieu(du, store: store)
    }

    func docTuThuVien(_ ds: [PhotosPickerItem], store: SKStore) async {
        chonAnh = []
        dangDoc = true
        var du: [Data] = []
        for item in ds.prefix(SKDocPhieu.trangToiDa) {
            if let d = try? await item.loadTransferable(type: Data.self), let anh = UIImage(data: d), let nen = SKAnh.nen(anh) {
                du.append(nen)
            }
        }
        await docDuLieu(du, store: store)
    }

    private func docDuLieu(_ du: [Data], store: SKStore) async {
        guard let tv = store.dangChon, let tvId = tv.id else {
            dangDoc = false
            loi = T("Thêm thành viên trước đã.", "Add a person first.")
            return
        }
        guard !du.isEmpty else {
            dangDoc = false
            loi = T("Không lấy được ảnh.", "Could not load the photo.")
            return
        }
        dangDoc = true
        let kq = await store.api.docPhieu(anh: du, thanhVienId: tvId)
        dangDoc = false
        switch kq {
        case .success(let p):
            nhap = SKNhapLanKham.tuPhieu(p, thanhVienId: tvId, anh: du)
        case .failure(let e):
            anhChoNhapTay = du
            loi = e.thongBao
        }
    }
}

extension View {
    func skLuongQuet(_ luong: SKLuongQuet) -> some View {
        modifier(SKLuongQuetModifier(luong: luong))
    }
}

private struct SKLuongQuetModifier: ViewModifier {
    @ObservedObject var luong: SKLuongQuet
    @EnvironmentObject var store: SKStore

    private var dangLoi: Binding<Bool> {
        Binding(get: { luong.loi != nil }, set: { if !$0 { luong.loi = nil } })
    }

    func body(content: Content) -> some View {
        content
            .confirmationDialog(T("Thêm lần khám", "Add a visit"), isPresented: $luong.hoiNguon, titleVisibility: .visible) {
                Button(T("Chụp phiếu (máy quét tài liệu)", "Scan a report")) { luong.moCamera() }
                Button(T("Chọn ảnh có sẵn", "Choose photos")) { luong.moThuVien = true }
                Button(T("Nhập tay", "Enter by hand")) { luong.nhapTay(store) }
                Button(T("Huỷ", "Cancel"), role: .cancel) {}
            } message: {
                Text(T("iPhone đọc chữ trên phiếu ngay trong máy, bạn so lại từng dòng trước khi lưu.", "Your iPhone reads the report on the device. Check every line before saving."))
            }
            .fullScreenCover(isPresented: $luong.moMayQuet) {
                SKMayQuetTaiLieu(xong: { anh in
                    luong.moMayQuet = false
                    Task { await luong.doc(anh, store: store) }
                }, huy: {
                    luong.moMayQuet = false
                })
                .ignoresSafeArea()
            }
            .fullScreenCover(isPresented: $luong.moChupAnh) {
                SKChupAnh(xong: { anh in
                    luong.moChupAnh = false
                    if let anh { Task { await luong.doc([anh], store: store) } }
                })
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: $luong.moThuVien, selection: $luong.chonAnh, maxSelectionCount: SKDocPhieu.trangToiDa, matching: .images)
            .onChange(of: luong.chonAnh) { ds in
                guard !ds.isEmpty else { return }
                Task { await luong.docTuThuVien(ds, store: store) }
            }
            .overlay {
                if luong.dangDoc { SKDangDoc() }
            }
            .alert(T("Chưa đọc được phiếu", "Could not read the report"), isPresented: dangLoi) {
                if !luong.anhChoNhapTay.isEmpty {
                    Button(T("Nhập tay, giữ ảnh", "Enter by hand, keep photos")) {
                        let anh = luong.anhChoNhapTay
                        luong.anhChoNhapTay = []
                        luong.nhapTay(store, anh: anh)
                    }
                }
                Button(T("Đóng", "Close"), role: .cancel) { luong.anhChoNhapTay = [] }
            } message: {
                Text(luong.loi ?? "")
            }
            .sheet(item: $luong.nhap) { nhap in
                SKLanKhamForm(nhap: nhap)
                    .environmentObject(store)
            }
    }
}

/// Lớp phủ khi máy đang đọc phiếu.
struct SKDangDoc: View {
    var chu = T("Đang đọc phiếu…", "Reading the report…")

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView().scaleEffect(1.3).tint(SK.chinh)
                Text(chu).font(SK.font(.headline, .semibold)).foregroundStyle(SK.chu)
                Text(T("Đọc ngay trên máy, không gửi ảnh đi đâu", "Read on this iPhone. Photos are never uploaded.")).font(SK.font(.footnote)).foregroundStyle(SK.chuPhu)
            }
            .padding(28)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white))
        }
    }
}

/// Nén ảnh trước khi lưu: vẽ lại (đúng chiều xoay), thu nhỏ vừa đủ rõ chữ phiếu.
enum SKAnh {
    static func nen(_ anh: UIImage, canhDai: CGFloat = 2600, chatLuong: CGFloat = 0.75) -> Data? {
        let w = anh.size.width * anh.scale
        let h = anh.size.height * anh.scale
        guard w > 0, h > 0 else { return nil }
        let tiLe = min(1, canhDai / max(w, h))
        let co = CGSize(width: floor(w * tiLe), height: floor(h * tiLe))
        let dinhDang = UIGraphicsImageRendererFormat.default()
        dinhDang.scale = 1
        dinhDang.opaque = true
        let moi = UIGraphicsImageRenderer(size: co, format: dinhDang).image { _ in
            anh.draw(in: CGRect(origin: .zero, size: co))
        }
        return moi.jpegData(compressionQuality: chatLuong)
    }
}

/// Máy quét tài liệu của iOS (tự cắt mép, làm phẳng trang).
struct SKMayQuetTaiLieu: UIViewControllerRepresentable {
    let xong: ([UIImage]) -> Void
    let huy: () -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(xong: xong, huy: huy) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let xong: ([UIImage]) -> Void
        let huy: () -> Void

        init(xong: @escaping ([UIImage]) -> Void, huy: @escaping () -> Void) {
            self.xong = xong
            self.huy = huy
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            var ds: [UIImage] = []
            for i in 0..<min(scan.pageCount, SKDocPhieu.trangToiDa) {
                ds.append(scan.imageOfPage(at: i))
            }
            xong(ds)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            huy()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            huy()
        }
    }
}

/// Dự phòng khi máy không có máy quét tài liệu: chụp 1 ảnh thường.
struct SKChupAnh: UIViewControllerRepresentable {
    let xong: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .camera
        p.delegate = context.coordinator
        return p
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(xong: xong) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let xong: (UIImage?) -> Void

        init(xong: @escaping (UIImage?) -> Void) { self.xong = xong }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            xong(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            xong(nil)
        }
    }
}
