import AppKit
import CmdTabCore
import SwiftUI

struct SwitcherView: View {
    @ObservedObject var viewModel: SwitcherViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if viewModel.windows.isEmpty {
                Text("No eligible windows")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 32)
            } else {
                ForEach(viewModel.windows) { window in
                    row(for: window)
                }
            }
            if let focusError = viewModel.focusError {
                VStack(alignment: .leading, spacing: 2) {
                    Text(focusError.message)
                    Text(focusError.remediation)
                        .foregroundStyle(.secondary)
                }
                .font(.footnote)
                .foregroundStyle(.orange)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .frame(width: 560)
        .background(.regularMaterial)
    }

    private var header: some View {
        HStack {
            Text("CmdTab")
                .font(.headline)
            Spacer()
            Text("Return focuses · Esc closes · Tab/↓/↑ moves")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func row(for window: WindowModel) -> some View {
        let selected = viewModel.selectedWindowID == window.id
        return HStack(spacing: 12) {
            thumbnail(for: window)
            VStack(alignment: .leading, spacing: 2) {
                Text(window.title.isEmpty ? "Untitled window" : window.title)
                    .lineLimit(1)
                Text(window.applicationName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(8)
        .background(selected ? Color.accentColor.opacity(0.15) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func thumbnail(for window: WindowModel) -> some View {
        if let preview = viewModel.preview(for: window.id),
           let imageData = preview.imageData,
           let image = NSImage(data: imageData) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 88, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel("Window thumbnail")
        } else if let iconData = window.applicationIconData,
                  let icon = NSImage(data: iconData) {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.18))
                .frame(width: 88, height: 56)
                .overlay(
                    Image(nsImage: icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 32, height: 32)
                )
                .accessibilityLabel("Application icon")
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.25))
                .frame(width: 88, height: 56)
                .overlay(Text(String(window.applicationName.prefix(1))).foregroundStyle(.white))
                .accessibilityHidden(true)
        }
    }
}
