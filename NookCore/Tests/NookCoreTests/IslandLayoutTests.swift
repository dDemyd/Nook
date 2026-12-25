import CoreGraphics
import Testing
@testable import NookCore

struct IslandLayoutTests {
    private let states: [IslandState] = [.collapsed, .hovering, .expanded]

    private let music = CompactSlots(left: .nowPlaying, right: .nowPlaying)
    private let timer = CompactSlots(left: .timer, right: .timer)
    private let both = CompactSlots(left: .nowPlaying, right: .timer)

    private func geometry(origin: CGPoint = .zero) throws -> NotchGeometry {
        try #require(NotchGeometry(
            screenFrame: CGRect(origin: origin, size: CGSize(width: 1512, height: 982)),
            topInset: 32, leftWidth: 663.5, rightWidth: 663.5
        ))
    }

    @Test func notchRectOnBuiltInScreen() throws {
        #expect(try geometry().notchRect == CGRect(x: 663.5, y: 950, width: 185, height: 32))
    }

    @Test func notchRectFollowsScreenOrigin() throws {
        let rect = try geometry(origin: CGPoint(x: -1512, y: 200)).notchRect
        #expect(rect == CGRect(x: -848.5, y: 1150, width: 185, height: 32))
    }

    @Test func screenWithoutNotchHasNoGeometry() {
        let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        #expect(NotchGeometry(screenFrame: frame, topInset: 0, leftWidth: nil, rightWidth: nil) == nil)
        #expect(NotchGeometry(screenFrame: frame, topInset: 32, leftWidth: nil, rightWidth: nil) == nil)
        #expect(NotchGeometry(screenFrame: frame, topInset: 32, leftWidth: 960, rightWidth: 960) == nil)
    }

    /// Смена размера окна в момент наведения видна как рывок.
    @Test func hoverDoesNotResizeWindow() throws {
        let layout = IslandLayout(geometry: try geometry())
        #expect(layout.windowFrame(for: .collapsed) == layout.windowFrame(for: .hovering))
    }

    @Test func idleWindowStaysCloseToNotch() throws {
        let frame = IslandLayout(geometry: try geometry()).windowFrame(for: .collapsed)
        #expect(frame == CGRect(x: 655, y: 944, width: 202, height: 38))
    }

    /// Иначе островок прыгал бы при смене размера окна.
    @Test func windowKeepsTopCenterInEveryState() throws {
        let geometry = try geometry(origin: CGPoint(x: 300, y: -50))
        let layout = IslandLayout(geometry: geometry)
        for state in states {
            let frame = layout.windowFrame(for: state)
            #expect(frame.midX == geometry.notchRect.midX)
            #expect(frame == frame.integral)
            #expect(frame.maxY == geometry.screenFrame.maxY)
            #expect(frame.width >= layout.metrics(for: state).outerWidth)
        }
    }

    @Test func activityWidensIslandOnBothSides() throws {
        let geometry = try geometry()
        let layout = IslandLayout(geometry: geometry)
        #expect(layout.metrics(for: .collapsed, slots: music).bodySize == CGSize(width: 257, height: 32))
        #expect(layout.metrics(for: .collapsed, slots: timer).bodySize == CGSize(width: 277, height: 32))
        #expect(layout.metrics(for: .collapsed, slots: both) == layout.metrics(for: .collapsed, slots: timer))
        #expect(layout.metrics(for: .expanded, slots: timer) == layout.metrics(for: .expanded))

        let point = CGPoint(x: 640, y: 970)
        #expect(layout.islandContains(point, in: .collapsed, slots: music))
        #expect(layout.windowFrame(for: .collapsed, slots: music).midX == geometry.notchRect.midX)
    }

    @Test func noWindowExceedsContentSize() throws {
        let layout = IslandLayout(geometry: try geometry())
        for state in states {
            let size = layout.windowFrame(for: state, slots: timer).size
            #expect(size.width <= IslandLayout.maxWindowSize.width)
            #expect(size.height <= IslandLayout.maxWindowSize.height)
        }
    }

    @Test func cursorAtScreenTopHitsIsland() throws {
        let layout = IslandLayout(geometry: try geometry())
        for state in states {
            #expect(layout.islandContains(CGPoint(x: 756, y: 982), in: state))
        }
    }

    @Test func pointBesideNotchHitsOnlyExpandedIsland() throws {
        let layout = IslandLayout(geometry: try geometry())
        let point = CGPoint(x: 640, y: 970)
        #expect(!layout.islandContains(point, in: .collapsed))
        #expect(!layout.islandContains(point, in: .hovering))
        #expect(layout.islandContains(point, in: .expanded))
    }
}
