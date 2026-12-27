import Foundation

/// Nhóm chỉ số — mã cố định, tên theo ngôn ngữ.
enum SKNhomCS: String {
    case mau, dengue, gan, than, duong, mo, viem, viemGanB, khac

    var ten: String {
        switch self {
        case .mau: return T("Công thức máu", "Blood count")
        case .dengue: return T("Sốt xuất huyết", "Dengue")
        case .gan: return T("Chức năng gan", "Liver")
        case .than: return T("Chức năng thận", "Kidney")
        case .duong: return T("Đường huyết", "Blood sugar")
        case .mo: return T("Mỡ máu", "Lipids")
        case .viem: return T("Viêm nhiễm", "Inflammation")
        case .viemGanB: return T("Viêm gan B", "Hepatitis B")
        case .khac: return T("Khác", "Other")
        }
    }
}

/// Một chỉ số xét nghiệm chuẩn. Khoảng ở đây chỉ dự phòng khi phiếu không in khoảng (người lớn) và CHỈ dùng khi
/// `PhamVi.nhanXet` bật — khoảng in trên phiếu luôn được ưu tiên.
final class SKDinhNghia {
    let ma: String
    let vi: String
    let en: String
    let nganVi: String
    let nganEn: String
    let nhom: SKNhomCS
    let donVi: String?
    var thap: Double?
    var cao: Double?
    var thapNam: Double?
    var caoNam: Double?
    var thapNu: Double?
    var caoNu: Double?
    var dinhTinh = false
    var mucDuongTinh = 3
    /// Lệch khỏi khoảng tới tỉ lệ này = "Theo dõi"; quá nguongRo = "Bất thường rõ".
    var nguongTheoDoi = 0.10
    var nguongRo = 0.50
    /// Chỉ số đếm tế bào — phiếu có thể in "250.000" (chấm hàng nghìn) với đơn vị /mm³.
    var demTeBao = false
    var quanTrong = false
    var quyDoi: [(String, Double)] = []
    /// Phiếu không ghi đơn vị: đoán theo độ lớn, trả hệ số nhân về đơn vị chuẩn.
    var doanHeSo: ((Double) -> Double)?
    var aliases: [[String]] = []
    /// Tên chỉ được nhận khi phiếu có ngữ cảnh sốt xuất huyết ("IgM" trơn có thể là IgM bệnh khác).
    var aliasNguCanh: Set<String> = []
    var thuTu = 0

    init(_ ma: String, _ vi: String, _ en: String, ngan: String, nganEn: String?, nhom: SKNhomCS, donVi: String?) {
        self.ma = ma
        self.vi = vi
        self.en = en
        self.nganVi = ngan
        self.nganEn = nganEn ?? ngan
        self.nhom = nhom
        self.donVi = donVi
    }

    var ten: String { T(vi, en) }
    var tenNgan: String { T(nganVi, nganEn) }
}

/// Danh mục chỉ số + chuẩn hoá tên/đơn vị/số đọc từ phiếu xét nghiệm (Việt + Anh). Thuần tính toán.
enum SKDanhMuc {
    static let tatCa: [SKDinhNghia] = tao()
    private static let theoMaDict: [String: SKDinhNghia] = Dictionary(uniqueKeysWithValues: tatCa.map { ($0.ma, $0) })

    static func theoMa(_ ma: String?) -> SKDinhNghia? {
        guard let ma else { return nil }
        return theoMaDict[ma.uppercased()]
    }

    /// Cặp "% ↔ số lượng tuyệt đối" của công thức bạch cầu.
    private static let capDem = ["NEU": "NEU#", "LYM": "LYM#", "MONO": "MONO#", "EOS": "EOS#", "BASO": "BASO#"]
    private static let thuTuCapDem = ["NEU", "LYM", "MONO", "EOS", "BASO"]

    // MARK: Danh mục

