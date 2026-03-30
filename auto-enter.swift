import Foundation
import CoreGraphics
import AppKit

var isRecording = false

func sendReturnKey() {
    let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: 0x24, keyDown: true)
    let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: 0x24, keyDown: false)
    keyDown?.flags = []
    keyUp?.flags = []
    keyDown?.post(tap: .cghidEventTap)
    keyUp?.post(tap: .cghidEventTap)
}

/// Trigger phrases that, when found at the end of a transcription, cause auto-enter.
/// Matched case-insensitively. Trailing punctuation is stripped before matching.
let triggerPhrases = ["press enter", "hit enter", "send it", "send message"]

/// Check if text ends with a trigger phrase. Returns the phrase if found, nil otherwise.
func findTriggerPhrase(in text: String) -> String? {
    let trimmed = text
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .trimmingCharacters(in: CharacterSet(charactersIn: ".,!?"))
        .lowercased()
    for phrase in triggerPhrases {
        if trimmed.hasSuffix(phrase) {
            return phrase
        }
    }
    return nil
}

/// Strip the trigger phrase (and any leading comma/punctuation) from the end of the text.
func stripTriggerPhrase(_ phrase: String, from text: String) -> String {
    var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
    // Remove trailing punctuation, then the phrase
    while let last = result.unicodeScalars.last,
          CharacterSet(charactersIn: ".,!?").contains(last) {
        result = String(result.dropLast())
    }
    let lower = result.lowercased()
    if lower.hasSuffix(phrase) {
        result = String(result.dropLast(phrase.count))
    }
    // Strip trailing comma/punctuation left behind (e.g. "hello, press enter" → "hello")
    result = result.trimmingCharacters(in: .whitespacesAndNewlines)
    while let last = result.unicodeScalars.last,
          CharacterSet(charactersIn: ".,!?").contains(last) {
        result = String(result.dropLast())
    }
    return result.trimmingCharacters(in: .whitespacesAndNewlines)
}

/// Monitor clipboard for OpenWhisper's paste-then-restore cycle.
/// Reads the transcription, and only sends Return if it ends with a trigger phrase.
/// If triggered, strips the phrase from the clipboard before OpenWhisper pastes.
func waitForClipboardCycleAndSendReturn() {
    let pasteboard = NSPasteboard.general
    let initialChangeCount = pasteboard.changeCount
    let pollInterval: TimeInterval = 0.05  // 50ms
    let timeout: TimeInterval = 5.0

    var pastedChangeCount: Int? = nil
    var shouldSendReturn = false
    var elapsed: TimeInterval = 0

    DispatchQueue.global(qos: .userInteractive).async {
        while elapsed < timeout {
            Thread.sleep(forTimeInterval: pollInterval)
            elapsed += pollInterval

            let currentChangeCount = pasteboard.changeCount

            if pastedChangeCount == nil {
                // Waiting for first clipboard change (OpenWhisper puts transcribed text in)
                if currentChangeCount != initialChangeCount {
                    pastedChangeCount = currentChangeCount

                    let text = pasteboard.string(forType: .string) ?? ""
                    print("  Transcription: \"\(text)\"")

                    if let phrase = findTriggerPhrase(in: text) {
                        let stripped = stripTriggerPhrase(phrase, from: text)
                        print("  Trigger found: \"\(phrase)\" — stripping, will send Return")
                        pasteboard.clearContents()
                        pasteboard.setString(stripped, forType: .string)
                        pastedChangeCount = pasteboard.changeCount
                        shouldSendReturn = true
                    } else {
                        print("  No trigger phrase — will not send Return")
                        return
                    }
                }
            } else {
                // Waiting for second clipboard change (OpenWhisper restores original)
                if currentChangeCount != pastedChangeCount {
                    if shouldSendReturn {
                        print("  Clipboard restored — sending Return")
                        DispatchQueue.main.async {
                            sendReturnKey()
                        }
                    }
                    return
                }
            }
        }

        if shouldSendReturn {
            print("  Clipboard monitor timed out — sending Return as fallback")
            DispatchQueue.main.async {
                sendReturnKey()
            }
        } else {
            print("  Clipboard monitor timed out — no action")
        }
    }
}

let callback: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        return Unmanaged.passUnretained(event)
    }

    guard type == .flagsChanged else {
        return Unmanaged.passUnretained(event)
    }

    let keyCode = event.getIntegerValueField(.keyboardEventKeycode)

    // 61 = right Option key
    guard keyCode == 61 else {
        return Unmanaged.passUnretained(event)
    }

    let flags = event.flags
    let altPressed = flags.contains(.maskAlternate)

    if altPressed {
        // Key down
        if isRecording {
            // Stopping transcription — monitor clipboard for paste cycle, then send Return
            print("Recording stopped — monitoring clipboard")
            waitForClipboardCycleAndSendReturn()
        } else {
            print("Recording started")
        }
        isRecording = !isRecording
    }

    return Unmanaged.passUnretained(event)
}

// Create event tap
guard let eventTap = CGEvent.tapCreate(
    tap: .cgSessionEventTap,
    place: .tailAppendEventTap,
    options: .listenOnly,
    eventsOfInterest: CGEventMask(1 << CGEventType.flagsChanged.rawValue),
    callback: callback,
    userInfo: nil
) else {
    print("Error: Could not create event tap.")
    print("Please grant Accessibility permission in:")
    print("  System Settings > Privacy & Security > Accessibility")
    exit(1)
}

let runLoopSource = CFMachPortCreateRunLoopSource(nil, eventTap, 0)
CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
CGEvent.tapEnable(tap: eventTap, enable: true)

print("auto-enter running. Press Ctrl+C to stop.")
print("Right Option toggles recording. Say 'press enter' at end to auto-send.")
CFRunLoopRun()
