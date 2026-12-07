// Makes the clips of the exhibition's life story (Model/Exhibit.swift). Not part of the app.
// For every <age>.mp4 in the source folder it writes, into the output folder:
//   nora-<age>.mov       only the person, HEVC with alpha (what the wall shows)
//   nora-<age>-raw.mov   the same frames with their background
// Both keep the whole frame and have no sound. It also prints where the head top and the feet are
// (fractions of the frame, from the top), which go into Exhibit.swift.
//
//   swiftc -O scripts/make-exhibit-clips.swift -o /tmp/make-exhibit-clips
//   /tmp/make-exhibit-clips <source folder> HeightRitual/Resources/Exhibit [age ...]
//
// macOS 14 or later, Apple silicon.
import AVFoundation
import CoreImage
import VideoToolbox
import Vision

/// Frames to keep. The generated clips of ages 3 and 10 start with Nora standing there, then she is
/// gone and walks in; age 16 ends on an empty wall.
let keep: [String: Range<Int>] = ["3": 19..<97, "10": 11..<97, "16": 0..<88]

/// A part of the frame (fractions, from the top left) that hardly moves but is not found in every
/// frame: there every frame gets the median mask of the whole clip. Age 5: the bag in her hand.
let still: [String: CGRect] = ["5": CGRect(x: 0.567, y: 0.705, width: 0.22, height: 0.245)]

/// Replaces the masks (one byte per pixel) inside `area` by their median over time.
func steady(_ masks: inout [[UInt8]], width: Int, height: Int, area: CGRect) {
    for y in Int(area.minY * Double(height))..<Int(area.maxY * Double(height)) {
        for x in Int(area.minX * Double(width))..<Int(area.maxX * Double(width)) {
            let i = y * width + x
            let median = masks.map { $0[i] }.sorted()[masks.count / 2]
            for frame in masks.indices { masks[frame][i] = median }
        }
    }
}

struct Mask {
    let width: Int, height: Int
    var values: [Float]

    init(_ buffer: CVPixelBuffer) {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        width = CVPixelBufferGetWidth(buffer)
        height = CVPixelBufferGetHeight(buffer)
        let row = CVPixelBufferGetBytesPerRow(buffer), base = CVPixelBufferGetBaseAddress(buffer)!
        let bytes = CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_OneComponent8
        values = []
        values.reserveCapacity(width * height)
        for y in 0..<height {
            let line = base + y * row
            for x in 0..<width {
                values.append(bytes ? Float(line.load(fromByteOffset: x, as: UInt8.self)) / 255
                                    : line.load(fromByteOffset: x * 4, as: Float.self))
            }
        }
    }

    var share: Double { Double(values.reduce(0) { $0 + ($1 > 0.5 ? 1 : 0) }) / Double(values.count) }

    /// Top and bottom of the mask in the middle of the frame, where Nora stands. A hand beside her
    /// head or a ball in front of her does not count.
    var body: (top: Double, bottom: Double)? {
        let columns = Int(Double(width) * 0.44)..<Int(Double(width) * 0.56)
        let rows = (0..<height).filter { y in columns.contains { values[y * width + $0] > 0.5 } }
        guard let first = rows.first, let last = rows.last else { return nil }
        return (Double(first) / Double(height), Double(last + 1) / Double(height))
    }
}

func writer(_ url: URL, _ codec: AVVideoCodecType, _ size: CGSize, _ compression: [String: Any]) throws
    -> (AVAssetWriter, AVAssetWriterInputPixelBufferAdaptor) {
    try? FileManager.default.removeItem(at: url)
    let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: codec, AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
        AVVideoCompressionPropertiesKey: compression,
    ])
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: size.width, kCVPixelBufferHeightKey as String: size.height,
    ])
    writer.add(input)
    guard writer.startWriting() else { throw writer.error! }
    writer.startSession(atSourceTime: .zero)
    return (writer, adaptor)
}

func append(_ buffer: CVPixelBuffer, _ time: CMTime, to adaptor: AVAssetWriterInputPixelBufferAdaptor) async throws {
    while !adaptor.assetWriterInput.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
    adaptor.append(buffer, withPresentationTime: time)
}

