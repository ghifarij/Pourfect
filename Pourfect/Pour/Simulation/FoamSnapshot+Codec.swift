//
//  FoamSnapshot+Codec.swift
//  Pourfect
//
//  A compact binary form of a `FoamSnapshot` (one byte per texel for foam and milk), used for
//  the reference-pour fixtures that recognition is tested against. Crema is not stored
//  (recognition doesn't read it) and decodes as fresh crema.
//
//  Layout (little-endian): "PFS2", UInt16 width, UInt16 height, then width × height bytes of
//  foam, then of milk, row 0 = bottom of the cup. Each byte is value / 2 quantised to 0…255.
//

import Foundation

nonisolated extension FoamSnapshot {
    private static let magic: [UInt8] = Array("PFS2".utf8)
    private static let scale: Float = 2

    enum CodecError: Error, Equatable {
        case badHeader
        case truncated
    }

    func encoded() -> Data {
        var data = Data(Self.magic)
        withUnsafeBytes(of: UInt16(width).littleEndian) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: UInt16(height).littleEndian) { data.append(contentsOf: $0) }
        for channel in [foam, milk] {
            data.append(contentsOf: channel.map { v -> UInt8 in
                UInt8((min(max(v / Self.scale, 0), 1) * 255).rounded())
            })
        }
        return data
    }

    init(encoded data: Data) throws {
        let bytes = [UInt8](data)
        guard bytes.count >= 8, Array(bytes[0..<4]) == Self.magic else { throw CodecError.badHeader }
        let width = Int(bytes[4]) | Int(bytes[5]) << 8
        let height = Int(bytes[6]) | Int(bytes[7]) << 8
        let count = width * height
        guard width > 0, height > 0 else { throw CodecError.badHeader }
        guard bytes.count >= 8 + count * 2 else { throw CodecError.truncated }
        func channel(_ i: Int) -> [Float] {
            bytes[(8 + i * count)..<(8 + (i + 1) * count)].map { Float($0) / 255 * Self.scale }
        }
        self.init(width: width, height: height, foam: channel(0),
                  crema: [Float](repeating: 1, count: count), milk: channel(1))
    }
}
