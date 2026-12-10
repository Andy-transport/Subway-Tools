import SwiftUI
import Combine
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - 设备端模型 (on-device model chat)
//
// User spec (2026-12-10, completed 2026-12-11): the
// grey-tile icon at the top right of the Notes history
// screen opens the on-device model. The user types a
// question, taps send, and the FoundationModels
// LanguageModelSession answers with streaming output
// (streamResponse snapshots are the full text so far).
// One session is reused so follow-up questions keep
// context. Everything runs on-device; no prompt or
// result leaves the phone. The app still deploys to
// iOS 16, so the framework is weak-linked in build.sh
// and every use is guarded by #available(iOS 26.0, *).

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

    struct Message: Identifiable, Equatable {
        let id = UUID()
        let isUser: Bool
        var text: String
    }

    @Published private(set) var availability: Availability = .idle
    @Published private(set) var messages: [Message] = []
    @Published private(set) var isGenerating = false

    /// The live LanguageModelSession, kept as AnyObject
    /// because the type only exists on iOS 26+.
    private var sessionBox: AnyObject?
    private var generationTask: Task<Void, Never>?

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

    /// Send one question and stream the reply into the
    /// last (assistant) bubble as snapshots arrive.
    func send(_ rawPrompt: String) {
        let prompt = rawPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        checkAvailability()
        guard isAvailable, !isGenerating, !prompt.isEmpty else { return }
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, *) else { return }
        messages.append(Message(isUser: true, text: prompt))
        messages.append(Message(isUser: false, text: ""))
        let replyIndex = messages.count - 1
        isGenerating = true
        generationTask = Task { @MainActor in
            defer {
                isGenerating = false
                generationTask = nil
            }
            do {
                let session: LanguageModelSession
                if let existing = sessionBox as? LanguageModelSession {
                    session = existing
                } else {
                    session = LanguageModelSession(
                        instructions: "你是城轨通的助手，回答地铁线路、换乘、时刻问题，简短直接。不确定的信息请说明不确定，不要编造时刻表。")
                    sessionBox = session
                }
                for try await snapshot in session.streamResponse(to: prompt) {
                    if Task.isCancelled { break }
                    if messages.indices.contains(replyIndex) {
                        messages[replyIndex].text = snapshot.content
                    }
                }
                if messages.indices.contains(replyIndex),
                   messages[replyIndex].text.isEmpty {
                    messages[replyIndex].text = "…"
                }
            } catch {
                // Drop the session so the next question
                // starts fresh (e.g. context window full).
                sessionBox = nil
                if messages.indices.contains(replyIndex) {
                    messages[replyIndex].text = error.localizedDescription
                }
            }
        }
        #endif
    }

    func stop() {
        generationTask?.cancel()
    }

    func clear() {
        stop()
        messages = []
        sessionBox = nil
    }
}

struct LocalAIModelView: View {
    @EnvironmentObject var store: NotesStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = LocalAIViewModel()
    @State private var draft = ""
    @FocusState private var inputFocused: Bool

    private var canSend: Bool {
        viewModel.isAvailable && !viewModel.isGenerating
            && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 14) {
                            if let img = UIImage(named: "LocalAIIcon") {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 56, height: 56)
                            }
                            statusCard
                            if viewModel.messages.isEmpty {
                                Text(store.t("localai.emptyHint"))
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            ForEach(viewModel.messages) { message in
                                bubble(message)
                                    .id(message.id)
                            }
                            if viewModel.isGenerating,
                               viewModel.messages.last?.text.isEmpty == true {
                                HStack(spacing: 10) {
                                    ProgressView()
                                    Text(store.t("localai.generating"))
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                            }
                            Color.clear.frame(height: 1).id("localai-bottom")
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity)
                    }
                    .onChange(of: viewModel.messages) { _ in
                        withAnimation {
                            proxy.scrollTo("localai-bottom", anchor: .bottom)
                        }
                    }
                }
                inputBar
            }
            .navigationTitle(store.t("localai.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !viewModel.messages.isEmpty {
                        Button(store.t("localai.clear")) {
                            viewModel.clear()
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("native.finish")) { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
        .onAppear { viewModel.checkAvailability() }
        .onDisappear { viewModel.stop() }
    }

    private var inputBar: some View {
        VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 10) {
                TextField(store.t("localai.placeholder"), text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .textFieldStyle(.roundedBorder)
                    .focused($inputFocused)
                    .disabled(!viewModel.isAvailable)
                    .onSubmit { submit() }
                if viewModel.isGenerating {
                    Button {
                        viewModel.stop()
                    } label: {
                        Image(systemName: "stop.circle.fill")
                            .font(.title2)
                    }
                    .accessibilityLabel(store.t("localai.stop"))
                } else {
                    Button {
                        submit()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                    }
                    .disabled(!canSend)
                    .accessibilityLabel(store.t("localai.send"))
                }
            }
            Text(store.t("localai.disclaimer"))
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Color.secondary.opacity(0.08))
    }

    private func submit() {
        guard canSend else { return }
        let prompt = draft
        draft = ""
        viewModel.send(prompt)
    }

    private func bubble(_ message: LocalAIViewModel.Message) -> some View {
        HStack {
            if message.isUser { Spacer(minLength: 40) }
            Text(message.text.isEmpty ? "…" : message.text)
                .font(.body)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    message.isUser
                        ? Color.accentColor.opacity(0.18)
                        : Color.secondary.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            if !message.isUser { Spacer(minLength: 40) }
        }
        .frame(maxWidth: .infinity,
               alignment: message.isUser ? .trailing : .leading)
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
            if !viewModel.isAvailable {
                Button(store.t("localai.recheck")) {
                    viewModel.checkAvailability()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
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
