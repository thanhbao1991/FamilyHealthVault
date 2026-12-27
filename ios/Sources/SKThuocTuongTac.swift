import Foundation

enum SKNhomThuoc: CaseIterable {
    case nsaid, chongDong, paracetamol, metamizol, penicillin, cephalosporin, khangHistamin, coMach, corticoid, opioid

    var ten: String {
        switch self {
        case .nsaid: return T("NSAID (giảm đau kháng viêm)", "NSAID (anti-inflammatory)")
        case .chongDong: return T("Chống đông / chống kết tập tiểu cầu", "Blood thinner / antiplatelet")
        case .paracetamol: return T("Paracetamol (hạ sốt giảm đau)", "Paracetamol (fever and pain)")
        case .metamizol: return T("Metamizol (Analgin)", "Metamizole (Analgin)")
        case .penicillin: return T("Kháng sinh nhóm penicillin", "Penicillin antibiotic")
        case .cephalosporin: return T("Kháng sinh nhóm cephalosporin", "Cephalosporin antibiotic")
        case .khangHistamin: return T("Kháng histamin (chống dị ứng)", "Antihistamine")
        case .coMach: return T("Co mạch (chống nghẹt mũi)", "Decongestant")
        case .corticoid: return T("Corticoid", "Corticosteroid")
        case .opioid: return T("Giảm đau gây nghiện nhẹ (codein, tramadol)", "Weak opioid (codeine, tramadol)")
        }
    }
}

/// Tủ thuốc: đoán hoạt chất theo tên thuốc hay gặp ở Việt Nam + nhắc khi trùng hoạt chất / nhóm cần thận trọng / dị ứng đã
/// ghi. CHỈ để nhắc hỏi bác sĩ, dược sĩ. Từ điển theo biệt dược Việt Nam nên cả phần này chỉ chạy khi PhamVi.nhanXet bật.
enum SKThuocTuongTac {
    private static let nhomCuaHoatChat: [String: [SKNhomThuoc]] = {
        var d: [String: [SKNhomThuoc]] = ["paracetamol": [.paracetamol], "aspirin": [.nsaid, .chongDong], "metamizol": [.metamizol]]
        func gan(_ ds: String, _ n: SKNhomThuoc) { for h in ds.components(separatedBy: ",") { d[h] = [n] } }
        gan("ibuprofen,diclofenac,meloxicam,naproxen,celecoxib,piroxicam,etoricoxib,ketoprofen,acid mefenamic,indomethacin,ketorolac", .nsaid)
        gan("warfarin,acenocoumarol,rivaroxaban,apixaban,dabigatran,clopidogrel,ticagrelor,enoxaparin,heparin", .chongDong)
        gan("amoxicillin,ampicillin,penicillin,cloxacillin", .penicillin)
        gan("cefuroxim,cefixim,cefaclor,cefpodoxim,cefdinir,cephalexin,ceftriaxon", .cephalosporin)
        gan("chlorpheniramine,loratadine,desloratadine,cetirizine,levocetirizine,fexofenadine,alimemazin,promethazine,diphenhydramine",
            .khangHistamin)
        gan("phenylephrine,pseudoephedrine", .coMach)
        gan("prednisolone,methylprednisolone,dexamethasone", .corticoid)
        gan("codeine,tramadol", .opioid)
        return d
    }()

