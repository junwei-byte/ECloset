import SwiftUI

struct FamilyMemberFormView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var displayName = ""
    @State private var birthMonthKnown = false
    @State private var birthYear = Calendar.current.component(.year, from: .now)
    @State private var birthMonth = 1
    @State private var avatarColor = ""
    @State private var tags = ""
    @State private var errorMessage: String?
    @State private var isSaving = false

    var body: some View {
        Form {
            Section {
                TextField("Display name", text: $displayName)
                Toggle("Birth month known", isOn: $birthMonthKnown)
                if birthMonthKnown {
                    Stepper("Year: \(birthYear)", value: $birthYear, in: 1900...2100)
                    Picker("Month", selection: $birthMonth) {
                        ForEach(1...12, id: \.self) { month in
                            Text("\(month)").tag(month)
                        }
                    }
                } else {
                    Text("Birth month unknown")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                TextField("Avatar color", text: $avatarColor)
                TextField("Tags", text: $tags)
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Save Member")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save Member") {
                    Task { await save() }
                }
                .disabled(displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
            }
        }
    }

    private func save() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isSaving = true
        defer { isSaving = false }

        let request = SaveFamilyMemberRequest(
            displayName: displayName,
            birthMonthKnown: birthMonthKnown,
            birthYear: birthMonthKnown ? birthYear : nil,
            birthMonth: birthMonthKnown ? birthMonth : nil,
            avatarColor: avatarColor.isEmpty ? nil : avatarColor,
            tagKeys: tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        )

        do {
            _ = try await apiClient.createFamilyMember(request, accessToken: accessToken)
            onSaved()
            dismiss()
        } catch {
            errorMessage = "Could not save. Check the connection and try again."
        }
    }
}
