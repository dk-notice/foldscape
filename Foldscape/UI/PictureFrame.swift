import SwiftUI

/// The room the panels leave for the picture, with the picture laid out inside it at the
/// aspect lock's shape and a dark matte around it (step 74). Free fills the room, as before.
///
/// The picture's own view is made smaller, instead of drawing into part of a full-size one: the
/// renderer's size, the camera's aspect, every click, zoom, eyedropper and probe already measure
/// from that view, so they all follow the lock without knowing of it, and no shader does either.
///
/// The picture is one view whatever the shape (one `frame`, its sides nil when free, never an
/// `if`): a second view would be a second `ViewportView`, and with it a second renderer
/// (`PictureFrameTests`).
struct PictureFrame<Picture: View>: View {
    let viewport: ViewportState
    @ViewBuilder let picture: Picture
    @Environment(\.displayScale) private var displayScale

    /// Dark, but not black: a picture with a black backdrop still shows where it ends.
    static var matte: Color { Color(white: 0.075) }

    var body: some View {
        GeometryReader { area in
            // Read here, in this small view's body: read in `ContentView`, a change of shape
            // would work out the whole window again.
            let rect = Self.pictureRect(for: viewport.aspectLock, in: area.size, displayScale: displayScale)
            picture
                // Over the picture itself, so the guides end where it does, never on the matte.
                .overlay { CompositionGuidesOverlay(viewport: viewport) }
                .frame(width: rect?.width, height: rect?.height)
                .padding(.leading, rect?.minX ?? 0)
                .padding(.top, rect?.minY ?? 0)
        }
        .background(Self.matte)
    }

    /// Where the picture goes in an area of `size` points, or nil to fill it (a free picture, or
    /// an area with no room yet). In points that are whole pixels on this display, so the
    /// drawable has exactly the fitted size and the picture isn't resampled.
    static func pictureRect(for lock: AspectLock, in size: CGSize, displayScale: CGFloat) -> CGRect? {
        guard lock.ratio != nil, displayScale > 0, size.width > 0, size.height > 0 else { return nil }
        // An area is whole pixels already, but for a float's tail: 799.9999 is 800.
        func pixels(_ points: CGFloat) -> Int { Int((points * displayScale + 0.01).rounded(.down)) }
        let fitted = lock.pictureRect(inAreaOfPixels: (pixels(size.width), pixels(size.height)))
        guard fitted.width > 0, fitted.height > 0 else { return nil }
        return CGRect(x: CGFloat(fitted.x) / displayScale, y: CGFloat(fitted.y) / displayScale,
                      width: CGFloat(fitted.width) / displayScale, height: CGFloat(fitted.height) / displayScale)
    }
}
