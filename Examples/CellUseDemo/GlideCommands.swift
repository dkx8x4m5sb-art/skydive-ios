import Foundation
import CellUse

enum GlideDecoded {
    case action(PhoneAction)
    case events([PhoneInputEvent])
}

struct GlideCursor {
    let width: Int
    let height: Int
    var x: Double?
    var y: Double?
    private(set) var dragStart: CGPoint?

    var isVerticalDrag: Bool {
        guard let start = dragStart, let x, let y else { return false }
        return abs(y - start.y) > abs(x - start.x)
    }

    // Local command routing no longer depends on which app is currently visible.
    static func permitsCommand(_ command: [String:Any], outsideApp: Bool) -> Bool {
        true
    }

    static func requestsHome(_ command: [String:Any]) -> Bool {
        guard command["modifiers"] == nil || (command["modifiers"] as? [Any])?.isEmpty == true else { return false }
        switch command["type"] as? String {
        case "computer.press": return (command["key"] as? String)?.lowercased() == "home"
        case "computer.hotkey":
            let keys = command["keys"] as? [String]
            guard keys == nil || keys?.count == 1 else { return false }
            let name = (command["name"] as? String ?? keys?.first ?? "").lowercased()
            return name == "home" || name == "show_desktop"
        default: return false
        }
    }

    private static func parseModifier(_ raw: String) -> PhoneInputModifiers? {
        switch raw.trimmingCharacters(in:.whitespacesAndNewlines).lowercased() {
        case "cmd", "command", "⌘", "meta", "super": return .command
        case "ctrl", "control", "⌃", "ctl": return .control
        case "alt", "opt", "option", "⌥": return .option
        case "shift", "⇧": return .shift
        default: return nil
        }
    }

    private static func parseModifiers(_ raw: Any?) -> PhoneInputModifiers {
        var result: PhoneInputModifiers = []
        func add(_ token: String) {
            for part in token.split(whereSeparator: { $0 == "+" || $0 == "," || $0 == " " }) {
                if let modifier = parseModifier(String(part)) {
                    result.formUnion(modifier)
                }
            }
        }
        if let string = raw as? String {
            add(string)
        } else if let values = raw as? [Any] {
            for value in values {
                guard let string = value as? String else { continue }
                if let modifier = parseModifier(string) {
                    result.formUnion(modifier)
                } else {
                    add(string)
                }
            }
        }
        return result
    }

    private static func parseKey(_ raw: String) -> PhoneInputKey? {
        let token = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !token.isEmpty else { return nil }
        switch token.lowercased() {
        case "return", "enter", "returnkey", "enterkey": return .returnKey
        case "delete", "backspace", "deletekey", "backspacekey": return .delete
        case "space", "spacebar", "spacekey": return .space
        case "tab", "tabkey": return .tab
        case "escape", "esc", "escapekey": return .escape
        case "up", "uparrow", "arrowup", "uparrowkey": return .up
        case "down", "downarrow", "arrowdown", "downarrowkey": return .down
        case "left", "leftarrow", "arrowleft", "leftarrowkey": return .left
        case "right", "rightarrow", "arrowright", "rightarrowkey": return .right
        default:
            if token.count == 1, let character = token.first {
                return .character(character)
            }
            return nil
        }
    }

    private static func parseKeySpec(_ raw: String) -> (PhoneInputModifiers, PhoneInputKey)? {
        let trimmed = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed == "+" { return ([], .character("+")) }
        if trimmed.hasSuffix("++") {
            let modifiers = parseModifiers(String(trimmed.dropLast(2)))
            return (modifiers, .character("+"))
        }
        let parts = trimmed.split(separator:"+",omittingEmptySubsequences:false).map(String.init)
        if parts.count == 1 {
            guard let key = parseKey(trimmed) else { return nil }
            return ([], key)
        }
        var modifiers: PhoneInputModifiers = []
        var keyText = ""
        for (index, part) in parts.enumerated() {
            let token = part.trimmingCharacters(in:.whitespacesAndNewlines)
            if token.isEmpty { return nil }
            if index == parts.count - 1 {
                keyText = token
            } else if let modifier = parseModifier(token) {
                modifiers.formUnion(modifier)
            } else {
                return nil
            }
        }
        guard let key = parseKey(keyText) else { return nil }
        return (modifiers, key)
    }

