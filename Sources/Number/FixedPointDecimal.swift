import ASCII
import UniqueString

/// A fixed-point decimal with 8 fractional digits, backed by `Int64`.
///
/// Values are stored as `value * 10^8`. Arithmetic traps on overflow, matching
/// `Int`; overflow-reporting and wrapping variants are available.
@frozen
public struct FixedPointDecimal: Sendable, BitwiseCopyable {
    @usableFromInline
    internal var _storage: Int64

    @inlinable
    public static var fractionalDigitCount: Int { 8 }

    @inlinable
    public static var scaleFactor: Int64 { 100_000_000 }

    @inlinable
    public init() {
        self._storage = 0
    }

    @inlinable
    public init(rawValue: Int64) {
        self._storage = rawValue
    }

    @inlinable
    public var rawValue: Int64 {
        _storage
    }

    public static let zero = FixedPointDecimal(rawValue: 0)
    public static let min = FixedPointDecimal(rawValue: .min)
    public static let max = FixedPointDecimal(rawValue: .max)
    public static let leastNonzeroMagnitude = FixedPointDecimal(rawValue: 1)
    public static let greatestFiniteMagnitude = max
    public static let leastFiniteMagnitude = min

    public var sign: FloatingPointSign {
        _storage < 0 ? .minus : .plus
    }

    public var ulp: FixedPointDecimal {
        .leastNonzeroMagnitude
    }

    public var nextUp: FixedPointDecimal {
        precondition(self < .max, "nextUp on .max")
        return FixedPointDecimal(rawValue: _storage + 1)
    }

    public var nextDown: FixedPointDecimal {
        precondition(self > .min, "nextDown on .min")
        return FixedPointDecimal(rawValue: _storage - 1)
    }

    internal var integerPart: Int64 {
        _storage / Self.scaleFactor
    }

    internal var fractionalPart: Int64 {
        _storage % Self.scaleFactor
    }

    public var numberOfFractionalDigits: Int {
        var fraction = (_storage % Self.scaleFactor).magnitude
        if fraction == 0 {
            return 0
        }
        var trailingZeros = 0
        while fraction % 10 == 0 {
            fraction /= 10
            trailingZeros &+= 1
        }
        return Self.fractionalDigitCount - trailingZeros
    }

    @inlinable
    @usableFromInline
    internal static func powerOf10(_ exponent: Int) -> Int64 {
        switch exponent {
        case 0: return 1
        case 1: return 10
        case 2: return 100
        case 3: return 1_000
        case 4: return 10_000
        case 5: return 100_000
        case 6: return 1_000_000
        case 7: return 10_000_000
        case 8: return 100_000_000
        case 9: return 1_000_000_000
        case 10: return 10_000_000_000
        case 11: return 100_000_000_000
        case 12: return 1_000_000_000_000
        case 13: return 10_000_000_000_000
        case 14: return 100_000_000_000_000
        case 15: return 1_000_000_000_000_000
        case 16: return 10_000_000_000_000_000
        case 17: return 100_000_000_000_000_000
        case 18: return 1_000_000_000_000_000_000
        default:
            preconditionFailure("exponent \(exponent) out of range 0...18")
        }
    }

    @inlinable
    internal static func rawValue(
        magnitude: UInt64,
        negative: Bool
    ) -> Int64? {
        if negative {
            if magnitude == UInt64(Int64.max) &+ 1 {
                return .min
            }
            guard magnitude <= UInt64(Int64.max) else {
                return nil
            }
            return -Int64(magnitude)
        }
        guard magnitude <= UInt64(Int64.max) else {
            return nil
        }
        return Int64(magnitude)
    }

    // MARK: - Integer initializers

    public init<T: BinaryInteger>(_ value: T) {
        let integer = Int64(value)
        let (result, overflow) = integer.multipliedReportingOverflow(
            by: Self.scaleFactor)
        precondition(!overflow, "FixedPointDecimal integer overflow")
        self._storage = result
    }

    public init?(exactly source: some BinaryInteger) {
        guard let integer = Int64(exactly: source) else {
            return nil
        }
        let (result, overflow) = integer.multipliedReportingOverflow(
            by: Self.scaleFactor)
        guard !overflow else {
            return nil
        }
        self._storage = result
    }

    public init(integer: Int64, fraction: Int64) {
        precondition(
            fraction >= 0 && fraction < Self.scaleFactor,
            "fraction must be in 0..<10^8")
        let (scaled, overflow) = integer.multipliedReportingOverflow(
            by: Self.scaleFactor)
        precondition(!overflow, "FixedPointDecimal integer part overflow")
        if integer >= 0 {
            let (combined, added) = scaled.addingReportingOverflow(fraction)
            precondition(!added, "FixedPointDecimal overflow")
            self._storage = combined
        } else {
            let (combined, subtracted) = scaled.subtractingReportingOverflow(
                fraction)
            precondition(!subtracted, "FixedPointDecimal overflow")
            self._storage = combined
        }
    }

    public init(significand: Int, exponent: Int) {
        let shift = Self.fractionalDigitCount + exponent
        let value = Int64(significand)
        if shift >= 0, shift <= 18 {
            let (result, overflow) = value.multipliedReportingOverflow(
                by: Self.powerOf10(shift))
            precondition(!overflow, "FixedPointDecimal significand overflow")
            self._storage = result
            return
        }
        if shift < 0, -shift <= 18 {
            let divisor = UInt64(Self.powerOf10(-shift))
            let (quotient, remainder) = value.magnitude.quotientAndRemainder(
                dividingBy: divisor)
            let twiceRemainder = remainder &<< 1
            let roundUp = twiceRemainder > divisor
                || (twiceRemainder == divisor && quotient & 1 != 0)
            let magnitude = roundUp ? quotient &+ 1 : quotient
            guard let raw = Self.rawValue(
                magnitude: magnitude,
                negative: value < 0
            ) else {
                preconditionFailure("FixedPointDecimal significand overflow")
            }
            self._storage = raw
            return
        }
        preconditionFailure("FixedPointDecimal significand out of range")
    }

    // MARK: - Power

    public static func pow(_ x: FixedPointDecimal, _ n: Int) -> FixedPointDecimal {
        if n == 0 {
            return FixedPointDecimal(rawValue: scaleFactor)
        }
        if n == 1 {
            return x
        }
        if x._storage == 10 * scaleFactor {
            let shift = fractionalDigitCount + n
            if shift >= 0, shift <= 18 {
                return FixedPointDecimal(rawValue: powerOf10(shift))
            }
            precondition(shift < 0, "FixedPointDecimal pow overflow")
            return .zero
        }
        if n < 0 {
            precondition(n != Int.min, "FixedPointDecimal pow overflow")
            let positive = pow(x, -n)
            precondition(positive != .zero, "division by zero in pow")
            return FixedPointDecimal(rawValue: scaleFactor) / positive
        }
        var result = x
        for _ in 1..<n {
            result = result * x
        }
        return result
    }
}
