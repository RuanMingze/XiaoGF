import Foundation

/* 日期键必须与后端一致，否则「今天做了几件事」「连击第几天」两边对不上。
   后端 todayKey() 的实现是 new Date(ts + 8h).toISOString().slice(0,10)，
   等价于固定用 UTC+8 切日；中国无夏令时，直接用 Asia/Shanghai 时区
   格式化得到同一天的字符串。 */
enum DayKey {
    private static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!
        cal.locale = Locale(identifier: "zh_CN")
        return cal
    }()

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func today() -> String { formatter.string(from: Date()) }

    static func key(for date: Date) -> String { formatter.string(from: date) }

    static func date(from key: String) -> Date? { formatter.date(from: key) }

    /// 与后端 weekKeyOf 一致：返回该日所在周的周一。
    static func weekKey(of key: String) -> String {
        guard let day = date(from: key) else { return key }
        var cal = calendar
        cal.firstWeekday = 2
        let weekday = cal.component(.weekday, from: day)
        let back = (weekday + 5) % 7
        guard let monday = cal.date(byAdding: .day, value: -back, to: day) else { return key }
        return formatter.string(from: monday)
    }

    static func shift(_ key: String, by days: Int) -> String {
        guard let day = date(from: key), let moved = calendar.date(byAdding: .day, value: days, to: day) else {
            return key
        }
        return formatter.string(from: moved)
    }

    /// 记录列表里用的短标签：今天 / 昨天 / 12月5日。
    static func display(_ key: String) -> String {
        let today = today()
        if key == today { return "今天" }
        if key == shift(today, by: -1) { return "昨天" }
        if key == shift(today, by: -2) { return "前天" }
        guard let day = date(from: key) else { return key }
        let comp = calendar.dateComponents([.month, .day], from: day)
        return "\(comp.month ?? 0)月\(comp.day ?? 0)日"
    }

    /// 现在距今多久，用于记录时间轴右侧。
    static func clock(_ milliseconds: Int64) -> String {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "HH:mm"
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(milliseconds) / 1000))
    }
}
