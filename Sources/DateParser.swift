import Foundation

struct DateParser {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }()

    private static let numerals = "0零〇1一2二两3三4四5五6六7七8八9九"
    private static let numberPattern = "[0-9零〇一二两三四五六七八九十]{1,3}"
    private static let timePattern =
        #"(?<![0-9:])([0-9]{1,2})\s*:\s*([0-9]{1,2})(?![0-9:])|("# + numberPattern +
        #")\s*(?:点|時|时)(?:\s*(半|一刻|三刻)|\s*([0-9零〇一二两三四五六七八九十]{1,3})\s*分)?|"# +
        #"(?<![0-9])("# + numberPattern + #")(?=\s*[~至到–—-]\s*"# + numberPattern + #"\s*(?:点|時|时))"#
    private static let fullDate = #"(?:^|(?<![0-9]))([0-9]{4})\s*(?:年|[-/.])\s*([0-9]{1,2})\s*(?:月|[-/.])\s*([0-9]{1,2})(?:日|号)?(?![0-9])"#
    private static let monthDay = #"(?<![0-9/.-])("# + numberPattern +
        #")\s*月\s*("# + numberPattern + #")(?:日|号)?(?![0-9零〇一二两三四五六七八九十])|(?<![0-9/.-])([0-9]{1,2})/([0-9]{1,2})(?![0-9/.-])"#
    private static let modifiers = "凌晨|早上|上午|中午|下午|傍晚|晚上"
    private static let week = #"(上|本|这|下下|下)?(?:周|星期|礼拜)([一二三四五六日天])"#
    private static let relativeDay = "大后天|后天|明天|今天|大前天|前天|昨天|今晚|明晚|今早|明早|今午|明午"
    private static let interval = "(" + numberPattern + #")\s*(?:个\s*)?(分钟|小时|天)\s*(?:之)?后"#

    func parse(_ source: String, now: Date = .now) -> Date? {
        let today = calendar.startOfDay(for: now)
        let text = source.folding(options: [.widthInsensitive], locale: nil)
            .replacingOccurrences(of: "後", with: "后")
            .replacingOccurrences(of: "點", with: "点")
            .replacingOccurrences(of: "鐘", with: "钟")
            .replacingOccurrences(of: "週", with: "周")
            .replacingOccurrences(of: "這", with: "这")
            .replacingOccurrences(of: "號", with: "号")
            .replacingOccurrences(of: "兩", with: "两")
            .components(separatedBy: .newlines).joined(separator: " ")

        if let offset = match(Self.interval, in: text), let amount = number(offset[1]) {
            switch offset[2] {
            case "分钟": return now.addingTimeInterval(Double(amount) * 60)
            case "小时": return now.addingTimeInterval(Double(amount) * 3600)
            default: return calendar.date(byAdding: .day, value: amount, to: now)
            }
        }

        var day = today
        var remainder = text
        var advanceIfPast = false
        var bareWeekday = false
        var hasDate = true
        var combinedModifier = ""
        var partialDate: (month: Int, day: Int)?

        if let parts = match(Self.fullDate, in: text) {
            guard let year = Int(parts[1]), let month = Int(parts[2]), let date = Int(parts[3]),
                  let exactDay = exactDate(year, month, date) else { return nil }
            day = exactDay
            remainder = removing(parts[0], from: text)
        } else if let parts = match(Self.monthDay, in: text) {
            guard let month = number(parts[1].isEmpty ? parts[3] : parts[1]),
                  let date = number(parts[2].isEmpty ? parts[4] : parts[2]) else { return nil }
            partialDate = (month, date)
            remainder = removing(parts[0], from: text)
        } else if let parts = match(Self.relativeDay, in: text) {
            let offsets = ["大前天": -3, "前天": -2, "昨天": -1, "今天": 0, "明天": 1, "后天": 2, "大后天": 3]
            let offset = offsets[parts[0]] ?? (parts[0].hasPrefix("明") ? 1 : 0)
            guard let relative = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            day = relative
            remainder = removing(parts[0], from: text)
            if parts[0].hasSuffix("晚") { combinedModifier = "晚上" }
            if parts[0].hasSuffix("早") { combinedModifier = "早上" }
            if parts[0].hasSuffix("午") { combinedModifier = "中午" }
        } else if let parts = match(Self.week, in: text) {
            let weekdays = ["日": 1, "天": 1, "一": 2, "二": 3, "三": 4, "四": 5, "五": 6, "六": 7]
            let weekday = weekdays[parts[2], default: 1]
            let todayWeekday = calendar.component(.weekday, from: today)
            let weekOffsets = ["上": -7, "下": 7, "下下": 14]
            let offset = (weekday + 5) % 7 - (todayWeekday + 5) % 7 + weekOffsets[parts[1], default: 0]
            guard let relative = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            day = relative
            remainder = removing(parts[0], from: text)
            bareWeekday = parts[1].isEmpty
        } else {
            hasDate = false
            advanceIfPast = true
        }

        let time = match(Self.timePattern, in: remainder)
        let prefix = time.flatMap { remainder.range(of: $0[0]).map { String(remainder[..<$0.lowerBound]) } } ?? remainder
        let modifier = match(Self.modifiers + #"(?!.*(?:"# + Self.modifiers + "))", in: prefix)?.first ?? combinedModifier

        let hour: Int
        let minute: Int
        if let time {
            let hourText = time[1].isEmpty ? (time[3].isEmpty ? time[6] : time[3]) : time[1]
            guard let parsedHour = number(hourText) else { return nil }
            switch modifier {
            case "中午":
                hour = (1...2).contains(parsedHour) ? parsedHour + 12 : parsedHour
            case "下午", "傍晚", "晚上":
                hour = (1...11).contains(parsedHour) ? parsedHour + 12 : parsedHour
            case "凌晨", "早上", "上午":
                guard parsedHour <= 12 else { return nil }
                hour = parsedHour == 12 ? 0 : parsedHour
            default:
                hour = parsedHour
            }
            if !time[2].isEmpty {
                minute = Int(time[2]) ?? -1
            } else if !time[5].isEmpty {
                minute = number(time[5]) ?? -1
            } else {
                minute = ["半": 30, "一刻": 15, "三刻": 45][time[4], default: 0]
            }
        } else {
            guard hasDate || !modifier.isEmpty else { return nil }
            guard match(#"[0-9]\s*[:：]|[0-9一二三四五六七八九十]{4,}(?:点|时|時)"#, in: remainder) == nil else { return nil }
            hour = ["凌晨": 0, "中午": 12, "下午": 15, "傍晚": 18, "晚上": 20][modifier, default: 9]
            minute = 0
        }

        guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        if let partialDate {
            let year = calendar.component(.year, from: today)
            for candidateYear in year...(year + 8) {
                if let date = exactDate(candidateYear, partialDate.month, partialDate.day),
                   let result = clockTime(hour, minute, on: date), result > now {
                    return result
                }
            }
            return nil
        }
        guard let result = clockTime(hour, minute, on: day) else { return nil }
        if result <= now && (advanceIfPast || bareWeekday),
           let next = calendar.date(byAdding: .day, value: bareWeekday ? 7 : 1, to: day) {
            return clockTime(hour, minute, on: next)
        }
        return result
    }

    private func clockTime(_ hour: Int, _ minute: Int, on day: Date) -> Date? {
        guard let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day,
                                       matchingPolicy: .strict),
              calendar.isDate(date, inSameDayAs: day) else { return nil }
        return date
    }

    private func exactDate(_ year: Int, _ month: Int, _ day: Int) -> Date? {
        guard year > 0, (1...12).contains(month), (1...31).contains(day),
              let date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
              calendar.component(.day, from: date) == day else { return nil }
        return calendar.startOfDay(for: date)
    }

    private func match(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
        }
    }

    private func removing(_ match: String, from text: String) -> String {
        guard let range = text.range(of: match) else { return text }
        var remainder = text
        remainder.replaceSubrange(range, with: " ")
        return remainder
    }

    private func number(_ text: String) -> Int? {
        if let direct = Int(text) { return direct }
        func digit(_ value: String) -> Int? {
            guard value.count == 1, let character = value.first,
                  let index = Self.numerals.firstIndex(of: character),
                  let marker = Self.numerals[...index].last(where: { $0.isASCII && $0.isNumber }) else { return nil }
            return marker.wholeNumberValue
        }
        let parts = text.components(separatedBy: "十")
        if parts.count == 2 {
            guard let tens = parts[0].isEmpty ? 1 : digit(parts[0]),
                  let units = parts[1].isEmpty ? 0 : digit(parts[1]) else { return nil }
            return tens * 10 + units
        }
        return digit(text)
    }
}