    /// "tên = hoạt chất + hoạt chất" — cụm dài khớp trước ("panadol extra" thắng "panadol").
    private static let nguon = """
    paracetamol=paracetamol;acetaminophen=paracetamol;panadol=paracetamol;efferalgan=paracetamol;hapacol=paracetamol
    tylenol=paracetamol;partamol=paracetamol;dopagan=paracetamol;tatanol=paracetamol;sara=paracetamol;biragan=paracetamol
    panadol extra=paracetamol+cafein;hapacol extra=paracetamol+cafein;panadol cam cum=paracetamol+phenylephrine+cafein
    efferalgan codeine=paracetamol+codeine;hapacol codein=paracetamol+codeine
    decolgen=paracetamol+phenylephrine+chlorpheniramine;tiffy=paracetamol+phenylephrine+chlorpheniramine
    coldacmin=paracetamol+chlorpheniramine;ameflu=paracetamol+phenylephrine+dextromethorphan;alaxan=paracetamol+ibuprofen
    ibuprofen=ibuprofen;advil=ibuprofen;brufen=ibuprofen;nurofen=ibuprofen;gofen=ibuprofen
    diclofenac=diclofenac;voltaren=diclofenac;cataflam=diclofenac;meloxicam=meloxicam;mobic=meloxicam
    naproxen=naproxen;naprosyn=naproxen;celecoxib=celecoxib;celebrex=celecoxib;etoricoxib=etoricoxib;arcoxia=etoricoxib
    piroxicam=piroxicam;feldene=piroxicam;ketoprofen=ketoprofen;profenid=ketoprofen;mefenamic=acid mefenamic
    ponstan=acid mefenamic;ketorolac=ketorolac;indomethacin=indomethacin
    aspirin=aspirin;aspegic=aspirin;aspilets=aspirin;acetylsalicylic=aspirin
    metamizol=metamizol;metamizole=metamizol;analgin=metamizol;novalgin=metamizol;dipyrone=metamizol
    warfarin=warfarin;coumadin=warfarin;sintrom=acenocoumarol;acenocoumarol=acenocoumarol;xarelto=rivaroxaban
    rivaroxaban=rivaroxaban;eliquis=apixaban;apixaban=apixaban;pradaxa=dabigatran;dabigatran=dabigatran;plavix=clopidogrel
    clopidogrel=clopidogrel;brilinta=ticagrelor;ticagrelor=ticagrelor;lovenox=enoxaparin;enoxaparin=enoxaparin;heparin=heparin
    augmentin=amoxicillin+acid clavulanic;klamentin=amoxicillin+acid clavulanic;curam=amoxicillin+acid clavulanic
    amoxicillin=amoxicillin;amoxicilin=amoxicillin;clamoxyl=amoxicillin;ospamox=amoxicillin;ampicillin=ampicillin
    penicillin=penicillin;cloxacillin=cloxacillin
    cefuroxim=cefuroxim;cefuroxime=cefuroxim;zinnat=cefuroxim;cefixim=cefixim;cefixime=cefixim;cefaclor=cefaclor
    cefpodoxim=cefpodoxim;cefdinir=cefdinir;cephalexin=cephalexin;cefalexin=cephalexin;ceftriaxon=ceftriaxon;ceftriaxone=ceftriaxon
    chlorpheniramine=chlorpheniramine;clorpheniramin=chlorpheniramine;chlorpheniramin=chlorpheniramine
    loratadin=loratadine;loratadine=loratadine;clarityne=loratadine;desloratadin=desloratadine;desloratadine=desloratadine
    aerius=desloratadine;cetirizin=cetirizine;cetirizine=cetirizine;zyrtec=cetirizine;levocetirizin=levocetirizine
    levocetirizine=levocetirizine;xyzal=levocetirizine;fexofenadin=fexofenadine;fexofenadine=fexofenadine;telfast=fexofenadine
    theralene=alimemazin;alimemazin=alimemazin;phenergan=promethazine;promethazin=promethazine;promethazine=promethazine
    diphenhydramin=diphenhydramine;diphenhydramine=diphenhydramine
    phenylephrin=phenylephrine;phenylephrine=phenylephrine;pseudoephedrin=pseudoephedrine;pseudoephedrine=pseudoephedrine
    prednisolon=prednisolone;prednisolone=prednisolone;medrol=methylprednisolone;methylprednisolon=methylprednisolone
    methylprednisolone=methylprednisolone;dexamethason=dexamethasone;dexamethasone=dexamethasone
    codein=codeine;codeine=codeine;tramadol=tramadol
    """

    private static let tuDien: [(tu: [String], hoatChat: [String])] = {
        var ds: [(tu: [String], hoatChat: [String])] = []
        for muc in nguon.components(separatedBy: CharacterSet(charactersIn: ";\n")) {
            let p = muc.components(separatedBy: "=")
            guard p.count == 2 else { continue }
            ds.append((SKDanhMuc.tachTu(SKDanhMuc.chuanHoaTen(p[0])), p[1].components(separatedBy: "+")))
        }
        return ds.sorted { a, b in
            if a.tu.count != b.tu.count { return a.tu.count > b.tu.count }
            return a.tu.joined().count > b.tu.joined().count
        }
    }()

    /// "Panadol Extra 500mg" → paracetamol, cafein. Rỗng = không biết.
    static func doanHoatChat(_ tenThuoc: String?) -> [String] {
        guard PhamVi.nhanXet else { return [] }
        let tu = SKDanhMuc.tachTu(SKDanhMuc.chuanHoaTen(tenThuoc))
        return tuDien.first { SKDanhMuc.chuaCum(tu, $0.tu) }?.hoatChat ?? []
    }

    /// Hoạt chất của một thuốc: ô người dùng nhập (quy về tên chuẩn nếu biết), trống thì đoán theo tên.
    static func hoatChatCua(_ t: SKThuoc) -> [String] {
        var ds: [String] = []
        for muc in (t.hoatChat ?? "").components(separatedBy: CharacterSet(charactersIn: ",;+")) {
            let n = SKDanhMuc.chuanHoaTen(muc)
            if n.isEmpty { continue }
            let doan = doanHoatChat(n)
            ds += doan.isEmpty ? [n] : doan
        }
        if ds.isEmpty { ds = doanHoatChat(t.tenThuoc) }
        return khongTrung(ds)
    }

