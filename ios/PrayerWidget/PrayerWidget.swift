import SwiftUI
import WidgetKit

// ويدجت "الصلاة الجاية" على iOS.
// التطبيق بيحفظ مواعيد الصلوات لكام يوم قدام في App Group
// ("prayers": وقت|اسم|الساعة؛...)، والويدجت بيعمل timeline بيتغير بعد كل صلاة.
// مفيش إنترنت ولا حساب على الويدجت: كله من اللي التطبيق حسبه.

private let appGroup = "group.com.ahmedsabry.alsalah"

struct PrayerItem {
  let at: Date
  let name: String
  let clock: String
}

struct PrayerEntry: TimelineEntry {
  let date: Date
  let next: PrayerItem?
  let following: [PrayerItem]
  let hijri: String
  let city: String
}

enum WidgetStore {
  static func read() -> (prayers: [PrayerItem], hijriDays: [(Date, String)], hijri: String, city: String) {
    let d = UserDefaults(suiteName: appGroup)
    let raw = d?.string(forKey: "prayers") ?? ""
    let prayers: [PrayerItem] = raw.split(separator: ";").compactMap { item in
      let p = item.split(separator: "|", omittingEmptySubsequences: false)
      guard p.count == 3, let ms = Double(p[0]) else { return nil }
      return PrayerItem(at: Date(timeIntervalSince1970: ms / 1000), name: String(p[1]), clock: String(p[2]))
    }
    let days: [(Date, String)] = (d?.string(forKey: "hijri_days") ?? "").split(separator: ";").compactMap { item in
      let p = item.split(separator: "|", maxSplits: 1)
      guard p.count == 2, let ms = Double(p[0]) else { return nil }
      return (Date(timeIntervalSince1970: ms / 1000), String(p[1]))
    }
    return (prayers, days, d?.string(forKey: "hijri") ?? "", d?.string(forKey: "city") ?? "")
  }

  static func entry(at date: Date) -> PrayerEntry {
    let s = read()
    let upcoming = s.prayers.filter { $0.at > date }
    // التاريخ الهجري بتاع اليوم ده (التطبيق بيحفظه لكام يوم قدام).
    let hijri = s.hijriDays.last(where: { $0.0 <= date })?.1 ?? s.hijri
    return PrayerEntry(
      date: date, next: upcoming.first, following: Array(upcoming.dropFirst().prefix(2)),
      hijri: hijri, city: s.city)
  }
}

struct PrayerProvider: TimelineProvider {
  func placeholder(in context: Context) -> PrayerEntry {
    PrayerEntry(
      date: Date(), next: PrayerItem(at: Date().addingTimeInterval(3600), name: "العصر", clock: "3:15 م"),
      following: [], hijri: "", city: "")
  }

  func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
    completion(context.isPreview ? placeholder(in: context) : WidgetStore.entry(at: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
    let now = Date()
    let prayers = WidgetStore.read().prayers.filter { $0.at > now }
    // entry دلوقتي، وواحد بعد كل صلاة بدقيقة عشان الويدجت يقلب على اللي بعدها.
    var entries = [WidgetStore.entry(at: now)]
    for p in prayers.prefix(10) {
      entries.append(WidgetStore.entry(at: p.at.addingTimeInterval(60)))
    }
    let refresh = prayers.last?.at ?? now.addingTimeInterval(6 * 3600)
    completion(Timeline(entries: entries, policy: .after(refresh)))
  }
}

private let green = Color(red: 0x0F / 255, green: 0x3D / 255, blue: 0x2E / 255)
private let gold = Color(red: 0xC9 / 255, green: 0xA2 / 255, blue: 0x27 / 255)

struct PrayerWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: PrayerEntry

  var title: String { entry.city.isEmpty ? "الصلاة الجاية" : "الصلاة الجاية • \(entry.city)" }

  var body: some View {
    Group {
      switch family {
      case .accessoryInline:
        if let n = entry.next { Text("\(n.name) \(n.clock)") } else { Text("الصلاح") }
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 1) {
          if let n = entry.next {
            Text(n.name).font(.headline)
            Text(n.clock)
            Text(n.at, style: .relative).font(.caption)
          } else {
            Text("افتح التطبيق وحدّد موقعك").font(.caption)
          }
        }
      case .systemMedium:
        HStack(spacing: 16) {
          main
          if !entry.following.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
              ForEach(entry.following, id: \.at) { p in
                HStack {
                  Text(p.name).foregroundColor(.white.opacity(0.85))
                  Spacer()
                  Text(p.clock).foregroundColor(gold)
                }.font(.subheadline)
              }
            }
          }
        }
      default:
        main
      }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .widgetBackground(green)
  }

  var main: some View {
    VStack(spacing: 4) {
      Text(title).font(.caption).foregroundColor(.white.opacity(0.9)).lineLimit(1)
      if let n = entry.next {
        Text(n.name).font(.title2.bold()).foregroundColor(gold)
        Text(n.clock).font(.headline).foregroundColor(.white)
        Text(n.at, style: .timer).font(.caption).foregroundColor(.white.opacity(0.75))
          .multilineTextAlignment(.center)
      } else {
        Text("افتح التطبيق وحدّد موقعك").font(.footnote).foregroundColor(gold)
          .multilineTextAlignment(.center)
      }
      if !entry.hijri.isEmpty {
        Text(entry.hijri).font(.caption2).foregroundColor(.white.opacity(0.7)).lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity)
  }
}

extension View {
  @ViewBuilder
  func widgetBackground(_ color: Color) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      containerBackground(color, for: .widget)
    } else {
      padding().background(color)
    }
  }
}

@main
struct PrayerWidget: Widget {
  let kind = "PrayerWidget"

  // الشاشة الرئيسية + شاشة القفل.
  let families: [WidgetFamily] = [.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline]

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: PrayerProvider()) { entry in
      PrayerWidgetView(entry: entry)
    }
    .configurationDisplayName("الصلاة الجاية")
    .description("الصلاة الجاية ومعادها والتاريخ الهجري")
    .supportedFamilies(families)
  }
}
