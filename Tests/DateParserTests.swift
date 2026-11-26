import Foundation

@main
struct DateParserTests {
    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let parser = DateParser(calendar: calendar)

        func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
        }

        let now = date(2026, 11, 26, 14, 5)
        let cases: [(String, Date?)] = [
            ("明天下午 15:00 ~ 15:30", date(2026, 11, 27, 15, 0)),
            ("线上会议  明天下午３：３０～４：００", date(2026, 11, 27, 15, 30)),
            ("明天下午 3–4 点", date(2026, 11, 27, 15, 0)),
            ("明天下午三点一刻", date(2026, 11, 27, 15, 15)),
            ("明晚八点半", date(2026, 11, 27, 20, 30)),
            ("明天上午十点二十分", date(2026, 11, 27, 10, 20)),
            ("明天下午三点三分", date(2026, 11, 27, 15, 3)),
            ("明天", date(2026, 11, 27, 9, 0)),
            ("後天", date(2026, 11, 28, 9, 0)),
            ("今天 08:00", date(2026, 11, 26, 8, 0)),
            ("09:00", date(2026, 11, 27, 9, 0)),
            ("星期四上午九点", date(2026, 12, 3, 9, 0)),
            ("下周一 18:00", date(2026, 11, 30, 18, 0)),
            ("30 分钟后休息", date(2026, 11, 26, 14, 35)),
            ("两个小时后", date(2026, 11, 26, 16, 5)),
            ("2026-12-01 18:00", date(2026, 12, 1, 18, 0)),
            ("2027年1月9日晚上八点", date(2027, 1, 9, 20, 0)),
            ("1月5日 18:00", date(2027, 1, 5, 18, 0)),
            ("2/29 上午十点", date(2028, 2, 29, 10, 0)),
            ("2027-02-29 15:00", nil),
            ("11月31日", nil),
            ("明天 27:00", nil),
            ("明天下午 15:99", nil),
            ("下次开会", nil)
        ]
        for (input, expected) in cases {
            let result = parser.parse(input, now: now)
            precondition(result == expected, "\(input): got \(String(describing: result)), expected \(String(describing: expected))")
        }

        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let dstParser = DateParser(calendar: calendar)
        precondition(dstParser.parse("2026-03-08 02:30", now: now) == nil)
        print("\(cases.count + 1) date parser cases passed")
    }
}
