import SwiftUI

struct GarmentSearchResultRow: View {
    let garment: Garment
    let onOpenDetail: () -> Void
    let onOpenStorage: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: onOpenDetail) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "tshirt")
                        .frame(width: 52, height: 52)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(garment.name)
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                        Text(garment.ownerDisplayName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("\(garment.currentState.label) · \(garment.fitStatus.label)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(garment.name), \(garment.ownerDisplayName), \(garment.currentState.label), \(garment.fitStatus.label), \(garment.storageFullPath)")

            Button(action: onOpenStorage) {
                Label(garment.storageFullPath, systemImage: "archivebox")
                    .font(.caption)
                    .foregroundStyle(.blue)
                    .lineLimit(2)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open Storage Location")
        }
        .padding(.vertical, 6)
    }
}
