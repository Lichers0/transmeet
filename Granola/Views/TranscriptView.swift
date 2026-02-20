import SwiftUI

struct TranscriptView: View {
    let segments: [TranscriptSegment]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(segments, id: \.id) { segment in
                        VStack(alignment: .leading, spacing: 2) {
                            if let speaker = segment.speaker {
                                Text(speaker)
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(
                                        segment.channel == 0 ? .blue : .green
                                    )
                            }
                            Text(segment.text)
                                .font(.body)
                                .opacity(segment.isFinal ? 1.0 : 0.5)
                                .italic(!segment.isFinal)
                        }
                        .id(segment.id)
                    }
                }
                .padding()
            }
            .onChange(of: segments.count) { _, _ in
                if let last = segments.last {
                    withAnimation {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }
}
