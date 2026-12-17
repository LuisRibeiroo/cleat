import CoreGraphics

enum LayoutSize {
    static let windowWidth: CGFloat = 900
    static let windowHeight: CGFloat = 600
    static let windowMinWidth: CGFloat = 720
    static let windowMinHeight: CGFloat = 440
    static let sidebarWidth: CGFloat = 200
    static let settingsWidth: CGFloat = 760
    static let settingsHeight: CGFloat = 540
    static let settingsSidebarWidth: CGFloat = 200
    static let categoryIcon: CGFloat = 20
    static let themePreviewWidth: CGFloat = 130
    static let themePreviewHeight: CGFloat = 82
    static let screenPreviewHeight: CGFloat = 170
    static let previewCleat: CGFloat = 84
    static let choiceCardHeight: CGFloat = 64
    static let sheetWidth: CGFloat = 460
    static let sheetHeight: CGFloat = 320
    static let tallSheetHeight: CGFloat = 460
    static let streamListMinWidth: CGFloat = 200
    static let streamListWidth: CGFloat = 220
    static let streamListMaxWidth: CGFloat = 320
    static let numberFieldWidth: CGFloat = 70
    static let argumentsEditorWidth: CGFloat = 360
    static let backdropLogo: CGFloat = 480
    static let menuBarBadge: CGFloat = 10
    static let popoverWidth: CGFloat = 380
    static let popoverMaxBodyHeight: CGFloat = 520
    static let deviceTile: CGFloat = 36
    /// As tall as the two lines beside it.
    static let menuDeviceTile: CGFloat = 38
    static let menuRunTile: CGFloat = 18
    static let menuAppIcon: CGFloat = 44
    static let menuStateDot: CGFloat = 8
    static let menuBandDot: CGFloat = 10
    static let menuVersionDot: CGFloat = 6
    static let menuFadeHeight: CGFloat = 40
    static let projectIcon: CGFloat = 38
    static let paneIcon: CGFloat = 56
    static let quickMenuWidth: CGFloat = 340
    static let logPreviewLines = 5
    static let logPreviewRow: CGFloat = 16
    static let quickMenuIcon: CGFloat = 34
    static let quickMenuGap: CGFloat = 8
    /// This many tabs share the menu's width; more keep `quickMenuTabWidth` and scroll.
    static let quickMenuTabsShown = 3
    static let quickMenuTabWidth: CGFloat = 104
    static let quickMenuTabHeight: CGFloat = 36
    static let quickMenuTabPadding: CGFloat = 10
    static let quickMenuTabGap: CGFloat = 6
    static let quickMenuTabIcon: CGFloat = 18
    static let quickMenuTabBadge: CGFloat = 11
    static let quickMenuTabClose: CGFloat = 16
    static let quickMenuTabAction: CGFloat = 24
    static let quickMenuTabScroll: CGFloat = 22
    static let quickMenuTabFade: CGFloat = 56
    static let quickMenuTabDot: CGFloat = 6
    /// The ring around the dot of a failure out of view.
    static let quickMenuTabDotRing: CGFloat = 1.5
    /// Share of a round button's side taken by its symbol.
    static let roundButtonSymbolRatio: CGFloat = 0.45
    /// Shares of an icon tile's side taken by the Cleat drawn in it.
    static let glyphWidthRatio: CGFloat = 0.65
    static let glyphHeightRatio: CGFloat = 0.41
    static let statusDot: CGFloat = 9
    static let paneFieldWidth: CGFloat = 240
    static let projectHeaderIcon: CGFloat = 48
    static let railWidth: CGFloat = 76
    static let railIcon: CGFloat = 40
    static let deviceCardMinWidth: CGFloat = 190
    static let runsBarMaxHeight: CGFloat = 140
}

enum Spacing {
    static let tiny: CGFloat = 4
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 20
}
