import LocalAuthentication
import SwiftUI
import UIKit

enum SKTab: Hashable {
    case tongQuan, hoSo, xuHuong, theoDoi, them
}

@main
struct FamilyHealthApp: App {
    init() { SKThuNghiem.chuanBi() }

    var body: some Scene {
        WindowGroup { SKGoc() }
    }
}

/// Đổi ngôn ngữ/đơn vị trong Cài đặt → tăng `lan` để dựng lại toàn bộ màn hình.
@MainActor
final class SKCaiDat: ObservableObject {
    @Published var lan = 0

    func doi(_ viec: () -> Void) {
        viec()
        lan += 1
    }
}

// MARK: - Khoá

/// Khoá bằng Face ID/mật mã máy (tắt được trong Cài đặt) + tấm che khi app rời màn hình. Tấm che là một cửa sổ riêng nằm TRÊN
/// mọi bảng đang mở, nên ảnh chụp nhanh của iOS không lộ kết quả và phiếu đang nhập dở vẫn còn nguyên sau khi mở khoá.
@MainActor
final class SKKhoa: ObservableObject {
    private static let khoaBat = "fhv.khoa"

    static var bat: Bool {
        get { UserDefaults.standard.object(forKey: khoaBat) == nil || UserDefaults.standard.bool(forKey: khoaBat) }
        set { UserDefaults.standard.set(newValue, forKey: khoaBat) }
    }

    @Published var daMoLanDau = false
    @Published private(set) var dangKhoa = SKKhoa.bat
    @Published private(set) var dangMo = false
    @Published private(set) var loi: String?
    private var tamChe: UIWindow?
    private var tuNen = false

    func doiPha(_ pha: ScenePhase) {
        switch pha {
        case .background:
            if Self.bat { dangKhoa = true }
            tuNen = true
            che()
        case .inactive:
            che()
        case .active:
            if !dangKhoa {
                boChe()
            } else if tuNen || !daMoLanDau {
                // Bấm "Để sau" thì không hỏi dồn liên tục — chờ người dùng bấm Mở khoá.
                Task { await moKhoa() }
            }
            tuNen = false
        @unknown default:
            break
        }
    }

    func khoaNgay() {
        dangKhoa = true
        loi = nil
        che()
    }

    func moKhoa() async {
        guard dangKhoa, !dangMo else {
            if !dangKhoa { xong() }
            return
        }
        guard UserDefaults.standard.bool(forKey: "fhv.daChao") else {
            xong()   // lần đầu mở app chưa có gì để giữ kín — cho xem màn chào trước, đừng hỏi Face ID ngay
            return
        }
        let ctx = LAContext()
        ctx.localizedCancelTitle = T("Để sau", "Not now")
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            xong()   // máy chưa đặt mật mã thì không có gì để khoá
            return
        }
        dangMo = true
        let ok = (try? await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: T("Mở hồ sơ sức khoẻ gia đình", "Open your family health folder"))) ?? false
        dangMo = false
        if ok { xong() } else { loi = T("Chưa mở khoá — chạm nút bên dưới để thử lại.", "Still locked — tap the button below to try again.") }
    }

    private func xong() {
        dangKhoa = false
        daMoLanDau = true
        loi = nil
        boChe()
    }

    private func che() {
        guard daMoLanDau, tamChe == nil else { return }   // lần đầu: màn khoá đã nằm ngay trong cửa sổ chính
        let canh = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        guard let canh else { return }
        let w = UIWindow(windowScene: canh)
        w.windowLevel = .alert + 1
        w.rootViewController = UIHostingController(rootView: SKManKhoa(khoa: self))
        w.isHidden = false
        tamChe = w
    }

    private func boChe() {
        tamChe?.isHidden = true
        tamChe = nil
    }
}

/// Màn khoá, cũng là tấm che khi app nằm trong bộ chuyển ứng dụng.
struct SKManKhoa: View {
    @ObservedObject var khoa: SKKhoa

