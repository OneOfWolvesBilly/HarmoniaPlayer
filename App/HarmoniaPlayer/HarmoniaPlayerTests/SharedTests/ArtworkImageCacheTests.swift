//
//  ArtworkImageCacheTests.swift
//  HarmoniaPlayerTests / SharedTests
//
//  Tests for ArtworkImageCache: one decode per track id and artwork bytes.
//

import AppKit
import XCTest
@testable import Harmonia_Player

/// `@MainActor` is required because `ArtworkImageCache` is `@MainActor` isolated.
@MainActor
final class ArtworkImageCacheTests: XCTestCase {

    private var sut: ArtworkImageCache!

    override func setUp() async throws {
        try await super.setUp()
        sut = ArtworkImageCache()
    }

    override func tearDown() async throws {
        sut = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    /// PNG bytes for a `size` × `size` bitmap; different sizes give different bytes.
    private func makePNGData(size: Int) -> Data {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: size,
            pixelsHigh: size,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        return rep.representation(using: .png, properties: [:])!
    }

    private func makeTrack(id: UUID = UUID(), artworkData: Data?) -> Track {
        Track(
            id: id,
            url: URL(fileURLWithPath: "/tmp/artwork-cache-test.mp3"),
            title: "Song",
            artworkData: artworkData
        )
    }

    // MARK: - Reuse

    func testImage_SameTrackTwice_ReturnsSameInstance() {
        let track = makeTrack(artworkData: makePNGData(size: 2))

        let first = sut.image(for: track)
        let second = sut.image(for: track)

        XCTAssertNotNil(first)
        XCTAssertNotNil(second)
        XCTAssertTrue(first === second)
    }

    // MARK: - Re-decode

    func testImage_DifferentTrack_DecodesNewInstance() {
        let trackT = makeTrack(artworkData: makePNGData(size: 2))
        let trackU = makeTrack(artworkData: makePNGData(size: 2))
        let imageT = sut.image(for: trackT)

        let imageU = sut.image(for: trackU)

        XCTAssertNotNil(imageU)
        XCTAssertFalse(imageT === imageU)
    }

    func testImage_SameTrackChangedArtwork_DecodesNewInstance() {
        let id = UUID()
        let original = makeTrack(id: id, artworkData: makePNGData(size: 2))
        let changed = makeTrack(id: id, artworkData: makePNGData(size: 3))
        let originalImage = sut.image(for: original)

        let changedImage = sut.image(for: changed)

        XCTAssertNotNil(changedImage)
        XCTAssertFalse(originalImage === changedImage)
    }

    // MARK: - No image

    func testImage_NoTrackOrNoArtwork_ReturnsNil() {
        XCTAssertNil(sut.image(for: nil))
        XCTAssertNil(sut.image(for: makeTrack(artworkData: nil)))
    }

    func testImage_UndecodableData_ReturnsNil() {
        let track = makeTrack(artworkData: Data([0x00, 0x01, 0x02]))

        XCTAssertNil(sut.image(for: track))
    }
}
