import SwiftUI

struct ReviewReasonTagView: View {
    let reason: ReviewPendingReason
    var count: Int?

    var body: some View {
        Text(label)
            .font(.caption2.weight(.medium))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(foregroundColor)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .accessibilityLabel(label)
    }

    private var label: String {
        if let count {
            "\(reason.label) \(count)"
        } else {
            reason.label
        }
    }

    private var backgroundColor: Color {
        switch reason.key {
        case .declutterCandidate, .tooSmall:
            Color(red: 1.0, green: 0.91, blue: 0.86)
        case .toWash:
            Color(red: 0.87, green: 0.93, blue: 1.0)
        case .lentOut:
            Color(red: 1.0, green: 0.93, blue: 0.82)
        case .tooLarge:
            Color(red: 0.86, green: 0.96, blue: 0.91)
        case .unknownFit:
            Color.secondary.opacity(0.12)
        }
    }

    private var foregroundColor: Color {
        switch reason.key {
        case .declutterCandidate, .tooSmall:
            Color(red: 0.58, green: 0.19, blue: 0.10)
        case .toWash:
            Color(red: 0.10, green: 0.28, blue: 0.52)
        case .lentOut:
            Color(red: 0.52, green: 0.28, blue: 0.05)
        case .tooLarge:
            Color(red: 0.12, green: 0.38, blue: 0.22)
        case .unknownFit:
            .secondary
        }
    }
}

struct ReviewReasonTagGroup: View {
    let reasons: [ReviewPendingReason]
    var maxVisible: Int = 2

    var body: some View {
        HStack(spacing: 4) {
            ForEach(visibleReasons) { reason in
                ReviewReasonTagView(reason: reason)
            }
            if hiddenCount > 0 {
                Text("+\(hiddenCount)")
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .foregroundStyle(.secondary)
                    .background(Color.secondary.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    private var visibleReasons: [ReviewPendingReason] {
        reasons.sorted { lhs, rhs in
            lhs.severity == rhs.severity ? lhs.key.rawValue < rhs.key.rawValue : lhs.severity < rhs.severity
        }
        .prefix(maxVisible)
        .map { $0 }
    }

    private var hiddenCount: Int {
        max(0, reasons.count - maxVisible)
    }
}

