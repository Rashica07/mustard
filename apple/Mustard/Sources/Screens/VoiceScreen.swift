import MustardCore
import SwiftUI

struct VoiceScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  let wide: Bool
  @State private var note = ""
  private let copy = Route.voice.copy

  var body: some View {
    GeometryReader { g in
      let talking = app.phase == .success && app.samples != nil
      HStack(spacing: 0) {
        ScrollView {
          VStack(spacing: look.pad(20)) {
            Spacer(minLength: 0)
            OrbView(state: app.orb, diameter: min(420, max(180, g.size.height * 0.46)), note: app.preview == nil ? "The microphone is off" : app.orbNote)
            VStack(spacing: 8) {
              Text(title).type(.display).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
              Text(line).type(.body).foregroundStyle(look.soft).multilineTextAlignment(.center)
            }
            .fixedSize(horizontal: false, vertical: true)
            if app.phase == .loading { PixelBar() }
            MicrophoneState(on: talking)
            if app.phase == .failure { TroubleBlock(copy: copy.failure).frame(maxWidth: 560) } else { controls(talking) }
            if app.preview == nil { LaterNote(text: copy.later).fixedSize(horizontal: g.size.width > 700 * look.scale, vertical: true).frame(maxWidth: 640 * look.scale) }
            if !note.isEmpty { HStack(spacing: 8) { LitPixel(); Text(note).type(.small).foregroundStyle(look.soft) } }
            if talking, !wide { transcript.frame(maxWidth: 520) }
            Spacer(minLength: 0)
          }
          .frame(maxWidth: .infinity, minHeight: g.size.height - 48).padding(24)
        }
        .scrollIndicators(.never)
        if talking, wide {
          Rectangle().fill(look.line).frame(width: 1)
          ScrollView { transcript.padding(24).padding(.top, 16) }.scrollIndicators(.never).frame(width: 320 * (1 + (look.scale - 1) * 0.6)).background(look.surface)
        }
      }
    }
  }

  private var title: String { switch app.phase { case .loading: copy.loading.title; case .empty: copy.empty.title; case .success: "Listening"; case .failure: "Not listening" } }
  private var line: String { switch app.phase { case .loading: copy.loading.body; case .empty: copy.empty.body; case .success: "Stop talking for a moment and Mustard answers"; case .failure: "Nothing was recorded" } }

  private func controls(_ talking: Bool) -> some View {
    HStack(spacing: 8) {
      if talking {
        ActionButton("Stop listening", icon: .stop, kind: .primary) { say("This is a preview") }
      } else if app.phase != .loading {
        ActionButton("Hold to talk", icon: .voice, kind: .primary) { say(app.preview == nil ? "Voice is not built yet, so the microphone stays off" : "This is a preview") }
        ActionButton("Keep listening") { say(app.preview == nil ? "Voice is not built yet, so the microphone stays off" : "This is a preview") }
      }
      ActionButton("Type instead", icon: .keyboard) { app.open(.chat); app.focusComposer += 1 }
    }
  }
  private func say(_ s: String) { note = s }

  private var transcript: some View {
    VStack(alignment: .leading, spacing: 20) {
      SectionTitle("Transcript", note: "Saved in the chat")
      ForEach(Array((app.samples?.transcript ?? []).enumerated()), id: \.offset) { i, l in
        VStack(alignment: .leading, spacing: 3) {
          Text(l.who == "you" ? "You" : "Mustard").type(.caption).foregroundStyle(look.faint)
          HStack(alignment: .lastTextBaseline, spacing: 6) { Text(l.text).type(.body).foregroundStyle(l.who == "you" ? look.text : look.soft).fixedSize(horizontal: false, vertical: true); if i == (app.samples?.transcript.count ?? 0) - 1 { LitPixel() } }
        }
        .accessibilityElement(children: .combine)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Never leave this to the orb alone: words, an icon and a colour say whether the microphone is on.
struct MicrophoneState: View {
  @Environment(\.look) private var look
  let on: Bool
  var body: some View {
    HStack(spacing: 10) {
      PixelIcon(on ? .voice : .voiceOff).foregroundStyle(on ? look.accent : look.soft)
      Text(on ? "Microphone on" : "Microphone off").type(.body, medium: true)
      if on { HStack(alignment: .center, spacing: 2) { ForEach([3, 6, 9, 5, 8, 4, 2], id: \.self) { Rectangle().fill(look.accent).frame(width: 4, height: CGFloat($0 * 2)) } }.decoration() }
    }
    .padding(.horizontal, 14).frame(minHeight: look.size(36)).background { PixelRect().fill(look.raised) }
    .accessibilityElement(children: .combine)
  }
}