    private static func keyEvent(from tokens: [String], base modifiers: PhoneInputModifiers) -> PhoneInputEvent? {
        guard let last = tokens.last, let key = parseKey(last) else { return nil }
        var combined = modifiers
        for token in tokens.dropLast() {
            guard let modifier = parseModifier(token) else { return nil }
            combined.formUnion(modifier)
        }
        return .key(key, modifiers:combined)
    }

    // A desktop drag can span several server messages, including a long hold
    // without movement. Keep a physical contact down across those messages.
    mutating func contact(_ command: [String:Any]) throws -> [PhoneInputEvent]? {
        let kind = command["type"] as? String
        let invalid = GlideError("Invalid touch sequence.")
        func point(_ x: Double?, _ y: Double?) throws -> CGPoint {
            guard let x, let y, x.isFinite, y.isFinite, width > 0, height > 0 else { throw invalid }
            let fx = min(1,max(0,x/Double(width)))
            let fy = min(1,max(0,y/Double(height)))
            return CGPoint(x:fx,y:fy)
        }
        if dragStart == nil {
            if kind == "computer.release" { throw invalid }
            guard kind == "computer.drag" || kind == "computer.hold",
                  command["to"] == nil, command["x"] == nil, command["y"] == nil else { return nil }
            _ = try decode(command)
            let p = try point(x,y)
            return [.touch(x:p.x,y:p.y,phase:.began)]
        }
        switch kind {
        case "computer.move":
            let a = try point(x,y)
            _ = try decode(command)
            let b = try point(x,y)
            let count = min(12,max(1,Int(ceil(hypot(b.x-a.x,b.y-a.y)*22))))
            let slowFinish = isVerticalDrag
            return (1...count).map { i in
                let t = Double(i)/Double(count)
                let f = slowFinish ? t * (2 - t) : t
                return .touch(x:a.x+(b.x-a.x)*f,y:a.y+(b.y-a.y)*f,phase:.moved)
            }
        case "computer.release":
            let p = try point(x,y)
            dragStart = nil
            return [.touch(x:p.x,y:p.y,phase:.ended)]
        case "computer.wait","computer.sleep","computer.inspect": return nil
        default: throw invalid
        }
    }

    private func swipe(_ from: CGPoint, _ to: CGPoint) throws -> PhoneAction {
        guard width > 0, height > 0 else { throw GlideError("Invalid swipe.") }
        let fromX = min(1,max(0,from.x/Double(width)))
        let fromY = min(1,max(0,from.y/Double(height)))
        let toX = min(1,max(0,to.x/Double(width)))
        let toY = min(1,max(0,to.y/Double(height)))
        var action = PhoneAction.swipe(fromX:fromX,fromY:fromY,toX:toX,toY:toY,duration:0.35)
        if action.inputValidationError != nil && fromX == toX && fromY == toY {
            let adjustedX = toX < 0.5 ? min(1,toX + 0.001) : max(0,toX - 0.001)
            action = PhoneAction.swipe(fromX:fromX,fromY:fromY,toX:adjustedX,toY:toY,duration:0.35)
        }
        guard action.inputValidationError == nil else {
            throw GlideError("Invalid swipe.")
        }
        return action
    }

