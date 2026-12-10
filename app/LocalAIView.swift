import SwiftUI
import Combine
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - 设备端模型 (on-device model check)
//
// User spec (2026-12-10): the grey-tile icon at the top
// right of the Notes history screen opens a check of the
// on-device model, implemented with the user's
// FoundationModels LocalAIViewModel approach:
// SystemLanguageModel.default.availability first, then a
// one-shot LanguageModelSession test reply when available.
// Everything runs on-device; no prompt or result leaves
// the phone. The app still deploys to iOS 16, so the
// framework is weak-linked in build.sh and every use is
// guarded by #available(iOS 26.0, *).

@MainActor
final class LocalAIViewModel: ObservableObject {
    enum Availability: Equatable {
        case idle
        case checking
        case available
        case systemTooOld
        case deviceNotEligible
        case appleIntelligenceNotEnabled
        case modelNotReady
        case unknown
    }

    @Published private(set) var availability: Availability = .idle
    @Published private(set) var isTesting = false
    @Published private(set) var testOutput: String = ""
    @Published private(set) var testError: String = ""

    var isAvailable: Bool { availability == .available }

    /// Availability only — safe to call on every open /
    /// re-check tap. Does not start the model.
    func checkAvailability() {
        availability = .checking
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, *) else {
            availability = .systemTooOld
            return
        }
        switch SystemLanguageModel.default.availability {
        case .available:
            availability = .available
        case .unavailable(.deviceNotEligible):
            availability = .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled):
            availability = .appleIntelligenceNotEnabled
        case .unavailable(.modelNotReady):
            availability = .modelNotReady
        case .unavailable(_):
            availability = .unknown
        @unknown default:
            availability = .unknown
        }
        #else
        availability = .systemTooOld
        #endif
    }

    /// One-shot generation test (only when available):
    /// proves the model actually answers on this device,
    /// not just that the availability flag says so.
    func runTest() {
        checkAvailability()
        guard isAvailable, !isTesting else { return }
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, *) else { return }
        isTesting = true
        testOutput = ""
        testError = ""
        Task { @MainActor in
            defer { isTesting = false }
            do {
                let session = LanguageModelSession(
                    instructions: "You are a device capability test. Reply briefly.")
                let response = try await session.respond(
                    to: "Reply with exactly: OK")
                testOutput = response.content
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            } catch {
                testError = error.localizedDescription
            }
        }
        #endif
    }
}

struct LocalAIModelView: View {
    @EnvironmentObject var store: NotesStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = LocalAIViewModel()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 18) {
                    if let img = UIImage(named: "LocalAIIcon") {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 72, height: 72)
                    }
                    statusCard
                    if viewModel.isTesting {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text(store.t("localai.testing"))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    if !viewModel.testOutput.isEmpty {
                        resultCard(title: store.t("localai.response"),
                                   text: viewModel.testOutput)
                        Text(store.t("localai.disclaimer"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    if !viewModel.testError.isEmpty {
                        resultCard(title: store.t("localai.failed"),
                                   text: viewModel.testError)
                    }
                    HStack(spacing: 12) {
                        Button(store.t("localai.recheck")) {
                            viewModel.checkAvailability()
                        }
                        .buttonStyle(.bordered)
                        Button(store.t("localai.test")) {
                            viewModel.runTest()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!viewModel.isAvailable || viewModel.isTesting)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle(store.t("localai.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("native.finish")) { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
        .onAppear { viewModel.checkAvailability() }
    }

    private var statusCard: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: statusSymbol)
                    .foregroundColor(statusColor)
                Text(statusTitle)
                    .font(.headline)
            }
            Text(statusDetail)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(Color.secondary.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func resultCard(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
            Text(text)
                .font(.body)
                .textSelection(.enabled)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var statusSymbol: String {
        switch viewModel.availability {
        case .available: return "checkmark.circle.fill"
        case .idle, .checking: return "hourglass"
        default: return "xmark.circle.fill"
        }
    }

    private var statusColor: Color {
        switch viewModel.availability {
        case .available: return .green
        case .idle, .checking: return .secondary
        default: return .red
        }
    }

    private var statusTitle: String {
        switch viewModel.availability {
        case .idle, .checking: return store.t("localai.checking")
        case .available: return store.t("localai.available")
        default: return store.t("localai.unavailable")
        }
    }

    private var statusDetail: String {
        switch viewModel.availability {
        case .idle, .checking: return store.t("localai.checking")
        case .available: return store.t("localai.detailAvailable")
        case .systemTooOld: return store.t("localai.systemTooOld")
        case .deviceNotEligible: return store.t("localai.deviceNotEligible")
        case .appleIntelligenceNotEnabled: return store.t("localai.notEnabled")
        case .modelNotReady: return store.t("localai.modelNotReady")
        case .unknown: return store.t("localai.unknown")
        }
    }
}
