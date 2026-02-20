import SwiftUI

struct SummaryView: View {
    let summary: MeetingSummary

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(summary.title)
                    .font(.title2)
                    .fontWeight(.bold)

                Text(summary.summary)
                    .font(.body)

                if !summary.keyPoints.isEmpty {
                    SectionHeader("Key Points")
                    ForEach(summary.keyPoints, id: \.self) { point in
                        HStack(alignment: .top) {
                            Text("--")
                            Text(point)
                        }
                    }
                }

                if !summary.actionItems.isEmpty {
                    SectionHeader("Action Items")
                    ForEach(Array(summary.actionItems.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .top) {
                            Image(systemName: "square")
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading) {
                                Text(item.description)
                                if let assignee = item.assignee {
                                    Text(assignee)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if !summary.decisions.isEmpty {
                    SectionHeader("Decisions")
                    ForEach(summary.decisions, id: \.self) { decision in
                        HStack(alignment: .top) {
                            Text("--")
                            Text(decision)
                        }
                    }
                }
            }
            .padding()
        }
    }
}

// MARK: - Reusable section header for summary sections

private struct SectionHeader: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        Text(title)
            .font(.headline)
    }
}