    mutating func decode(_ command: [String:Any]) throws -> GlideDecoded? {
        let invalid = GlideError("Unsupported control request")
        func axis(_ value: Any?, _ previous: Double?, _ limit: Int) throws -> Double? {
            guard let value else { return previous }
            let axis = value as? [String:Any]
            var n = value as? Double ?? axis?["absolute"] as? Double
            if let delta = axis?["relative"] as? Double, let previous { n = previous + delta }
            guard let n, n.isFinite else { throw invalid }
            return min(Double(limit),max(0,n))
        }
        switch command["type"] as? String {
        case "computer.move","computer.click":
            let a = try axis(command["x"],x,width)
            let b = try axis(command["y"],y,height)
            x = a; y = b
            if command["type"] as? String == "computer.move" { return nil }
            guard let a, let b, width > 0, height > 0 else { throw invalid }
            let pointX = min(1,max(0,a/Double(width)))
            let pointY = min(1,max(0,b/Double(height)))
            let count = max(1,(command["count"] ?? command["clicks"]) as? Int ?? 1)
            if count == 1 {
                return .action(.tap(x:pointX,y:pointY))
            }
            return .events(Array(repeating:.tap(x:pointX,y:pointY),count:count))
        case "computer.drag","computer.hold":
            let from = command["from"] as? [String:Any]
            guard let a = try axis(from?["x"],x,width), let b = try axis(from?["y"],y,height) else { throw invalid }
            let start = CGPoint(x:a,y:b)
            let end = command["to"] as? [String:Any] ?? command
            if end["x"] == nil && end["y"] == nil {
                dragStart = start; x = a; y = b
                return nil
            }
            dragStart = nil
            guard let c = try axis(end["x"],a,width), let d = try axis(end["y"],b,height) else { throw invalid }
            let action = try swipe(start,CGPoint(x:c,y:d))
            x = c; y = d
            return .action(action)
        case "computer.scroll":
            let dx = (command["dx"] ?? command["delta_x"]) as? Double ?? 0
            let vertical = (command["dy"] ?? command["delta_y"] ?? command["y"]) as? Double ?? 0
            guard dx.isFinite, vertical.isFinite else { throw invalid }
            let horizontal = abs(dx) > abs(vertical)
            let delta = horizontal ? dx : vertical
            guard delta != 0 else { throw invalid }
            let distance = min(0.92,max(0.01,abs(delta) * 0.032))
            let start = 0.5 + (delta < 0 ? distance : -distance) / 2
            let end = 1 - start
            let duration = distance < 0.4 ? 0.23 : 0.30
            if horizontal {
                return .action(.swipe(fromX:start,fromY:0.5,toX:end,toY:0.5,duration:duration))
            }
            return .action(.swipe(fromX:0.5,fromY:start,toX:0.5,toY:end,duration:duration))
        case "computer.hotkey":
            let keys = command["keys"] as? [String]
            let raw = (command["name"] as? String)
                ?? (keys?.count == 1 ? keys?.first : nil)
                ?? (command["key"] as? String)
                ?? ""
            let lower = raw.lowercased()
            if lower == "spotlight" {
                // Spotlight gesture on the Home Screen.
                return .action(.swipe(fromX:0.5,fromY:0.3,toX:0.5,toY:0.77,duration:0.3))
            }
            if lower == "home" || lower == "show_desktop" {
                return .events([.button(.home)])
            }
            let base = Self.parseModifiers(command["modifiers"])
            if let spec = Self.parseKeySpec(raw) {
                var modifiers = spec.0
                modifiers.formUnion(base)
                return .events([.key(spec.1,modifiers:modifiers)])
            }
            if let keys, !keys.isEmpty, let event = Self.keyEvent(from:keys,base:base) {
                return .events([event])
            }
            if raw.count == 1, let character = raw.first {
                if base.isEmpty { return .events([.character(character)]) }
                return .events([.key(.character(character),modifiers:base)])
            }
            return .events([])
        case "computer.press":
            let pressedModifiers = Self.parseModifiers(command["modifiers"])
            if let value = command["character"] as? String {
                if value.count == 1, let character = value.first {
                    if character == "\n" || character == "\r" {
                        return .events([.key(.returnKey,modifiers:pressedModifiers)])
                    }
                    if pressedModifiers.isEmpty {
                        return .events([.character(character)])
                    }
                    return .events([.key(.character(character),modifiers:pressedModifiers)])
                }
                if let spec = Self.parseKeySpec(value) {
                    var modifiers = spec.0
                    modifiers.formUnion(pressedModifiers)
                    return .events([.key(spec.1,modifiers:modifiers)])
                }
                return .events([])
            }
            let keys = command["keys"] as? [String]
            let rawKey = (command["key"] as? String)
                ?? (command["name"] as? String)
                ?? (keys?.count == 1 ? keys?.first : nil)
                ?? ""
            let lower = rawKey.lowercased()
            if lower == "home" || lower == "show_desktop" {
                return .events([.button(.home)])
            }
            if let spec = Self.parseKeySpec(rawKey) {
                var modifiers = spec.0
                modifiers.formUnion(pressedModifiers)
                return .events([.key(spec.1,modifiers:modifiers)])
            }
            if let keys, !keys.isEmpty, let event = Self.keyEvent(from:keys,base:pressedModifiers) {
                return .events([event])
            }
            if rawKey.count == 1, let character = rawKey.first {
                if pressedModifiers.isEmpty { return .events([.character(character)]) }
                return .events([.key(.character(character),modifiers:pressedModifiers)])
            }
            return .events([])
        case "computer.text":
            if QuickLaunch.parse(command) != nil { throw invalid }
            let text = command["text"] as? String ?? ""
            if text.isEmpty { return .events([]) }
            let action = PhoneAction.typeText(text)
            guard action.inputValidationError == nil else { throw invalid }
            return .action(action)
        case "computer.release":
            defer { dragStart = nil }
            guard let start = dragStart, let x, let y else { return nil }
            let action = try swipe(start,CGPoint(x:x,y:y))
            return .action(action)
        default: throw invalid
        }
    }
}

