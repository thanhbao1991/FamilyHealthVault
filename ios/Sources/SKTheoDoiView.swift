import SwiftUI
import Charts

/// Tab Theo dõi: nhật ký hằng ngày (nhiệt độ, triệu chứng), tủ thuốc, tiêm chủng.
struct SKTheoDoiView: View {
    @EnvironmentObject private var store: SKStore
    @State private var muc = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                SKDauTrang(tieuDe: T("Theo dõi", "Track"))
                Picker(T("Mục", "Section"), selection: $muc) {
                    Text(T("Nhật ký", "Diary")).tag(0)
                    Text(T("Tủ thuốc", "Medicines")).tag(1)
                    Text(T("Tiêm chủng", "Vaccines")).tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if store.dangChon == nil {
                            SKTrong(icon: "person.2", tieuDe: T("Chưa có thành viên", "No people yet"), moTa: T("Thêm người trong nhà ở đầu trang trước.", "Add someone at the top of the page first."))
                        } else {
                            switch muc {
                            case 0: SKMucNhatKy()
                            case 1: SKMucTuThuoc()
                            default: SKMucTiemChung()
                            }
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 20)
                }
                .refreshable { await store.taiNguoiDangChon() }
            }
            .background(SK.nen)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

// MARK: - Nhật ký

struct SKMucNhatKy: View {
    @EnvironmentObject private var store: SKStore
    @State private var sua: SKNhatKy?

    private var ds: [SKNhatKy] { store.nhatKy.sorted { $0.thoiGian > $1.thoiGian } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                if let id = store.chonId { sua = SKNhatKyForm.moi(thanhVienId: id) }
            } label: {
                Label(T("Ghi nhật ký (nhiệt độ, triệu chứng)", "Add a diary entry"), systemImage: "square.and.pencil")
            }
            .buttonStyle(SKNutChinh(mau: SK.sanHo))
            SKBieuDoNhatKy(ds: ds)
            if ds.isEmpty {
                SKTrong(icon: "thermometer.medium", tieuDe: T("Chưa có nhật ký", "No diary entries yet"),
                        moTa: (PhamVi.nhanXet ? T("Khi ốm, ghi nhiệt độ và triệu chứng vài lần mỗi ngày, app nhận ra dấu hiệu cảnh báo (nhất là sốt xuất huyết) và nhắc đi khám.", "When someone is ill, note temperature and symptoms a few times a day. The app points out warning signs (especially of dengue) and reminds you to see a doctor.") : T("Ghi huyết áp, cân nặng, nhiệt độ, triệu chứng để cho bác sĩ xem.", "Note blood pressure, weight, temperature and symptoms to show your doctor.")))
            }
            ForEach(ds) { nk in
                SKTheNhatKy(nk: nk)
                    .onTapGesture { sua = nk }
            }
        }
        .sheet(item: $sua) { nk in
            SKNhatKyForm(nhatKy: nk)
                .environmentObject(store)
        }
    }
}

/// Biểu đồ các số đo trong nhật ký (chỉ hiện loại đã đo từ 2 lần); nhiệt độ xem 14 ngày, còn lại một năm.
private struct SKBieuDoNhatKy: View {
    let ds: [SKNhatKy]
    @State private var chonLoai: Loai?

    private enum Loai: String, CaseIterable, Identifiable {
        case nhiet, huyetAp, nhipTim, spO2, canNang
        var id: String { rawValue }

        var ten: String {
            switch self {
            case .nhiet: return T("Nhiệt độ", "Temperature")
            case .huyetAp: return T("Huyết áp", "Blood pressure")
            case .nhipTim: return T("Nhịp tim", "Heart rate")
            case .spO2: return "SpO2"
            case .canNang: return T("Cân nặng", "Weight")
            }
        }

        var donVi: String {
            switch self {
            case .nhiet: return DonVi.nhiet
            case .huyetAp: return "mmHg"
            case .nhipTim: return T("l/ph", "bpm")
            case .spO2: return "%"
            case .canNang: return DonVi.can
            }
        }
    }

