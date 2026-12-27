import Metal
import MustardCore
import SwiftUI

/// Renders the orb on the GPU, one texture pixel per orb pixel. The screen then enlarges it without smoothing, which keeps it cheap and sharp.
actor OrbRenderer {
  static let shared = OrbRenderer()
  private struct U { var size: SIMD2<Float>; var pad = SIMD2<Float>(); var a, b, c, d, e, hue, hue2: SIMD4<Float> }
  private var pipe: (any MTLComputePipelineState)?
  private var queue: (any MTLCommandQueue)?
  private var tried = false

  // Compiled at run time: this Mac has no Metal Toolchain component, and the source is shared with Android.
  private func prepare() {
    guard !tried else { return }
    tried = true
    guard let device = MTLCreateSystemDefaultDevice() else { return }
    let source = """
    #include <metal_stdlib>
    using namespace metal;
    struct U { float2 size; float2 pad; float4 a, b, c, d, e, hue, hue2; };
    \(OrbShader.source)
    kernel void draw(texture2d<float, access::write> o [[texture(0)]], constant U &u [[buffer(0)]], uint2 g [[thread_position_in_grid]]) {
      o.write(orb(float2(g) + 0.5, u.size, u.a, u.b, u.c, u.d, u.e, u.hue.xyz, u.hue2.xyz), g);
    }
    """
    do {
      guard let f = try device.makeLibrary(source: source, options: nil).makeFunction(name: "draw") else { return }
      pipe = try device.makeComputePipelineState(function: f); queue = device.makeCommandQueue()
    } catch { NSLog("Orb shader did not compile: \(error)") }
  }

  func image(_ v: OrbUniforms, cells n: Int) async -> CGImage? {
    prepare()
    guard let pipe, let queue, n > 0 else { return nil }
    let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: n, height: n, mipmapped: false)
    td.usage = [.shaderWrite]; td.storageMode = .shared
    guard let tex = queue.device.makeTexture(descriptor: td), let buffer = queue.makeCommandBuffer(), let enc = buffer.makeComputeCommandEncoder() else { return nil }
    let rgb = { (h: UInt32) in SIMD4<Float>(Float(h >> 16 & 255) / 255, Float(h >> 8 & 255) / 255, Float(h & 255) / 255, 1) }
    var u = U(size: [Float(n), Float(n)], a: v.a, b: v.b, c: v.c, d: v.d, e: v.e, hue: rgb(v.hue), hue2: rgb(v.hue2))
    enc.setComputePipelineState(pipe); enc.setTexture(tex, index: 0); enc.setBytes(&u, length: MemoryLayout<U>.stride, index: 0)
    enc.dispatchThreads(MTLSize(width: n, height: n, depth: 1), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1)); enc.endEncoding()
    await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in buffer.addCompletedHandler { _ in done.resume() }; buffer.commit() }
    var px = [UInt8](repeating: 0, count: n * n * 4)
    tex.getBytes(&px, bytesPerRow: n * 4, from: MTLRegionMake2D(0, 0, n, n), mipmapLevel: 0)
    guard let data = CGDataProvider(data: Data(px) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
    return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
  }
}

extension EnvironmentValues { @Entry var screenAwake = true }

/// A layer that shows small pictures enlarged without smoothing. SwiftUI only places it, frames go straight to the layer.
final class PixelLayerView: NSView {
  override init(frame: NSRect) {
    super.init(frame: frame)
    wantsLayer = true; layerContentsRedrawPolicy = .never
    layer?.magnificationFilter = .nearest; layer?.contentsGravity = .resize
    setAccessibilityElement(false)
  }
  required init?(coder: NSCoder) { nil }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
  func show(_ image: CGImage) { CATransaction.begin(); CATransaction.setDisableActions(true); layer?.contents = image; CATransaction.commit() }
}

struct PixelLayer: NSViewRepresentable {
  let view: PixelLayerView
  func makeNSView(context: Context) -> PixelLayerView { view }
  func updateNSView(_ view: PixelLayerView, context: Context) {}
}

struct OrbView: View {
  @Environment(\.look) private var look
  @Environment(\.screenAwake) private var awake
  let state: OrbState
  var diameter = 200.0
  /// What the state means here, for example "No AI is connected yet".
  var note = ""

  /// Not observed on purpose: a new frame changes one layer, not the whole window.
  @State private var stage = Stage()
  @MainActor private final class Stage { var motion = OrbMotion(); let screen = PixelLayerView() }

  private struct Key: Equatable { let state: OrbState, look: Look, fps: Int, cells: Int }

  var body: some View {
    let cell = OrbQuality.cell(diameter: diameter), cells = Int(diameter / cell)
    let fps = OrbQuality.fps(state, visible: awake, still: look.still || Snapshot.running, saver: ProcessInfo.processInfo.isLowPowerModeEnabled)
    PixelLayer(view: stage.screen)
    .frame(width: Double(cells) * cell, height: Double(cells) * cell)
    .accessibilityElement().accessibilityAddTraits(.isImage)
    .accessibilityLabel("Mustard").accessibilityValue("\(state.label). \(note.isEmpty ? state.meaning : note)")
    .task(id: Key(state: state, look: look, fps: fps, cells: cells)) {
      let clock = ContinuousClock(); var last = clock.now
      repeat {
        let now = clock.now, dt = Double((now - last).components.attoseconds) / 1e18 + Double((now - last).components.seconds); last = now
        stage.motion.step(dt, state: state, fall: look.seasonLook.speck.fall, still: fps == 0)
        if let next = await OrbRenderer.shared.image(stage.motion.uniforms(cell: 1, light: look.light, look: look.seasonLook, danger: look.light ? 0xE5484D : 0xFF7A70), cells: cells) { stage.screen.show(next) }
        guard fps > 0 else { break }
        try? await clock.sleep(until: now + .seconds(1.0 / Double(fps)))
      } while !Task.isCancelled
    }
  }
}
