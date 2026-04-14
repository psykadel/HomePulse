import SwiftUI

struct RecentPatternView: View {
    let samples: [PingSample]

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(samples.enumerated()), id: \.offset) { _, sample in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(sample.success ? Color.green.opacity(0.72) : Color.orange.opacity(0.92))
                    .frame(width: 12, height: sample.success ? 14 : 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