    private struct Diem: Identifiable {
        let id: String
        let luc: Date
        let v: Double
        let duong: String
    }

    private func diem(_ l: Loai) -> [Diem] {
        let moc = Date().addingTimeInterval(l == .nhiet ? -14 * 86_400 : -365 * 86_400)
        return ds.flatMap { n -> [Diem] in
            guard let luc = SKNgay.doc(n.thoiGian), luc >= moc else { return [] }
            let id = n.id ?? n.thoiGian
            func mot(_ v: Double?, _ duong: String = "") -> [Diem] { v.map { [Diem(id: id + duong, luc: luc, v: $0, duong: duong)] } ?? [] }
            switch l {
            case .nhiet: return mot(n.nhietDo.map { DonVi.hienNhiet($0) })
            case .huyetAp: return mot(n.huyetApTamThu.map(Double.init), T("Tâm thu", "Systolic")) + mot(n.huyetApTamTruong.map(Double.init), T("Tâm trương", "Diastolic"))
            case .nhipTim: return mot(n.nhipTim.map(Double.init))
            case .spO2: return mot(n.spO2.map(Double.init))
            case .canNang: return mot(n.canNangKg.map { DonVi.hienCan($0) })
            }
        }
    }

    var body: some View {
        let co = Loai.allCases.filter { Set(diem($0).map(\.luc)).count >= 2 }
        if let l = chonLoai.flatMap({ co.contains($0) ? $0 : nil }) ?? co.first {
            SKThe(dem: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(l.ten) (\(l.donVi))").font(SK.font(.subheadline, .semibold)).foregroundStyle(SK.chu)
                        Spacer()
                        if co.count > 1 {
                            Menu(T("Số đo khác", "Other readings")) {
                                ForEach(co) { x in Button(x.ten) { chonLoai = x } }
                            }
                            .font(SK.font(.caption, .semibold))
                        }
                    }
                    bieuDo(diem(l), l).frame(height: 160)
                }
            }
        }
    }

    private func bieuDo(_ d: [Diem], _ l: Loai) -> some View {
        Chart(d) { x in
            LineMark(x: .value(T("Lúc", "Time"), x.luc), y: .value(l.ten, x.v), series: .value(T("Đường", "Line"), x.duong))
                .foregroundStyle(mau(x, l))
            PointMark(x: .value(T("Lúc", "Time"), x.luc), y: .value(l.ten, x.v))
                .foregroundStyle(mau(x, l))
                .symbolSize(32)
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXScale(range: .plotDimension(endPadding: 44))
    }

    private func mau(_ x: Diem, _ l: Loai) -> Color { l == .huyetAp && x.duong == T("Tâm trương", "Diastolic") ? SK.chinh : SK.sanHo }
}

private struct SKTheNhatKy: View {
    let nk: SKNhatKy

    private var chiSo: [String] {
        var ds: [String] = []
        if let t = nk.nhietDo { ds.append("🌡 " + DonVi.chuNhiet(t)) }
        if let s = nk.spO2 { ds.append("SpO2 \(s)%") }
        if let a = nk.huyetApTamThu, let b = nk.huyetApTamTruong { ds.append(T("HA \(a)/\(b)", "BP \(a)/\(b)")) }
        if let m = nk.nhipTim { ds.append(T("Mạch \(m)", "Pulse \(m)")) }
        if let c = nk.canNangKg { ds.append(DonVi.chuCan(c)) }
        switch nk.nuocTieu {
        case "it": ds.append(T("Tiểu ít", "Little urine"))
        case "nhieu": ds.append(T("Tiểu nhiều", "Lots of urine"))
        case "binh-thuong": ds.append(T("Tiểu bình thường", "Normal urine"))
        default: break
        }
        return ds
    }

