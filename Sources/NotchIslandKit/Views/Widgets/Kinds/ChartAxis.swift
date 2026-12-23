import SwiftUI

/// Where a chart's plot is in its room, and the small letters round it: the percentages down its trailing
/// side, each on its line, and what its bars are (the hours, the days) under it. The battery's charts share
/// it, so their axes match side by side.
///
/// The letters reach the room's edges, not their lines: nothing a chart draws is nearer the widget's edge
/// than its texts are.
nonisolated struct ChartAxis: Equatable {
    /// The whole chart's room.
    let size: CGSize
    let plot: CGRect
    /// The letters' size.
    let points: CGFloat
    let showsPercentages: Bool
    let showsNames: Bool

    /// A name's middle, up and down.
    var nameY: CGFloat { size.height - LayoutKit.band(points) / 2 }
    /// The percentages' column.
    var percentWidth: CGFloat { points * Self.percentShare }

    /// Lower than this a chart is one beside texts, on one row: its letters are the smallest, and it has no percentages.
    static let low: CGFloat = 38
    /// From this height on its letters are larger.
    private static let tall: CGFloat = 75
    /// Narrower than this the percentages would take the room its bars need.
    private static let leastWide: CGFloat = 140
    /// "100%"'s width at one point of size.
    private static let percentShare: CGFloat = 3
    /// Between the plot and the percentages.
    private static let gap: CGFloat = 5

    /// `names`: false for a chart that says no more than how it went. `overhang`: how far past the plot's ends its first
    /// and last names reach, at one point of size (an hour is centred on its line; a day under its bar reaches past nothing).
    init(size: CGSize, percentages: Bool, names: Bool = true, overhang: CGFloat = 0) {
        self.size = size
        let isLow = size.height < Self.low
        points = isLow ? 8 : size.height < Self.tall ? 9 : 10
        let band = LayoutKit.band(points), gap: CGFloat = isLow ? 3.5 : 4.5
        showsNames = names && size.height >= band * 3 + gap
        showsPercentages = percentages && !isLow && size.width >= Self.leastWide
        let lead = showsNames ? overhang * points : 0
        let trail = showsPercentages ? max(points * Self.percentShare + Self.gap, lead) : lead
        // The highest percentage stands on the plot's top, half of it over it; the lowest, where no
        // names are, half under its bottom.
        let top = showsPercentages ? band / 2 : 0
        let bottom = showsNames ? band + gap : top
        plot = CGRect(x: lead, y: top, width: max(size.width - lead - trail, 1), height: max(size.height - top - bottom, 1))
    }

    /// Where a percentage's line is.
    func y(_ percent: Double) -> CGFloat { plot.maxY - plot.height * CGFloat(min(max(percent, 0), 100)) / 100 }
}

/// The percentages down a chart's trailing side: as many as stand clear of each other, 0 and 100 % always.
struct ChartPercentages: View {
    let axis: ChartAxis
    let percentages: [Int]

    var body: some View {
        if axis.showsPercentages {
            ForEach(BatteryChartPlot.written(percentages, height: axis.plot.height, line: axis.points * 1.35), id: \.self) { percent in
                Text(verbatim: IslandFormat.percent(Double(percent) / 100))
                    .fixedSize()
                    .frame(width: axis.percentWidth, height: axis.points, alignment: .trailing)
                    .position(x: axis.size.width - axis.percentWidth / 2, y: axis.y(Double(percent)))
            }
        }
    }
}

extension View {
    /// A chart's axis letters: small and quiet.
    func chartAxisFont(_ axis: ChartAxis) -> some View {
        font(.system(size: axis.points, weight: .medium).monospacedDigit())
            .foregroundStyle(.tertiary)
            .lineLimit(1)
    }
}
