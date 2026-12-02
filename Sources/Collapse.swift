import AppKit
import ApplicationServices
import OSLog

private let logger = Logger(subsystem: "io.github.ljtdsjtw.CodexSidebarCollapse", category: "service")

private let targetID = "com.openai.codex"

func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
    return value
}

func children(_ element: AXUIElement) -> [AXUIElement] {
    attribute(element, "AXChildren") as? [AXUIElement] ?? []
}

func expanded(_ element: AXUIElement) -> Bool {
    (attribute(element, "AXExpanded") as? NSNumber)?.boolValue == true
}

func sidebarRows(_ window: AXUIElement) -> [AXUIElement] {
    var result: [AXUIElement] = []
    func scan(_ element: AXUIElement, inNavigation: Bool) {
        let role = attribute(element, "AXRole") as? String ?? ""
        let subrole = attribute(element, "AXSubrole") as? String ?? ""
        if ["AXLandmarkMain", "AXLandmarkBanner"].contains(subrole) ||
            ["AXStaticText", "AXTextField", "AXTextArea", "AXMenu", "AXMenuBar"].contains(role) { return }
        if !inNavigation && subrole == "AXLandmarkNavigation" {
            // The mode selector belongs to the same navigation landmark as the projects.
            var isCodex = false
            func findMode(_ item: AXUIElement, depth: Int) {
                guard depth < 5, !isCodex else { return }
                let role = attribute(item, "AXRole") as? String
                if role == "AXPopUpButton" {
                    let title = attribute(item, "AXTitle") as? String ?? ""
                    isCodex = title.lowercased().hasSuffix("codex")
                    return
                }
                guard role == "AXGroup" else { return }
                for child in children(item) { findMode(child, depth: depth + 1) }
            }
            findMode(element, depth: 0)
            if isCodex { for child in children(element) { scan(child, inNavigation: true) } }
            return
        }
        if inNavigation && role == "AXButton" {
            let classes = attribute(element, "AXDOMClassList") as? [String] ?? []
            if classes.contains("group/folder-row") && classes.contains("[content-visibility:auto]") {
                // Some row variants have a separate disclosure button.
                func disclosure(_ item: AXUIElement, depth: Int) -> AXUIElement? {
                    guard depth < 5 else { return nil }
                    for child in children(item) {
                        let title = attribute(child, "AXTitle") as? String ?? ""
                        if attribute(child, "AXRole") as? String == "AXButton" &&
                            ["折叠 ", "展开 ", "Collapse ", "Expand "].contains(where: title.hasPrefix) { return child }
                        if let found = disclosure(child, depth: depth + 1) { return found }
                    }
                    return nil
                }
                result.append(disclosure(element, depth: 0) ?? element)
            }
            return
        }
        for child in children(element) { scan(child, inNavigation: inNavigation) }
    }
    scan(window, inNavigation: false)
    return result
}

func activeWindow() -> AXUIElement? {
    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: targetID).first else { return nil }
    let element = AXUIElementCreateApplication(app.processIdentifier)
    guard let window = attribute(element, "AXFocusedWindow"), CFGetTypeID(window) == AXUIElementGetTypeID() else { return nil }
    return (window as! AXUIElement)
}

func clickExpandedProject(_ row: AXUIElement, app: AXUIElement) -> Bool {
    func verifiedPoint() -> CGPoint? {
        guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == targetID,
              expanded(row),
              let origin = attribute(row, "AXPosition"), let size = attribute(row, "AXSize"),
              CFGetTypeID(origin) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID()
        else { return nil }
        var pos = CGPoint.zero, dimensions = CGSize.zero
        guard AXValueGetValue(origin as! AXValue, .cgPoint, &pos),
              AXValueGetValue(size as! AXValue, .cgSize, &dimensions),
              dimensions.width > 4, dimensions.height > 4 else { return nil }
        let point = CGPoint(x: pos.x + min(70, dimensions.width * 0.35), y: pos.y + dimensions.height / 2)
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(app, Float(point.x), Float(point.y), &hit) == .success else { return nil }
        while let current = hit {
            if CFEqual(current, row) { return point }
            let role = attribute(current, "AXRole") as? String
            if ["AXButton", "AXPopUpButton", "AXWebArea", "AXWindow"].contains(role ?? "") { return nil }
            guard let parent = attribute(current, "AXParent") else { return nil }
            hit = (parent as! AXUIElement)
        }
        return nil
    }
    var point = verifiedPoint()
    if point == nil {
        AXUIElementPerformAction(row, "AXScrollToVisible" as CFString)
        for _ in 0..<10 {
            Thread.sleep(forTimeInterval: 0.05)
            point = verifiedPoint()
            if point != nil { break }
        }
    }
    guard let point else { return false }
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
        guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left) else { return false }
        event.setIntegerValueField(.mouseEventClickState, value: 1)
        event.post(tap: .cghidEventTap)
        if type == .leftMouseDown { Thread.sleep(forTimeInterval: 0.04) }
    }
    for _ in 0..<8 {
        Thread.sleep(forTimeInterval: 0.035)
        if !expanded(row) { return true }
    }
    return false
}

func collapse(_ window: AXUIElement) -> (total: Int, pending: Int) {
    guard let codex = NSRunningApplication.runningApplications(withBundleIdentifier: targetID).first else { return (0, 0) }
    let app = AXUIElementCreateApplication(codex.processIdentifier)
    var rows = sidebarRows(window)
    for _ in 0..<3 {
        let openRows = rows.filter(expanded)
        guard !openRows.isEmpty else { break }
        var closed = 0
        for row in openRows {
            guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == targetID else { break }
            if clickExpandedProject(row, app: app) { closed += 1 }
        }
        rows = sidebarRows(window)
        if closed == 0 { break }
    }
    return (rows.count, rows.filter(expanded).count)
}

final class Service: NSObject, NSApplicationDelegate {
    private var running = false
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
        logger.notice("Service is ready")
    }
    @objc func collapseProjects(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard !running else { return }
        running = true
        // A synchronous Services call can keep the requesting app's menu tracking active.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            defer { NSApp.terminate(nil) }
            logger.notice("Shortcut invoked")
            guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == targetID else { return }
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            guard AXIsProcessTrustedWithOptions(options) else { logger.notice("Accessibility permission required"); return }
            guard let window = activeWindow() else { return }
            let result = collapse(window)
            logger.notice("After shortcut: \(result.total) projects, \(result.pending) still expanded")
        }
    }
}
if CommandLine.arguments.contains("--inspect") || CommandLine.arguments.contains("--collapse") {
    guard AXIsProcessTrusted(), let window = activeWindow() else { print("access unavailable"); exit(1) }
    let rows = sidebarRows(window)
    print("projects=\(rows.count) expanded=\(rows.filter(expanded).count)")
    if CommandLine.arguments.contains("--collapse") {
        let result = collapse(window)
        print("after: projects=\(result.total) expanded=\(result.pending)")
    }
} else {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    let service = Service()
    app.delegate = service
    app.run()
}