    var body: some View {
        ZStack {
            SK.nenDau.ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer()
                SKBieuTuong(co: 104)
                Text("Family Health Folder")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Spacer()
                if khoa.dangKhoa {
                    if khoa.dangMo {
                        ProgressView().tint(Color.white)
                    } else {
                        if let loi = khoa.loi {
                            Text(loi).font(SK.font(.footnote)).foregroundStyle(Color.white.opacity(0.9))
                                .multilineTextAlignment(.center).padding(.horizontal, 32)
                        }
                        Button {
                            Task { await khoa.moKhoa() }
                        } label: {
                            Label(T("Mở khoá", "Unlock"), systemImage: "lock.open.fill")
                        }
                        .buttonStyle(SKNutChinh(mau: SK.dam))
                        .padding(.horizontal, 40)
                    }
                }
                Spacer().frame(height: 30)
            }
        }
        .preferredColorScheme(.light)
    }
}

struct SKBieuTuong: View {
    let co: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: co * 0.27, style: .continuous)
            .fill(Color.white.opacity(0.18))
            .frame(width: co, height: co)
            .overlay(Image(systemName: "heart.text.square.fill").font(.system(size: co * 0.54, weight: .semibold)).foregroundStyle(Color.white))
    }
}

// MARK: - Gốc

