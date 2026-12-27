import XCTest

/// Đi một vòng app như người dùng thật, cả hai tiếng; ảnh từng bước ở /tmp/cham/<tiếng>-<n>-<tên>.png (dùng luôn làm ảnh store).
final class DiMotVongTests: XCTestCase {
    private var app = XCUIApplication()
    private var tieng = ""
    private var buoc = 0

    func testViet() { diMotVong("vi", "vi_VN") }
    func testAnh() { diMotVong("en", "en_US") }

    /// Máy mới chưa có gì: phải thấy ngay chỗ nhập dữ liệu từ máy cũ và mở được màn chọn tệp.
    func testMayMoi() {
        continueAfterFailure = false
        tieng = "vi"
        buoc = 100
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(vi)", "-AppleLocale", "vi_VN", "-fhvtest.xoa", "YES", "-fhv.khoa", "NO"]
        app.launch()
        cham(app.buttons["Tôi đã hiểu, bắt đầu"])
        cho(app.buttons["Nhập dữ liệu từ máy khác"])
        sleep(1)
        chup("may-moi")
        app.buttons["Nhập dữ liệu từ máy khác"].tap()
        sleep(5)
        chup("chon-tep")
    }

    private func diMotVong(_ t: String, _ vung: String) {
        continueAfterFailure = false
        tieng = t
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(t))", "-AppleLocale", vung, "-fhvtest.xoa", "YES", "-fhv.khoa", "NO"]
        app.launch()
        cham(app.buttons[c("Xem thử với dữ liệu mẫu", "Explore with sample data")], chup: "chao")
        cho(app.buttons["tab-tongQuan"])
        cham(app.buttons[c("Bố", "Dad")].firstMatch)
        sleep(2)
        chup("tong-quan")

        tab("hoSo")
        chup("ho-so")
        cham(app.staticTexts[c("Khám sức khoẻ định kỳ", "Routine check-up")].firstMatch)
        cho(app.staticTexts[c("Ảnh phiếu", "Report photos")].firstMatch)
        sleep(1)
        chup("lan-kham")
        ve()

