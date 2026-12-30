import SwiftUI

struct DailyView: View {
    @Environment(Session.self) var s
    @State private var blocked = false
    var batch: Daily { s.daily }
    var day: String { batch.day }
    var keys: [String] { s.dailyKeys(day) }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text("Daily Mix").titleFont(29)
                Spacer()
                art("ns_brand_waves",43)
            }.frame(width:365,height:57)
            Postcard(row:0) {
                VStack(alignment:.leading,spacing:1) {
                    Text(Day.label(day,"MMMM d")).titleFont(21).fitLine()
                    Text(Day.label(day,"EEEE, yyyy")).ui(14).fitLine()
                }.frame(width:230,alignment:.leading)
            }
            if day != s.day {
                HStack {
                    Button("Resume "+Day.label(day,"MMM d")) { if batch.done < keys.count { s.start(keys[batch.done],.daily,date:day) } }
                    Spacer()
                    Action("Start today") { s.switchDay() }.frame(width:149)
                }.frame(width:363).padding(.vertical,10)
            }
            let streak = s.profile.streak(s.day)
            HStack {
                Text(batch.done == 3 ? "All three complete!" : day == s.day ? "Today" : Day.label(day,"MMM d")).titleFont(22).fitLine()
                Spacer(minLength:7)
                HStack(spacing:5) {
                    icon("daily",17)
                    Text("\(streak) day\(streak == 1 ? "" : "s") in a row").ui(14).fitLine()
                }.pill(.sun,.ink)
            }.frame(width:365,height:55)
            VStack(spacing:12) {
                if keys.isEmpty { Action("Try again") { s.loadError {} } }
                ForEach(Array(keys.enumerated()),id:\.element) { i,key in puzzle(i,key,day) }
            }.frame(width:366)
            if blocked {
                Button("Finish the previous puzzle first.  ×") { blocked = false }.ui(15).pill(.sun,.ink).padding(.top,14)
            }
            calendar.padding(.top,18)
            Text("Daily puzzles repeat every 30 days.").ui(14,false).foregroundStyle(Color.muted).padding(.vertical,16)
        }
    }
    func puzzle(_ i: Int, _ key: String, _ date: String) -> some View {
        let mode = s.library.all[key]?.mode
        let current = i == batch.done, done = i < batch.done
        let fg: Color = current ? .ink:.text
        return Button {
            guard s.daily.day == date else { return }
            if i > s.daily.done { blocked = true } else { s.start(key,.daily,date:date) }
        } label: {
            HStack(spacing:15) {
                if let mode { ModeIcon(mode:mode) }
                VStack(alignment:.leading,spacing:0) {
                    Text("Puzzle \(i+1) of 3").ui(13,false)
                    Text(mode?.name ?? "Try again").ui(18).fitLine()
                }
                Spacer(minLength:2)
                if current || done {
                    icon(done ? "check":"play",21).frame(width:33,height:33).ticket(done ? .sea:.paper,radius:17,border:.ink,depth:0)
                } else { icon("lock",21,.muted).padding(7) }
            }.padding(.horizontal,11).frame(width:366,height:67).foregroundStyle(fg)
                .ticket(current ? .sun:.sheet)
        }.accessibilityHint(done ? "Replay" : current ? "Play" : "Locked")
    }
    var calendar: some View {
        let date = Day.date(day) ?? Date()
        let month = String(day.prefix(7))
        let first = Day.date(month+"-01") ?? date
        let offset = Day.calendar.component(.weekday,from:first)-1
        let count = Day.calendar.range(of:.day,in:.month,for:date)?.count ?? 31
        return VStack(spacing:5) {
            HStack { Text("Calendar"); Spacer(); Text(Day.label(day,"MMMM yyyy")).ui(14,false).foregroundStyle(Color.muted) }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:1) {
                ForEach(0..<7) { n in Text(["S","M","T","W","T","F","S"][n]).ui(12).foregroundStyle(Color.muted) }
                ForEach(0..<(offset+count),id:\.self) { index in
                    let n = index+1-offset
                    let k = month+String(format:"-%02d",n)
                    let done = s.profile.completed.contains(k), today = k == s.day
                    Text(n>0 ? String(n) : "").ui(12,done || k<=s.day)
                        .foregroundStyle(done ? Color.white : today ? .ink : .text)
                        .frame(width:25,height:25).background(done ? Color.ink : today ? .sun : .clear,in:Circle())
                        .overlay { if today { Circle().stroke(Color.redInk,lineWidth:2) } }
                        .accessibilityLabel(n>0 ? "\(n)"+(done ? ", Complete" : "") : "")
                }
            }
        }.padding(14).frame(width:366).ticket()
    }
}
