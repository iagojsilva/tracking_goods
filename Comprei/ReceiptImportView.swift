import AVFoundation
import PhotosUI
import SwiftData
import SwiftUI
import Vision

struct ReceiptImportView: View {
    let list: BuyingList
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var photo: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var showsCamera = false
    @State private var permissionDenied = false
    @State private var isReading = false
    @State private var entries: [ReceiptEntry] = []
    @State private var errorMessage: String?

    private var selectedEntries: [ReceiptEntry] {
        entries.filter {
            $0.isIncluded && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && $0.code.range(of: #"^\d{4,14}$"#, options: .regularExpression) != nil
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Fotografar cupom", systemImage: "camera", action: openCamera)
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label("Escolher foto do cupom", systemImage: "photo")
                    }
                } footer: {
                    Text("Fotografe o cupom inteiro, com boa iluminação e os códigos dos produtos legíveis. O reconhecimento acontece neste dispositivo.")
                }
                .disabled(isReading)

                if isReading {
                    ProgressView("Lendo cupom…")
                } else if !entries.isEmpty {
                    Section {
                        ForEach($entries) { $entry in
                            HStack {
                                Toggle("Incluir produto", isOn: $entry.isIncluded)
                                    .labelsHidden()
                                VStack(alignment: .leading) {
                                    TextField("Nome do produto", text: $entry.name, axis: .vertical)
                                    TextField("Código do produto", text: $entry.code)
                                        .keyboardType(.numberPad)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .accessibilityLabel("Código do produto")
                                }
                            }
                        }
                    } header: {
                        Text("Revisar \(entries.count) produtos")
                    } footer: {
                        Text("Confira os nomes antes de adicionar. Suas alterações serão lembradas pelo código nas próximas importações. Os produtos serão adicionados como comprados.")
                    }
                }
                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Importar cupom")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Adicionar (\(selectedEntries.count))", action: importEntries)
                        .disabled(isReading || selectedEntries.isEmpty)
                }
            }
            .fullScreenCover(isPresented: $showsCamera) {
                CameraPicker(imageData: $imageData).ignoresSafeArea()
            }
            .alert("Permitir acesso à câmera", isPresented: $permissionDenied) {
                Button("Abrir Ajustes") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Permita o acesso à câmera nos Ajustes para fotografar o cupom.")
            }
            .task(id: photo) {
                guard let photo else { return }
                do { imageData = try await photo.loadTransferable(type: Data.self) }
                catch { errorMessage = "Não foi possível carregar a foto." }
                self.photo = nil
            }
            .task(id: imageData) {
                guard let imageData else { return }
                isReading = true
                errorMessage = nil
                entries = []
                defer { isReading = false }
                do {
                    let result = try await Task.detached(priority: .userInitiated) {
                        try ReceiptRecognition.read(imageData)
                    }.value
                    guard !Task.isCancelled else { return }
                    let known = try context.fetch(FetchDescriptor<ReceiptProductName>())
                    let names = Dictionary(known.map { ($0.code, $0.name) }, uniquingKeysWith: { first, _ in first })
                    entries = result.map { entry in
                        var entry = entry
                        entry.name = names[entry.code] ?? entry.name
                        return entry
                    }
                    if entries.isEmpty {
                        errorMessage = "Nenhum produto com código foi encontrado. Tente uma foto mais próxima e nítida, incluindo as colunas ITEM, COD. e DESC."
                    }
                } catch {
                    if !Task.isCancelled { errorMessage = "Não foi possível ler o cupom. Tente outra foto." }
                }
            }
        }
    }

    private func openCamera() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            errorMessage = "Câmera indisponível. Escolha uma foto da biblioteca."
            return
        }
        Task {
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: showsCamera = true
            case .notDetermined:
                if await AVCaptureDevice.requestAccess(for: .video) { showsCamera = true }
                else { permissionDenied = true }
            default: permissionDenied = true
            }
        }
    }

    private func importEntries() {
        guard list.modelContext != nil, !list.isDeleted else { return }
        do {
            var position = (list.items.map(\.position).max() ?? -1) + 1
            for entry in selectedEntries {
                let name = entry.name.trimmingCharacters(in: .whitespacesAndNewlines)
                try ReceiptProductName.remember(code: entry.code, name: name, in: context)
                let item = BuyingItem(name: name, position: position)
                item.receiptProductCode = entry.code
                item.setBought(true)
                context.insert(item)
                list.items.append(item)
                position += 1
            }
            try BuyingListProductSync.synchronize(in: context)
            try context.save()
            Task { await BuyingListLiveActivity.refresh(in: context) }
            dismiss()
        } catch {
            context.rollback()
            errorMessage = "Não foi possível salvar os produtos. Tente novamente."
        }
    }
}

nonisolated enum ReceiptRecognition {
    static func read(_ data: Data) throws -> [ReceiptEntry] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["pt-BR", "en-US"]
        request.usesLanguageCorrection = false // Preserve product codes and abbreviated labels.
        try VNImageRequestHandler(data: data).perform([request])
        let observations = (request.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }
        // Vision may return separate observations for the item, code and description.
        // Group fragments sharing a baseline before parsing the item header.
        var rows: [[VNRecognizedTextObservation]] = []
        for observation in observations {
            if let index = rows.firstIndex(where: { row in
                guard let first = row.first else { return false }
                return abs(first.boundingBox.midY - observation.boundingBox.midY) < min(first.boundingBox.height, observation.boundingBox.height) * 0.5
            }) {
                rows[index].append(observation)
            } else {
                rows.append([observation])
            }
        }
        let lines = rows.map { row in
            row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                .compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: " ")
        }
        return ReceiptParser.parse(lines: lines)
    }
}
