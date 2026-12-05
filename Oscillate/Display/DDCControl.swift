import AppKit
import CoreGraphics
import Foundation
import IOKit
import OSLog

/// Brightness control for external displays, over DDC/CI.
///
/// macOS exposes no public way to set an external monitor's brightness — the slider in
/// System Settings only moves the built-in panel. The hardware route is DDC/CI, a small
/// command protocol carried over the display cable's I2C channel.
///
/// On Apple silicon that requires `IOAVService`, which is private. Every symbol is resolved
/// with `dlsym` at runtime rather than linked, so if Apple removes or renames them the app
/// keeps running and simply reports that brightness control is unavailable.
///
/// Many monitors implement DDC/CI badly or ship with it disabled, so failure here is normal
/// and is surfaced plainly rather than retried forever.
enum DDCControl {
    /// Standard DDC/CI "VCP" feature codes.
    private enum VCP: UInt8 {
        case brightness = 0x10
        case contrast = 0x12
    }

    private static let i2cAddress: UInt32 = 0x37

    private typealias CreateWithService = @convention(c) (CFAllocator?, io_service_t) -> Unmanaged<CFTypeRef>?
    private typealias WriteI2C = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn

    private static let ioKit: UnsafeMutableRawPointer? = dlopen(
        "/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY
    )

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let ioKit, let pointer = dlsym(ioKit, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    static var isSupported: Bool {
        symbol("IOAVServiceCreateWithService", as: CreateWithService.self) != nil
            && symbol("IOAVServiceWriteI2C", as: WriteI2C.self) != nil
    }

    struct Display: Identifiable, Equatable {
        let id: CGDirectDisplayID
        let name: String
        static func == (lhs: Display, rhs: Display) -> Bool { lhs.id == rhs.id }
    }

    /// External displays only — the built-in panel is handled by the system slider.
    static func externalDisplays() -> [Display] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }

        return ids.compactMap { id in
            guard CGDisplayIsBuiltin(id) == 0 else { return nil }
            return Display(id: id, name: name(for: id))
        }
    }

    private static func name(for id: CGDirectDisplayID) -> String {
        // NSScreen carries the friendly name; match it by display number.
        for screen in NSScreen.screens {
            if let number = screen.deviceDescription[.init("NSScreenNumber")] as? NSNumber,
               CGDirectDisplayID(number.uint32Value) == id {
                return screen.localizedName
            }
        }
        return "Display \(id)"
    }

    /// Sets brightness as 0...1. Returns false when the monitor refuses or has DDC/CI off.
    @discardableResult
    static func setBrightness(_ value: Double, on display: CGDirectDisplayID) -> Bool {
        let clamped = min(max(value, 0), 1)
        return setVCP(.brightness, value: UInt16(clamped * 100), on: display)
    }

    private static func setVCP(_ code: VCP, value: UInt16, on display: CGDirectDisplayID) -> Bool {
        guard let write = symbol("IOAVServiceWriteI2C", as: WriteI2C.self),
              let service = avService(for: display) else {
            Logger.features.info("DDC unavailable for display \(display, privacy: .public)")
            return false
        }

        // DDC/CI "set VCP feature": source address, length|0x80, opcode, code, hi, lo, checksum.
        var message: [UInt8] = [
            0x51, 0x84, 0x03, code.rawValue,
            UInt8(value >> 8), UInt8(value & 0xFF), 0x00,
        ]
        // Checksum is an XOR over the frame, seeded with the destination address.
        var checksum: UInt8 = 0x6E
        for byte in message.dropLast() { checksum ^= byte }
        message[message.count - 1] = checksum

        let result = message.withUnsafeMutableBytes { buffer -> IOReturn in
            write(service, i2cAddress, 0x51, buffer.baseAddress!, UInt32(buffer.count))
        }
        if result != KERN_SUCCESS {
            Logger.features.info("DDC write refused by display \(display, privacy: .public)")
        }
        return result == KERN_SUCCESS
    }

    /// Walks the IORegistry for the AV service belonging to one display.
    private static func avService(for display: CGDirectDisplayID) -> CFTypeRef? {
        guard let create = symbol("IOAVServiceCreateWithService", as: CreateWithService.self) else {
            return nil
        }
        var iterator = io_iterator_t()
        guard IOServiceGetMatchingServices(
            kIOMainPortDefault, IOServiceMatching("DCPAVServiceProxy"), &iterator
        ) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }

        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            // Skip the internal panel's proxy; only external links carry DDC.
            let location = IORegistryEntryCreateCFProperty(
                service, "Location" as CFString, kCFAllocatorDefault, 0
            )?.takeRetainedValue() as? String
            guard location == "External" else { continue }
            if let ref = create(kCFAllocatorDefault, service) {
                return ref.takeRetainedValue()
            }
        }
        return nil
    }
}