    private static let demG: [(String, Double)] = [
        ("g/l", 1), ("10^9/l", 1), ("10^3/ul", 1), ("k/ul", 1), ("10^3/mm3", 1), ("k/mm3", 1), ("nghin/mm3", 1), ("giga/l", 1),
        ("thousand/ul", 1), ("thous/ul", 1), ("/mm3", 0.001), ("/ul", 0.001), ("tb/mm3", 0.001), ("tebao/mm3", 0.001),
        ("cells/ul", 0.001), ("cells/mm3", 0.001),
    ]
    private static let demT: [(String, Double)] = [
        ("t/l", 1), ("10^12/l", 1), ("m/ul", 1), ("10^6/ul", 1), ("10^6/mm3", 1), ("m/mm3", 1), ("trieu/mm3", 1), ("tera/l", 1),
        ("million/ul", 1), ("mill/ul", 1), ("mil/ul", 1), ("/mm3", 0.000001), ("/ul", 0.000001),
    ]
    private static let phanTram: [(String, Double)] = [("%", 1)]
    private static let uL: [(String, Double)] = [("u/l", 1), ("ui/l", 1), ("iu/l", 1), ("units/l", 1)]
    private static let glu: [(String, Double)] = [("mmol/l", 1), ("mg/dl", 0.0555), ("g/l", 5.55)]
    private static let chol: [(String, Double)] = [("mmol/l", 1), ("mg/dl", 0.02586), ("g/l", 2.586)]
    private static let tg: [(String, Double)] = [("mmol/l", 1), ("mg/dl", 0.01129), ("g/l", 1.129)]
    private static let crea: [(String, Double)] = [("umol/l", 1), ("mg/dl", 88.4), ("mmol/l", 1000)]
    private static let ua: [(String, Double)] = [("umol/l", 1), ("mg/dl", 59.48), ("mmol/l", 1000)]
    private static let bil: [(String, Double)] = [("umol/l", 1), ("mg/dl", 17.1)]
    private static let ure: [(String, Double)] = [("mmol/l", 1), ("mg/dl", 0.1665)]
    private static let hgb: [(String, Double)] = [("g/l", 1), ("g/dl", 10), ("mmol/l", 16.11)]
    private static let mchc: [(String, Double)] = [("g/l", 1), ("g/dl", 10)]
    private static let hct: [(String, Double)] = [("%", 1), ("l/l", 100)]
    private static let fl: [(String, Double)] = [("fl", 1)]
    private static let pg: [(String, Double)] = [("pg", 1)]
    private static let mgL: [(String, Double)] = [("mg/l", 1), ("mg/dl", 10)]

    private static func doanG(_ v: Double) -> Double { v > 300 ? 0.001 : 1 }

