//
//  ArtworkImageCache.swift
//  HarmoniaPlayer / Shared / Views
//
//  SPDX-License-Identifier: MIT
//
//  PURPOSE
//  -------
//  Keeps the decoded album art of the current track so the player panel's
//  art view does not decode `artworkData` on every render or resize.
//

import AppKit

/// Decodes a track's embedded artwork once and returns the same image
/// until the track or its artwork changes.
///
/// Owned by the player panel's album art view, so the art is not decoded
/// again when the view re-renders or is resized.
@MainActor
final class ArtworkImageCache {

    private var trackID: UUID?
    private var artworkData: Data?
    private var image: NSImage?

    /// The decoded artwork of `track`, or `nil` when there is no track,
    /// the track has no artwork, or the data is not a decodable image.
    /// Decodes only when `track.id` or `track.artworkData` differs from
    /// the previous call.
    func image(for track: Track?) -> NSImage? {
        guard let track, let data = track.artworkData else {
            trackID = nil
            artworkData = nil
            image = nil
            return nil
        }
        if track.id == trackID, data == artworkData {
            return image
        }
        trackID = track.id
        artworkData = data
        image = NSImage(data: data)
        return image
    }
}
