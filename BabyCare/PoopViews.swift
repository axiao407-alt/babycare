import SwiftUI
import SwiftData
import PhotosUI
import UIKit

struct PoopEditor: View {
    @Bindable var poop: PoopRecord
    let isNew: Bool

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var photo: UIImage?
    @State private var confirmDelete = false

    init(poop: PoopRecord, isNew: Bool) {
        self.poop = poop
        self.isNew = isNew
        _photo = State(initialValue: PhotoStore.load(poop.photoName))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("时间") {
                    DatePicker("拉臭臭时间", selection: $poop.time)
                }

                Section("颜色") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4),
                              spacing: 10) {
                        ForEach(PoopColor.allCases) { c in
                            Button {
                                poop.color = c
                                haptic(.light)
                            } label: {
                                VStack(spacing: 5) {
                                    Circle()
                                        .fill(c.swatch)
                                        .frame(width: 34, height: 34)
                                        .overlay(
                                            Circle().strokeBorder(
                                                poop.color == c ? Palette.ink : .clear,
                                                lineWidth: 2.5
                                            )
                                        )
                                        .overlay {
                                            if poop.color == c {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 13, weight: .bold))
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                    Text(c.rawValue)
                                        .font(.rounded(.caption2, weight: poop.color == c ? .bold : .regular))
                                        .foregroundStyle(Palette.ink)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, bottom: 10, leading: 12, trailing: 12))
                    if let alert = poop.color.alert {
                        Label(alert, systemImage: "exclamationmark.triangle.fill")
                            .font(.rounded(.footnote))
                            .foregroundStyle(Palette.danger)
                    }
                }

                Section("性状") {
                    SingleChipRow(options: PoopTexture.allCases.map(\.rawValue),
                                  selection: $poop.textureRaw)
                        .listRowInsets(EdgeInsets(top: 8, bottom: 8, leading: 12, trailing: 12))
                }

                Section("照片（只存本机）") {
                    if let photo {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .listRowInsets(EdgeInsets(top: 8, bottom: 8, leading: 12, trailing: 12))
                        Button("移除照片", role: .destructive) { removePhoto() }
                    }
                    HStack(spacing: 12) {
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Label("从相册选", systemImage: "photo.on.rectangle")
                                .font(.rounded(.footnote, weight: .semibold))
                        }
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button {
                                showCamera = true
                            } label: {
                                Label("拍一张", systemImage: "camera.fill")
                                    .font(.rounded(.footnote, weight: .semibold))
                            }
                        }
                    }
                }

                Section("备注") {
                    TextField("气味、量多量少…（可选）", text: $poop.note, axis: .vertical)
                        .lineLimit(2...4)
                }

                if !isNew {
                    Section {
                        Button("删除这条便便记录", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(isNew ? "记一次便便" : "便便记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        if isNew { PhotoStore.delete(poop.photoName) }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if isNew { context.insert(poop) }
                        try? context.save()
                        haptic(.light)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onChange(of: pickerItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        attach(img)
                    }
                }
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { img in attach(img) }
                    .ignoresSafeArea()
            }
            .confirmationDialog("删除这条便便记录？照片也会一并删除。",
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    PhotoStore.delete(poop.photoName)
                    context.delete(poop)
                    try? context.save()
                    dismiss()
                }
            }
        }
    }

    private func attach(_ img: UIImage) {
        PhotoStore.delete(poop.photoName)
        poop.photoName = PhotoStore.save(img)
        photo = img
        haptic(.light)
    }

    private func removePhoto() {
        PhotoStore.delete(poop.photoName)
        poop.photoName = nil
        photo = nil
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    let onPick: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage {
                parent.onPick(img)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}