import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(.sRGB,red:Double(hex>>16)/255,green:Double(hex>>8 & 255)/255,blue:Double(hex & 255)/255)
    }
    static func pair(_ light: Int, _ dark: Int) -> Color {
        Color(uiColor:UIColor { traits in UIColor(Color(traits.userInterfaceStyle == .dark ? dark : light)) })
    }
    static let ink = Color(0x14285a), paper = Color(0xfff5d8), sun = Color(0xffce43), sea = Color(0x9cede0)
    static let sky = Color(0x99d8fc), redInk = Color(0xc93625), navy = Color(0x083561)
    static let page = pair(0xfff5d8,0x0c2041), text = pair(0x14285a,0xfff5df), muted = pair(0x3c5176,0xbdd8f2)
    static let sheet = pair(0xfffaf0,0x1b375f), edge = pair(0x14285a,0x617fa2), signal = pair(0xc93625,0xffb28c)
    static let success = pair(0x08624f,0x9cede0)
}
extension Mode {
    var color: Color { Color([0x99d8fc,0xffce43,0xffac84,0xb8dfaf,0xd2c5ff,0xfff1bb,0xffb49e][index]) }
    var art: String { "ns_mode_"+name.assetKey }
}
extension View {
    func ui(_ size: CGFloat = 16, _ bold: Bool = true) -> some View {
        font(.custom(bold ? "AvenirNext-Bold":"AvenirNext-DemiBold",size:size,relativeTo:.body))
    }
    func titleFont(_ size: CGFloat) -> some View {
        font(.custom("Futura-Bold",size:size,relativeTo:.title)).tracking(-size*0.047)
    }
    func ticket(_ color: Color = .sheet, radius: CGFloat = 15, border: Color = .edge, depth: CGFloat = 3) -> some View {
        background {
            let shape = RoundedRectangle(cornerRadius:radius)
            if depth > 0 { shape.fill(Color.ink).offset(x:2,y:depth) }
            shape.fill(color).overlay(shape.stroke(border,lineWidth:1.9))
        }.contentShape(RoundedRectangle(cornerRadius:radius))
    }
    func pill(_ bg: Color = .ink, _ fg: Color = .white) -> some View {
        padding(.horizontal,14).padding(.vertical,6).foregroundStyle(fg).background(bg,in:Capsule())
    }
    func fitLine() -> some View { lineLimit(1).minimumScaleFactor(0.62) }
}
// Image sets live in the application catalog, including the adaptive wordmark.
func artImage(_ name: String) -> Image {
    Image(decorative:name, bundle:.main).renderingMode(.original)
}
func art(_ name: String, _ w: CGFloat, _ h: CGFloat? = nil) -> some View {
    artImage(name).resizable().scaledToFit().frame(width:w,height:h)
        .allowsHitTesting(false).accessibilityHidden(true)
}
func icon(_ name: String, _ size: CGFloat = 22, _ color: Color = .ink) -> some View {
    Image(decorative:"ns_icon_"+name, bundle:.main).renderingMode(.template).resizable().scaledToFit()
        .frame(width:size,height:size).foregroundStyle(color).accessibilityHidden(true)
}
func backArt(_ r: Reward, _ width: CGFloat) -> some View {
    let name = "ns_back_"+r.rawValue.assetKey
    return art(UIImage(named:name, in:.main, compatibleWith:nil) == nil ? "ns_back_classic" : name,width)
}
struct Press: ButtonStyle {
    var disableMotion = false
    @Environment(\.accessibilityReduceMotion) var less
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle()).offset(y:configuration.isPressed && !disableMotion && !less ? 2 : 0)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
struct Action: View {
    var label: String
    var symbol: String?
    var color: Color
    var enabled: Bool
    var run: () -> Void
    init(_ label: String,_ symbol: String? = nil,_ color: Color = .sun, enabled: Bool = true, run: @escaping () -> Void) {
        self.label = label; self.symbol = symbol; self.color = color; self.enabled = enabled; self.run = run
    }
    var body: some View {
        let fg: Color = enabled ? (color == .redInk ? .white : .ink) : Color(0x435573)
        Button(action:run) {
            HStack(spacing:6) {
                if let symbol { icon(symbol,symbol == "play" ? 15 : 19,fg) }
                Text(label).ui(17).fitLine()
            }.foregroundStyle(fg).padding(.horizontal,8).frame(maxWidth:.infinity,minHeight:49)
                .ticket(enabled ? color : Color(0xb9ceda),radius:25,border:.ink,depth:enabled ? 3.3 : 0)
        }.disabled(!enabled)
    }
}
struct RoundButton: View {
    var symbol: String, label: String
    var run: () -> Void
    init(_ symbol: String, _ label: String, run:@escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.run = run
    }
    var body: some View {
        Button(action:run) {
            icon(symbol,symbol == "help" ? 24 : 22,.ink).frame(width:39,height:39)
                .ticket(.paper,radius:20,border:.ink,depth:2)
                .frame(width:46,height:46).contentShape(Rectangle())
        }.accessibilityLabel(label)
    }
}
struct Rays: View {
    var color: Color = .white.opacity(0.42)
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x:size.width/2,y:size.height*0.42)
            for i in 0..<42 {
                let a = Double(i)*2*Double.pi/42
                var p = Path()
                p.move(to:center)
                for v in [a,a+0.017] { p.addLine(to:CGPoint(x:center.x+cos(v)*500,y:center.y+sin(v)*500)) }
                p.closeSubpath()
                context.fill(p,with:.color(color))
            }
        }.allowsHitTesting(false)
    }
}
struct Postcard<Content:View>: View {
    var row: Int
    @ViewBuilder var content: () -> Content
    var body: some View {
        ZStack(alignment:.leading) {
            // Clipping the three-panel artwork alone leaves its full hit area over adjacent controls.
            artImage("ns_art_postcards").resizable().frame(width:402,height:268)
                .offset(y:CGFloat(1-row)*89.33).frame(width:402,height:88).clipped()
                .allowsHitTesting(false).accessibilityHidden(true)
            content().foregroundStyle(Color.ink).padding(.leading,19)
        }.frame(width:402,height:88).contentShape(Rectangle())
            .overlay(Rectangle().stroke(Color.edge,lineWidth:1.5).allowsHitTesting(false))
    }
}
struct Top: View {
    @Environment(Session.self) var s
    var title: String
    var body: some View {
        HStack(spacing:12) {
            RoundButton("left","Back") { s.back() }.accessibilityIdentifier("nav.back")
            Text(title).titleFont(title.count > 14 ? 23 : 29).fitLine()
            Spacer(minLength:0)
            art("ns_brand_waves",44)
        }.padding(.horizontal,15).frame(minHeight:57).zIndex(1)
    }
}
struct Face: View {
    var card: Card
    var width: CGFloat
    var mini = false
    var body: some View {
        artImage((mini ? "ns_small_" : "ns_face_")+card.lowercased())
            .resizable().scaledToFit().frame(width:width)
            .accessibilityElement(children:.ignore).accessibilityLabel(card.spoken)
    }
}
struct ModeIcon: View {
    var mode: Mode
    var w: CGFloat = 70
    var body: some View {
        art(mode.art,w*0.92,w*0.68).frame(width:w,height:w*0.71)
            .background(mode.color,in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).stroke(Color.ink,lineWidth:1))
    }
}
struct WaveTable: View {
    @Environment(\.colorScheme) var scheme
    var body: some View {
        GeometryReader { g in
            artImage("ns_art_surf").resizable().scaledToFill()
                .frame(width:g.size.width,height:g.size.height,alignment:.bottom)
                .clipped().brightness(scheme == .dark ? -0.15 : 0)
        }.ignoresSafeArea().allowsHitTesting(false)
    }
}
struct Stripe: View {
    var body: some View {
        VStack(spacing:0) {
            ForEach([Color.redInk,.sun,Color(0x0964bb)],id:\.self) { c in c.frame(height:2) }
        }
    }
}
