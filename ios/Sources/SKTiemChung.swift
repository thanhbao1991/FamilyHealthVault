import SwiftUI

/// Sổ tiêm chủng của người đang xem — mũi sắp hẹn lên đầu.
struct SKMucTiemChung: View {
    @EnvironmentObject private var store: SKStore
    @State private var sua: SKMuiTiem?

    private var sapHen: [SKMuiTiem] {
        store.tiemChung
            .filter { m in (SKNgay.conMayNgay(m.ngayHenMuiSau) ?? -1) >= 0 && !daTiemMuiSau(m) }
            .sorted { ($0.ngayHenMuiSau ?? "") < ($1.ngayHenMuiSau ?? "") }
    }

    private var daTiem: [SKMuiTiem] { store.tiemChung.sorted { $0.ngayTiem > $1.ngayTiem } }

    /// Đã có mũi cùng vắc xin tiêm sau mũi này → hẹn của mũi này đã xong.
    private func daTiemMuiSau(_ m: SKMuiTiem) -> Bool {
        store.tiemChung.contains { $0.id != m.id && $0.tenVacXin == m.tenVacXin && $0.ngayTiem > m.ngayTiem }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                if let id = store.chonId { sua = SKMuiTiemForm.moi(thanhVienId: id) }
            } label: {
                Label(T("Thêm mũi tiêm", "Add a vaccine"), systemImage: "syringe")
            }
            .buttonStyle(SKNutChinh())
            if !sapHen.isEmpty {
                SKTieuDeMuc(chu: T("Sắp hẹn", "Next doses"), icon: "calendar.badge.clock", mau: SK.sanHo)
                ForEach(sapHen) { m in
                    SKTheHenTiem(m: m)
                        .onTapGesture { sua = m }
                }
            }
            if daTiem.isEmpty {
                SKTrong(icon: "syringe", tieuDe: T("Chưa có mũi tiêm nào", "No vaccines yet"), moTa: T("Ghi lại mũi đã tiêm để nhớ lịch mũi tiếp theo.", "Record vaccines so you remember when the next dose is due."))
            } else {
                SKTieuDeMuc(chu: T("Đã tiêm (\(daTiem.count))", "Given (\(daTiem.count))"), icon: "checkmark.shield")
                ForEach(daTiem) { m in
                    SKTheMuiTiem(m: m)
                        .onTapGesture { sua = m }
                }
            }
        }
        .sheet(item: $sua) { m in
            SKMuiTiemForm(m: m)
                .environmentObject(store)
        }
    }
}

private struct SKTheHenTiem: View {
    let m: SKMuiTiem

    var body: some View {
        SKThe(dem: 14) {
            HStack(spacing: 12) {
                Image(systemName: "syringe.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(SK.sanHo)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(SK.sanHo.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.tenVacXin + T(" · mũi \((m.muiThu ?? 1) + 1)", " · dose \((m.muiThu ?? 1) + 1)")).font(SK.font(.subheadline, .semibold)).foregroundStyle(SK.chu)
                    Text(T("Hẹn \(SKNgay.chuGan(m.ngayHenMuiSau).skGiuaCau)", "Due: \(SKNgay.chuGan(m.ngayHenMuiSau))") + (m.nhacHen ? T(" · có nhắc", " · reminder on") : ""))
                        .font(SK.font(.footnote))
                        .foregroundStyle(SK.sanHo)
                }
                Spacer()
            }
        }
    }
}

private struct SKTheMuiTiem: View {
    let m: SKMuiTiem

    private var phu: [String] {
        var ds: [String] = []
        if let v = m.noiTiem?.skNil { ds.append(v) }
        if let v = m.hangSanXuat?.skNil { ds.append(v) }
        if let v = m.soLo?.skNil { ds.append(T("Lô \(v)", "Lot \(v)")) }
        return ds
    }

