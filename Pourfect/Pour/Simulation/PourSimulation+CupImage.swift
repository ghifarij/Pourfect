//
//  PourSimulation+CupImage.swift
//  Pourfect
//
//  A picture of the finished cup: one offscreen render of the current frame into a square,
//  cup centred with its rim and a little of the table around it. Stored with the pour and
//  used by Save to Photos and the gallery.
//

import Foundation
import Metal

extension PourSimulation {
    /// Cup radius (liquid edge) as a share of half the image side. Leaves room for the lip
    /// and its contact shadow.
    static let cupImageRadiusShare: CGFloat = 1 / 1.22

    /// Renders the cup as it looks now and encodes it as PNG. Ordered after every frame
    /// already committed, so it shows the latest step.
    func renderCupPNG(side: Int = 768) async -> Data? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Self.colorPixelFormat, width: side, height: side, mipmapped: false)
        descriptor.usage = [.renderTarget]
        descriptor.storageMode = .private
        let bytesPerRow = side * 4
        guard let texture = device.makeTexture(descriptor: descriptor),
              let readback = device.makeBuffer(length: bytesPerRow * side, options: .storageModeShared),
              let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }
        commandBuffer.label = "Cup image"

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        let bg = backgroundColor
        pass.colorAttachments[0].clearColor = MTLClearColor(red: Double(bg.x), green: Double(bg.y), blue: Double(bg.z), alpha: 1)
        let half = CGFloat(side) / 2
        let geometry = CupGeometry(center: CGPoint(x: half, y: half), radius: half * Self.cupImageRadiusShare)
        encodeRender(commandBuffer: commandBuffer, renderPass: pass, geometry: geometry, contentScale: 1)

        guard let blit = commandBuffer.makeBlitCommandEncoder() else { return nil }
        blit.copy(from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                  sourceSize: MTLSize(width: side, height: side, depth: 1), to: readback, destinationOffset: 0,
                  destinationBytesPerRow: bytesPerRow, destinationBytesPerImage: bytesPerRow * side)
        blit.endEncoding()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            commandBuffer.addCompletedHandler { _ in continuation.resume() }
            commandBuffer.commit()
        }
        let pixels = Data(bytes: readback.contents(), count: bytesPerRow * side)
        return await Task.detached(priority: .userInitiated) {
            CupImageEncoder.png(bgra: pixels, side: side)
        }.value
    }
}
