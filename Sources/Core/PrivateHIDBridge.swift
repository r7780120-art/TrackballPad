import CoreGraphics
import Foundation

// MARK: - 私有 IOHIDEvent / SkyLight 接口（运行时动态加载，找不到时自动降级）
//
// 背景：macOS 26 及以前，Dock 读取合成 DockSwipe 事件上的 CGEvent 私有字段；
// 从 macOS 27 开始，Dock 改为读取 CGEvent 内嵌的 IOHIDEvent（类型 23 = DockSwipe），
// 因此在 macOS 27 上需要先构造 IOHIDEvent，再用 SLEventSetIOHIDEvent 挂到 CGEvent 上。
// 做法参考开源项目 Mac Mouse Fix 在 macOS 27 上的实现思路。

typealias IOHIDEventRefPtr = UnsafeMutableRawPointer

private typealias IOHIDEventCreateFn = @convention(c) (
    CFAllocator?, UInt32, UInt64, UInt32
) -> Unmanaged<AnyObject>?
private typealias IOHIDEventSetIntFn = @convention(c) (IOHIDEventRefPtr, Int32, CFIndex) -> Void
private typealias IOHIDEventSetFloatFn = @convention(c) (IOHIDEventRefPtr, Int32, Double) -> Void
private typealias IOHIDEventAppendFn = @convention(c) (IOHIDEventRefPtr, IOHIDEventRefPtr, UInt32) -> Void
private typealias SLEventSetIOHIDEventFn = @convention(c) (CGEvent, IOHIDEventRefPtr) -> Void

enum HIDConst {
    static let typeVelocity: UInt32 = 9
    static let typeDockSwipe: UInt32 = 23

    static func fieldBase(_ type: UInt32) -> Int32 { Int32(type << 16) }

    static let dockSwipeMotion: Int32 = fieldBase(typeDockSwipe) | 1
    static let dockSwipeProgress: Int32 = fieldBase(typeDockSwipe) | 2
    static let dockSwipeFlavor: Int32 = fieldBase(typeDockSwipe) | 5

    static let velocityX: Int32 = fieldBase(typeVelocity) | 0
    static let velocityY: Int32 = fieldBase(typeVelocity) | 1
    static let velocityZ: Int32 = fieldBase(typeVelocity) | 2

    static let gestureFlavorDockPrimary: CFIndex = 3
    static let phaseShift: UInt32 = 24
}

final class PrivateHIDBridge {
    static let shared = PrivateHIDBridge()

    private var create: IOHIDEventCreateFn?
    private var setInt: IOHIDEventSetIntFn?
    private var setFloat: IOHIDEventSetFloatFn?
    private var append: IOHIDEventAppendFn?
    private var setHID: SLEventSetIOHIDEventFn?

    /// 当前系统是否为 macOS 27 及以上
    let isMacOS27OrLater: Bool = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27

    private init() {
        let iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY)
        let sky = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
        func sym<T>(_ h: UnsafeMutableRawPointer?, _ name: String, as: T.Type) -> T? {
            guard let h, let p = dlsym(h, name) else { return nil }
            return unsafeBitCast(p, to: T.self)
        }
        create = sym(iokit, "IOHIDEventCreate", as: IOHIDEventCreateFn.self)
        setInt = sym(iokit, "IOHIDEventSetIntegerValue", as: IOHIDEventSetIntFn.self)
        setFloat = sym(iokit, "IOHIDEventSetFloatValue", as: IOHIDEventSetFloatFn.self)
        append = sym(iokit, "IOHIDEventAppendEvent", as: IOHIDEventAppendFn.self)
        setHID = sym(sky, "SLEventSetIOHIDEvent", as: SLEventSetIOHIDEventFn.self)
            ?? sym(dlopen(nil, RTLD_LAZY), "SLEventSetIOHIDEvent", as: SLEventSetIOHIDEventFn.self)
    }

    var isAvailable: Bool {
        create != nil && setInt != nil && setFloat != nil && append != nil && setHID != nil
    }

    /// 构造一个内嵌 DockSwipe IOHIDEvent 的 CGEvent（macOS 27 路径）。失败返回 nil。
    func makeDockSwipeEvent(motion: Int, phase: Int64, progress: Double, velocity: Double?) -> CGEvent? {
        guard let create, let setInt, let setFloat, let append, let setHID else { return nil }
        let options = UInt32(truncatingIfNeeded: phase) << HIDConst.phaseShift
        guard let hidObj = create(kCFAllocatorDefault, HIDConst.typeDockSwipe, 0, options) else { return nil }
        let hid = Unmanaged.passRetained(hidObj.takeRetainedValue()).toOpaque()
        defer { Unmanaged<AnyObject>.fromOpaque(hid).release() }

        setInt(hid, HIDConst.dockSwipeMotion, CFIndex(motion))
        setInt(hid, HIDConst.dockSwipeFlavor, HIDConst.gestureFlavorDockPrimary)
        setFloat(hid, HIDConst.dockSwipeProgress, progress)

        if let v = velocity {
            if let childObj = create(kCFAllocatorDefault, HIDConst.typeVelocity, 0, 0) {
                let child = Unmanaged.passRetained(childObj.takeRetainedValue()).toOpaque()
                setFloat(child, HIDConst.velocityX, v)
                setFloat(child, HIDConst.velocityY, v)
                setFloat(child, HIDConst.velocityZ, 0)
                append(hid, child, 0)
                Unmanaged<AnyObject>.fromOpaque(child).release()
            }
        }

        guard let cg = CGEvent(source: nil) else { return nil }
        cg.type = CGEventType(rawValue: 30)!   // kCGSEventDockControl
        setHID(cg, hid)
        return cg
    }
}
