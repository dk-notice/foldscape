import SwiftUI

extension View {
    /// The label of one segment in a Darkroom pill bar: the inspector's and the Studio Drawer's
    /// tabs, the Vary scope and strength rows, a light's Front / Rim choice. Caption text, bolder
    /// and on a lighter plate when selected, as wide as its share of the bar. The bar itself
    /// (spacing, padding, the track behind) is each caller's, since they differ.
    func pillSegment(isSelected: Bool, verticalPadding: CGFloat = 5, cornerRadius: CGFloat = 6) -> some View {
        font(.caption.weight(isSelected ? .semibold : .medium))
            .foregroundStyle(isSelected ? .primary : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, verticalPadding)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(.primary.opacity(0.16))
                }
            }
            .contentShape(.rect(cornerRadius: cornerRadius))
    }
}