    private static func tao() -> [SKDinhNghia] {
        var ds: [SKDinhNghia] = []

        func them(_ ma: String, _ vi: String, _ en: String, ngan: String, nganEn: String? = nil, _ nhom: SKNhomCS, _ donVi: String?,
                  _ alias: [String], _ dat: (SKDinhNghia) -> Void) {
            let d = SKDinhNghia(ma, vi, en, ngan: ngan, nganEn: nganEn, nhom: nhom, donVi: donVi)
            d.aliases = alias.map { tachTu(chuanHoaTen($0)) }.filter { !$0.isEmpty }
            dat(d)
            d.thuTu = ds.count
            ds.append(d)
        }
        /// Bạch cầu từng loại: "%" và "#" dùng chung tên gọi.
        func capBachCau(_ ma: String, _ vi: String, _ en: String, _ tl: (Double, Double), _ sl: (Double, Double), _ alias: [String]) {
            them(ma, "\(vi) % (\(ma)%)", "\(en) % (\(ma)%)", ngan: "\(ma)%", .mau, "%", alias) {
                $0.thap = tl.0; $0.cao = tl.1; $0.quyDoi = phanTram
            }
            them(ma + "#", "\(vi) (\(ma)#)", "\(en) (\(ma)#)", ngan: "\(ma)#", .mau, "G/L", []) {
                $0.thap = sl.0; $0.cao = sl.1; $0.demTeBao = true; $0.quyDoi = demG; $0.doanHeSo = doanG
            }
        }

        // Công thức máu
        them("WBC", "Bạch cầu (WBC)", "White blood cells (WBC)", ngan: "WBC", .mau, "G/L",
             ["wbc", "bach cau", "so luong bach cau", "tong so bach cau", "white blood cell", "white blood cells", "leukocyte",
              "leukocytes", "leucocytes"]) {
            $0.thap = 4; $0.cao = 10; $0.demTeBao = true; $0.quanTrong = true; $0.quyDoi = demG; $0.doanHeSo = doanG
        }
        capBachCau("NEU", "Bạch cầu trung tính", "Neutrophils", (40, 75), (2, 7.5),
                   ["neu", "neut", "neutrophil", "neutrophils", "bach cau trung tinh", "trung tinh", "bach cau da nhan trung tinh", "gran",
                    "gra", "granulocyte", "granulocytes"])
        capBachCau("LYM", "Lympho", "Lymphocytes", (20, 40), (1, 4),
                   ["lym", "lymph", "lymphs", "lympho", "lymphocyte", "lymphocytes", "bach cau lympho", "bach cau lymphocyte"])
        capBachCau("MONO", "Mono", "Monocytes", (2, 10), (0.2, 1),
                   ["mono", "monocyte", "monocytes", "bach cau mono", "bach cau don nhan", "bach cau monocyte"])
        capBachCau("EOS", "Ái toan", "Eosinophils", (0, 6), (0, 0.5),
                   ["eos", "eosinophil", "eosinophils", "bach cau ai toan", "ai toan", "bach cau eosinophil"])
        capBachCau("BASO", "Ái kiềm", "Basophils", (0, 2), (0, 0.2),
                   ["baso", "basos", "basophil", "basophils", "bach cau ai kiem", "ai kiem", "bach cau basophil"])
        them("RBC", "Hồng cầu (RBC)", "Red blood cells (RBC)", ngan: "RBC", .mau, "T/L",
             ["rbc", "hong cau", "so luong hong cau", "red blood cell", "red blood cells", "erythrocyte", "erythrocytes"]) {
            $0.thap = 3.9; $0.cao = 5.8; $0.thapNam = 4.3; $0.caoNam = 5.8; $0.thapNu = 3.9; $0.caoNu = 5.2
            $0.demTeBao = true; $0.quyDoi = demT
            $0.doanHeSo = { $0 > 1000 ? 0.000001 : 1 }
        }
        them("HGB", "Huyết sắc tố (HGB)", "Hemoglobin (HGB)", ngan: "HGB", .mau, "g/L",
             ["hgb", "hb", "hemoglobin", "haemoglobin", "huyet sac to", "luong huyet sac to", "nong do huyet sac to"]) {
            $0.thap = 120; $0.cao = 170; $0.thapNam = 130; $0.caoNam = 170; $0.thapNu = 120; $0.caoNu = 150
            $0.quanTrong = true; $0.quyDoi = hgb
            $0.doanHeSo = { $0 < 25 ? 10 : 1 }
        }
        them("HCT", "Hematocrit (HCT)", "Hematocrit (HCT)", ngan: "HCT", .mau, "%",
             ["hct", "hematocrit", "hematocrite", "haematocrit", "the tich khoi hong cau", "dung tich hong cau", "khoi hong cau"]) {
            $0.thap = 36; $0.cao = 50; $0.thapNam = 40; $0.caoNam = 50; $0.thapNu = 36; $0.caoNu = 46
            $0.quanTrong = true; $0.quyDoi = hct
            $0.doanHeSo = { $0 < 1.5 ? 100 : 1 }
        }
        them("MCV", "Thể tích TB hồng cầu (MCV)", "Mean cell volume (MCV)", ngan: "MCV", .mau, "fL",
             ["mcv", "the tich trung binh hong cau", "the tich hong cau trung binh", "mean corpuscular volume", "mean cell volume"]) {
            $0.thap = 80; $0.cao = 100; $0.quyDoi = fl
        }
        them("MCH", "Lượng HST TB hồng cầu (MCH)", "Mean cell hemoglobin (MCH)", ngan: "MCH", .mau, "pg",
             ["mch", "luong huyet sac to trung binh hong cau", "luong hst trung binh hong cau", "huyet sac to trung binh hong cau",
              "luong huyet sac to trung binh", "luong hst trung binh", "mean corpuscular hemoglobin", "mean cell hemoglobin"]) {
            $0.thap = 27; $0.cao = 32; $0.quyDoi = pg
        }
        them("MCHC", "Nồng độ HST TB hồng cầu (MCHC)", "Mean cell Hb concentration (MCHC)", ngan: "MCHC", .mau, "g/L",
             ["mchc", "nong do huyet sac to trung binh hong cau", "nong do hst trung binh hong cau", "nong do huyet sac to trung binh",
              "nong do hst trung binh", "mean corpuscular hemoglobin concentration", "mean cell hemoglobin concentration",
              "mean corpuscular hemoglobin conc", "mean cell hemoglobin conc"]) {
            $0.thap = 320; $0.cao = 360; $0.quyDoi = mchc
            $0.doanHeSo = { $0 < 50 ? 10 : 1 }
        }
        them("RDW", "Phân bố hồng cầu (RDW-CV)", "Red cell distribution width (RDW-CV)", ngan: "RDW", .mau, "%",
             ["rdw", "rdw cv", "do phan bo hong cau", "dai phan bo kich thuoc hong cau", "do phan bo kich thuoc hong cau",
              "red cell distribution width", "red blood cell distribution width"]) { $0.quyDoi = phanTram }
        them("RDWSD", "Phân bố hồng cầu (RDW-SD)", "Red cell distribution width (RDW-SD)", ngan: "RDW-SD", .mau, "fL", ["rdw sd"]) {
            $0.quyDoi = fl
        }
        them("PLT", "Tiểu cầu (PLT)", "Platelets (PLT)", ngan: "PLT", .mau, "G/L",
             ["plt", "tieu cau", "so luong tieu cau", "platelet", "platelets", "platelet count", "thrombocyte", "thrombocytes"]) {
            $0.thap = 150; $0.cao = 400; $0.demTeBao = true; $0.quanTrong = true; $0.quyDoi = demG
            $0.doanHeSo = { $0 > 2000 ? 0.001 : 1 }
        }
        them("MPV", "Thể tích TB tiểu cầu (MPV)", "Mean platelet volume (MPV)", ngan: "MPV", .mau, "fL",
             ["mpv", "the tich trung binh tieu cau", "the tich tieu cau trung binh", "mean platelet volume"]) { $0.quyDoi = fl }
        them("PDW", "Phân bố tiểu cầu (PDW)", "Platelet distribution width (PDW)", ngan: "PDW", .mau, nil,
             ["pdw", "do phan bo tieu cau", "dai phan bo kich thuoc tieu cau", "do phan bo kich thuoc tieu cau",
              "platelet distribution width"]) { _ in }
        them("PCT", "Thể tích khối tiểu cầu (PCT)", "Plateletcrit (PCT)", ngan: "PCT", .mau, "%",
             ["pct", "the tich khoi tieu cau", "plateletcrit"]) { $0.quyDoi = phanTram }

        // Sốt xuất huyết
        them("NS1", "Dengue NS1Ag", "Dengue NS1 antigen", ngan: "NS1", .dengue, nil,
             ["ns1", "ns1ag", "ns1 ag", "dengue ns1", "dengue ns1ag", "dengue ns1 ag", "khang nguyen ns1", "ns1 antigen",
              "dengue ns1 antigen"]) { $0.dinhTinh = true; $0.quanTrong = true }
        them("DENGUE_IGM", "Dengue IgM", "Dengue IgM", ngan: "IgM", .dengue, nil,
             ["dengue igm", "igm dengue", "anti dengue igm", "khang the igm dengue", "igm", "khang the igm"]) {
            $0.dinhTinh = true; $0.aliasNguCanh = ["igm", "khang the igm"]
        }
        them("DENGUE_IGG", "Dengue IgG", "Dengue IgG", ngan: "IgG", .dengue, nil,
             ["dengue igg", "igg dengue", "anti dengue igg", "khang the igg dengue", "igg", "khang the igg"]) {
            $0.dinhTinh = true; $0.mucDuongTinh = 2; $0.aliasNguCanh = ["igg", "khang the igg"]
        }

        // Gan
        them("AST", "AST (GOT)", "AST (SGOT)", ngan: "AST", .gan, "U/L",
             ["ast", "got", "sgot", "aspartate aminotransferase", "aspartat aminotransferase", "aspartate transaminase"]) {
            $0.thap = 0; $0.cao = 40; $0.nguongTheoDoi = 0.25; $0.nguongRo = 2; $0.quanTrong = true; $0.quyDoi = uL
        }
        them("ALT", "ALT (GPT)", "ALT (SGPT)", ngan: "ALT", .gan, "U/L",
             ["alt", "gpt", "sgpt", "alanine aminotransferase", "alanin aminotransferase", "alanine transaminase"]) {
            $0.thap = 0; $0.cao = 40; $0.nguongTheoDoi = 0.25; $0.nguongRo = 2; $0.quanTrong = true; $0.quyDoi = uL
        }
        them("GGT", "GGT", "GGT", ngan: "GGT", .gan, "U/L",
             ["ggt", "gamma gt", "gama gt", "γgt", "γ gt", "gamma glutamyl transferase", "gamma glutamyl transpeptidase",
              "gamma glutamyltransferase"]) {
            $0.thap = 0; $0.cao = 50; $0.thapNu = 0; $0.caoNu = 32; $0.nguongTheoDoi = 0.25; $0.nguongRo = 2; $0.quyDoi = uL
        }
        them("BIL", "Bilirubin toàn phần", "Total bilirubin", ngan: "Bil TP", nganEn: "T-Bil", .gan, "µmol/L",
             ["bilirubin", "bilirubin toan phan", "bilirubin tp", "bil tp", "t bil", "tbil", "total bilirubin", "bilirubin total"]) {
            $0.thap = 0; $0.cao = 17; $0.nguongTheoDoi = 0.2; $0.nguongRo = 1; $0.quyDoi = bil
        }
        them("BILD", "Bilirubin trực tiếp", "Direct bilirubin", ngan: "Bil TT", nganEn: "D-Bil", .gan, "µmol/L",
             ["bilirubin truc tiep", "bilirubin tt", "bil tt", "d bil", "dbil", "direct bilirubin", "bilirubin direct"]) {
            $0.thap = 0; $0.cao = 5.1; $0.nguongTheoDoi = 0.2; $0.nguongRo = 1; $0.quyDoi = bil
        }

        // Thận
        them("URE", "Urê", "Urea", ngan: "Urê", nganEn: "Urea", .than, "mmol/L", ["ure", "urea", "ure mau", "urea mau", "u re"]) {
            $0.thap = 2.5; $0.cao = 7.5; $0.quyDoi = ure
        }
        them("CREA", "Creatinin", "Creatinine", ngan: "Crea", .than, "µmol/L",
             ["creatinin", "creatinine", "crea", "cre", "creatinin mau", "creatinine mau"]) {
            $0.thap = 44; $0.cao = 106; $0.thapNam = 62; $0.caoNam = 106; $0.thapNu = 44; $0.caoNu = 80
            $0.quanTrong = true; $0.quyDoi = crea
            $0.doanHeSo = { $0 < 20 ? 88.4 : 1 }
        }
        them("UA", "Acid uric", "Uric acid", ngan: "Uric", .than, "µmol/L", ["acid uric", "axit uric", "uric acid", "uric", "a uric"]) {
            $0.thap = 140; $0.cao = 420; $0.thapNam = 200; $0.caoNam = 420; $0.thapNu = 140; $0.caoNu = 340; $0.quyDoi = ua
            $0.doanHeSo = { $0 < 20 ? 59.48 : 1 }
        }

        // Đường huyết
        them("GLU", "Glucose (đường huyết)", "Glucose", ngan: "Glucose", .duong, "mmol/L",
             ["glucose", "glu", "duong huyet", "duong mau", "glucose mau", "glucose doi", "glucose luc doi", "glucose huyet tuong"]) {
            $0.thap = 3.9; $0.cao = 6.4; $0.quanTrong = true; $0.quyDoi = glu
            $0.doanHeSo = { $0 > 35 ? 0.0555 : 1 }
        }
        them("HBA1C", "HbA1c", "HbA1c", ngan: "HbA1c", .duong, "%",
             ["hba1c", "hb a1c", "a1c", "hemoglobin a1c", "haemoglobin a1c", "glycated hemoglobin", "glycosylated hemoglobin"]) {
            $0.thap = 4; $0.cao = 5.6; $0.nguongTheoDoi = 0.15; $0.quanTrong = true; $0.quyDoi = phanTram
        }

        // Mỡ máu
        them("CHOL", "Cholesterol toàn phần", "Total cholesterol", ngan: "Chol", .mo, "mmol/L",
             ["cholesterol", "cholesterol toan phan", "cholesterol tp", "chol", "total cholesterol", "cholesterol total"]) {
            $0.thap = 0; $0.cao = 5.2; $0.nguongRo = 0.2; $0.quanTrong = true; $0.quyDoi = chol
            $0.doanHeSo = { $0 > 25 ? 0.02586 : 1 }
        }
        them("TG", "Triglycerid", "Triglycerides", ngan: "TG", .mo, "mmol/L", ["triglycerid", "triglyceride", "triglycerides", "tg", "trig"]) {
            $0.thap = 0; $0.cao = 1.7; $0.nguongTheoDoi = 0.15; $0.nguongRo = 1; $0.quyDoi = tg
            $0.doanHeSo = { $0 > 30 ? 0.01129 : 1 }
        }
        them("HDL", "HDL-C", "HDL cholesterol", ngan: "HDL", .mo, "mmol/L", ["hdl", "hdl c", "hdl cholesterol", "cholesterol hdl"]) {
            $0.thap = 1; $0.thapNam = 1; $0.thapNu = 1.3; $0.quyDoi = chol
            $0.doanHeSo = { $0 > 25 ? 0.02586 : 1 }
        }
        them("LDL", "LDL-C", "LDL cholesterol", ngan: "LDL", .mo, "mmol/L", ["ldl", "ldl c", "ldl cholesterol", "cholesterol ldl"]) {
            $0.thap = 0; $0.cao = 3.4; $0.nguongRo = 0.3; $0.quanTrong = true; $0.quyDoi = chol
            $0.doanHeSo = { $0 > 25 ? 0.02586 : 1 }
        }

        // Viêm, viêm gan B
        them("CRP", "CRP", "CRP", ngan: "CRP", .viem, "mg/L",
             ["crp", "c reactive protein", "protein c phan ung", "crp hs", "hs crp", "hscrp", "crp dinh luong"]) {
            $0.thap = 0; $0.cao = 5; $0.nguongTheoDoi = 0.2; $0.nguongRo = 3; $0.quyDoi = mgL
        }
        them("HBSAG", "HBsAg (viêm gan B)", "HBsAg (hepatitis B)", ngan: "HBsAg", .viemGanB, nil,
             ["hbsag", "hbs ag", "hbsag test nhanh", "hbsag nhanh", "khang nguyen be mat viem gan b", "hepatitis b surface antigen",
              "hep b surface ag"]) { $0.dinhTinh = true }
        return ds
    }

