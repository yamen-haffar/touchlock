// TouchLock — press ⌘⇧L to arm. While armed, any mouse movement, click,
// trackpad touch, scroll or key press locks the Mac immediately.
// Unlocking with your password disarms it. While armed (and while locked
// afterwards) the Mac is kept from idle-sleeping so remote work keeps running.
//
// Uses no special permissions: detection polls the system's "seconds since
// last input event" counter instead of tapping events.

import Carbon
import Cocoa
import IOKit.pwr_mgt
import ServiceManagement

let gracePeriod: TimeInterval = 3      // time to take your hands off after arming
let pollInterval: TimeInterval = 0.2

final class TouchLock: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var armed = false
    private var armedAt = Date()
    private var timer: Timer?
    private var sleepAssertion: IOPMAssertionID = 0
    private var hasAssertion = false
    private var hotKeyRef: EventHotKeyRef?

    func applicationDidFinishLaunching(_ note: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        refreshUI()
        registerHotKey()
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(screenUnlocked),
            name: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil)
        if #available(macOS 13.0, *) {
            try? SMAppService.mainApp.register()   // start at login
        }
    }

    // MARK: Hotkey (⌘⇧L)

    private func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            let me = Unmanaged<TouchLock>.fromOpaque(userData!).takeUnretainedValue()
            DispatchQueue.main.async { me.hotKeyPressed() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)

        let id = EventHotKeyID(signature: OSType(0x544C_434B), id: 1) // 'TLCK'
        let err = RegisterEventHotKey(UInt32(kVK_ANSI_L), UInt32(cmdKey | shiftKey),
                                      id, GetApplicationEventTarget(), 0, &hotKeyRef)
        if err != noErr {
            NSLog("TouchLock: could not register ⌘⇧L (error \(err)) — another app may own it")
        }
    }

    private func hotKeyPressed() {
        // When already armed, the key press itself counts as a touch and locks.
        if !armed { arm() }
    }

    // MARK: Arm / detect / lock

    @objc func arm() {
        guard !armed else { return }
        armed = true
        armedAt = Date()
        holdSleepAssertion()
        NSSound(named: "Tink")?.play()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.check()
        }
        refreshUI()
    }

    private func check() {
        let sinceArm = Date().timeIntervalSince(armedAt)
        guard sinceArm > gracePeriod else { return }
        let anyInput = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: anyInput)
        // Input happened after the grace period ended → someone touched it.
        if idle < sinceArm - gracePeriod {
            lockNow()
        }
    }

    @objc func lockNow() {
        timer?.invalidate()
        timer = nil
        // Stay "armed" (icon + sleep prevention) until the owner unlocks.
        if !lockScreenImmediately() {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            p.arguments = ["displaysleepnow"]
            try? p.run()
        }
    }

    private func lockScreenImmediately() -> Bool {
        let path = "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login"
        guard let handle = dlopen(path, RTLD_NOW),
              let sym = dlsym(handle, "SACLockScreenImmediate") else { return false }
        typealias LockFn = @convention(c) () -> Int32
        _ = unsafeBitCast(sym, to: LockFn.self)()
        return true
    }

    @objc private func screenUnlocked() {
        guard armed else { return }
        armed = false
        timer?.invalidate()
        timer = nil
        releaseSleepAssertion()
        refreshUI()
    }

    // MARK: Sleep prevention

    private func holdSleepAssertion() {
        guard !hasAssertion else { return }
        hasAssertion = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "TouchLock armed — keeping Mac awake" as CFString,
            &sleepAssertion) == kIOReturnSuccess
    }

    private func releaseSleepAssertion() {
        if hasAssertion { IOPMAssertionRelease(sleepAssertion) }
        hasAssertion = false
    }

    // MARK: Menu bar

    private func refreshUI() {
        let symbol = armed ? "lock.fill" : "lock.open"
        statusItem.button?.image = NSImage(systemSymbolName: symbol,
                                           accessibilityDescription: armed ? "TouchLock armed" : "TouchLock off")
        let menu = NSMenu()
        if armed {
            let item = NSMenuItem(title: "Armed — any touch locks", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        } else {
            let item = NSMenuItem(title: "Arm  (⌘⇧L)", action: #selector(arm), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        let lock = NSMenuItem(title: "Lock now", action: #selector(lockNow), keyEquivalent: "")
        lock.target = self
        menu.addItem(lock)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit TouchLock", action: #selector(NSApplication.terminate(_:)),
                                keyEquivalent: ""))
        statusItem.menu = menu
    }
}

let app = NSApplication.shared
let delegate = TouchLock()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
