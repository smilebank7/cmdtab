#if canImport(Carbon)
import Carbon
import Foundation

public enum HotKeyRegistrationError: Error, Equatable, Sendable {
    case unsupportedKey(String)
    case unsupportedModifier(String)
    case registrationFailed(OSStatus)
    case handlerInstallFailed(OSStatus)
    case streamClosed
}

public final class CarbonHotKeyService: InputService, @unchecked Sendable {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let stream: AsyncStream<InputEvent>
    private let continuation: AsyncStream<InputEvent>.Continuation
    private var iterator: AsyncStream<InputEvent>.Iterator
    private var observedChord: CmdTabKeyChord?

    public init() {
        var capturedContinuation: AsyncStream<InputEvent>.Continuation!
        self.stream = AsyncStream { continuation in
            capturedContinuation = continuation
        }
        self.continuation = capturedContinuation
        self.iterator = stream.makeAsyncIterator()
    }

    deinit {
        stopObserving()
        continuation.finish()
    }

    public func startObserving(_ chord: CmdTabKeyChord) throws {
        stopObserving()
        let keyCode = try Self.keyCode(for: chord.key)
        let modifiers = try Self.carbonModifiers(for: chord.modifiers)
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: 1)
        var eventSpec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return noErr }
                let service = Unmanaged<CarbonHotKeyService>.fromOpaque(userData).takeUnretainedValue()
                service.emitPressedEvent()
                return noErr
            },
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef
        )
        guard handlerStatus == noErr else { throw HotKeyRegistrationError.handlerInstallFailed(handlerStatus) }

        let registerStatus = RegisterEventHotKey(
            UInt32(keyCode),
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        guard registerStatus == noErr else {
            stopObserving()
            throw HotKeyRegistrationError.registrationFailed(registerStatus)
        }
        observedChord = chord
    }

    public func stopObserving() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
        observedChord = nil
    }

    public func nextEvent() async throws -> InputEvent {
        guard let event = await iterator.next() else { throw HotKeyRegistrationError.streamClosed }
        return event
    }

    private func emitPressedEvent() {
        continuation.yield(InputEvent(chord: observedChord ?? .defaultActivation, phase: .began))
    }

    public static func keyCode(for key: String) throws -> Int {
        switch key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "space": return kVK_Space
        case "tab": return kVK_Tab
        case "grave", "`": return kVK_ANSI_Grave
        case "escape", "esc": return kVK_Escape
        default: throw HotKeyRegistrationError.unsupportedKey(key)
        }
    }

    public static func carbonModifiers(for modifiers: Set<String>) throws -> UInt32 {
        try modifiers.reduce(UInt32(0)) { result, modifier in
            switch modifier.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "command", "cmd": return result | UInt32(cmdKey)
            case "option", "alt": return result | UInt32(optionKey)
            case "control", "ctrl": return result | UInt32(controlKey)
            case "shift": return result | UInt32(shiftKey)
            default: throw HotKeyRegistrationError.unsupportedModifier(modifier)
            }
        }
    }

    private static let signature: OSType = {
        let scalars = Array("CTab".unicodeScalars).map { OSType($0.value) }
        return (scalars[0] << 24) | (scalars[1] << 16) | (scalars[2] << 8) | scalars[3]
    }()
}
#endif