    // MARK: Chuẩn hoá chữ

    static func boDau(_ s: String) -> String {
        var ra = ""
        for u in s.decomposedStringWithCanonicalMapping.unicodeScalars {
            if u.properties.generalCategory == .nonspacingMark { continue }
            switch u {
            case "đ": ra.append("d")
            case "Đ": ra.append("D")
            default: ra.unicodeScalars.append(u)
            }
        }
        return ra.precomposedStringWithCanonicalMapping
    }

    /// "Số lượng tiểu cầu (PLT)" → "so luong tieu cau plt"; giữ % và # (tách riêng thành một từ).
    static func chuanHoaTen(_ s: String?) -> String {
        guard let s, !s.isEmpty else { return "" }
        var ra = ""
        for ch in boDau(s).lowercased() {
            if ch == "%" || ch == "#" {
                ra += " \(ch) "
            } else {
                ra.append(ch.isLetter || ch.isNumber ? ch : " ")
            }
        }
        return tachTu(ra).joined(separator: " ")
    }

    static func tachTu(_ chuanHoa: String) -> [String] {
        chuanHoa.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    /// "x10^9/L" → "10^9/l", "U/L (37°C)" → "u/l", "µmol/L" → "umol/l", "/mm³" → "/mm3", "K/mcL" → "k/ul".
    static func chuanHoaDonVi(_ s: String?) -> String {
        guard let s, !s.trimmingCharacters(in: .whitespaces).isEmpty else { return "" }
        let mu = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        // "10⁹/L", "x10³/µL": số mũ viết chỉ số trên → "10^9" (làm TRƯỚC khi đổi ³ của "/mm³" thành 3).
        var t = ""
        let kt = Array(s)
        var i = 0
        while i < kt.count {
            if kt[i] == "1", i + 2 < kt.count, kt[i + 1] == "0", mu.contains(kt[i + 2]) {
                t += "10^"
                i += 2
                while i < kt.count, let so = mu.firstIndex(of: kt[i]) {
                    t += String(so)
                    i += 1
                }
            } else {
                t.append(kt[i])
                i += 1
            }
        }
        for (a, b) in [("µ", "u"), ("μ", "u"), ("³", "3"), ("²", "2"), ("×", "x")] { t = t.replacingOccurrences(of: a, with: b) }
        t = boDau(t).lowercased()
        t = SKRx.thay(#"\(.*?\)"#, trong: t, bang: "")
        t = SKRx.thay(#"[\s°]"#, trong: t, bang: "")
        t = SKRx.thay(#"10e(\d+)"#, trong: t, bang: "10^$1")
        t = SKRx.thay(#"10\*(\d+)"#, trong: t, bang: "10^$1")
        t = SKRx.thay(#"^x(?=10)"#, trong: t, bang: "")
        t = SKRx.thay(#"/mcl$"#, trong: t, bang: "/ul")
        t = SKRx.thay(#"/(cumm|cmm)$"#, trong: t, bang: "/mm3")
        t = SKRx.thay(#"^mc(mol|g)"#, trong: t, bang: "u$1")
        return t
    }

    // MARK: Nhận diện tên

    /// Từ báo hiệu một xét nghiệm KHÁC dù cùng tên gốc (nước tiểu, hồng cầu lưới, VLDL, BUN…) — để dạng tự thêm.
    private static let tuLoai: Set<String> = [
        "nieu", "urine", "luoi", "reticulocyte", "reticulocytes", "indirect", "ratio", "nitrogen", "bun", "vldl", "esterase",
        "nucleated", "nrbc", "immature", "clearance", "estimated", "average", "egfr",
    ]

    /// Khớp tên in trên phiếu về chỉ số chuẩn; nil = chỉ số lạ (lưu dạng tự thêm, mã "X:…").
    static func nhanDien(_ tenTrenPhieu: String?, _ donVi: String?, nguCanhDengue: Bool) -> SKDinhNghia? {
        let n = chuanHoaTen(tenTrenPhieu)
        guard !n.isEmpty, let goc = tenTrenPhieu else { return nil }
        let tu = tachTu(n)
        if n.contains("nuoc tieu") || n.contains("gian tiep") || n.contains("non hdl") || tu.contains(where: { tuLoai.contains($0) })
            || (tu.contains("ldl") && tu.contains("hdl")) {
            return nil
        }
        let coNguCanh = nguCanhDengue || n.contains("dengue") || n.contains("sxh") || n.contains("sot xuat huyet") || n.contains("ns1")

        var tot: SKDinhNghia?
        // 1) Mã viết tắt trong ngoặc ("Số lượng tiểu cầu (PLT)") là tín hiệu mạnh nhất.
        for m in SKRx.tim(#"\(([^()]{1,25})\)"#, trong: goc) {
            let trong = tachTu(chuanHoaTen(m[1])).filter { $0 != "%" && $0 != "#" }
            if trong.isEmpty { continue }
            let khoa = trong.joined(separator: " ")
            tot = tatCa.first { d in d.aliases.contains(trong) && (coNguCanh || !d.aliasNguCanh.contains(khoa)) }
            if tot != nil { break }
        }
        // 2) Cụm alias dài nhất xuất hiện trọn từ trong tên ("the tich khoi hong cau" thắng "hong cau").
        if tot == nil {
            var diemTot = 0
            for d in tatCa {
                for a in d.aliases where chuaCum(tu, a) {
                    if !coNguCanh && d.aliasNguCanh.contains(a.joined(separator: " ")) { continue }
                    let diem = a.count * 1000 + a.reduce(0) { $0 + $1.count }
                    if diem > diemTot {
                        diemTot = diem
                        tot = d
                    }
                }
            }
        }
        guard var kq = tot else { return nil }
        // "Số lượng bạch cầu lympho": cụm chung "so luong bach cau" (WBC) dài hơn — loại bạch cầu cụ thể thắng.
        if kq.ma == "WBC",
           let rieng = thuTuCapDem.compactMap({ theoMaDict[$0] }).first(where: { d in d.aliases.contains { chuaCum(tu, $0) } }) {
            kq = rieng
        }
        let dv = chuanHoaDonVi(donVi)
        // Công thức bạch cầu: "#", "absolute" hoặc đơn vị đếm = số lượng tuyệt đối; "%" = tỉ lệ.
        if let maDem = capDem[kq.ma], let dem = theoMaDict[maDem] {
            let coThang = tu.contains("#") || tu.contains("absolute") || tu.contains("abs")
            let coPhanTram = tu.contains("%")
            let laSoLuong = chuaCum(tu, ["so", "luong"])
            if coThang || (!coPhanTram && ((!dv.isEmpty && dv != "%") || laSoLuong)) { kq = dem }
        }
        // "PCT" đơn vị ng/mL là procalcitonin, không phải thể tích khối tiểu cầu.
        if kq.ma == "PCT" && dv.contains("ng") { return nil }
        return kq
    }

    static func chuaCum(_ tu: [String], _ cum: [String]) -> Bool {
        guard !cum.isEmpty, cum.count <= tu.count else { return false }
        for i in 0...(tu.count - cum.count) where Array(tu[i..<(i + cum.count)]) == cum { return true }
        return false
    }

    /// Mã cho chỉ số tự thêm — cùng tên (sau chuẩn hoá) thì cùng mã, nên vẫn vẽ được xu hướng.
    static func maTuDo(_ ten: String) -> String {
        "X:" + String(chuanHoaTen(ten).prefix(36)).trimmingCharacters(in: .whitespaces)
    }

    static func laMaTuDo(_ ma: String) -> Bool { ma.hasPrefix("X:") }

    // MARK: Đơn vị

    /// Hệ số nhân để quy giá trị về đơn vị chuẩn; nil = đơn vị lạ, không quy đổi.
    static func heSoVeChuan(_ d: SKDinhNghia, _ giaTri: Double, _ donVi: String?) -> Double? {
        let dv = chuanHoaDonVi(donVi)
        if dv.isEmpty { return d.doanHeSo?(giaTri) ?? 1 }
        if let chuan = d.donVi, chuanHoaDonVi(chuan) == dv { return 1 }
        return d.quyDoi.first { $0.0 == dv }?.1
    }

    static func thamChieuMacDinh(_ d: SKDinhNghia, _ gioiTinh: String?) -> (Double?, Double?) {
        let g = chuanHoaTen(gioiTinh)
        if g == "nam" && (d.thapNam != nil || d.caoNam != nil) { return (d.thapNam ?? d.thap, d.caoNam ?? d.cao) }
        if g == "nu" && (d.thapNu != nil || d.caoNu != nil) { return (d.thapNu ?? d.thap, d.caoNu ?? d.cao) }
        return (d.thap, d.cao)
    }

    // MARK: Đọc số

    /// true = chấm/phẩy có thể là dấu hàng nghìn ("250.000" tiểu cầu /mm³).
    static func uuTienHangNghin(_ d: SKDinhNghia?, _ donVi: String?) -> Bool {
        guard let d, d.demTeBao else { return false }
        return ["", "/mm3", "/ul", "tb/mm3", "tebao/mm3", "cells/ul", "cells/mm3"].contains(chuanHoaDonVi(donVi))
    }

    /// "4,52" → 4.52; "250.000" (đếm tế bào) → 250000; "1.234,5" → 1234.5. nil nếu không phải số.
    static func docSoChuoi(_ vao: String?, _ uuTienHangNghin: Bool) -> Double? {
        guard var s = vao?.filter({ !$0.isWhitespace }) else { return nil }
        while let c = s.last, c == "." || c == "," { s.removeLast() }
        guard !s.isEmpty else { return nil }
        let soCham = s.filter { $0 == "." }.count
        let soPhay = s.filter { $0 == "," }.count
        if soCham > 0 && soPhay > 0 {
            let chamSau = (s.lastIndex(of: ".") ?? s.startIndex) > (s.lastIndex(of: ",") ?? s.startIndex)
            s = chamSau ? s.replacingOccurrences(of: ",", with: "")
                : s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if soPhay > 0 {
            let laNghin = soPhay > 1 || (uuTienHangNghin && SKRx.khop(#"^\d{1,3},\d{3}$"#, s))
            s = s.replacingOccurrences(of: ",", with: laNghin ? "" : ".")
        } else if soCham > 1 || (soCham == 1 && uuTienHangNghin && SKRx.khop(#"^\d{1,3}\.\d{3}$"#, s)) {
            s = s.replacingOccurrences(of: ".", with: "")
        }
        guard SKRx.khop(#"^[+-]?\d*\.?\d+$"#, s) else { return nil }
        return Double(s)
    }

    static let duongTinh = "duong-tinh"
    static let amTinh = "am-tinh"

    /// Đọc ô kết quả: số (kèm dấu < > nếu có) hoặc định tính dương/âm tính.
    static func docKetQua(_ text: String?, _ uuTienHangNghin: Bool) -> (so: Double?, dinhTinh: String?, dau: String?) {
        guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return (nil, nil, nil) }
        let n = " " + chuanHoaTen(t) + " "
        if SKRx.khop(" (am tinh|negative|neg|khong phat hien|non reactive|nonreactive|not detected|none detected) ", n)
            || SKRx.khop(#"^\(?\s*-\s*\)?$"#, t) {
            return (nil, amTinh, nil)
        }
        if SKRx.khop(" (duong tinh|positive|pos|phat hien|reactive|detected) ", n) || SKRx.khop(#"^\(?\s*\+{1,4}\s*\)?$"#, t) {
            return (nil, duongTinh, nil)
        }
        let dau = SKRx.tim(#"^\s*(<=|>=|≤|≥|<|>)"#, trong: t).first?[1]
        guard let so = SKRx.tim(#"\d[\d.,\s]*\d|\d"#, trong: t).first?[0] else { return (nil, nil, nil) }
        return (docSoChuoi(so, uuTienHangNghin), nil, dau)
    }

    /// "4.0 - 10.0" → (4, 10); "< 40" → (nil, 40); "Nam: 130-170; Nữ: 120-150" → theo giới (không rõ giới: khoảng rộng nhất).
    static func docThamChieu(_ text: String?, _ gioiTinh: String?, _ uuTienHangNghin: Bool) -> (Double?, Double?) {
        guard let text, !text.trimmingCharacters(in: .whitespaces).isEmpty else { return (nil, nil) }
        let t = boDau(text).lowercased()
        let mNam = SKRx.tim(#"\b(?:nam|male|men|m)\b\s*[:=]?\s*([^a-z]*)"#, trong: t).first
        let mNu = SKRx.tim(#"\b(?:nu|female|women|f)\b\s*[:=]?\s*([^a-z]*)"#, trong: t).first
        if let mNam, let mNu {
            let g = chuanHoaTen(gioiTinh)
            let nam = docMotKhoang(mNam[1], uuTienHangNghin)
            let nu = docMotKhoang(mNu[1], uuTienHangNghin)
            if g == "nam" { return nam }
            if g == "nu" { return nu }
            return (gan(nam.0, nu.0, min), gan(nam.1, nu.1, max))
        }
        return docMotKhoang(t, uuTienHangNghin)
    }

    private static func gan(_ a: Double?, _ b: Double?, _ chon: (Double, Double) -> Double) -> Double? {
        guard let a else { return b }
        guard let b else { return a }
        return chon(a, b)
    }

    private static func docMotKhoang(_ t: String, _ uuTien: Bool) -> (Double?, Double?) {
        let so = #"(\d[\d.,]*)"#
        if let m = SKRx.tim(so + #"\s*(?:-|–|—|~|den|toi|to)\s*"# + so, trong: t).first {
            return (docSoChuoi(m[1], uuTien), docSoChuoi(m[2], uuTien))
        }
        if let m = SKRx.tim(#"(?:<=|=<|≤|<)\s*"# + so, trong: t).first { return (nil, docSoChuoi(m[1], uuTien)) }
        if let m = SKRx.tim(#"(?:>=|=>|≥|>)\s*"# + so, trong: t).first { return (docSoChuoi(m[1], uuTien), nil) }
        return (nil, nil)
    }

    static func danhSachChon() -> [SKChiSo] {
        tatCa.map { d in
            SKChiSo(ma: d.ma, ten: d.ten, tenNgan: d.tenNgan, nhom: d.nhom.ten, donVi: d.donVi, dinhTinh: d.dinhTinh,
                    thamChieuThap: PhamVi.nhanXet ? d.thap : nil, thamChieuCao: PhamVi.nhanXet ? d.cao : nil)
        }
    }
}

/// Biểu thức chính quy gọn: nhóm không khớp trả chuỗi rỗng.
enum SKRx {
    private static let khoa = NSLock()
    private static var nho: [String: NSRegularExpression] = [:]

    private static func lay(_ mau: String) -> NSRegularExpression? {
        khoa.lock()
        defer { khoa.unlock() }
        if let r = nho[mau] { return r }
        guard let r = try? NSRegularExpression(pattern: mau) else {
            assertionFailure("Mẫu sai: \(mau)")
            return nil
        }
        nho[mau] = r
        return r
    }

    static func khop(_ mau: String, _ s: String) -> Bool {
        lay(mau)?.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }

    static func tim(_ mau: String, trong s: String) -> [[String]] {
        guard let r = lay(mau) else { return [] }
        return r.matches(in: s, range: NSRange(s.startIndex..., in: s)).map { m in
            (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: s).map { String(s[$0]) } ?? "" }
        }
    }

    static func thay(_ mau: String, trong s: String, bang moi: String) -> String {
        lay(mau)?.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: moi) ?? s
    }
}