struct SKGoc: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = SKStore()
    @StateObject private var khoa = SKKhoa()
    @StateObject private var caiDat = SKCaiDat()
    @AppStorage("fhv.daChao") private var daChao = false
    @State private var tab: SKTab = SKThuNghiem.tab

    var body: some View {
        Group {
            if !khoa.daMoLanDau {
                SKManKhoa(khoa: khoa)
            } else if !daChao {
                SKManChao(xong: { daChao = true })
            } else {
                noiDung
            }
        }
        .id(caiDat.lan)
        .environment(\.locale, Ngon.locale)
        .environmentObject(store)
        .environmentObject(khoa)
        .environmentObject(caiDat)
        .preferredColorScheme(.light)
        .tint(SK.chinh)
        .task {
            await SKThuNghiem.napMau(store.api)
            await khoa.moKhoa()
        }
        .onChange(of: scenePhase) { khoa.doiPha($0) }
        .onChange(of: caiDat.lan) { _ in Task { await store.taiDau() } }
        .onOpenURL { store.tepNhan = SKTepNhan(url: $0) }
    }

    private var noiDung: some View {
        VStack(spacing: 0) {
            Group {
                switch tab {
                case .tongQuan: SKTongQuanView(chuyenTab: { tab = $0 })
                case .hoSo: SKHoSoView()
                case .xuHuong: SKXuHuongView()
                case .theoDoi: SKTheoDoiView()
                case .them: SKThemView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            SKThanhTab(tab: $tab)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .task {
            if !store.daTaiLanDau { await store.taiDau() }
        }
        .sheet(item: $store.tepNhan) { t in
            NavigationStack { SKKhoiPhucView(tep: t.url) }
                .environmentObject(store)
                .tint(SK.chinh)
        }
    }
}

// MARK: - Màn chào

struct SKManChao: View {
    @EnvironmentObject private var store: SKStore
    @EnvironmentObject private var caiDat: SKCaiDat
    @State private var dangTao = false
    let xong: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: 18, style: .continuous).fill(SK.nenDau).frame(width: 66, height: 66)
                            .overlay(Image(systemName: "heart.text.square.fill").font(.system(size: 36, weight: .semibold)).foregroundStyle(Color.white))
                        Spacer()
                        Menu {
                            ForEach(SKNgonNgu.allCases) { n in
                                Button(n.ten) { caiDat.doi { Ngon.chon = n } }
                            }
                        } label: {
                            Label(Ngon.la.ten, systemImage: "globe").font(SK.font(.subheadline, .semibold))
                        }
                    }
                    Text(T("Hồ sơ sức khoẻ cả nhà, ở một chỗ", "Your family's health records in one place"))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(SK.chu)
                    dong("doc.viewfinder", T("Chụp phiếu xét nghiệm", "Scan lab reports"),
                         T("iPhone tự đọc chữ thành từng chỉ số, bạn so lại với phiếu rồi lưu.", "Your iPhone reads the results. You check them against the paper, then save."))
                    dong("chart.xyaxis.line", T("So với lần trước", "See changes over time"),
                         T("Biểu đồ từng chỉ số, thuốc, tiêm chủng, nhật ký và nhắc lịch.", "Charts for every result, plus medicines, vaccines, a diary and reminders."))
                    dong("iphone.gen3", T("Dữ liệu ở trong máy bạn", "Your data stays on your iPhone"),
                         T("Không tài khoản, không máy chủ, không quảng cáo. Muốn chuyển máy hay chia sẻ thì tạo tệp sao lưu có mật khẩu.",
                           "No account, no server, no ads. To move or share it, make a password-protected backup file."))
                }
                .padding(24)
            }
            VStack(spacing: 10) {
                luuY
                Button(action: xong) { Text(T("Tôi đã hiểu, bắt đầu", "I understand, get started")) }
                    .buttonStyle(SKNutChinh())
                Button {
                    dangTao = true
                    Task {
                        await store.api.taoMau()
                        await store.taiDau()
                        dangTao = false
                        xong()
                    }
                } label: {
                    Text(T("Xem thử với dữ liệu mẫu", "Explore with sample data"))
                }
                .buttonStyle(SKNutPhu())
                .disabled(dangTao)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .background(SK.nen.ignoresSafeArea())
    }

    /// Đứng cố định ngay trên nút "Tôi đã hiểu" để máy nhỏ cũng thấy trọn.
    private var luuY: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "stethoscope").foregroundStyle(SK.sanHo)
            Text(T("App chỉ giúp lưu và so sánh kết quả, không chẩn đoán và không thay bác sĩ. Luôn hỏi bác sĩ trước khi quyết định điều trị. Trường hợp khẩn cấp hãy gọi cấp cứu.",
                   "This app only helps you store and compare results. It does not diagnose and does not replace a doctor. Always ask a doctor before making medical decisions. In an emergency, call your local emergency number."))
                .font(SK.font(.footnote)).foregroundStyle(SK.chu).fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(SK.sanHo.opacity(0.10)))
    }

    private func dong(_ icon: String, _ tieuDe: String, _ moTa: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold)).foregroundStyle(SK.chinh)
                .frame(width: 42, height: 42).background(Circle().fill(SK.nhat))
            VStack(alignment: .leading, spacing: 3) {
                Text(tieuDe).font(SK.font(.headline, .semibold)).foregroundStyle(SK.chu)
                Text(moTa).font(SK.font(.subheadline)).foregroundStyle(SK.chuPhu).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Đầu trang + thanh tab

/// Đầu trang chung của các tab: tiêu đề, menu phụ, dãy chọn thành viên.
struct SKDauTrang: View {
    let tieuDe: String
    var hienNguoi = true
    @EnvironmentObject private var store: SKStore
    @EnvironmentObject private var khoa: SKKhoa
    @State private var themNguoi = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text(tieuDe)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                menuPhu
            }
            if hienNguoi { dayNguoi }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .background(SK.nenDau.clipShape(SKBoGoc(banKinh: 26)).ignoresSafeArea(edges: .top))
        .sheet(isPresented: $themNguoi) {
            SKThanhVienForm(tv: nil).environmentObject(store)
        }
    }

    private var menuPhu: some View {
        Menu {
            Button { themNguoi = true } label: { Label(T("Thêm thành viên", "Add a person"), systemImage: "person.badge.plus") }
            if SKKhoa.bat {
                Button { khoa.khoaNgay() } label: { Label(T("Khoá ngay", "Lock now"), systemImage: "lock.fill") }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 44, height: 32)
                .background(Capsule().fill(Color.black.opacity(0.18)))
        }
        .accessibilityLabel(T("Tuỳ chọn", "Options"))
    }

    private var dayNguoi: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.thanhViens) { tv in
                    SKChipNguoi(tv: tv, mau: store.mau(tv), dangChon: tv.id == store.chonId) {
                        Task { await store.chon(tv.id) }
                    }
                }
                Button {
                    themNguoi = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus").font(.system(size: 12, weight: .bold))
                        Text(store.thanhViens.isEmpty ? T("Thêm người đầu tiên", "Add the first person") : T("Thêm", "Add")).font(SK.font(.subheadline, .semibold))
                    }
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().stroke(Color.white.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                }
            }
        }
    }
}

