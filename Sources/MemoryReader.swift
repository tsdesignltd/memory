import Darwin
import Foundation
import IOKit

struct MemorySample {
    let time = Date()
    let used: UInt64?
    let gpu: UInt64?

    var general: UInt64? {
        guard let used, let gpu, gpu <= used else { return nil }
        return used - gpu
    }
}

struct MemoryReader {
    let capacity: UInt64

    var supportsUnifiedGPUMemory: Bool {
        #if arch(arm64)
        true
        #else
        false
        #endif
    }

    init() {
        let reportedCapacity = ProcessInfo.processInfo.physicalMemory
        if reportedCapacity > 0 {
            capacity = reportedCapacity
            return
        }

        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var info = host_basic_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_info(host, HOST_BASIC_INFO, $0, &count)
            }
        }
        capacity = result == KERN_SUCCESS ? info.max_mem : 0
    }

    func sample() -> MemorySample {
        MemorySample(used: usedMemory(), gpu: supportsUnifiedGPUMemory ? gpuMemory() : nil)
    }

    private func usedMemory() -> UInt64? {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var statistics = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: statistics) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        let anonymous = UInt64(statistics.internal_page_count)
        let purgeable = min(anonymous, UInt64(statistics.purgeable_count))
        let wired = UInt64(statistics.wire_count)
        let compressed = UInt64(statistics.compressor_page_count)
        return (anonymous - purgeable + wired + compressed) * UInt64(vm_kernel_page_size)
    }

    private func gpuMemory() -> UInt64? {
        var iterator: io_iterator_t = 0
        let result = IOServiceGetMatchingServices(
            kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator
        )
        guard result == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }

        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard
                let properties = IORegistryEntryCreateCFProperty(
                    service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0
                )?.takeRetainedValue() as? [String: NSNumber],
                let inUse = properties["In use system memory"], inUse.int64Value >= 0
            else { continue }

            // Apple Silicon has one system-memory GPU accelerator.
            return inUse.uint64Value
        }
        return nil
    }
}
