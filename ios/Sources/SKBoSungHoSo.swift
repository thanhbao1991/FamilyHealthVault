import SwiftUI

/// Thông tin về chính người khám đọc được trên phiếu (không phải kết quả xét nghiệm).
struct SKNguoiTrenPhieu: Equatable {
    var namSinh: Int?
    var tuoi: Int?
    var gioiTinh: String?
    var abo: String?
    var rh: String?
    var chieuCaoCm: Double?
    var canNangKg: Double?
    var diUng: String?

    var nhomMau: String? { abo.map { $0 + (rh ?? "") } }
}

// MARK: - Đọc trên phiếu

extension SKDocPhieu {
    /// Gọi cho từng hàng chữ của phiếu. Tuổi, giới tính… chỉ tìm ở phần đầu; nhóm máu có thể nằm trong bảng kết quả.
    static func docNguoi(_ h: String, _ i: Int, _ ng: inout SKNguoiTrenPhieu) {
        docNhomMau(h, &ng)
        guard i < 40 else { return }
        let n = " " + SKDanhMuc.chuanHoaTen(h) + " "
        if ng.namSinh == nil {
            // Giữa nhãn và năm chỉ được có ngày/tháng, kẻo ô ngày sinh bỏ trống lại lấy nhầm năm của ngày khám.
            let mau = #" (?:nam sinh|ngay sinh|sinh ngay|sinh nam|date of birth|birth ?date|year of birth|birth year|dob|d o b|born)"#
                + #"(?: (?:\d{1,2}|ngay|thang|nam|(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*)){0,5}? ((?:19|20)\d{2}) "#
            if let m = SKRx.tim(mau, trong: n).first, let nam = Int(m[1]), nam <= SKNgay.lich.component(.year, from: Date()) { ng.namSinh = nam }
        }
        if ng.tuoi == nil {
            let mau = #" (?:tuoi|age)(?: (?:gioi tinh|gioi|sex|gender))? (\d{1,3})(?! (?:thang|tuan|ngay|months?|mos?|weeks?|days?|\d))(?= )"#
            let mauSau = #" (\d{1,3}) (?:tuoi|years? old|yrs?|y o) "#
            if let m = SKRx.tim(mau, trong: n).first ?? SKRx.tim(mauSau, trong: n).first, let t = Int(m[1]), (1...115).contains(t) { ng.tuoi = t }
        }
        if ng.gioiTinh == nil {
            // "Giới tính: Nam / Nữ" chưa đánh dấu thì bỏ qua; "Giới: Nam  Năm sinh…" vẫn đọc được.
            let mau = #"(?<! the) (?:gioi tinh|gioi|phai|sex|gender)(?: (?:tuoi|age))?(?: \d{1,3})? (nam(?! sinh)|nu|male|female|m|f)(?! (?:nam(?! sinh)|nu|male|female|m|f) )(?= )"#
            if let m = SKRx.tim(mau, trong: n).first { ng.gioiTinh = ["nam", "male", "m"].contains(m[1]) ? "Nam" : "Nữ" }
        }
        let s = SKDanhMuc.boDau(h).lowercased()
        if ng.chieuCaoCm == nil { ng.chieuCaoCm = docChieuCao(s) }
        if ng.canNangKg == nil { ng.canNangKg = docCanNang(s) }
        if ng.diUng == nil, let d = sau(h, #"(?i)(?:dị ứng|di ung|allerg(?:y|ies))(?:\s*\([^)]*\))?\s*[:.]\s*"#),
           !SKRx.khop("^(?:khong|ko|chua|phu nhan|none|no|nil|nkda|nka|na|n a|negative|denies|unknown|am tinh)(?: |$)", SKDanhMuc.chuanHoaTen(d)) {
            ng.diUng = d
        }
    }

    private static func docNhomMau(_ h: String, _ ng: inout SKNguoiTrenPhieu) {
        let s = SKDanhMuc.boDau(h)
        let nhom = #"(?<![A-Za-z0-9-])(AB|A|B|O|0)"#
        if ng.abo == nil, let r = s.range(of: #"(?i)\b(?:nhom mau|blood\s*(?:type|group)(?:ing)?|abo)\b"#, options: .regularExpression) {
            let con = String(s[r.upperBound...].prefix(40))
            if let m = SKRx.tim(nhom + #"(?![A-Za-z0-9]|[.,]\d)"#, trong: con).first {
                ng.abo = m[1] == "0" ? "O" : m[1]   // máy hay đọc chữ O thành số 0
                // Dấu dính ngay sau nhóm: "A+", "O (-)", "B Positive". "O - Rh…" thì gạch chỉ là dấu ngăn.
                if ng.rh == nil, let d = SKRx.tim(nhom + #"\s*,?\s*\(?(\+|-(?! ?\(?[A-Za-z0-9+])|(?i:positive|pos|negative|neg|duong tinh|am tinh)\b)"#, trong: con).first {
                    ng.rh = dau(d[2])
                }
            }
        }
        let rh = #"(?i)\brh(?:\s*\(?\s*d\s*\)?)?"#
        if let m = SKRx.tim(rh + #"[\s:=(.-]*(positive|pos|negative|neg|duong|am)\b"#, trong: s).first
            ?? SKRx.tim(rh + #"[\s:=(]*(\+|-(?!\s*\(?\s*[a-z+]))"#, trong: s).first {
            ng.rh = dau(m[1])
        }
    }

    private static func dau(_ s: String) -> String {
        let t = s.lowercased()
        return t == "+" || t.hasPrefix("pos") || t.hasPrefix("duong") ? "+" : "-"
    }

    private static func docChieuCao(_ s: String) -> Double? {
        var cm: Double?
        if let m = SKRx.tim(#"\b(?:chieu cao|cao)\s*[:=]?\s*([12])\s*m\s*(\d{2})(?!\d)"#, trong: s).first, let a = Double(m[1]), let b = Double(m[2]) {
            cm = a * 100 + b
        } else if let m = SKRx.tim(#"\bheight\s*[:=]?\s*([1-7])\s*(?:'|’|ft|feet)\s*(\d{1,2})?"#, trong: s).first, let ft = Double(m[1]) {
            cm = (ft * 12 + (Double(m[2]) ?? 0)) * 2.54
        } else if let m = SKRx.tim(#"\b(chieu cao|height)\s*(?:\((cm|m|in)\)\s*)?[:=]?\s*(\d{1,3}(?:[.,]\d{1,2})?)\s*(cm|m|in|inches)?(?!\w)"#, trong: s).first,
                  let v = Double(m[3].replacingOccurrences(of: ",", with: ".")) {
            let dv = m[4].skNil ?? m[2].skNil
            if dv?.hasPrefix("in") == true {
                cm = v * 2.54
            } else if v < 3 {
                cm = v * 100
            } else if dv != nil || m[1] != "height" || v > 100 {   // "Height: 65" không ghi đơn vị: không đoán inch hay cm
                cm = v
            }
        }
        return cm.flatMap { (40...230).contains($0) ? ($0 * 10).rounded() / 10 : nil }
    }

    private static func docCanNang(_ s: String) -> Double? {
        guard let m = SKRx.tim(#"\b(can nang|the trong|weight)\s*(?:\((kg|lbs?)\)\s*)?[:=]?\s*(\d{1,3}(?:[.,]\d{1,2})?)\s*(kg|lbs?|pounds?)?(?!\w)"#, trong: s).first,
              let v = Double(m[3].replacingOccurrences(of: ",", with: ".")) else { return nil }
        let dv = m[4].skNil ?? m[2].skNil
        if dv == nil && m[1] == "weight" { return nil }
        let kg = dv == nil || dv == "kg" ? v : v * 0.45359237
        return (1...300).contains(kg) ? (kg * 10).rounded() / 10 : nil
    }
}

// MARK: - So với hồ sơ

/// Một thông tin hồ sơ còn thiếu mà app vừa thấy — chỉ ghi vào hồ sơ khi người dùng đồng ý.
struct SKGoiYHoSo: Identifiable, Equatable {
    enum Muc: String { case namSinh, gioiTinh, nhomMau, chieuCao, canNang, diUng, benhNen }

    let muc: Muc
    let giaTri: String
    let hien: String
    var phu: String?

    /// Ghi lại khi người dùng từ chối. Chiều cao, cân nặng thay đổi luôn nên từ chối một lần là thôi.
    var id: String { muc == .chieuCao || muc == .canNang ? muc.rawValue : muc.rawValue + ":" + giaTri }

    var ten: String {
        switch muc {
        case .namSinh: return T("Năm sinh", "Birth year")
        case .gioiTinh: return T("Giới tính", "Sex")
        case .nhomMau: return T("Nhóm máu", "Blood type")
        case .chieuCao: return T("Chiều cao", "Height")
        case .canNang: return T("Cân nặng", "Weight")
        case .diUng: return T("Dị ứng", "Allergies")
        case .benhNen: return T("Bệnh nền", "Condition")
        }
    }

    static func tim(tv: SKThanhVien, nguoi: SKNguoiTrenPhieu = SKNguoiTrenPhieu(), chanDoan: String? = nil, ngay: Date = Date(), homNay: Date = Date()) -> [SKGoiYHoSo] {
        var ds: [SKGoiYHoSo] = []
        if tv.namSinh == nil {
            if let n = nguoi.namSinh {
                ds.append(SKGoiYHoSo(muc: .namSinh, giaTri: String(n), hien: String(n)))
            } else if let t = nguoi.tuoi {
                let n = SKNgay.lich.component(.year, from: ngay) - t
                ds.append(SKGoiYHoSo(muc: .namSinh, giaTri: String(n), hien: String(n),
                                     phu: T("Tính từ \(t) tuổi trên phiếu, kiểm tra lại giúp.", "Worked out from age \(t) on the report. Please check.")))
            }
        }
        if tv.gioiTinh?.skNil == nil, let g = nguoi.gioiTinh {
            ds.append(SKGoiYHoSo(muc: .gioiTinh, giaTri: g, hien: g == "Nam" ? T("Nam", "Male") : T("Nữ", "Female")))
        }
        if let m = nguoi.nhomMau {
            let cu = tv.nhomMau?.skNil
            // Hồ sơ mới có "O" mà phiếu ghi rõ "O+" thì cũng là thông tin còn thiếu.
            if cu == nil || (cu == nguoi.abo && nguoi.rh != nil) { ds.append(SKGoiYHoSo(muc: .nhomMau, giaTri: m, hien: m)) }
        }
        // Phiếu cũ quá một năm: chiều cao, cân nặng có thể không còn đúng.
        if abs(SKNgay.soNgay(tu: ngay, den: homNay)) <= 365 {
            if tv.chieuCaoCm == nil, let c = nguoi.chieuCaoCm { ds.append(SKGoiYHoSo(muc: .chieuCao, giaTri: String(c), hien: DonVi.chuCao(c))) }
            if tv.canNangKg == nil, let c = nguoi.canNangKg { ds.append(SKGoiYHoSo(muc: .canNang, giaTri: String(c), hien: DonVi.chuCan(c))) }
        }
        if tv.diUng?.skNil == nil, let d = nguoi.diUng?.skNil { ds.append(SKGoiYHoSo(muc: .diUng, giaTri: d, hien: d)) }
        ds += benhMan(chanDoan, daCo: tv.benhNen).map {
            SKGoiYHoSo(muc: .benhNen, giaTri: $0.ma, hien: $0.ten, phu: T("Có trong chẩn đoán vừa lưu", "From the diagnosis you just saved"))
        }
        let bo = Set(tv.boQua ?? [])
        return ds.filter { !bo.contains($0.id) }
    }

    /// Ghi mục đã chọn vào hồ sơ, nhớ mục bị từ chối để lần sau không hỏi lại.
    static func ghi(_ ds: [SKGoiYHoSo], chon: Set<String>, vao tv: SKThanhVien) -> SKThanhVien {
        var v = tv
        for g in ds {
            guard chon.contains(g.id) else {
                v.boQua = (v.boQua ?? []).filter { $0 != g.id } + [g.id]
                continue
            }
            switch g.muc {
            case .namSinh: v.namSinh = Int(g.giaTri)
            case .gioiTinh: v.gioiTinh = g.giaTri
            case .nhomMau: v.nhomMau = g.giaTri
            case .chieuCao: v.chieuCaoCm = Double(g.giaTri)
            case .canNang: v.canNangKg = Double(g.giaTri)
            case .diUng: v.diUng = g.giaTri
            case .benhNen: v.benhNen = [v.benhNen?.skNil, g.hien].compactMap { $0 }.joined(separator: ", ")
            }
        }
        return v
    }

    // MARK: Bệnh lâu dài ghi trong chẩn đoán

    struct Benh {
        let ma: String
        let vi: String
        let en: String
        let mau: String
        var tru = ""
        var ten: String { T(vi, en) }
    }

    private static let benhs: [Benh] = [
        Benh(ma: "tha", vi: "Tăng huyết áp", en: "High blood pressure", mau: "tang huyet ap|cao huyet ap|huyet ap cao|hypertension|high blood pressure",
             tru: "thai ky|gestational|pulmonary|ocular"),
        Benh(ma: "dtd", vi: "Tiểu đường", en: "Diabetes", mau: "dai thao duong|tieu duong|diabetes", tru: "tien dai thao|tien tieu|thai ky|gestational|insipidus|pre diabetes"),
        Benh(ma: "hen", vi: "Hen suyễn", en: "Asthma", mau: "hen phe quan|hen suyen|asthma"),
        Benh(ma: "copd", vi: "Phổi tắc nghẽn mạn tính (COPD)", en: "COPD", mau: "copd|phoi tac nghen man|chronic obstructive pulmonary"),
        Benh(ma: "lipid", vi: "Mỡ máu cao", en: "High cholesterol",
             mau: "roi loan (?:chuyen hoa )?lipid|roi loan mo mau|mo mau cao|tang lipid mau|tang cholesterol|dyslipidemia|hyperlipidemia|hypercholesterolemia|high cholesterol"),
        Benh(ma: "than", vi: "Bệnh thận mạn", en: "Chronic kidney disease", mau: "suy than man|benh than man|chronic kidney disease|ckd"),
        Benh(ma: "suytim", vi: "Suy tim", en: "Heart failure", mau: "suy tim|heart failure"),
        Benh(ma: "vanh", vi: "Bệnh mạch vành", en: "Coronary artery disease", mau: "mach vanh|tim thieu mau cuc bo|thieu mau co tim|coronary artery disease"),
        Benh(ma: "rungnhi", vi: "Rung nhĩ", en: "Atrial fibrillation", mau: "rung nhi|atrial fibrillation"),
        Benh(ma: "gut", vi: "Gút", en: "Gout", mau: "benh gut|benh gout|gout|viem khop gut"),
        Benh(ma: "suygiap", vi: "Suy giáp", en: "Underactive thyroid", mau: "suy giap|hypothyroidism"),
        Benh(ma: "cuonggiap", vi: "Cường giáp", en: "Overactive thyroid", mau: "cuong giap|basedow|hyperthyroidism|graves disease"),
        Benh(ma: "vgb", vi: "Viêm gan B mạn", en: "Chronic hepatitis B", mau: "viem gan (?:vi rut |virus |sieu vi )?b man|chronic hepatitis b"),
        Benh(ma: "vgc", vi: "Viêm gan C mạn", en: "Chronic hepatitis C", mau: "viem gan (?:vi rut |virus |sieu vi )?c man|chronic hepatitis c"),
        Benh(ma: "dongkinh", vi: "Động kinh", en: "Epilepsy", mau: "dong kinh|epilepsy"),
        Benh(ma: "thal", vi: "Thalassemia", en: "Thalassemia", mau: "thalassemia|tan mau bam sinh"),
        Benh(ma: "g6pd", vi: "Thiếu men G6PD", en: "G6PD deficiency", mau: "thieu (?:men )?g6pd|g6pd deficiency"),
        Benh(ma: "vkdt", vi: "Viêm khớp dạng thấp", en: "Rheumatoid arthritis", mau: "viem khop dang thap|rheumatoid arthritis"),
    ]

    /// Chỉ chép lại bệnh đã ghi rõ trong chẩn đoán; mệnh đề nghi ngờ, theo dõi, loại trừ hay của người nhà thì bỏ qua.
    static func benhMan(_ chanDoan: String?, daCo: String?) -> [Benh] {
        guard let c = chanDoan?.skNil else { return [] }
        let chuaChac = " (?:khong|chua|loai tru|nghi|nghi ngo|theo doi|td|tam soat|kiem tra|gia dinh|me|bo|ong|ba|rule out|r o|suspected|possible|probable|screening|family|no|not|without|denies|risk|nguy co) "
        let ve = c.components(separatedBy: CharacterSet(charactersIn: ",;.+\n")).map { " " + SKDanhMuc.chuanHoaTen($0) + " " }
            .filter { !SKRx.khop(chuaChac, $0) }
        let cu = " " + SKDanhMuc.chuanHoaTen(daCo) + " "
        return benhs.filter { b in
            let daGhi = SKRx.khop(" (?:\(b.mau))", cu) || [b.vi, b.en].contains { cu.contains(" " + SKDanhMuc.chuanHoaTen($0)) }
            return !daGhi && ve.contains { v in SKRx.khop(" (?:\(b.mau))", v) && (b.tru.isEmpty || !SKRx.khop(b.tru, v)) }
        }
    }
}

// MARK: - Màn hỏi

struct SKHoiBoSung: Identifiable {
    let id = UUID()
    let nguoi: SKThanhVien
    let ds: [SKGoiYHoSo]
    /// Tên trên phiếu khác người đang lưu: nhắc và để tắt sẵn mọi mục.
    var canhBao: String?
}

struct SKBoSungHoSo: View {
    @EnvironmentObject private var store: SKStore
    @Environment(\.dismiss) private var dismiss
    let hoi: SKHoiBoSung
    @State private var chon: Set<String>
    @State private var dangLuu = false
    @State private var loi: String?

    init(hoi: SKHoiBoSung) {
        self.hoi = hoi
        _chon = State(initialValue: hoi.canhBao == nil ? Set(hoi.ds.map(\.id)) : [])
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let c = hoi.canhBao {
                        Label(c, systemImage: "person.fill.questionmark").font(SK.font(.footnote, .semibold)).foregroundStyle(SK.cam)
                    }
                    ForEach(hoi.ds) { g in
                        Toggle(isOn: Binding(get: { chon.contains(g.id) }, set: { if $0 { chon.insert(g.id) } else { chon.remove(g.id) } })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(g.ten).font(SK.font(.footnote)).foregroundStyle(SK.chuPhu)
                                Text(g.hien).font(SK.font(.body, .semibold)).foregroundStyle(SK.chu)
                                if let p = g.phu { Text(p).font(SK.font(.caption)).foregroundStyle(SK.chuPhu) }
                            }
                        }
                    }
                } header: {
                    Text(T("Hồ sơ của \(hoi.nguoi.tenHienThi) còn thiếu các mục này. Thêm vào không?", "These are missing from \(hoi.nguoi.tenHienThi)'s profile. Add them?"))
                        .font(SK.font(.subheadline)).foregroundStyle(SK.chu).textCase(nil).padding(.bottom, 6)
                } footer: {
                    Text(T("Mục nào tắt thì lần sau không hỏi lại.", "You will not be asked again about anything you leave off."))
                }
                Section {
                    VStack(spacing: 10) {
                        Button { Task { await luu(chon) } } label: {
                            if dangLuu { ProgressView().tint(Color.white) } else { Text(T("Thêm vào hồ sơ", "Add to profile")) }
                        }
                        .buttonStyle(SKNutChinh())
                        .disabled(chon.isEmpty || dangLuu)
                        .opacity(chon.isEmpty ? 0.45 : 1)
                        Button(T("Không thêm", "Do not add")) { Task { await luu([]) } }
                            .buttonStyle(SKNutPhu())
                            .disabled(dangLuu)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(SK.nen)
            .navigationTitle(T("Bổ sung hồ sơ", "Complete the profile"))
            .navigationBarTitleDisplayMode(.inline)
            .alert(T("Chưa lưu được", "Not saved"), isPresented: Binding(get: { loi != nil }, set: { if !$0 { loi = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(loi ?? "")
            }
        }
        .tint(SK.chinh)
        .presentationDetents(hoi.ds.count > 2 ? [.large] : [.medium, .large])
        .interactiveDismissDisabled(dangLuu)
    }

    private func luu(_ chon: Set<String>) async {
        dangLuu = true
        let kq = await store.luu(SKGoiYHoSo.ghi(hoi.ds, chon: chon, vao: hoi.nguoi))
        dangLuu = false
        if let kq { loi = kq } else { dismiss() }
    }
}
