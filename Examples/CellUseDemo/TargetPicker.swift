import DeviceHubClient
import DeviceHubCore
import DeviceHubMedia
import SwiftUI
import UIKit

struct TargetPicker: View {
    let frame: RemoteDisplayFrame
    let confirm: (Double, Double) -> Void
    @State private var point: CGPoint?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let compact = geometry.size.height < 460 || verticalSizeClass == .compact
                Group {
                    if compact {
                        HStack(alignment: .top, spacing: 12) {
                            image
                            controls(compact: true)
                                .frame(width: min(260, geometry.size.width * 0.38))
                        }
                    } else {
                        VStack(spacing: 12) {
                            instruction
                            image
                            controls(compact: false)
                        }
                    }
                }
                .padding(.horizontal, compact ? 12 : 16)
                .padding(.vertical, compact ? 8 : 12)
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
            .navigationTitle("Select the test target")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }

    private var instruction: some View {
        Text("Check that this is Calculator showing 0. Tap the center of 7 in this image, then confirm.")
            .font(.callout)
            .multilineTextAlignment(.leading)
    }

    private var image: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / Double(frame.image.width),
                            geometry.size.height / Double(frame.image.height))
            let width = Double(frame.image.width) * scale
            let height = Double(frame.image.height) * scale
            Image(uiImage: UIImage(cgImage: frame.image))
                .resizable().frame(width: width, height: height)
                .overlay {
                    if let point {
                        Image(systemName: "plus.circle.fill")
                            .font(.title).foregroundStyle(.cyan)
                            .position(x: point.x * width, y: point.y * height)
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { value in
                    let x = value.location.x / width, y = value.location.y / height
                    if (0.02...0.98).contains(x), (0.02...0.98).contains(y) {
                        point = CGPoint(x: x, y: y)
                    }
                })
                .frame(width: geometry.size.width, height: geometry.size.height)
                .privacySensitive()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func controls(compact: Bool) -> some View {
        if compact {
            ScrollView {
                controlStack(compact: true).frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            controlStack(compact: false)
        }
    }

    private func controlStack(compact: Bool) -> some View {
        VStack(alignment: compact ? HorizontalAlignment.leading : .center, spacing: compact ? 8 : 12) {
            if compact { instruction }
            Button("Confirm 7 target") {
                if let point { confirm(point.x, point.y); dismiss() }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .frame(maxWidth: compact ? CGFloat.infinity : nil, minHeight: 44)
            .disabled(point == nil)
            Text("Saving the selection sends no input. Arm it from the main screen when connected.")
                .font(.caption).foregroundStyle(.secondary)
                .multilineTextAlignment(compact ? .leading : .center)
        }
    }
}
