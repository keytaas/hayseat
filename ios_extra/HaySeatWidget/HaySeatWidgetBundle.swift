import SwiftUI
import WidgetKit

@main
struct HaySeatWidgetBundle: WidgetBundle {
  var body: some Widget {
    HaySeatWidget()
    AncToggleControl()
    AncCycleControl()
    PresetControl()
  }
}