    var body: some View {
        SKThe(dem: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(m.tenVacXin).font(SK.font(.headline, .bold)).foregroundStyle(SK.chu)
                    if let mt = m.muiThu { SKVien(chu: T("Mũi \(mt)", "Dose \(mt)")) }
                    Spacer()
                    Text(SKNgay.chuNgay(m.ngayTiem)).font(SK.font(.footnote, .semibold)).foregroundStyle(SK.chuPhu)
                }
                if let pb = m.phongBenh?.skNil {
                    Text(T("Phòng: \(pb)", "Protects against: \(pb)")).font(SK.font(.footnote)).foregroundStyle(SK.dam)
                }
                if !phu.isEmpty {
                    Text(phu.joined(separator: " · ")).font(SK.font(.caption)).foregroundStyle(SK.chuPhu)
                }
            }
        }
    }
}

/// Form thêm/sửa mũi tiêm, có menu vắc xin hay gặp để khỏi gõ.
struct SKMuiTiemForm: View {
    @EnvironmentObject private var store: SKStore
    @Environment(\.dismiss) private var dismiss
    @State private var m: SKMuiTiem
    @State private var ngayTiem: Date
    @State private var coHen: Bool
    @State private var ngayHen: Date
    @State private var muiThu: Int
    @State private var dangLuu = false
    @State private var loi: String?
    @State private var hoiXoa = false

    private struct GoiY: Hashable {
        let ten: String
        let phong: String

        init(_ ten: String, _ phong: String) {
            self.ten = ten
            self.phong = phong
        }
    }

    private static var hayGap: [GoiY] { [
        GoiY(T("Vắc xin cúm", "Flu vaccine"), T("Cúm mùa", "Seasonal flu")),
        GoiY(T("Vắc xin sốt xuất huyết", "Dengue vaccine"), T("Sốt xuất huyết Dengue", "Dengue")),
        GoiY(T("Vắc xin viêm gan B", "Hepatitis B vaccine"), T("Viêm gan B", "Hepatitis B")),
        GoiY(T("Vắc xin HPV", "HPV vaccine"), T("HPV, ung thư cổ tử cung", "HPV, cervical cancer")),
        GoiY(T("Vắc xin phế cầu", "Pneumococcal vaccine"), T("Viêm phổi, viêm màng não do phế cầu", "Pneumococcal pneumonia, meningitis")),
        GoiY(T("Vắc xin uốn ván", "Tetanus vaccine"), T("Uốn ván", "Tetanus")),
        GoiY(T("Vắc xin sởi - quai bị - rubella", "MMR vaccine"), T("Sởi, quai bị, rubella", "Measles, mumps, rubella")),
        GoiY(T("Vắc xin thuỷ đậu", "Chickenpox vaccine"), T("Thuỷ đậu", "Chickenpox")),
        GoiY(T("Vắc xin viêm não Nhật Bản", "Japanese encephalitis vaccine"), T("Viêm não Nhật Bản", "Japanese encephalitis")),
        GoiY(T("Vắc xin dại", "Rabies vaccine"), T("Bệnh dại", "Rabies")),
        GoiY(T("Vắc xin 6 trong 1", "6-in-1 vaccine"), T("Bạch hầu, ho gà, uốn ván, bại liệt, Hib, viêm gan B", "Diphtheria, pertussis, tetanus, polio, Hib, hepatitis B")),
        GoiY(T("Vắc xin Rota", "Rotavirus vaccine"), T("Tiêu chảy do Rota virus", "Rotavirus diarrhea")),
        GoiY(T("Vắc xin não mô cầu", "Meningococcal vaccine"), T("Viêm màng não do não mô cầu", "Meningococcal meningitis")),
        GoiY(T("Vắc xin COVID-19", "COVID-19 vaccine"), "COVID-19"),
    ] }

    static func moi(thanhVienId: String) -> SKMuiTiem {
        SKMuiTiem(id: nil, thanhVienId: thanhVienId, tenVacXin: "", phongBenh: nil, muiThu: 1, ngayTiem: SKNgay.vietNgay(Date()),
                  soLo: nil, hangSanXuat: nil, noiTiem: nil, ngayHenMuiSau: nil, nhacHen: true, ghiChu: nil)
    }

    init(m: SKMuiTiem) {
        _m = State(initialValue: m)
        let nt = SKNgay.doc(m.ngayTiem) ?? Date()
        _ngayTiem = State(initialValue: nt)
        let hen = SKNgay.doc(m.ngayHenMuiSau)
        _coHen = State(initialValue: hen != nil)
        _ngayHen = State(initialValue: hen ?? (SKNgay.lich.date(byAdding: .month, value: 1, to: nt) ?? nt))
        _muiThu = State(initialValue: m.muiThu ?? 1)
    }

