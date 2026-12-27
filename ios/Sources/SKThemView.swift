import SwiftUI
import UserNotifications

/// Tab Thêm: thẻ khẩn cấp, báo cáo PDF cho bác sĩ, thành viên, nhắc hẹn, sao lưu, cài đặt, nguồn tham khảo.
struct SKThemView: View {
    @EnvironmentObject private var store: SKStore
    @State private var suaNguoi: SKThanhVien?
    @State private var themNguoi = false
    @State private var baoCao: SKTepBaoCao?
    @State private var dangTaoBaoCao = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                SKDauTrang(tieuDe: T("Thêm", "More"), hienNguoi: false)
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        mucKhac
                        mucThanhVien
                        mucBaoCao
                        if PhamVi.nhanXet { SKTheNguyHiem() }
                    }
                    .padding(16)
                    .padding(.bottom, 20)
                }
            }
            .background(SK.nen)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $suaNguoi) { tv in
                SKThanhVienForm(tv: tv)
                    .environmentObject(store)
            }
            .sheet(isPresented: $themNguoi) {
                SKThanhVienForm(tv: nil)
                    .environmentObject(store)
            }
            .sheet(item: $baoCao) { t in
                SKXemBaoCao(url: t.url)
            }
        }
    }

    private var mucBaoCao: some View {
        VStack(alignment: .leading, spacing: 8) {
            SKTieuDeMuc(chu: T("Báo cáo cho bác sĩ", "Report for your doctor"), icon: "doc.richtext")
            SKThe {
                VStack(alignment: .leading, spacing: 10) {
                    Text(T("Một trang PDF tóm tắt hồ sơ, chỉ số gần nhất kèm xu hướng, thuốc đang dùng và nhật ký vài ngày — đưa bác sĩ xem hoặc in ra.", "A PDF summary with the latest results, trends, current medicines and recent diary entries. Show it to your doctor or print it."))
                        .font(SK.font(.footnote))
                        .foregroundStyle(SK.chuPhu)
                    Button {
                        taoBaoCao()
                    } label: {
                        if dangTaoBaoCao {
                            ProgressView().tint(Color.white)
                        } else {
                            Label(store.dangChon.map { T("Tạo báo cáo của \($0.tenHienThi)", "Create report for \($0.tenHienThi)") } ?? T("Chọn thành viên trước", "Add a person first"), systemImage: "doc.badge.plus")
                        }
                    }
                    .buttonStyle(SKNutChinh())
                    .disabled(store.dangChon == nil || dangTaoBaoCao)
                }
            }
        }
    }

    private var mucThanhVien: some View {
        VStack(alignment: .leading, spacing: 8) {
            SKTieuDeMuc(chu: T("Thành viên (\(store.thanhViens.count))", "People (\(store.thanhViens.count))"), icon: "person.2.fill")
            SKThe(dem: 4) {
                VStack(spacing: 0) {
                    ForEach(store.thanhViens) { tv in
                        Button {
                            suaNguoi = tv
                        } label: {
                            SKDongNguoi(tv: tv, mau: store.mau(tv))
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 60)
                    }
                    Button {
                        themNguoi = true
                    } label: {
                        Label(T("Thêm thành viên", "Add a person"), systemImage: "person.badge.plus")
                            .font(SK.font(.subheadline, .semibold))
                            .foregroundStyle(SK.chinh)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var mucKhac: some View {
        VStack(alignment: .leading, spacing: 8) {
            SKThe(dem: 4) {
                VStack(spacing: 0) {
                    NavigationLink { SKTheKhanCapView() } label: { SKDongMenu(icon: "cross.case.fill", chu: T("Thẻ khẩn cấp", "Emergency card"), phu: nil) }
                    Divider().padding(.leading, 52)
                    NavigationLink { SKNhacHenView() } label: { SKDongMenu(icon: "bell.badge.fill", chu: T("Nhắc hẹn & thông báo", "Reminders"), phu: "\(store.nhacHen.count)") }
                    Divider().padding(.leading, 52)
                    NavigationLink { SKSaoLuuView() } label: { SKDongMenu(icon: "arrow.triangle.2.circlepath", chu: T("Sao lưu & chuyển máy", "Backup & transfer"), phu: nil) }
                    Divider().padding(.leading, 52)
                    NavigationLink { SKCaiDatView() } label: { SKDongMenu(icon: "gearshape.fill", chu: T("Cài đặt", "Settings"), phu: nil) }
                    Divider().padding(.leading, 52)
                    NavigationLink { SKNguonView() } label: { SKDongMenu(icon: "books.vertical.fill", chu: T("Nguồn tham khảo", "Medical sources"), phu: nil) }
                    Divider().padding(.leading, 52)
                    NavigationLink { SKGioiThieu() } label: { SKDongMenu(icon: "info.circle.fill", chu: T("Giới thiệu & lưu ý", "About & disclaimer"), phu: nil) }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func taoBaoCao() {
        guard let tv = store.dangChon else { return }
        dangTaoBaoCao = true
        let du = SKDuLieuBaoCao(tv: tv, tomTat: store.tomTat, xuHuong: store.xuHuong,
                                thuoc: (store.tuThuoc?.thuocs ?? []).filter { $0.dangDung ?? true },
                                canhBaoThuoc: store.tuThuoc?.canhBao ?? [], nhatKy: store.nhatKy, tiemChung: store.tiemChung)
        baoCao = SKBaoCaoPdf.tao(du).map { SKTepBaoCao(url: $0) }
        dangTaoBaoCao = false
    }
}

/// Tệp PDF vừa tạo (bọc URL để dùng với .sheet(item:)).
struct SKTepBaoCao: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

private struct SKDongNguoi: View {
    let tv: SKThanhVien
    let mau: Color

    private var moTa: String {
        var ds: [String] = []
        if let s = tv.moTaNgan.skNil { ds.append(s) }
        ds.append(T("\(tv.soLanKham ?? 0) lần khám", "\(skDem(tv.soLanKham ?? 0, "visit"))"))
        return ds.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 12) {
            SKAvatar(ten: tv.tenHienThi, mau: mau, co: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(tv.hoTen).font(SK.font(.subheadline, .semibold)).foregroundStyle(SK.chu)
                Text(moTa).font(SK.font(.caption)).foregroundStyle(SK.chuPhu)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(SK.vien)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

private struct SKDongMenu: View {
    let icon: String
    let chu: String
    let phu: String?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(SK.chinh)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(SK.nhat))
            Text(chu).font(SK.font(.subheadline, .semibold)).foregroundStyle(SK.chu)
            Spacer()
            if let phu { Text(phu).font(SK.font(.caption)).foregroundStyle(SK.chuPhu) }
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(SK.vien)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

/// Dấu hiệu phải đi viện ngay (chỉ ở Việt Nam).
private struct SKTheNguyHiem: View {
    private let dauHieu = [
        T("Khó thở, tím tái, đau ngực", "Trouble breathing, blue lips, chest pain"),
        T("Li bì, khó đánh thức, lú lẫn, co giật", "Very drowsy, hard to wake, confused, seizures"),
        T("Chảy máu không cầm (chân răng, mũi), nôn ra máu, phân đen", "Bleeding that will not stop (gums, nose), vomiting blood, black stools"),
        T("Đau bụng dữ dội, nôn liên tục không uống được", "Severe stomach pain, constant vomiting, cannot drink"),
        T("Tay chân lạnh, tiểu rất ít hoặc không tiểu trong nhiều giờ", "Cold hands and feet, very little or no urine for hours"),
        T("Sốt cao không hạ dù đã dùng thuốc hạ sốt", "High fever that does not come down with medicine"),
    ]

    var body: some View {
        SKThe {
            VStack(alignment: .leading, spacing: 10) {
                Label(T("Đi viện ngay khi có", "Go to hospital right away for"), systemImage: "cross.case.fill")
                    .font(SK.font(.headline, .bold))
                    .foregroundStyle(SK.do_)
                ForEach(dauHieu, id: \.self) { d in
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(SK.do_).frame(width: 6, height: 6).padding(.top, 6)
                        Text(d).font(SK.font(.subheadline)).foregroundStyle(SK.chu)
                    }
                }
                Text(T("Sốt xuất huyết: ngày 3–7 của bệnh là giai đoạn nguy hiểm, kể cả khi đã hết sốt. Hạ sốt chỉ dùng paracetamol đúng liều — không tự dùng ibuprofen, aspirin, analgin.", "Dengue: days 3–7 are the critical phase, even after the fever is gone. For fever use only paracetamol at the correct dose. Do not take ibuprofen, aspirin or Analgin on your own."))
                    .font(SK.font(.footnote))
                    .foregroundStyle(SK.chuPhu)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(SK.sanHo.opacity(0.08)))
                Link(destination: URL(string: "tel:115")!) {
                    Label(T("Gọi cấp cứu 115", "Call 115 (Vietnam emergency)"), systemImage: "phone.fill")
                }
                .buttonStyle(SKNutChinh(mau: SK.do_))
            }
        }
    }
}

// MARK: - Thành viên

struct SKThanhVienForm: View {
    @EnvironmentObject private var store: SKStore
    @Environment(\.dismiss) private var dismiss
    @State private var tv: SKThanhVien
    @State private var namSinh: String
    @State private var chieuCao: String
    @State private var canNang: String
    @State private var dangLuu = false
    @State private var loi: String?
    @State private var hoiXoa = false

    private static let nhomMau = ["", "A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-", "A", "B", "AB", "O"]

    init(tv: SKThanhVien?) {
        let v = tv ?? SKThanhVien(id: nil, hoTen: "")
        _tv = State(initialValue: v)
        _namSinh = State(initialValue: v.namSinh.map { String($0) } ?? "")
        _chieuCao = State(initialValue: v.chieuCaoCm.map { DonVi.oCao($0) } ?? "")
        _canNang = State(initialValue: v.canNangKg.map { DonVi.oCan($0) } ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(T("Thông tin", "Details")) {
                    TextField(T("Họ tên (như trên phiếu khám)", "Full name (as on reports)"), text: $tv.hoTen)
                    TextField(T("Tên gọi trong nhà (Bố, Mẹ, Bé Na…)", "Short name (Mom, Dad, Mia…)"), text: $tv.tenGoi.skChu)
                    SKONhapSo(nhan: T("Năm sinh", "Birth year"), chu: $namSinh, banPhim: .numberPad, goiY: "1990")
                    Picker(T("Giới tính", "Sex"), selection: $tv.gioiTinh.skChu) {
                        Text(T("Chưa chọn", "Not set")).tag("")
                        Text(T("Nam", "Male")).tag("Nam")
                        Text(T("Nữ", "Female")).tag("Nữ")
                    }
                    Picker(T("Nhóm máu", "Blood type"), selection: $tv.nhomMau.skChu) {
                        ForEach(Self.nhomMau, id: \.self) { n in
                            Text(n.isEmpty ? T("Chưa biết", "Unknown") : n.last?.isLetter == true ? T("\(n) (chưa rõ Rh)", "\(n) (Rh unknown)") : n).tag(n)
                        }
                    }
                    SKONhapSo(nhan: T("Chiều cao", "Height"), chu: $chieuCao, donVi: DonVi.cao)
                    SKONhapSo(nhan: T("Cân nặng", "Weight"), chu: $canNang, donVi: DonVi.can)
                }
                Section {
                    TextField(T("Dị ứng (thuốc, thức ăn…)", "Allergies (medicine, food…)"), text: $tv.diUng.skChu, axis: .vertical)
                    TextField(T("Bệnh nền (huyết áp, tiểu đường…)", "Conditions (blood pressure, diabetes…)"), text: $tv.benhNen.skChu, axis: .vertical)
                    TextField(T("Ghi chú", "Notes"), text: $tv.ghiChu.skChu, axis: .vertical)
                } header: {
                    Text(T("Sức khoẻ", "Health"))
                } footer: {
                    Text(PhamVi.nhanXet ? T("Giới tính giúp chọn đúng khoảng tham chiếu (vd Hb, HCT nam khác nữ). Dị ứng được đối chiếu khi thêm thuốc.", "Sex helps pick the right reference range (hemoglobin differs for men and women). Allergies are checked when you add medicines.") : T("Giới tính giúp chọn đúng khoảng khi phiếu in riêng cho nam và nữ.", "Sex is used when a report prints separate ranges for men and women."))
                }
                Section(T("Liên hệ khi khẩn cấp", "Emergency contact")) {
                    TextField(T("Tên người liên hệ", "Contact name"), text: $tv.lienHeTen.skChu)
                    TextField(T("Số điện thoại", "Phone number"), text: $tv.lienHeSdt.skChu).keyboardType(.phonePad)
                }
                if tv.id != nil {
                    Section {
                        Button(T("Xoá thành viên", "Delete person"), role: .destructive) { hoiXoa = true }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(SK.nen)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(tv.id == nil ? T("Thêm thành viên", "Add a person") : T("Sửa thành viên", "Edit person"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { thanhCongCu }
            .alert(T("Chưa lưu được", "Not saved"), isPresented: Binding(get: { loi != nil }, set: { if !$0 { loi = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(loi ?? "")
            }
            .confirmationDialog(T("Xoá \(tv.tenHienThi)?", "Delete \(tv.tenHienThi)?"), isPresented: $hoiXoa, titleVisibility: .visible) {
                Button(T("Xoá hẳn cả hồ sơ", "Delete all their records"), role: .destructive) { Task { await xoa() } }
                Button(T("Huỷ", "Cancel"), role: .cancel) {}
            } message: {
                Text(T("Mọi lần khám, kết quả, ảnh phiếu, thuốc, nhật ký và tiêm chủng của người này sẽ bị xoá, không khôi phục được.", "Every visit, result, photo, medicine, diary entry and vaccine of this person will be deleted. This cannot be undone."))
            }
        }
        .tint(SK.chinh)
        .interactiveDismissDisabled(dangLuu)
    }

    @ToolbarContentBuilder
    private var thanhCongCu: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(T("Huỷ", "Cancel")) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            if dangLuu {
                ProgressView()
            } else {
                Button(T("Lưu", "Save")) { Task { await luu() } }
                    .font(SK.font(.body, .bold))
                    .disabled(tv.hoTen.skNil == nil)
            }
        }
    }

    private func luu() async {
        var gui = tv
        gui.hoTen = tv.hoTen.trimmingCharacters(in: .whitespacesAndNewlines)
        if namSinh.skNil != nil {
            guard let n = SKSo.docNguyen(namSinh) else {
                loi = T("Năm sinh phải là số (vd 1990).", "Birth year must be a number (e.g. 1990).")
                return
            }
            gui.namSinh = n
        } else {
            gui.namSinh = nil
        }
        if chieuCao.skNil != nil {
            guard let v = SKSo.doc(chieuCao) else {
                loi = T("Chiều cao không đúng định dạng số.", "Height: enter a number.")
                return
            }
            gui.chieuCaoCm = DonVi.luuCao(v)
        } else {
            gui.chieuCaoCm = nil
        }
        if canNang.skNil != nil {
            guard let v = SKSo.doc(canNang) else {
                loi = T("Cân nặng không đúng định dạng số.", "Weight: enter a number.")
                return
            }
            gui.canNangKg = DonVi.luuCan(v)
        } else {
            gui.canNangKg = nil
        }
        dangLuu = true
        let kq = await store.luu(gui)
        dangLuu = false
        if let kq { loi = kq } else { dismiss() }
    }

    private func xoa() async {
        if let kq = await store.xoa(thanhVien: tv) { loi = kq } else { dismiss() }
    }
}

// MARK: - Nhắc hẹn

struct SKNhacHenView: View {
    @EnvironmentObject private var store: SKStore
    @State private var bat = SKNhac.bat
    @State private var quyen: UNAuthorizationStatus = .notDetermined

    private func theoLoai(_ loai: String) -> [SKNhacHen] { store.nhacHen.filter { $0.loai == loai } }

    var body: some View {
        List {
            Section {
                Toggle(T("Thông báo nhắc trên máy này", "Reminders on this iPhone"), isOn: $bat)
                if bat && quyen == .notDetermined && !store.nhacHen.isEmpty {
                    Button(T("Cho phép thông báo", "Allow notifications")) {
                        Task {
                            await SKNhac.dongBo(store.nhacHen, hoi: true)
                            await docQuyen()
                        }
                    }
                }
                if quyen == .denied {
                    Button(T("Thông báo đang bị tắt — mở Cài đặt", "Notifications are off — open Settings")) {
                        if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
                    }
                    .foregroundStyle(SK.do_)
                }
            } footer: {
                Text(T("Tái khám, hẹn tiêm: nhắc 19h hôm trước và 7h sáng hôm hẹn. Thuốc: đúng các giờ uống đã đặt. Thông báo tự cập nhật mỗi lần mở app.", "Visits and vaccines: 7 PM the day before and 7 AM on the day. Medicines: at the times you set. Reminders refresh each time you open the app."))
            }
            mucLoai("tai-kham", T("Tái khám", "Follow-up visits"), "stethoscope")
            mucLoai("tiem", T("Hẹn tiêm", "Vaccine appointments"), "syringe")
            mucLoai("thuoc", T("Uống thuốc", "Medicines"), "pills")
            if store.nhacHen.isEmpty {
                Section {
                    Text(T("Chưa có lịch nào. Đặt ngày tái khám khi lưu lần khám, ngày hẹn mũi sau khi thêm mũi tiêm, hoặc bật nhắc uống khi thêm thuốc.", "Nothing scheduled. Set a follow-up date on a visit, a next dose on a vaccine, or reminders on a medicine."))
                        .font(SK.font(.footnote))
                        .foregroundStyle(SK.chuPhu)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(SK.nen)
        .navigationTitle(T("Nhắc hẹn", "Reminders"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { await docQuyen() }
        .refreshable { await store.taiNhacHen() }
        .onChange(of: bat) { v in
            SKNhac.bat = v
            Task {
                await SKNhac.dongBo(store.nhacHen, hoi: v)
                await docQuyen()
            }
        }
    }

    @ViewBuilder
    private func mucLoai(_ loai: String, _ ten: String, _ icon: String) -> some View {
        let ds = theoLoai(loai)
        if !ds.isEmpty {
            Section(ten) {
                ForEach(ds) { n in
                    SKDongNhac(n: n, icon: icon)
                }
            }
        }
    }

    private func docQuyen() async {
        quyen = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
}

private struct SKDongNhac: View {
    let n: SKNhacHen
    let icon: String

    private var khi: String {
        if n.loai == "thuoc" {
            var s = n.gioUong.map { SKNgay.chuGioUong($0) }.joined(separator: ", ")
            if let kt = n.ngayKetThuc { s += T(" · đến \(SKNgay.chuNgay(kt))", " · until \(SKNgay.chuNgay(kt))") }
            return s
        }
        if n.loai == "tai-kham" { return T("\(SKNgay.chuGan(n.thoiGian)) lúc \(SKNgay.chuGio(n.thoiGian))", "\(SKNgay.chuGan(n.thoiGian)), \(SKNgay.chuGio(n.thoiGian))") }
        return SKNgay.chuGan(n.thoiGian)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(SK.chinh).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(n.tieuDe).font(SK.font(.subheadline, .semibold)).foregroundStyle(SK.chu)
                Text("\(n.tenThanhVien) · \(khi)").font(SK.font(.caption)).foregroundStyle(SK.chuPhu)
            }
        }
    }
}

// MARK: - Giới thiệu

struct SKGioiThieu: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                muc(T("App làm gì", "What the app does"), "heart.text.square.fill", [
                    T("Lưu lần khám, kết quả xét nghiệm, ảnh phiếu, thuốc, nhật ký và tiêm chủng của cả nhà ở một chỗ.", "Keeps the whole family's visits, lab results, report photos, medicines, diary and vaccines in one place."),
                    T("iPhone tự đọc chữ trên phiếu. Máy có thể đọc nhầm, luôn so lại với phiếu gốc trước khi lưu.", "Your iPhone reads the text on reports. It can make mistakes, so always check against the paper before saving."),
                    T("So với lần trước, vẽ biểu đồ, tạo báo cáo PDF cho bác sĩ, nhắc tái khám, hẹn tiêm và giờ uống thuốc.", "Compares results with last time, draws charts, makes a PDF report for your doctor, and reminds you about visits, vaccines and medicines."),
                ])
                muc(T("Không thay bác sĩ", "Not a doctor"), "stethoscope", [
                    T("App không chẩn đoán, không kê đơn. Hãy hỏi bác sĩ trước khi quyết định điều trị.", "The app does not diagnose or prescribe. Ask a doctor before making any medical decision."),
                    PhamVi.nhanXet
                        ? T("Ưu tiên khoảng tham chiếu in trên phiếu; phiếu không ghi thì dùng khoảng thường gặp ở người lớn — trẻ em, phụ nữ có thai có thể khác.", "The range printed on the report comes first. If none is printed, a common adult range is used; children and pregnant women may differ.")
                        : T("Kết quả chỉ được đối chiếu với khoảng tham chiếu in trên phiếu của bạn.", "Results are only compared with the reference range printed on your own report."),
                    PhamVi.nhanXet ? T("Có dấu hiệu nặng: đến cơ sở y tế hoặc gọi 115 ngay, đừng chờ app.", "For severe symptoms go to a hospital or call 115 right away. Do not wait for the app.") : T("Trường hợp khẩn cấp: gọi số cấp cứu nơi bạn ở.", "In an emergency, call your local emergency number."),
                ])
                muc(T("Dữ liệu được giữ ở đâu", "Where your data is kept"), "lock.shield.fill", [
                    T("Chỉ trong iPhone này, được iOS mã hoá khi máy khoá. App không có tài khoản, không gửi dữ liệu đi đâu, không quảng cáo, không theo dõi.", "Only on this iPhone, encrypted by iOS while the phone is locked. No account, no uploads, no ads, no tracking."),
                    T("Xoá app là mất dữ liệu. Hãy tạo tệp sao lưu có mật khẩu và cất ở nơi khác.", "Deleting the app deletes the data. Make a password-protected backup file and keep it somewhere else."),
                ])
                Link(destination: URL(string: "https://api.denncoffee.com/privacy/family-health-folder.html")!) {
                    Label(T("Chính sách quyền riêng tư", "Privacy policy"), systemImage: "hand.raised.fill")
                }
                .buttonStyle(SKNutPhu())
                Text(verbatim: "Family Health Folder \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
                    .font(SK.font(.caption)).foregroundStyle(SK.chuPhu).frame(maxWidth: .infinity)
            }
            .padding(16)
            .padding(.bottom, 20)
        }
        .background(SK.nen)
        .navigationTitle(T("Giới thiệu", "About"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func muc(_ tieuDe: String, _ icon: String, _ dong: [String]) -> some View {
        SKThe {
            VStack(alignment: .leading, spacing: 10) {
                Label(tieuDe, systemImage: icon).font(SK.font(.headline, .bold)).foregroundStyle(SK.dam)
                ForEach(dong, id: \.self) { d in
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(SK.chinh).frame(width: 6, height: 6).padding(.top, 6)
                        Text(d).font(SK.font(.subheadline)).foregroundStyle(SK.chu).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}
