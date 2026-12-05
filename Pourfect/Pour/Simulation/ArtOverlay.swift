//
//  ArtOverlay.swift
//  Pourfect
//
//  The guided pour's art and guide, handed to the renderer once per frame
//  (DECISIONS "Guided two-stage pour"). The renderer treats the art as foam on the crema, so
//  it is lit, raised and haloed exactly like simulated milk, and draws the guide on the
//  crema underneath it, so the milk covers the line as it's poured.
//
//  Images are uploaded to the GPU only when `key` changes (a new move); between changes only
//  the scalars move.
//

import Metal

nonisolated struct ArtOverlayFrame: Sendable {
    /// Identity of the images below. Change it whenever any image changes.
    var key: Int
    var side: Int
    /// Milk before and after the current move (r8, row 0 = top of the screen).
    var before: [UInt8]
    var after: [UInt8]
    /// When each pixel of the move's new milk appears (r8).
    var reveal: [UInt8]
    /// Guide line alpha and distance along it (rg8), or nil for no guide.
    var guide: [UInt8]?
    /// The finished pattern's edges (r8), or nil.
    var outline: [UInt8]?
    /// Reveal front 0…1: pixels whose reveal value is below it show `after`.
    var front: Float
    /// 0…1.
    var guideOpacity: Float
    var outlineOpacity: Float
    /// Share of the guide's path already poured (0…1); that part fades.
    var guideDone: Float
}

nonisolated extension ArtOverlayFrame {
    /// Half-width of the reveal front's soft edge, in reveal units (the shader's `art.y`).
    static let revealWidth: Float = 0.05

    /// The milk this frame shows (0…255 per pixel), computed as the shader does: `after`
    /// wherever the reveal front has passed, `before` elsewhere. For crossfading between two
    /// frames.
    func coverage() -> [UInt8] {
        let w = Self.revealWidth
        let f = front * (1 + 2 * w) - w
        var out = [UInt8](repeating: 0, count: before.count)
        guard after.count == before.count, reveal.count == before.count else { return before }
        for i in out.indices {
            let t = Float(reveal[i]) / 255
            let x = min(max((f - (t - w)) / (2 * w), 0), 1)
            let s = x * x * (3 - 2 * x)
            let b = Float(before[i]), n = Float(after[i])
            out[i] = UInt8((b + (n - b) * s).rounded())
        }
        return out
    }

    /// A crossfade from what `from` shows to what `to` shows: the new milk spreads outward
    /// from the cup's centre as `front` goes 0 → 1. No guide or outline.
    static func crossfade(from: ArtOverlayFrame, to: ArtOverlayFrame, key: Int) -> ArtOverlayFrame? {
        guard from.side == to.side else { return nil }
        let side = to.side
        var reveal = [UInt8](repeating: 0, count: side * side)
        for row in 0..<side {
            for column in 0..<side {
                let x = (Float(column) + 0.5) / Float(side) * 2 - 1
                let y = 1 - (Float(row) + 0.5) / Float(side) * 2
                reveal[row * side + column] = UInt8(min((x * x + y * y).squareRoot(), 1) * 255)
            }
        }
        return ArtOverlayFrame(key: key, side: side, before: from.coverage(), after: to.coverage(), reveal: reveal,
                               guide: nil, outline: nil, front: 0, guideOpacity: 0, outlineOpacity: 0,
                               guideDone: 0)
    }
}

/// Supplies the overlay for the frame about to be drawn. Implemented by the tutorial and free pours.
protocol ArtOverlaySource: AnyObject {
    func artOverlayFrame() -> ArtOverlayFrame?
}

/// The overlay's textures, rebuilt when the frame's key changes. Fresh textures each time,
/// so frames still in flight keep reading the old ones.
final class ArtOverlayTextures {
    private(set) var key: Int?
    private(set) var before: MTLTexture?
    private(set) var after: MTLTexture?
    private(set) var reveal: MTLTexture?
    private(set) var guide: MTLTexture?
    private(set) var outline: MTLTexture?
    /// A 1×1 stand-in for a missing image.
    let blankR: MTLTexture
    let blankRG: MTLTexture

    init?(device: MTLDevice) {
        guard let r = Self.texture(device: device, format: .r8Unorm, side: 1, bytes: [0], channels: 1),
              let rg = Self.texture(device: device, format: .rg8Unorm, side: 1, bytes: [0, 0], channels: 2)
        else { return nil }
        blankR = r
        blankRG = rg
        self.device = device
    }

    private let device: MTLDevice

    func update(with frame: ArtOverlayFrame) {
        guard frame.key != key else { return }
        key = frame.key
        let side = frame.side
        before = Self.texture(device: device, format: .r8Unorm, side: side, bytes: frame.before, channels: 1)
        after = Self.texture(device: device, format: .r8Unorm, side: side, bytes: frame.after, channels: 1)
        reveal = Self.texture(device: device, format: .r8Unorm, side: side, bytes: frame.reveal, channels: 1)
        guide = frame.guide.flatMap { Self.texture(device: device, format: .rg8Unorm, side: side, bytes: $0, channels: 2) }
        outline = frame.outline.flatMap { Self.texture(device: device, format: .r8Unorm, side: side, bytes: $0, channels: 1) }
    }

    private static func texture(device: MTLDevice, format: MTLPixelFormat, side: Int, bytes: [UInt8],
                                channels: Int) -> MTLTexture? {
        guard bytes.count == side * side * channels else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: side, height: side,
                                                                  mipmapped: false)
        descriptor.usage = [.shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        texture.label = "Art overlay"
        bytes.withUnsafeBytes { raw in
            texture.replace(region: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0,
                            withBytes: raw.baseAddress!, bytesPerRow: side * channels)
        }
        return texture
    }
}