    static func nhomCua(_ hoatChat: [String]) -> [SKNhomThuoc] {
        guard PhamVi.nhanXet else { return [] }
        return khongTrung(hoatChat.flatMap { nhomCuaHoatChat[$0] ?? [] })
    }

    static func dangDung(_ t: SKThuoc, _ homNay: Date) -> Bool {
        if let bd = SKNgay.doc(t.ngayBatDau), SKNgay.soNgay(tu: homNay, den: bd) > 0 { return false }
        if let kt = SKNgay.doc(t.ngayKetThuc), SKNgay.soNgay(tu: homNay, den: kt) < 0 { return false }
        return true
    }

    private static func khongTrung<X: Equatable>(_ ds: [X]) -> [X] {
        var ra: [X] = []
        for x in ds where !ra.contains(x) { ra.append(x) }
        return ra
    }

    private typealias Muc = (thuoc: SKThuoc, hoatChat: [String], nhom: [SKNhomThuoc])

    /// Nhắc trên các thuốc ĐANG dùng của một người.
    static func kiemTra(_ thuocs: [SKThuoc], diUng: String?, nghiSotXuatHuyet: Bool, tieuCauThap: Bool, homNay: Date) -> [SKCanhBaoThuoc] {
        guard PhamVi.nhanXet else { return [] }
        let dang: [Muc] = thuocs.filter { dangDung($0, homNay) }.map { t in
            let h = hoatChatCua(t)
            return (t, h, nhomCua(h))
        }
        var ds: [SKCanhBaoThuoc] = []
        func them(_ mucDo: Int, _ tieuDe: String, _ noiDung: String, _ cac: [SKThuoc]) {
            ds.append(SKCanhBaoThuoc(mucDo: mucDo, tieuDe: tieuDe, noiDung: noiDung, thuocIds: cac.compactMap(\.id)))
        }

        // 1) Trùng hoạt chất.
        for h in khongTrung(dang.flatMap(\.hoatChat)) {
            let cac = dang.filter { $0.hoatChat.contains(h) }.map(\.thuoc)
            guard cac.count >= 2 else { continue }
            let para = h == "paracetamol"
            let ten = noiTen(cac)
            them(para ? 4 : 3, T("Trùng hoạt chất \(h)", "Same ingredient: \(h)"),
                 T("\(ten) cùng chứa \(h) — dùng chung dễ quá liều.", "\(ten) both contain \(h) — taking them together risks an overdose.")
                    + (para ? T(" Quá liều paracetamol có thể gây tổn thương gan.", " Too much paracetamol can damage the liver.") : "")
                    + T(" Hỏi bác sĩ/dược sĩ trước khi dùng cùng lúc.", " Ask a doctor or pharmacist first."), cac)
        }

        // 2) Cùng nhóm, khác hoạt chất.
        func haiThuocCungNhom(_ nhom: SKNhomThuoc, _ mucDo: Int, _ tieuDe: String, _ hau: String) {
            let trong = dang.filter { $0.nhom.contains(nhom) }
            let khac = Set(trong.flatMap(\.hoatChat).filter { nhomCuaHoatChat[$0]?.contains(nhom) == true })
            guard trong.count >= 2, khac.count >= 2 else { return }
            them(mucDo, tieuDe, noiTen(trong.map(\.thuoc)) + " — " + hau, trong.map(\.thuoc))
        }
        haiThuocCungNhom(.nsaid, 3, T("Hai thuốc giảm đau kháng viêm (NSAID) dùng chung", "Two anti-inflammatory painkillers (NSAIDs) together"),
                         T("tăng nguy cơ viêm loét, xuất huyết dạ dày. Hỏi bác sĩ/dược sĩ.", "higher risk of stomach ulcers and bleeding. Ask a doctor or pharmacist."))
        haiThuocCungNhom(.khangHistamin, 2, T("Hai thuốc kháng histamin dùng chung", "Two antihistamines together"),
                         T("dễ buồn ngủ, khô miệng. Hỏi dược sĩ trước khi dùng chung.", "may cause drowsiness and dry mouth. Ask a pharmacist first."))
        haiThuocCungNhom(.coMach, 2, T("Hai thuốc co mạch (chống nghẹt mũi) dùng chung", "Two decongestants together"),
                         T("dễ tăng huyết áp, hồi hộp. Hỏi dược sĩ.", "may raise blood pressure and heart rate. Ask a pharmacist."))

        let nsaid = dang.filter { $0.nhom.contains(.nsaid) }.map(\.thuoc)
        let chongDong = dang.filter { $0.nhom.contains(.chongDong) && !$0.hoatChat.contains("aspirin") }.map(\.thuoc)
        if !nsaid.isEmpty && !chongDong.isEmpty {
            them(4, T("Thuốc kháng viêm dùng cùng thuốc chống đông", "Anti-inflammatory with a blood thinner"),
                 T("\(noiTen(nsaid)) cùng \(noiTen(chongDong)) — tăng nguy cơ chảy máu. Hỏi bác sĩ ngay.",
                   "\(noiTen(nsaid)) with \(noiTen(chongDong)) — higher bleeding risk. Ask your doctor now."), nsaid + chongDong)
        }

        // 3) Đang nghi sốt xuất huyết / tiểu cầu thấp: tránh NSAID, aspirin, metamizol.
        if nghiSotXuatHuyet || tieuCauThap {
            let tranh = dang.filter { $0.nhom.contains(.nsaid) || $0.nhom.contains(.metamizol) }.map(\.thuoc)
            if !tranh.isEmpty {
                let ten = noiTen(tranh)
                them(4, nghiSotXuatHuyet ? T("Đang nghi sốt xuất huyết: tránh \(ten)", "Possible dengue: avoid \(ten)")
                        : T("Tiểu cầu thấp: tránh \(ten)", "Low platelets: avoid \(ten)"),
                     T("Không tự dùng aspirin, ibuprofen, các thuốc giảm đau kháng viêm NSAID và Analgin (metamizol) vì làm tăng nguy cơ xuất huyết. Hạ sốt theo chỉ định của bác sĩ.",
                       "Do not self-medicate with aspirin, ibuprofen, other NSAIDs or Analgin (metamizole): they raise the risk of bleeding. Treat fever as your doctor advises."), tranh)
            }
        }

        // 4) Dị ứng đã ghi trong hồ sơ.
        let nDiUng = SKDanhMuc.chuanHoaTen(diUng)
        if !nDiUng.isEmpty, let diUng {
            for m in dang {
                let lyDo = khongTrung(lyDoDiUng(m, nDiUng))
                if lyDo.isEmpty { continue }
                let ghi = diUng.trimmingCharacters(in: .whitespacesAndNewlines)
                let ke = lyDo.joined(separator: ", ")
                them(4, T("Hồ sơ ghi dị ứng liên quan tới \(m.thuoc.tenThuoc)", "Recorded allergy related to \(m.thuoc.tenThuoc)"),
                     T("Dị ứng đã ghi: \"\(ghi)\" (\(ke)). Kiểm tra lại với bác sĩ/dược sĩ trước khi dùng.",
                       "Recorded allergy: \"\(ghi)\" (\(ke)). Check with a doctor or pharmacist before using it."), [m.thuoc])
            }
        }
        return [4, 3, 2].flatMap { muc in ds.filter { $0.mucDo == muc } }
    }