private struct SKChipNguoi: View {
    let tv: SKThanhVien
    let mau: Color
    let dangChon: Bool
    let chon: () -> Void

    var body: some View {
        Button(action: chon) {
            HStack(spacing: 6) {
                SKAvatar(ten: tv.tenHienThi, mau: mau, co: 26)
                Text(tv.tenHienThi)
                    .font(SK.font(.subheadline, .semibold))
                    .foregroundStyle(dangChon ? SK.dam : Color.white)
                    .lineLimit(1)
            }
            .padding(.leading, 4)
            .padding(.trailing, 12)
            .padding(.vertical, 4)
            .background(Capsule().fill(dangChon ? Color.white : Color.white.opacity(0.18)))
        }
        .accessibilityAddTraits(dangChon ? .isSelected : [])
    }
}

/// Bo 2 góc dưới của đầu trang.
struct SKBoGoc: Shape {
    var banKinh: CGFloat

    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(roundedRect: rect, byRoundingCorners: [.bottomLeft, .bottomRight], cornerRadii: CGSize(width: banKinh, height: banKinh)).cgPath)
    }
}

private struct SKThanhTab: View {
    @Binding var tab: SKTab

    var body: some View {
        HStack(spacing: 0) {
            nut(.tongQuan, "house.fill", T("Tổng quan", "Overview"))
            nut(.hoSo, "doc.text.fill", T("Hồ sơ", "Records"))
            nut(.xuHuong, "chart.xyaxis.line", T("Xu hướng", "Trends"))
            nut(.theoDoi, "heart.text.square.fill", T("Theo dõi", "Track"))
            nut(.them, "square.grid.2x2.fill", T("Thêm", "More"))
        }
        .padding(.horizontal, 6)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(SK.the.shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: -2).ignoresSafeArea(edges: .bottom))
    }

    private func nut(_ t: SKTab, _ icon: String, _ ten: String) -> some View {
        Button {
            tab = t
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 19, weight: .semibold))
                Text(ten).font(SK.font(.caption2, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(tab == t ? SK.chinh : SK.chuPhu.opacity(0.8))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab-\(t)")
        .accessibilityAddTraits(tab == t ? .isSelected : [])
    }
}

// MARK: - Tham số mở app để chụp ảnh giới thiệu / chạy test

enum SKThuNghiem {
    private static var ud: UserDefaults { .standard }

    static var tab: SKTab {
        switch ud.string(forKey: "fhvtest.tab") {
        case "hoSo": return .hoSo
        case "xuHuong": return .xuHuong
        case "theoDoi": return .theoDoi
        case "them": return .them
        default: return .tongQuan
        }
    }

    static func chuanBi() {
        #if DEBUG
        if ud.bool(forKey: "fhvtest.xoa") {
            try? FileManager.default.removeItem(at: SKKho.thuMucChinh)
            ud.removeObject(forKey: "fhv.daChao")   // hiện lại màn chào như máy mới
        }
        #endif
    }

    static func napMau(_ kho: SKKho) async {
        #if DEBUG
        if ud.bool(forKey: "fhvtest.mau") { await kho.taoMau() }
        #endif
    }
}
