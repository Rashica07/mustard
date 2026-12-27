import MustardCore
import SwiftUI

/// The orb in the middle, the name on a small plate over its lower edge, and the chat below. Used by Chat and the quick bar.
struct OrbCrown: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  let diameter: Double
  var title = ""
  var status = ""

  var body: some View {
    VStack(spacing: 0) {
      OrbView(state: app.orb, diameter: diameter, note: app.orbNote)
      NamePlate().offset(y: -8).padding(.bottom, -4)
      if !title.isEmpty { Text(title).type(.title).foregroundStyle(look.text).lineLimit(1).accessibilityAddTraits(.isHeader) }
      if !status.isEmpty { Text(status).type(.small).foregroundStyle(look.soft).lineLimit(1) }
    }
  }
}

struct NamePlate: View {
  @Environment(\.look) private var look
  var body: some View {
    Text("Mustard").type(.small, medium: true).foregroundStyle(look.text).padding(.horizontal, 12).padding(.vertical, 3)
      .background { PixelRect(radius: 3).fill(look.raised) }.overlay { PixelRect(radius: 3).strokeBorder(look.line, lineWidth: 1) }.fixedSize()
  }
}
