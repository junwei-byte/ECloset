import AuthenticationServices
import SwiftUI

struct SignInView: View {
    @ObservedObject var sessionStore: SessionStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            IClosetLoginBackground(colorScheme: colorScheme)

            GeometryReader { geometry in
                ScrollView {
                    VStack(spacing: IClosetTheme.Spacing.xl) {
                        Spacer(minLength: max(80, geometry.size.height * 0.16))

                        VStack(spacing: IClosetTheme.Spacing.lg) {
                            IClosetWardrobeMark()

                            Text("iCloset")
                                .font(IClosetTheme.Typography.display)
                                .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))

                            Text("家庭衣橱 · 井井有条")
                                .font(IClosetTheme.Typography.body)
                                .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                        }
                        .multilineTextAlignment(.center)
                        .accessibilityElement(children: .combine)

                        Spacer(minLength: max(56, geometry.size.height * 0.12))

                        signInPanel

                        if let errorMessage = sessionStore.errorMessage {
                            IClosetStatusBadge(title: errorMessage, style: .error)
                        }
                    }
                    .padding(.horizontal, IClosetTheme.Spacing.lg)
                    .padding(.bottom, IClosetTheme.Spacing.xl)
                    .frame(maxWidth: 480)
                    .frame(minHeight: geometry.size.height)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: sessionStore.errorMessage)
    }

    private var signInPanel: some View {
        IClosetGlassSurface(cornerRadius: 28, isInteractive: false) {
            VStack(spacing: IClosetTheme.Spacing.md) {
                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName, .email]
                } onCompletion: { result in
                    Task {
                        await handle(result)
                    }
                }
                .signInWithAppleButtonStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .accessibilityLabel("使用 Apple 登录")

                #if DEBUG
                IClosetButton("本地调试登录", systemImage: "ladybug", variant: .quiet) {
                    Task {
                        await debugSignIn()
                    }
                }
                #endif

                VStack(spacing: IClosetTheme.Spacing.xxs) {
                    Text("登录即表示你同意 iCloset 的")
                    HStack(spacing: IClosetTheme.Spacing.xxs) {
                        Text("服务条款")
                            .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                        Text("和")
                        Text("隐私政策")
                            .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                    }
                }
                .font(IClosetTheme.Typography.caption)
                .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .combine)
            }
            .padding(IClosetTheme.Spacing.md)
        }
        .frame(maxWidth: 360)
        .accessibilityElement(children: .contain)
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.10), radius: 24, x: 0, y: 12)
    }

    private func handle(_ result: Result<ASAuthorization, Error>) async {
        guard case let .success(authorization) = result,
              let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let identityTokenData = credential.identityToken,
              let identityToken = String(data: identityTokenData, encoding: .utf8) else {
            return
        }

        let displayName = credential.fullName
            .map { PersonNameComponentsFormatter().string(from: $0) }
            .flatMap { $0.isEmpty ? nil : $0 }

        await sessionStore.signInWithApple(
            identityToken: identityToken,
            authorizationCode: credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) },
            displayName: displayName,
            email: credential.email
        )
    }

    #if DEBUG
    private func debugSignIn() async {
        await sessionStore.signInWithApple(
            identityToken: "test-apple-sub:local-debug-user",
            authorizationCode: nil,
            displayName: "Local Debug User",
            email: "local-debug@example.test"
        )
    }
    #endif
}

private struct IClosetLoginBackground: View {
    let colorScheme: ColorScheme

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    IClosetTheme.ColorToken.background(for: colorScheme),
                    colorScheme == .dark ? IClosetTheme.ColorToken.darkSurface : Color(hex: 0xEFE8DC)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            GeometryReader { geometry in
                let width = geometry.size.width
                let height = geometry.size.height

                Circle()
                    .fill(IClosetTheme.ColorToken.accentPrimary.opacity(colorScheme == .dark ? 0.18 : 0.16))
                    .frame(width: width * 0.42)
                    .offset(x: -width * 0.28, y: height * 0.24)
                    .blur(radius: 18)
            }
        }
        .ignoresSafeArea()
    }
}

private struct IClosetWardrobeMark: View {
    var body: some View {
        IClosetGlassSurface(cornerRadius: 24, isInteractive: false) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(IClosetTheme.ColorToken.accentPrimary)
                    .frame(width: 68, height: 68)

                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        wardrobeDoor
                        wardrobeDoor
                    }

                    HStack(spacing: 8) {
                        drawer
                        drawer
                    }
                    .padding(.top, 5)
                }
                .padding(11)

                Image(systemName: "leaf")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .offset(x: -14, y: -2)
            }
            .frame(width: 92, height: 92)
        }
        .shadow(color: Color.black.opacity(0.12), radius: 18, x: 0, y: 10)
        .accessibilityLabel("iCloset 衣柜")
    }

    private var wardrobeDoor: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .stroke(Color.white.opacity(0.72), lineWidth: 1)
            .frame(width: 22, height: 34)
            .overlay(alignment: .trailing) {
                Circle()
                    .fill(Color.white.opacity(0.82))
                    .frame(width: 3, height: 3)
                    .padding(.trailing, 4)
            }
    }

    private var drawer: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .stroke(Color.white.opacity(0.72), lineWidth: 1)
            .frame(width: 18, height: 12)
            .overlay {
                Capsule()
                    .fill(Color.white.opacity(0.76))
                    .frame(width: 7, height: 1.5)
            }
    }
}

#Preview {
    SignInView(sessionStore: SessionStore(apiClient: .preview, keychain: .inMemory))
}