    var body: some View {
        NavigationStack {
            Form {
                mucVacXin
                mucLich
                Section(T("Chi tiết (không bắt buộc)", "Details (optional)")) {
                    TextField(T("Nơi tiêm (VNVC, trạm y tế…)", "Place (clinic, pharmacy…)"), text: $m.noiTiem.skChu)
                    TextField(T("Hãng sản xuất", "Manufacturer"), text: $m.hangSanXuat.skChu)
                    TextField(T("Số lô", "Lot number"), text: $m.soLo.skChu)
                    TextField(T("Ghi chú (phản ứng sau tiêm…)", "Notes (side effects…)"), text: $m.ghiChu.skChu, axis: .vertical)
                }
                if m.id != nil {
                    Section {
                        Button(T("Xoá mũi tiêm này", "Delete this vaccine"), role: .destructive) { hoiXoa = true }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(SK.nen)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(m.id == nil ? T("Thêm mũi tiêm", "Add a vaccine") : T("Sửa mũi tiêm", "Edit vaccine"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { thanhCongCu }
            .alert(T("Chưa lưu được", "Not saved"), isPresented: Binding(get: { loi != nil }, set: { if !$0 { loi = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(loi ?? "")
            }
            .confirmationDialog(T("Xoá mũi tiêm này?", "Delete this vaccine?"), isPresented: $hoiXoa, titleVisibility: .visible) {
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

    private var mucVacXin: some View {
        Section(T("Vắc xin", "Vaccine")) {
            HStack {
                TextField(T("Tên vắc xin", "Vaccine name"), text: $m.tenVacXin)
                Menu {
                    ForEach(Self.hayGap, id: \.self) { v in
                        Button(v.ten) {
                            m.tenVacXin = v.ten
                            m.phongBenh = v.phong
                        }
                    }
                } label: {
                    Image(systemName: "list.bullet.circle.fill").font(.system(size: 22))
                }
            }
            TextField(T("Phòng bệnh", "Protects against"), text: $m.phongBenh.skChu)
            Stepper(T("Mũi thứ \(muiThu)", "Dose \(muiThu)"), value: $muiThu, in: 1...20)
        }
    }

    private var mucLich: some View {
        Section {
            DatePicker(T("Ngày tiêm", "Date given"), selection: $ngayTiem, displayedComponents: .date)
            Toggle(T("Có hẹn mũi sau", "Next dose scheduled"), isOn: $coHen)
            if coHen {
                DatePicker(T("Hẹn mũi sau", "Next dose on"), selection: $ngayHen, in: ngayTiem.addingTimeInterval(86_400)..., displayedComponents: .date)
                Toggle(T("Nhắc trước 1 ngày và sáng hôm hẹn", "Remind me the day before and on the day"), isOn: $m.nhacHen)
            }
        } header: {
            Text(T("Lịch tiêm", "Schedule"))
        }
    }

    private func luu() async {
        var gui = m
        gui.tenVacXin = m.tenVacXin.trimmingCharacters(in: .whitespacesAndNewlines)
        gui.muiThu = muiThu
        gui.ngayTiem = SKNgay.vietNgay(ngayTiem)
        let henSomNhat = SKNgay.lich.date(byAdding: .day, value: 1, to: ngayTiem) ?? ngayTiem
        gui.ngayHenMuiSau = coHen ? SKNgay.vietNgay(max(ngayHen, henSomNhat)) : nil
        if !coHen { gui.nhacHen = false }
        dangLuu = true
        switch await store.api.luuMuiTiem(gui) {
        case .success:
            await store.sauKhiSua()
            dangLuu = false
            dismiss()
        case .failure(let e):
            dangLuu = false
            loi = e.thongBao
        }
    }

    private func xoa() async {
        guard let id = m.id else { return }
        switch await store.api.xoaMuiTiem(id) {
        case .success:
            await store.sauKhiSua()
            dismiss()
        case .failure(let e):
            loi = e.thongBao
        }
    }
}
