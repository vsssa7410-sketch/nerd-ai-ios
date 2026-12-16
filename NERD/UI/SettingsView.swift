import Observation
import SwiftUI

struct SettingsView: View {
    var embedded = false
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    @State private var apiKey = ""
    @State private var baseURL = ""
    @State private var model = ""
    @State private var modelId = ""
    @State private var savedNote = ""
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Ключ", text: $apiKey)
                        .textContentType(.password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Базовый URL", text: $baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("Модель", text: $model)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Сохранить") { save() }
                    if !savedNote.isEmpty {
                        Text(savedNote)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Онлайн API")
                } footer: {
                    Text("Формат OpenAI: база без /chat/completions. Локальный сервер по http тоже подойдёт.")
                }

                Section {
                    TextField("Идентификатор модели", text: $modelId)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .disabled(app.router.mlx.isLoaded || app.router.mlx.isLoading)
                    Button {
                        Task { await app.loadOfflineModel(id: modelId) }
                    } label: {
                        HStack {
                            Text(loadTitle)
                            Spacer()
                            if app.router.mlx.isLoading {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(app.router.mlx.isLoading || app.router.mlx.isLoaded)
                    Text(app.router.mlx.status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Оффлайн Qwen3")
                } footer: {
                    Text("Первая загрузка качает модель один раз. Дальше она остаётся на телефоне и поднимается сама, без интернета и без кнопки.")
                }

                Section("Характер") {
                    Picker("Интенсивность", selection: Binding(
                        get: { app.personality },
                        set: { app.setPersonality($0) }
                    )) {
                        ForEach(PersonalityMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    Text(app.personality.blurb)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Голос") {
                    Toggle("Озвучивать ответы", isOn: Binding(
                        get: { app.voiceEnabled },
                        set: { app.setVoiceEnabled($0) }
                    ))
                    Text("Микрофон включается один раз. После паузы в пять секунд NERD отвечает и снова слушает. Повторное нажатие заканчивает разговор.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Более живой голос — Милена. Настройки iPhone → Универсальный доступ → Контент проговаривания → Голоса → Русский. Скачай улучшенную версию, приложение возьмёт её само.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("История") {
                    Button("Очистить историю", role: .destructive) {
                        confirmClear = true
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(NerdTheme.background)
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !embedded {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Закрыть") { dismiss() }
                    }
                }
            }
            .confirmationDialog("Стереть переписку?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Стереть", role: .destructive) { app.clearHistory() }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Сообщения исчезнут с телефона.")
            }
            .onAppear(perform: loadFields)
        }
        .presentationBackground(NerdTheme.background)
        .presentationDragIndicator(.visible)
    }

    private var loadTitle: String {
        if app.router.mlx.isLoaded { return "Qwen3 загружена" }
        if app.router.mlx.isLoading { return "Загружаю…" }
        return "Скачать Qwen3"
    }

    private func loadFields() {
        apiKey = app.router.online.apiKey
        baseURL = app.router.online.baseURL
        model = app.router.online.model
        modelId = app.router.mlx.modelId
    }

    private func save() {
        app.saveOnline(apiKey: apiKey, baseURL: baseURL, model: model)
        savedNote = "Ключ лежит в Keychain."
    }
}
