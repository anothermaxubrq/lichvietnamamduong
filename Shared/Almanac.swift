import Foundation

/// Các mục xem ngày in trên lịch bloc: giờ hoàng đạo, hành, sao, trực.
/// Đã đối chiếu với tờ lịch in ngày 1/1/2027 và lịch vạn niên của quantrimang.com (xem `AlmanacTests`).
extension DayInfo {
    private var dayCycle: Int { Self.mod(day.jdn + 49, 60) }

    /// Can chi của giờ Tý, giờ mở đầu một ngày.
    var canChiFirstHour: String { Self.can[(dayCycle % 10) * 2 % 10] + " Tý" }

    /// Sáu giờ hoàng đạo, tính theo chi của ngày; hai ngày xung nhau như Tý và Ngọ thì giống nhau.
    var goodHours: [String] {
        let table = ["110100101100", "001101001011", "110011010010", "101100110100", "001011001101", "010010110011"]
        return zip(Self.chi, table[dayCycle % 12 % 6]).filter { $0.1 == "1" }.map(\.0)
    }

    /// Hành của ngày theo nạp âm, hai ngày liền nhau chung một hành.
    var element: String {
        let table = Array("KHMTKHWTKMWTHMWKHMTKHWTKMWTHMW")
        return ["K": "Kim", "H": "Hỏa", "M": "Mộc", "T": "Thổ", "W": "Thủy"][table[dayCycle / 2]]!
    }

    /// Một trong 28 sao, mỗi ngày một sao.
    var star: String {
        let names = ["Giác", "Cang", "Đê", "Phòng", "Tâm", "Vĩ", "Cơ", "Đẩu", "Ngưu", "Nữ", "Hư", "Nguy", "Thất", "Bích",
                     "Khuê", "Lâu", "Vị", "Mão", "Tất", "Chủy", "Sâm", "Tỉnh", "Quỷ", "Liễu", "Tinh", "Trương", "Dực", "Chẩn"]
        return names[Self.mod(day.jdn + 11, 28)]
    }

    /// Một trong 12 trực: chi của ngày so với chi của tháng, tháng ở đây tính theo tiết khí.
    var officer: String {
        let month = ((AmLich.solarTerm(on: day.jdn) + 3) % 24) / 2 + 2
        return ["Kiến", "Trừ", "Mãn", "Bình", "Định", "Chấp", "Phá", "Nguy", "Thành", "Thu", "Khai", "Bế"][Self.mod(dayCycle % 12 - month, 12)]
    }

    /// Tiết khí đang ở trong đó.
    var term: String { Self.termNames[AmLich.solarTerm(on: day.jdn)] }

    var weekdayEnglish: String { ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][day.weekday] }
    /// "Tháng Mười Một (Đ)": tháng đủ 30 ngày, (T) là tháng thiếu.
    var lunarMonthSized: String { lunarMonth + (lunar.monthLength == 30 ? " (Đ)" : " (T)") }
}
