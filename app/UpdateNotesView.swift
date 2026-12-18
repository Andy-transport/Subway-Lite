import SwiftUI

// MARK: - Update-notes page (native SwiftUI, user 2026-12-17)
//
// The second first-launch popup (“轻地铁”新功能): Home-style
// sheet — big left-aligned title, blue-symbol feature rows
// (bold headline + grey body), small footnote and a blue
// capsule confirm pinned above the safe area. Content still
// comes from the web payload (structured items, with the
// plain-lines fallback parsed by the shell); this file is
// only the native rendering. The welcome page keeps its
// diagram hero in AppDelegate.

struct UpdateNotesItem: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let body: String
}

struct UpdateNotesView: View {
    let title: String
    let subtitle: String
    let items: [UpdateNotesItem]
    let footnote: String
    let confirmTitle: String
    /// Resolved by the shell from the app theme (not just the
    /// system appearance), matching the welcome page.
    let dark: Bool
    let onConfirm: () -> Void

    private var pageBackground: Color {
        dark ? .black : Color(.systemGray5)
    }
    private var sheetBackground: Color {
        dark
            ? Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0)
            : .white
    }
    private var foreground: Color { dark ? .white : .black }
    private var secondary: Color {
        dark ? Color.white.opacity(0.55) : Color.black.opacity(0.55)
    }
    private var accent: Color {
        Color(red: 0.05, green: 0.55, blue: 1.0)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                pageBackground
                sheet(bottomInset: proxy.safeAreaInsets.bottom,
                          pageWidth: proxy.size.width)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, proxy.safeAreaInsets.top + 24)
            }
            .ignoresSafeArea()
        }
        .environment(\.colorScheme, dark ? .dark : .light)
    }

    private func sheet(bottomInset: CGFloat,
                       pageWidth: CGFloat) -> some View {
        // ~65% centred column on iPad/Duo (user
        // 2026-12-17), full width on iPhone / narrow
        // windows; 36pt padding sits inside the column.
        // 展开铺满 (2026-12-18): unfolded Duo fills
        // the page; only iPad keeps the 65% column.
        let columnWidth: CGFloat =
            DuoLayout.isWideColumnLayout(
                contentWidth: pageWidth)
            ? pageWidth * 0.65 - 72 : .infinity
        return VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(foreground)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 48)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 17))
                    .foregroundColor(secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 30) {
                    ForEach(items) { item in
                        row(item)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 8)
            }
            .padding(.top, 32)
            if !footnote.isEmpty {
                Text(footnote)
                    .font(.system(size: 13))
                    .foregroundColor(secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 16)
            }
            Button(action: onConfirm) {
                Text(confirmTitle)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.bottom, 20 + bottomInset)
        }
        .frame(maxWidth: columnWidth, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .duoScreenCentered()
        .background(
            sheetBackground
                .clipShape(RoundedCorner(radius: 36, corners: [.topLeft, .topRight]))
        )
    }

    private func row(_ item: UpdateNotesItem) -> some View {
        HStack(alignment: .top, spacing: 18) {
            Image(systemName: item.icon)
                .font(.system(size: 30))
                .foregroundColor(accent)
                .frame(width: 44)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                if !item.title.isEmpty {
                    Text(item.title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(foreground)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !item.body.isEmpty {
                    Text(item.body)
                        .font(.system(size: 17))
                        .foregroundColor(secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Top-only rounded corners for the sheet, matching the
/// previous UIKit maskedCorners layout.
private struct RoundedCorner: Shape {
    var radius: CGFloat
    var corners: UIRectCorner

    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        ).cgPath)
    }
}