    private var dauHieu: [String] {
        var ds: [String] = []
        if nk.luDu { ds.append(T("Li bì / vật vã", "Drowsy / restless")) }
        if nk.khoTho { ds.append(T("Khó thở", "Trouble breathing")) }
        if nk.xuatHuyet { ds.append(T("Chảy máu", "Bleeding")) }
        if nk.dauBung { ds.append(T("Đau bụng", "Stomach pain")) }
        if nk.nonNhieu { ds.append(T("Nôn nhiều", "Repeated vomiting")) }
        if nk.phuTayChan { ds.append(T("Phù", "Swelling")) }
        if nk.phatBan { ds.append(T("Phát ban", "Rash")) }
        return ds
    }

    var body: some View {
        SKThe(dem: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(SKNgay.chuGan(nk.thoiGian) + " · " + SKNgay.chuGio(nk.thoiGian))
                        .font(SK.font(.subheadline, .semibold))
                        .foregroundStyle(SK.chu)
                    Spacer()
                    if let md = nk.mucDo, md > 0 { SKHuyHieu(mucDo: md) }
                }
                if !chiSo.isEmpty || !dauHieu.isEmpty {
                    SKDongChay {
                        ForEach(chiSo, id: \.self) { SKVien(chu: $0) }
                        ForEach(dauHieu, id: \.self) { SKVien(chu: $0, icon: "exclamationmark", mau: SK.do_) }
                    }
                }
                ForEach(nk.canhBao ?? [], id: \.self) { c in
                    Label(c, systemImage: "exclamationmark.triangle.fill")
                        .font(SK.font(.caption, .semibold))
                        .foregroundStyle(SK.mau(max(nk.mucDo ?? 3, 3)))
                }
                if let k = nk.trieuChungKhac?.skNil {
                    Text(k).font(SK.font(.footnote)).foregroundStyle(SK.chu)
                }
                if let g = nk.ghiChu?.skNil {
                    Text(g).font(SK.font(.footnote)).foregroundStyle(SK.chuPhu)
                }
            }
        }
    }
}

/// Form ghi/sửa một lần nhật ký.
struct SKNhatKyForm: View {
    @EnvironmentObject private var store: SKStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var n: SKNhatKy
    @State private var thoiGian: Date
    @State private var nhietDo: String
    @State private var canNang: String
    @State private var nhipTim: String
    @State private var tamThu: String
    @State private var tamTruong: String
    @State private var spO2: String
    @State private var dangLuu = false
    @State private var loi: String?
    @State private var canhBao: [String] = []
    @State private var hoiXoa = false
    @State private var boSung: SKHoiBoSung?

    static func moi(thanhVienId: String) -> SKNhatKy {
        SKNhatKy(id: nil, thanhVienId: thanhVienId, thoiGian: SKNgay.viet(Date()), nhietDo: nil, canNangKg: nil, nhipTim: nil,
                 huyetApTamThu: nil, huyetApTamTruong: nil, spO2: nil, nuocTieu: nil, phatBan: false, phuTayChan: false,
                 xuatHuyet: false, dauBung: false, nonNhieu: false, luDu: false, khoTho: false, trieuChungKhac: nil,
                 ghiChu: nil, mucDo: nil, canhBao: nil)
    }

