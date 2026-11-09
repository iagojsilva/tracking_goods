import AVFoundation
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct BuyingItemDetailsView: View {
    let item: BuyingItem
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @State private var brandDraft: String?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var errorMessage: String?
    @State private var isShowingCamera = false
    @State private var isShowingPhotoLibrary = false
    @State private var isCameraPermissionDenied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BrandField(brand: Binding(
                get: { brandDraft ?? item.brand },
                set: { value in brandDraft = value }
            ), onCommit: {
                if let brandDraft { update { item.brand = brandDraft } }
            })
            .padding(.vertical, 12)

            Divider()
            Toggle("É alimento?", isOn: savedBinding(\.isFood))
                .padding(.vertical, 12)

            if item.isFood {
                Divider()
                Toggle("Adicionar data de validade", isOn: Binding(
                    get: { item.expirationDate != nil },
                    set: { enabled in update { item.expirationDate = enabled ? Date() : nil } }
                ))
                .padding(.vertical, 12)

                if item.expirationDate != nil {
                    Divider()
                    DatePicker("Data de validade", selection: Binding(
                        get: { item.expirationDate ?? Date() },
                        set: { date in update { item.expirationDate = date } }
                    ), displayedComponents: .date)
                    .padding(.vertical, 12)
                }
            }

            Divider()
            if let data = item.uiImage, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 180, alignment: .leading)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel("Foto de \(item.name)")
                    .padding(.top, 12)
            }

            HStack {
                Menu {
                    Button("Tirar foto", systemImage: "camera", action: openCamera)
                    Button("Escolher da galeria", systemImage: "photo.on.rectangle") {
                        isShowingPhotoLibrary = true
                    }
                    if item.uiImage != nil {
                        Button("Remover foto", systemImage: "trash", role: .destructive) {
                            update { item.uiImage = nil }
                            selectedPhoto = nil
                        }
                    }
                } label: {
                    Label(item.uiImage == nil ? "Adicionar foto" : "Trocar foto", systemImage: "photo")
                }
                .buttonStyle(.borderless)
                .disabled(isLoadingPhoto)

                Spacer()
                if isLoadingPhoto { ProgressView().accessibilityLabel("Carregando foto") }
            }
            .padding(.vertical, 12)
        }
        .padding(.horizontal, 12)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color("DividerColor"), lineWidth: 1)
        }
        .photosPicker(isPresented: $isShowingPhotoLibrary, selection: $selectedPhoto, matching: .images)
        .fullScreenCover(isPresented: $isShowingCamera) {
            CameraPicker(imageData: savedBinding(\.uiImage))
                .ignoresSafeArea()
        }
        .alert("Permitir acesso à câmera", isPresented: $isCameraPermissionDenied) {
            Button("Abrir Ajustes") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Permita o acesso à câmera nos Ajustes para fotografar seus produtos.")
        }
        .task(id: selectedPhoto) {
            guard let selectedPhoto else { return }
            isLoadingPhoto = true
            defer {
                isLoadingPhoto = false
                self.selectedPhoto = nil
            }
            do {
                guard let data = try await selectedPhoto.loadTransferable(type: Data.self),
                      UIImage(data: data) != nil else {
                    errorMessage = "Não foi possível carregar esta imagem. Escolha outra foto."
                    return
                }
                guard !Task.isCancelled else { return }
                update { item.uiImage = data }
            } catch {
                if !Task.isCancelled {
                    errorMessage = "Não foi possível carregar a foto. Tente novamente."
                }
            }
        }
        .buyingError($errorMessage)
    }

    private func openCamera() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            errorMessage = "A câmera não está disponível neste dispositivo. Você pode escolher uma foto da biblioteca."
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            isShowingCamera = true
        case .notDetermined:
            Task {
                if await AVCaptureDevice.requestAccess(for: .video) {
                    isShowingCamera = true
                } else {
                    isCameraPermissionDenied = true
                }
            }
        case .denied, .restricted:
            isCameraPermissionDenied = true
        @unknown default:
            errorMessage = "Não foi possível acessar a câmera. Você pode escolher uma foto da biblioteca."
        }
    }

    private func savedBinding<Value>(_ keyPath: ReferenceWritableKeyPath<BuyingItem, Value>) -> Binding<Value> {
        Binding(
            get: { item[keyPath: keyPath] },
            set: { value in update { item[keyPath: keyPath] = value } }
        )
    }

    private func update(_ change: () -> Void) {
        guard item.modelContext != nil, !item.isDeleted else { return }
        _ = saveBuyingChange(in: context, error: $errorMessage, change: change)
    }
}
