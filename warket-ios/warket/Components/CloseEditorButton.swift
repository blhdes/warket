import SwiftUI

/// The ✕ of a sheet where someone writes: with unsaved changes it asks before losing them.
struct CloseEditorButton: View {
    let hasChanges: Bool
    let close: () -> Void
    @State private var isAsking = false

    var body: some View {
        Button(role: .close) {
            if hasChanges { isAsking = true } else { close() }
        }
        .confirmationDialog("Discard your changes?", isPresented: $isAsking, titleVisibility: .visible) {
            Button("Discard Changes", role: .destructive, action: close)
            Button("Keep Editing", role: .cancel) {}
        }
    }
}