    private static func lyDoDiUng(_ m: Muc, _ nDiUng: String) -> [String] {
        let tu = SKDanhMuc.tachTu(nDiUng)
        var lyDo = m.hoatChat.filter { SKDanhMuc.chuaCum(tu, SKDanhMuc.tachTu($0)) }
        if let dau = SKDanhMuc.tachTu(SKDanhMuc.chuanHoaTen(m.thuoc.tenThuoc)).first, dau.count >= 4, tu.contains(dau) {
            lyDo.append(m.thuoc.tenThuoc)
        }
        if m.nhom.contains(.nsaid) && (tu.contains("nsaid") || nDiUng.contains("khang viem") || nDiUng.contains("aspirin")) {
            lyDo.append(T("nhóm NSAID", "NSAID group"))
        }
        if m.nhom.contains(.penicillin)
            && (tu.contains("penicillin") || nDiUng.contains("beta lactam") || tu.contains("amoxicillin") || tu.contains("augmentin")) {
            lyDo.append(T("nhóm penicillin", "penicillin group"))
        }
        if m.nhom.contains(.cephalosporin) && (nDiUng.contains("cephalosporin") || nDiUng.contains("cef")) {
            lyDo.append(T("nhóm cephalosporin", "cephalosporin group"))
        }
        return lyDo
    }

    private static func noiTen(_ ds: [SKThuoc]) -> String {
        guard let cuoi = ds.last else { return "" }
        if ds.count == 1 { return cuoi.tenThuoc }
        return ds.dropLast().map(\.tenThuoc).joined(separator: ", ") + T(" và ", " and ") + cuoi.tenThuoc
    }
}
