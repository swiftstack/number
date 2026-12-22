import Number
import UniqueString

// Fixed-point microbenchmarks. Every operation is checked before timing.

let roundIterations = 1_000
let batchCount = 256
let measureDuration = Duration.milliseconds(500)

private func seconds(_ duration: Duration) -> Double {
    Double(duration.components.seconds)
        + Double(duration.components.attoseconds) / 1e18
}

private enum Sink {
    nonisolated(unsafe) static var value: UInt64 = 0
}

@inline(never)
private func blackHole<T: Copyable>(_ value: T) {
    withUnsafeBytes(of: value) { bytes in
        if let byte = bytes.first {
            Sink.value &+= UInt64(byte)
        }
    }
}

private func best(_ body: () -> UInt64) -> Double {
    for _ in 0..<100 {
        blackHole(body())
    }
    let deadline = ContinuousClock.now.advanced(by: measureDuration)
    var fastest = Double.infinity
    while ContinuousClock.now < deadline {
        let start = ContinuousClock.now
        for _ in 0..<roundIterations {
            blackHole(body())
        }
        let perIteration = seconds(start.duration(to: .now))
            / Double(roundIterations)
        if perIteration < fastest {
            fastest = perIteration
        }
    }
    return fastest
}

private func measure(_ name: String, operations: Int = 1, _ task: () -> UInt64) {
    let perIteration = best(task)
    let rate = Double(operations) / perIteration
    print("\(name): \(Int(rate)) ops/s")
}

let seed = Int64(CommandLine.arguments.count - 1)
precondition(seed == 0)
let a = FixedPointDecimal(rawValue: 12_345_000_000 + seed) // 123.45
let b = FixedPointDecimal(rawValue: 325_000_000 + seed)    // 3.25
let parsed = FixedPointDecimal("123.456789")!
let bytes = Array("123.456789".utf8)

// Sanity checks: each operation must produce the expected value first.
precondition((a + b).rawValue == 12_670_000_000)
precondition((a - b).rawValue == 12_020_000_000)
precondition((a * b).rawValue == 40_121_250_000)
precondition((a / b).rawValue == 3_798_461_538)
precondition((a % b).rawValue == 320_000_000)
precondition(!(a < b))
precondition(parsed.rawValue == 12_345_678_900)
precondition(bytes.withUnsafeBufferPointer {
    FixedPointDecimal($0.span)?.rawValue
} == 12_345_678_900)
precondition(a.string().equals(UniqueString("123.45")))
precondition(Double(a) == 123.45)
precondition(parsed.rounded(scale: 2).rawValue == 12_346_000_000)

// A buffer of varying pairs keeps the optimizer from hoisting pure
// arithmetic out of the measured loop.
var storage: [FixedPointDecimal] = []
storage.reserveCapacity(128)
for index in 0..<64 {
    let first = Int64(100 + index) * 1_000_000_000 / 10 + 4_567_890
    let second = Int64(3 + index % 10) * 100_000_000 + 1_234_560
    storage.append(FixedPointDecimal(rawValue: first))
    storage.append(FixedPointDecimal(rawValue: second))
}

storage.withUnsafeBufferPointer { input in
    measure("add", operations: batchCount) {
        var checksum: UInt64 = 0
        for index in 0..<batchCount {
            let pair = (index & 63) * 2
            let value = input[pair] + input[pair &+ 1]
            checksum ^= UInt64(bitPattern: value.rawValue)
        }
        return checksum
    }
    measure("subtract", operations: batchCount) {
        var checksum: UInt64 = 0
        for index in 0..<batchCount {
            let pair = (index & 63) * 2
            let value = input[pair] - input[pair &+ 1]
            checksum ^= UInt64(bitPattern: value.rawValue)
        }
        return checksum
    }
    measure("multiply", operations: batchCount) {
        var checksum: UInt64 = 0
        for index in 0..<batchCount {
            let pair = (index & 63) * 2
            let value = input[pair] * input[pair &+ 1]
            checksum ^= UInt64(bitPattern: value.rawValue)
        }
        return checksum
    }
    measure("divide", operations: batchCount) {
        var checksum: UInt64 = 0
        for index in 0..<batchCount {
            let pair = (index & 63) * 2
            let value = input[pair] / input[pair &+ 1]
            checksum ^= UInt64(bitPattern: value.rawValue)
        }
        return checksum
    }
    measure("remainder", operations: batchCount) {
        var checksum: UInt64 = 0
        for index in 0..<batchCount {
            let pair = (index & 63) * 2
            let value = input[pair] % input[pair &+ 1]
            checksum ^= UInt64(bitPattern: value.rawValue)
        }
        return checksum
    }
    measure("compare", operations: batchCount) {
        var checksum: UInt64 = 0
        for index in 0..<batchCount {
            let pair = (index & 63) * 2
            checksum ^= (input[pair] < input[pair &+ 1]) ? 1 : 0
        }
        return checksum
    }
    measure("toDouble", operations: batchCount) {
        var checksum: UInt64 = 0
        for index in 0..<batchCount {
            let pair = (index & 63) * 2
            checksum ^= Double(input[pair]).bitPattern
        }
        return checksum
    }
    measure("round(scale: 2)", operations: batchCount) {
        var checksum: UInt64 = 0
        for index in 0..<batchCount {
            let pair = (index & 63) * 2
            let value = input[pair].rounded(scale: 2)
            checksum ^= UInt64(bitPattern: value.rawValue)
        }
        return checksum
    }
}

measure("parse") {
    let value = bytes.withUnsafeBufferPointer {
        FixedPointDecimal($0.span)
    }
    return UInt64(bitPattern: value?.rawValue ?? 0)
}

measure("format") {
    var count: UInt64 = 0
    let text = a.string()
    text.withUTF8Span { count = UInt64($0.count) }
    return count
}

print("sink: \(Sink.value)")
