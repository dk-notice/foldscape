import AppKit
import Foundation

/// Lists and invokes macOS menu-bar items (`NSApp.mainMenu`) for the control channel's `menus`
/// and `menu` commands (step 65c-2). Calls `NSMenu.update()` down the path before reading or
/// invoking so SwiftUI's dynamic menus, titles, enabled states, and checkmarks are always current.
enum ControlMenuBar {
    /// Lists menu-bar leaf items as `Menu > Item<TAB>enabled|disabled[<TAB>checked]`, optionally
    /// narrowed to a single menu or submenu path (`"View"`, `"View > Camera Slots"`).
    static func list(in mainMenu: NSMenu? = NSApp.mainMenu, filter: String? = nil) throws -> String {
        guard let mainMenu else {
            throw ControlError("menu bar is not available")
        }
        var lines: [String] = []
        if let filter {
            let segments = parseSegments(filter)
            guard !segments.isEmpty else {
                throw ControlError("usage: menus [<Menu [> Submenu]>]")
            }
            let (targetMenu, prefix) = try resolveSubmenu(segments: segments, in: mainMenu)
            collect(from: targetMenu, prefix: prefix, includeServices: true, into: &lines)
        } else {
            for item in mainMenu.items where !item.isHidden && !item.isSeparatorItem {
                guard let submenu = item.submenu else { continue }
                let title = menuTitle(of: item)
                guard !title.isEmpty else { continue }
                refresh(submenu)
                collect(from: submenu, prefix: [title], includeServices: false, into: &lines)
            }
        }
        return lines.isEmpty ? "(no menu items)" : lines.joined(separator: "\n")
    }

    /// Validates and resolves a menu-bar item by its `>`-separated title path (e.g.
    /// `"View > Clean Canvas"`), refusing disabled items and submenu headers. Returns the
    /// canonical path and a closure that invokes the item, so callers can dispatch the action on
    /// `DispatchQueue.main.async` and never block inside a synchronous modal action.
    static func prepareInvocation(
        path: String,
        in mainMenu: NSMenu? = NSApp.mainMenu
    ) throws -> (canonicalPath: String, perform: @MainActor () -> Void) {
        guard let mainMenu else {
            throw ControlError("menu bar is not available")
        }
        let segments = parseSegments(path)
        guard segments.count >= 2 else {
            throw ControlError("usage: menu <Menu > Item> (e.g. menu View > Clean Canvas)")
        }
        let (parentMenu, prefix) = try resolveSubmenu(segments: Array(segments.dropLast()), in: mainMenu, requireEnabled: true)
        let targetName = segments[segments.count - 1]
        let candidates = visibleItems(in: parentMenu)
        guard let item = ControlAlert.matchItem(named: targetName, in: candidates, title: \.title) else {
            let available = candidates.map { "'\($0.title)'" }.joined(separator: ", ")
            throw ControlError("no menu item '\(targetName)' in '\(prefix.joined(separator: " > "))': it has \(available)")
        }
        let canonical = (prefix + [item.title]).joined(separator: " > ")
        if let submenu = item.submenu {
            refresh(submenu)
            let available = visibleItems(in: submenu).map { "'\($0.title)'" }.joined(separator: ", ")
            throw ControlError("'\(canonical)' is a submenu: choose one of \(available)")
        }
        guard item.isEnabled, item.action != nil else {
            throw ControlError("'\(canonical)' is disabled")
        }
        guard parentMenu.index(of: item) >= 0 else {
            throw ControlError("'\(canonical)' is no longer in its menu")
        }
        return (canonical, {
            let index = parentMenu.index(of: item)
            if index >= 0 {
                parentMenu.performActionForItem(at: index)
            }
        })
    }

    /// Invokes a menu-bar item immediately by its `>`-separated title path.
    @discardableResult
    static func invoke(path: String, in mainMenu: NSMenu? = NSApp.mainMenu) throws -> String {
        let (canonical, perform) = try prepareInvocation(path: path, in: mainMenu)
        perform()
        return canonical
    }

    // MARK: Pieces

    private static func parseSegments(_ path: String) -> [String] {
        path.split(separator: ">", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func menuTitle(of item: NSMenuItem) -> String {
        if let title = item.submenu?.title, !title.isEmpty { return title }
        return item.title
    }

    private static func visibleItems(in menu: NSMenu) -> [NSMenuItem] {
        menu.items.filter { !$0.isHidden && !$0.isSeparatorItem && !$0.title.isEmpty }
    }

    /// Forces SwiftUI's menu delegate to rebuild dynamic titles/items (`menuNeedsUpdate`), then
    /// validates enabled state and checkmarks (`update`).
    private static func refresh(_ menu: NSMenu) {
        menu.delegate?.menuNeedsUpdate?(menu)
        menu.update()
    }

    /// Walks `segments` from `mainMenu`, refreshing each submenu, and returns the
    /// target submenu together with its canonical title path.
    private static func resolveSubmenu(
        segments: [String],
        in mainMenu: NSMenu,
        requireEnabled: Bool = false
    ) throws -> (NSMenu, [String]) {
        let topLevel = mainMenu.items.filter { !$0.isHidden && !$0.isSeparatorItem && $0.submenu != nil }
        guard let first = ControlAlert.matchItem(named: segments[0], in: topLevel, title: menuTitle(of:)),
              var current = first.submenu else {
            let available = topLevel.map { "'\(menuTitle(of: $0))'" }.joined(separator: ", ")
            throw ControlError("no menu named '\(segments[0])': available menus are \(available)")
        }
        refresh(current)
        var prefix = [menuTitle(of: first)]

        for segment in segments.dropFirst() {
            let candidates = visibleItems(in: current)
            guard let nextItem = ControlAlert.matchItem(named: segment, in: candidates, title: \.title) else {
                let available = candidates.map { "'\($0.title)'" }.joined(separator: ", ")
                throw ControlError("no menu item '\(segment)' in '\(prefix.joined(separator: " > "))': it has \(available)")
            }
            let nextPath = (prefix + [nextItem.title]).joined(separator: " > ")
            guard let sub = nextItem.submenu else {
                throw ControlError("'\(nextPath)' is not a submenu")
            }
            if requireEnabled && !nextItem.isEnabled {
                throw ControlError("'\(nextPath)' is disabled")
            }
            refresh(sub)
            prefix.append(nextItem.title)
            current = sub
        }
        return (current, prefix)
    }

    private static func collect(from menu: NSMenu, prefix: [String], includeServices: Bool, into lines: inout [String]) {
        for item in visibleItems(in: menu) {
            let path = prefix + [item.title]
            if let submenu = item.submenu {
                // macOS populates the Services submenu lazily with third-party system services;
                // skip it in an unfiltered `menus` dump unless explicitly requested.
                if !includeServices && submenu.title == "Services" { continue }
                refresh(submenu)
                collect(from: submenu, prefix: path, includeServices: includeServices, into: &lines)
            } else {
                let usable = item.isEnabled && item.action != nil
                var fields = [path.joined(separator: " > "), usable ? "enabled" : "disabled"]
                if item.state == .on { fields.append("checked") }
                lines.append(fields.joined(separator: "\t"))
            }
        }
    }
}