func convert(_ age: String, from source: URL, to folder: URL) async throws {
    let asset = AVURLAsset(url: source.appendingPathComponent("\(age).mp4"))
    let track = try await asset.loadTracks(withMediaType: .video)[0]
    let size = try await track.load(.naturalSize)
    let bounds = CGRect(origin: .zero, size: size)
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    ])
    reader.add(output)
    reader.startReading()
    let (cutWriter, cut) = try writer(folder.appendingPathComponent("nora-\(age).mov"), .hevcWithAlpha, size, [
        AVVideoAverageBitRateKey: 5_000_000, kVTCompressionPropertyKey_TargetQualityForAlpha as String: 0.8,
    ])
    let (rawWriter, raw) = try writer(folder.appendingPathComponent("nora-\(age)-raw.mov"), .hevc, size, [
        AVVideoAverageBitRateKey: 3_000_000,
    ])

    let context = CIContext()
    let clear = CIImage(color: .clear).cropped(to: bounds)
    // Fades the sides of the frame, so someone walking in or an arm reaching in has no hard edge.
    let fade = size.width * 0.07
    func side(_ from: CGFloat, _ to: CGFloat) -> CIImage {
        CIFilter(name: "CILinearGradient", parameters: [
            "inputPoint0": CIVector(x: from, y: 0), "inputColor0": CIColor.black,
            "inputPoint1": CIVector(x: to, y: 0), "inputColor1": CIColor.white,
        ])!.outputImage!.cropped(to: bounds)
    }
    let sides = side(0, fade).applyingFilter("CIMultiplyCompositing", parameters: [
        kCIInputBackgroundImageKey: side(size.width, size.width - fade)])

    var index = -1, start: CMTime?, report: [String] = []
    var frames: [(buffer: CVPixelBuffer, time: CMTime)] = [], masks: [[UInt8]] = []
    let width = Int(size.width), height = Int(size.height), gray = CGColorSpaceCreateDeviceGray()
    while let sample = output.copyNextSampleBuffer() {
        guard let frame = CMSampleBufferGetImageBuffer(sample) else { continue }
        index += 1
        if let range = keep[age], !range.contains(index) { continue }
        let stamp = CMSampleBufferGetPresentationTimeStamp(sample)
        if start == nil { start = stamp }
        let time = stamp - start!

        let person = VNGeneratePersonSegmentationRequest()
        person.qualityLevel = .accurate
        person.outputPixelFormat = kCVPixelFormatType_OneComponent8
        let things = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: frame)
        try handler.perform([person, things])

        let personBuffer = person.results![0].pixelBuffer
        let small = CIImage(cvPixelBuffer: personBuffer)
        // A little more contrast: drops the faint ghosts of things that are not the person.
        var mask = small
            .transformed(by: .init(scaleX: size.width / small.extent.width, y: size.height / small.extent.height))
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 1.6, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 1.6, y: 0, z: 0, w: 0),
                "inputBVector": CIVector(x: 1.6, y: 0, z: 0, w: 0), "inputBiasVector": CIVector(x: -0.4, y: -0.4, z: -0.4, w: 0),
            ])
            .applyingFilter("CIColorClamp")
        // What she wears or holds (crown, ball) comes from the foreground mask. On an empty wall that
        // mask is the wall itself, so a large one is not used.
        if let found = things.results?.first {
            let buffer = try found.generateScaledMaskForImage(forInstances: found.allInstances, from: handler)
            if Mask(buffer).share < 0.35 {
                let image = CIImage(cvPixelBuffer: buffer).applyingFilter("CIColorMatrix", parameters: [
                    "inputGVector": CIVector(x: 1, y: 0, z: 0, w: 0), "inputBVector": CIVector(x: 1, y: 0, z: 0, w: 0),
                ])
                mask = mask.applyingFilter("CILightenBlendMode", parameters: [kCIInputBackgroundImageKey: image])
            }
        }
        mask = mask.applyingFilter("CIMultiplyCompositing", parameters: [kCIInputBackgroundImageKey: sides])

        var bytes = [UInt8](repeating: 0, count: width * height)
        context.render(mask, toBitmap: &bytes, rowBytes: width, bounds: bounds, format: .L8, colorSpace: gray)
        masks.append(bytes)
        frames.append((frame, time))

        if index % 12 == 0 {
            report.append(Mask(personBuffer).body.map { String(format: "%d: %.3f-%.3f", index, $0.top, $0.bottom) } ?? "\(index): nobody")
        }
    }
    if let area = still[age] { steady(&masks, width: width, height: height, area: area) }
    for (frame, bytes) in zip(frames, masks) {
        let mask = CIImage(bitmapData: Data(bytes), bytesPerRow: width, size: size, format: .L8, colorSpace: gray)
        let image = CIImage(cvPixelBuffer: frame.buffer).applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: clear, kCIInputMaskImageKey: mask,
        ]).composited(over: clear)
        var out: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, cut.pixelBufferPool!, &out)
        context.render(image, to: out!, bounds: bounds, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        try await append(out!, frame.time, to: cut)
        try await append(frame.buffer, frame.time, to: raw)
    }
    for (writer, adaptor) in [(cutWriter, cut), (rawWriter, raw)] {
        adaptor.assetWriterInput.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error! }
    }
    print("\(age):", report.joined(separator: "  "))
}

let arguments = CommandLine.arguments
guard arguments.count > 2 else { fatalError("usage: make-exhibit-clips <source folder> <output folder> [age ...]") }
let source = URL(fileURLWithPath: arguments[1]), folder = URL(fileURLWithPath: arguments[2])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let ages = arguments.count > 3 ? Array(arguments[3...]) : ["1", "2", "3", "4", "5", "6", "8", "10", "12", "14", "16", "19"]
for age in ages { try await convert(age, from: source, to: folder) }