    init(nhatKy: SKNhatKy) {
        _n = State(initialValue: nhatKy)
        _thoiGian = State(initialValue: SKNgay.doc(nhatKy.thoiGian) ?? Date())
        _nhietDo = State(initialValue: nhatKy.nhietDo.map { DonVi.oNhiet($0) } ?? "")
        _canNang = State(initialValue: nhatKy.canNangKg.map { DonVi.oCan($0) } ?? "")
        _nhipTim = State(initialValue: nhatKy.nhipTim.map { String($0) } ?? "")
        _tamThu = State(initialValue: nhatKy.huyetApTamThu.map { String($0) } ?? "")
        _tamTruong = State(initialValue: nhatKy.huyetApTamTruong.map { String($0) } ?? "")
        _spO2 = State(initialValue: nhatKy.spO2.map { String($0) } ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(T("Thời gian", "Time"), selection: $thoiGian, in: ...Date().addingTimeInterval(300))
                }
                mucChiSo
                mucDauHieu
                Section(T("Ghi thêm", "More details")) {
                    TextField(T("Triệu chứng khác (ho, đau đầu, đau mỏi…)", "Other symptoms (cough, headache, aches…)"), text: $n.trieuChungKhac.skChu, axis: .vertical)
                    TextField(T("Ghi chú (đã uống thuốc gì…)", "Notes (medicine taken…)"), text: $n.ghiChu.skChu, axis: .vertical)
                }
                if n.id != nil {
                    Section {
                        Button(T("Xoá lần ghi này", "Delete this entry"), role: .destructive) { hoiXoa = true }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(SK.nen)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(n.id == nil ? T("Ghi nhật ký", "Add diary entry") : T("Sửa nhật ký", "Edit diary entry"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { thanhCongCu }
            .alert(T("Chưa lưu được", "Not saved"), isPresented: Binding(get: { loi != nil }, set: { if !$0 { loi = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(loi ?? "")
            }
            .alert(T("Có dấu hiệu cần chú ý", "Signs that need attention"), isPresented: Binding(get: { !canhBao.isEmpty }, set: { if !$0 { canhBao = [] } })) {
                Button(T("Gọi cấp cứu 115", "Call 115 (Vietnam emergency)")) {
                    if let u = URL(string: "tel:115") { openURL(u) }
                    dismiss()
                }
                Button(T("Đã hiểu", "OK"), role: .cancel) { dismiss() }
            } message: {
                Text(canhBao.joined(separator: "\n") + T("\n\nNên đưa đi khám ngay, đừng chờ.", "\n\nPlease see a doctor now. Do not wait."))
            }
            .sheet(item: $boSung, onDismiss: { dismiss() }) { SKBoSungHoSo(hoi: $0).environmentObject(store) }
            .confirmationDialog(T("Xoá lần ghi này?", "Delete this entry?"), isPresented: $hoiXoa, titleVisibility: .visible) {
                Button(T("Xoá", "Delete"), role: .destructive) { Task { await xoa() } }
                Button(T("Huỷ", "Cancel"), role: .cancel) {}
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
                Button(T("Lưu", "Save")) { Task { await luu() } }.font(SK.font(.body, .bold))
            }
        }
    }

    private var mucChiSo: some View {
        Section(T("Chỉ số đo được", "Readings")) {
            SKONhapSo(nhan: T("Nhiệt độ", "Temperature"), chu: $nhietDo, donVi: DonVi.nhiet, goiY: DonVi.my ? "98.6" : SKSo.chu1(36.8))
            SKONhapSo(nhan: "SpO2", chu: $spO2, donVi: "%", banPhim: .numberPad, goiY: "98")
            SKONhapSo(nhan: T("Huyết áp tâm thu", "Systolic pressure"), chu: $tamThu, donVi: "mmHg", banPhim: .numberPad, goiY: "120")
            SKONhapSo(nhan: T("Huyết áp tâm trương", "Diastolic pressure"), chu: $tamTruong, donVi: "mmHg", banPhim: .numberPad, goiY: "80")
            SKONhapSo(nhan: T("Nhịp tim", "Heart rate"), chu: $nhipTim, donVi: T("l/ph", "bpm"), banPhim: .numberPad, goiY: "80")
            SKONhapSo(nhan: T("Cân nặng", "Weight"), chu: $canNang, donVi: DonVi.can)
            Picker(T("Nước tiểu", "Urine"), selection: $n.nuocTieu.skChu) {
                Text(T("Không ghi", "Not recorded")).tag("")
                Text(T("Ít", "Little")).tag("it")
                Text(T("Bình thường", "Normal")).tag("binh-thuong")
                Text(T("Nhiều", "A lot")).tag("nhieu")
            }
        }
    }

    private var mucDauHieu: some View {
        Section {
            Toggle(T("Li bì, mệt lả hoặc vật vã", "Drowsy, very weak or restless"), isOn: $n.luDu)
            Toggle(T("Khó thở, thở nhanh", "Trouble breathing, fast breathing"), isOn: $n.khoTho)
            Toggle(T("Chảy máu (chân răng, mũi, chấm đỏ dưới da)", "Bleeding (gums, nose, red spots on skin)"), isOn: $n.xuatHuyet)
            Toggle(T("Đau bụng nhiều", "Severe stomach pain"), isOn: $n.dauBung)
            Toggle(T("Nôn nhiều", "Repeated vomiting"), isOn: $n.nonNhieu)
            Toggle(T("Phù tay chân", "Swollen hands or feet"), isOn: $n.phuTayChan)
            Toggle(T("Phát ban", "Rash"), isOn: $n.phatBan)
        } header: {
            Text(T("Dấu hiệu", "Symptoms"))
        } footer: {
            if PhamVi.nhanXet {
                Text(T("Li bì/vật vã, khó thở, chảy máu, đau bụng nhiều, nôn nhiều, tiểu ít là dấu hiệu cảnh báo — có một trong số đó nên đi khám ngay.", "Drowsiness, trouble breathing, bleeding, severe stomach pain, repeated vomiting and little urine are warning signs. If you see any of them, get medical help now."))
            }
        }
        .tint(SK.do_)
    }

    private func so(_ chu: String, _ ten: String) throws -> Double? {
        guard chu.skNil != nil else { return nil }
        guard let v = SKSo.doc(chu) else { throw SKLoi(thongBao: T("\(ten) không đúng định dạng số.", "\(ten): enter a number.")) }
        return v
    }

    private func nguyen(_ chu: String, _ ten: String) throws -> Int? {
        guard chu.skNil != nil else { return nil }
        guard let v = SKSo.docNguyen(chu) else { throw SKLoi(thongBao: T("\(ten) phải là số nguyên.", "\(ten): enter a whole number.")) }
        return v
    }

    private func luu() async {
        var gui = n
        do {
            gui.nhietDo = try so(nhietDo, T("Nhiệt độ", "Temperature")).map { DonVi.luuNhiet($0) }
            gui.canNangKg = try so(canNang, T("Cân nặng", "Weight")).map { DonVi.luuCan($0) }
            gui.nhipTim = try nguyen(nhipTim, T("Nhịp tim", "Heart rate"))
            gui.huyetApTamThu = try nguyen(tamThu, T("Huyết áp tâm thu", "Systolic pressure"))
            gui.huyetApTamTruong = try nguyen(tamTruong, T("Huyết áp tâm trương", "Diastolic pressure"))
            gui.spO2 = try nguyen(spO2, "SpO2")
        } catch let e as SKLoi {
            loi = e.thongBao
            return
        } catch {
            return
        }
        gui.thoiGian = SKNgay.viet(thoiGian)
        gui.mucDo = nil
        gui.canhBao = nil
        dangLuu = true
        let kq = await store.api.luuNhatKy(gui)
        switch kq {
        case .success(let daLuu):
            await store.sauKhiSua()
            dangLuu = false
            let cb = daLuu.canhBao ?? []
            if (daLuu.mucDo ?? 0) >= 4 && !cb.isEmpty {
                canhBao = cb
            } else {
                if let tv = store.thanhViens.first(where: { $0.id == gui.thanhVienId }), let can = gui.canNangKg {
                    let ds = SKGoiYHoSo.tim(tv: tv, nguoi: SKNguoiTrenPhieu(canNangKg: can), ngay: thoiGian)
                    if !ds.isEmpty {
                        boSung = SKHoiBoSung(nguoi: tv, ds: ds)   // đóng màn hỏi thì đóng luôn form
                        return
                    }
                }
                dismiss()
            }
        case .failure(let e):
            dangLuu = false
            loi = e.thongBao
        }
    }

    private func xoa() async {
        guard let id = n.id else { return }
        switch await store.api.xoaNhatKy(id) {
        case .success:
            await store.sauKhiSua()
            dismiss()
        case .failure(let e):
            loi = e.thongBao
        }
    }
}
