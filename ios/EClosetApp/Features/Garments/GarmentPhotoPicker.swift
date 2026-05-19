import PhotosUI
import SwiftUI

struct GarmentPhotoPicker: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var selectedItem: PhotosPickerItem?

    func body(content: Content) -> some View {
        content.photosPicker(isPresented: $isPresented, selection: $selectedItem, matching: .images)
    }
}

extension View {
    func garmentPhotoPicker(isPresented: Binding<Bool>, selectedItem: Binding<PhotosPickerItem?>) -> some View {
        modifier(GarmentPhotoPicker(isPresented: isPresented, selectedItem: selectedItem))
    }
}
