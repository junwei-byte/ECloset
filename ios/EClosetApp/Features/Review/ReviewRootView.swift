import SwiftUI

struct ReviewRootView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var members: [ReviewMemberSummary] = []
    @State private var selectedMemberID: String?
    @State private var selectedGarment: Garment?
    @State private var refreshToken = UUID()
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                regularLayout
            } else {
                compactLayout
            }
        }
        .navigationTitle("整理")
        .onAppear {
            loadCachedMembers()
        }
        .task {
            await loadMembers()
        }
        .refreshable {
            await loadMembers()
        }
    }

    private var compactLayout: some View {
        List {
            if let errorMessage {
                Section {
                    errorView(errorMessage)
                }
            }

            if isLoading && members.isEmpty {
                Section {
                    HStack {
                        ProgressView()
                        Text("加载中")
                            .foregroundStyle(.secondary)
                    }
                }
            } else if members.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("暂无家庭成员", systemImage: "person.2")
                    } description: {
                        Text("添加家庭成员后，就可以按成员整理衣物。")
                    }
                }
            } else {
                Section("家庭成员") {
                    ForEach(members) { member in
                        NavigationLink {
                            ReviewMemberDetailView(
                                member: member,
                                apiClient: apiClient,
                                sessionStore: sessionStore,
                                onChanged: { Task { await loadMembers() } }
                            )
                        } label: {
                            ReviewMemberSummaryRow(member: member)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var regularLayout: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                columnHeader("家庭成员")
                memberList
            }
            .frame(minWidth: 280, idealWidth: 320, maxWidth: 340)

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                columnHeader("衣物")
                if let selectedMember {
                    ReviewMemberDetailView(
                        member: selectedMember,
                        apiClient: apiClient,
                        sessionStore: sessionStore,
                        refreshToken: refreshToken,
                        onSelectGarment: { reviewGarment in selectedGarment = reviewGarment.garment },
                        onChanged: { Task { await loadMembers() } }
                    )
                    .id(selectedMember.id)
                } else {
                    ContentUnavailableView("选择家庭成员", systemImage: "person", description: Text("成员的整理衣物会显示在这里。"))
                }
            }
            .frame(minWidth: 360, idealWidth: 440)

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                columnHeader("详情")
                detailColumn
            }
            .frame(minWidth: 420, maxWidth: .infinity)
        }
        .background(Color(red: 0.969, green: 0.973, blue: 0.965))
    }

    private var memberList: some View {
        List(selection: $selectedMemberID) {
            if let errorMessage {
                Section {
                    errorView(errorMessage)
                }
            }

            if isLoading && members.isEmpty {
                Section {
                    HStack {
                        ProgressView()
                        Text("加载中")
                            .foregroundStyle(.secondary)
                    }
                }
            } else if members.isEmpty {
                ContentUnavailableView {
                    Label("暂无家庭成员", systemImage: "person.2")
                } description: {
                    Text("添加家庭成员后，就可以按成员整理衣物。")
                }
            } else {
                ForEach(members) { member in
                    ReviewMemberSummaryRow(member: member)
                        .tag(member.id)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectMember(member.id)
                        }
                }
            }
        }
        .listStyle(.plain)
    }

    @ViewBuilder
    private var detailColumn: some View {
        if let selectedGarment {
            NavigationStack {
                GarmentDetailView(garment: selectedGarment, apiClient: apiClient, sessionStore: sessionStore) {
                    refreshToken = UUID()
                    Task { await loadMembers() }
                }
            }
        } else {
            ContentUnavailableView("选择衣物进行整理", systemImage: "tshirt", description: Text("从列表选择衣物后，可以查看详情并调整状态。"))
        }
    }

    private var selectedMember: ReviewMemberSummary? {
        guard let selectedMemberID else { return nil }
        return members.first { $0.id == selectedMemberID }
    }

    private func columnHeader(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background)
    }

    private func errorView(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(message)
                .foregroundStyle(.red)
            Button("重试") {
                Task { await loadMembers() }
            }
        }
    }

    private func loadCachedMembers() {
        guard members.isEmpty, let cachedMembers = sessionStore.bootstrap?.familyMembers, !cachedMembers.isEmpty else {
            return
        }
        members = cachedMembers.map { member in
            ReviewMemberSummary(
                id: member.id,
                displayName: member.displayName,
                totalGarmentCount: 0,
                pendingGarmentCount: 0,
                topPendingReasons: []
            )
        }
        ensureSelectedMember()
    }

    private func loadMembers() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isLoading = true
        let previousMembers = members
        defer { isLoading = false }

        do {
            members = try await apiClient.listReviewMembers(accessToken: accessToken).members
            errorMessage = nil
            ensureSelectedMember()
        } catch {
            members = previousMembers
            errorMessage = "暂时无法加载整理数据，请检查连接后重试。"
        }
    }

    private func ensureSelectedMember() {
        if let selectedMemberID, members.contains(where: { $0.id == selectedMemberID }) {
            return
        }
        selectedMemberID = members.first?.id
        selectedGarment = nil
        refreshToken = UUID()
    }

    private func selectMember(_ id: String) {
        guard selectedMemberID != id else { return }
        selectedMemberID = id
        selectedGarment = nil
        refreshToken = UUID()
    }
}

private struct ReviewMemberSummaryRow: View {
    let member: ReviewMemberSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(member.displayName)
                    .font(.body.weight(.medium))
                Spacer()
                if member.pendingGarmentCount == 0 {
                    Text("暂无待处理")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Text("衣物 \(member.totalGarmentCount) · 待处理 \(member.pendingGarmentCount)")
                .font(.caption)
                .foregroundStyle(.secondary)

            if !member.topPendingReasons.isEmpty {
                HStack(spacing: 4) {
                    ForEach(member.topPendingReasons.prefix(3)) { summary in
                        ReviewReasonTagView(reason: summary.reason, count: summary.count)
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    ReviewRootView(apiClient: .preview, sessionStore: SessionStore(apiClient: .preview))
}