// Keep the session alive while the device or target app changes orientation,
// the input service reattaches, or the display waits for a fresh frame.
enum GlideControlState: Equatable {
    case disconnected, paused, ready

    static func evaluate(sameDevice: Bool, channelOpen: Bool, background: Bool,
                         inputReady: Bool, freshFrame: Bool) -> Self {
        guard sameDevice, channelOpen else { return .disconnected }
        return .ready
    }
}

// Input feedback no longer waits for a settling screenshot or rejects commands
// against the previous frame.
struct NavigationFeedback {
    private(set) var pending: Date?
    private var publishedAt = -Double.infinity

    private(set) var vertical = false

    private(set) var tap = false
    private(set) var target: CGPoint?

    mutating func began(at lift: Date, vertical: Bool = false, tap: Bool = false, target: CGPoint? = nil) {
        self.target = target
        self.tap = tap
        pending = lift
        self.vertical = vertical
    }

    func canSample(previous: Date, frame: Date) -> Bool {
        true
    }

    func ready(previous: Date, frame: Date, switchChanged: Bool = false) -> Bool {
        true
    }

    mutating func published(at time: Double) {
        guard pending != nil else { return }
        pending = nil
        vertical = false
        tap = false
        target = nil
        publishedAt = time
    }

    func accepts(arrival: Double, kind: String?) -> Bool {
        true
    }
}

// Local routing never forwards a supplied URL, shortcut name or arguments.
// Only a complete reserved command can select one of three fixed app links.
enum QuickLaunch: String, CaseIterable {
    case clock = "f1", spotify = "f2", maps = "f3", routine = "f4"
    var pairedTarget: UInt32? {
        switch self {
        case .clock: 1
        case .spotify: 2
        case .maps: 3
        case .routine: nil
        }
    }
    static let routineURL = URL(string:"shortcuts://run-shortcut?name=Skydive%20Alarms")!

    static func reserved(_ command: [String:Any]) -> Bool {
        command["type"] as? String == "computer.text" &&
            (command["text"] as? String)?.lowercased().hasPrefix("[[skydive:") == true
    }

    static func parse(_ command: [String:Any]) -> Self? {
        if reserved(command) {
            guard command["modifiers"] == nil || (command["modifiers"] as? [Any])?.isEmpty == true else { return nil }
            switch command["text"] as? String {
            case "[[skydive:clock]]": return .clock
            case "[[skydive:spotify]]": return .spotify
            case "[[skydive:maps]]": return .maps
            default: return nil
            }
        }
        guard command["type"] as? String == "computer.press",
              command["modifiers"] == nil || (command["modifiers"] as? [Any])?.isEmpty == true,
              command["character"] == nil, command["keys"] == nil,
              (command["count"] as? Int ?? 1) == 1,
              let key = command["key"] as? String else { return nil }
        return Self(rawValue:key.lowercased())
    }

    func permitted(disabled: Bool, routineEnabled: Bool, outside: Bool, attempted: Set<Self>) -> Bool {
        guard !disabled, !attempted.contains(self) else { return false }
        return self != .routine || (routineEnabled && !outside)
    }
}