        tab("xuHuong")
        chup("xu-huong")
        cham(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "LDL")).firstMatch)
        sleep(2)
        chup("xu-huong-ldl")
        ve()

        tab("theoDoi")
        chup("nhat-ky")
        ghiNhatKy()
        cham(app.buttons[c("Tủ thuốc", "Medicines")].firstMatch)
        chup("thuoc")
        themThuoc()
        cham(app.buttons[c("Tiêm chủng", "Vaccines")].firstMatch)
        chup("tiem")

        tab("them")
        chup("them")
        for ten in [c("Thẻ khẩn cấp", "Emergency card"), c("Nhắc hẹn & thông báo", "Reminders"), c("Sao lưu & chuyển máy", "Backup & transfer"),
                    c("Cài đặt", "Settings"), c("Nguồn tham khảo", "Medical sources"), c("Giới thiệu & lưu ý", "About & disclaimer")] {
            let nut = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ten)).firstMatch
            if !nut.waitForExistence(timeout: 10) || !nut.isHittable { app.swipeDown() }
            cham(nut)
            sleep(1)
            chup("muc")
            ve()
        }
        let baoCao = app.buttons[c("Tạo báo cáo của Bố", "Create report for Dad")]
        for _ in 0..<4 where !baoCao.isHittable { app.swipeUp() }
        cham(baoCao)
        cho(app.buttons[c("Đóng", "Close")].firstMatch)
        sleep(3)
        chup("bao-cao")
        cham(app.buttons[c("Đóng", "Close")].firstMatch)

        themNguoi()
        boSungHoSo()
        lanKhamNhapTay()
    }

    private func ghiNhatKy() {
        cham(app.buttons[c("Ghi nhật ký (nhiệt độ, triệu chứng)", "Add a diary entry")])
        let o = app.textFields.firstMatch
        cham(o)
        o.typeText(c("38,5", "101.3"))
        chup("ghi-nhat-ky")
        cham(app.buttons[c("Lưu", "Save")])
        // Ở Việt Nam sốt cao có thể hiện hộp nhắc; đóng nếu có.
        let hieu = app.buttons[c("Đã hiểu", "OK")]
        if hieu.waitForExistence(timeout: 4) { hieu.tap() }
        cho(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", c("38,5°C", "101.3°F"))).firstMatch)
        chup("nhat-ky-sau")
    }

    private func themThuoc() {
        cham(app.buttons[c("Thêm thuốc", "Add a medicine")].firstMatch)
        let o = app.textFields.firstMatch
        cham(o)
        o.typeText("Panadol")
        sleep(2)
        chup("them-thuoc")
        cham(app.buttons[c("Lưu", "Save")])
        cho(app.staticTexts["Panadol"].firstMatch)
    }

    private func themNguoi() {
        tab("tongQuan")
        cham(app.buttons[c("Tuỳ chọn", "Options")])
        cham(app.buttons[c("Thêm thành viên", "Add a person")])
        let o = app.textFields.firstMatch
        cham(o)
        o.typeText("Zoe Test")
        chup("them-nguoi")
        cham(app.buttons[c("Lưu", "Save")])
        cho(app.buttons["Zoe Test"].firstMatch)
        sleep(1)
        chup("nguoi-moi")
    }

    /// Zoe chưa có cân nặng: ghi cân nặng vào nhật ký thì app hỏi thêm vào hồ sơ.
    private func boSungHoSo() {
        tab("theoDoi")
        cham(app.buttons[c("Ghi nhật ký (nhiệt độ, triệu chứng)", "Add a diary entry")])
        let o = app.textFields[c("Cân nặng", "Weight")]
        cham(o)
        o.typeText(c("52", "115"))
        cham(app.buttons[c("Lưu", "Save")])
        cho(app.buttons[c("Thêm vào hồ sơ", "Add to profile")])
        sleep(1)
        chup("bo-sung-ho-so")
        cham(app.buttons[c("Thêm vào hồ sơ", "Add to profile")])
        cho(app.buttons["tab-tongQuan"])
        sleep(1)
        tab("tongQuan")
        chup("sau-bo-sung")
    }

    private func lanKhamNhapTay() {
        cham(app.buttons[c("Bố", "Dad")].firstMatch)
        tab("hoSo")
        cham(app.buttons[c("Thêm lần khám (quét phiếu / nhập tay)", "Add a visit (scan or type)")])
        cham(app.buttons[c("Nhập tay", "Enter by hand")])
        cho(app.buttons[c("Lưu", "Save")])
        chup("nhap-tay")
        cham(app.buttons[c("Huỷ", "Cancel")].firstMatch)
    }

    // MARK: Phụ

    private func c(_ vi: String, _ en: String) -> String { tieng == "vi" ? vi : en }

    private func tab(_ t: String) {
        cham(app.buttons["tab-\(t)"])
        sleep(2)
    }

    private func ve() {
        cham(app.navigationBars.buttons.element(boundBy: 0))
        sleep(1)
    }

    /// Máy ảo trên runner Intel chậm: chờ tới một phút.
    private func cho(_ e: XCUIElement, _ dong: UInt = #line) {
        for _ in 0..<12 {
            if e.waitForExistence(timeout: 5) { return }
            let hop = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch   // hộp xin quyền của iOS
            if hop.exists { chup("hop-he-thong"); hop.buttons.element(boundBy: 1).tap() }
        }
        chup("HONG")
        print("CÁC NÚT:", app.buttons.allElementsBoundByIndex.map(\.label), "CHỮ:", app.staticTexts.allElementsBoundByIndex.prefix(60).map(\.label))
        XCTFail("Không thấy \(e)", line: dong)
    }

    private func cham(_ e: XCUIElement, chup ten: String? = nil, _ dong: UInt = #line) {
        cho(e, dong)
        if let ten { chup(ten) }
        for _ in 0..<5 where !e.isHittable { app.swipeUp() }
        e.tap()
    }

    private func chup(_ ten: String) {
        buoc += 1
        let u = URL(fileURLWithPath: String(format: "/tmp/cham/%@-%02d-%@.png", tieng, buoc, ten))
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: u)
    }
}
