extension FixedPointDecimal {
    @inlinable
    @usableFromInline
    internal static func bankersDiv(
        _ numerator: Int128,
        _ denominator: Int128
    ) -> Int128 {
        let (quotient, remainder) = numerator.quotientAndRemainder(
            dividingBy: denominator)
        if remainder == 0 {
            return quotient
        }
        let twiceRemainder = remainder.magnitude &* 2
        let magnitude = denominator.magnitude
        if twiceRemainder > magnitude
            || (twiceRemainder == magnitude && quotient & 1 != 0)
        {
            let positive = (numerator >= 0) == (denominator >= 0)
            return quotient + (positive ? 1 : -1)
        }
        return quotient
    }

    /// Divides the unsigned 128-bit value `high:low` by 10^8.
    @inlinable
    internal static func divideByScaleFactor(
        high: UInt64,
        low: UInt64
    ) -> (quotientHigh: UInt64, quotientLow: UInt64, remainder: UInt64) {
        let divisor = UInt64(scaleFactor)
        let quotientHigh = high / divisor
        let upper = (high % divisor) << 32 | low >> 32
        let lower = (upper % divisor) << 32 | low & 0xFFFF_FFFF
        return (
            quotientHigh,
            (upper / divisor) << 32 | lower / divisor,
            lower % divisor)
    }

    @inlinable
    internal static func scaledProductMagnitude(
        _ lhs: Int64,
        _ rhs: Int64
    ) -> (magnitude: UInt64, overflow: Bool) {
        let (high, low) = lhs.magnitude.multipliedFullWidth(by: rhs.magnitude)
        let (quotientHigh, quotientLow, remainder) = divideByScaleFactor(
            high: high,
            low: low)
        let half = UInt64(scaleFactor) / 2
        let roundUp = remainder > half
            || (remainder == half && quotientLow & 1 != 0)
        let (rounded, carry) = quotientLow.addingReportingOverflow(
            roundUp ? 1 : 0)
        return (rounded, quotientHigh != 0 || carry)
    }

    @inlinable
    internal static func scaledQuotientMagnitude(
        _ lhs: Int64,
        _ rhs: Int64
    ) -> (magnitude: UInt64, overflow: Bool) {
        let divisor = rhs.magnitude
        let (high, low) = lhs.magnitude.multipliedFullWidth(
            by: UInt64(scaleFactor))
        let quotient: UInt64
        let remainder: UInt64
        if high == 0 {
            (quotient, remainder) = low.quotientAndRemainder(
                dividingBy: divisor)
        } else if high < divisor {
            (quotient, remainder) = divisor.dividingFullWidth((high, low))
        } else {
            return (0, true)
        }
        let twiceRemainder = remainder &<< 1
        let roundUp = twiceRemainder > divisor
            || (twiceRemainder == divisor && quotient & 1 != 0)
        let (rounded, carry) = quotient.addingReportingOverflow(
            roundUp ? 1 : 0)
        if carry {
            return (0, true)
        }
        return (rounded, false)
    }

    @inlinable
    internal static func signed(
        magnitude: UInt64,
        negative: Bool
    ) -> Int64 {
        Int64(bitPattern: negative ? 0 &- magnitude : magnitude)
    }

}

// MARK: - Trapping arithmetic

extension FixedPointDecimal {
    @inlinable
    public static func + (lhs: Self, rhs: Self) -> Self {
        let (result, overflow) = lhs._storage.addingReportingOverflow(
            rhs._storage)
        precondition(!overflow, "FixedPointDecimal addition overflow")
        return Self(rawValue: result)
    }

    public static func += (lhs: inout Self, rhs: Self) {
        lhs = lhs + rhs
    }

    @inlinable
    public static func - (lhs: Self, rhs: Self) -> Self {
        let (result, overflow) = lhs._storage.subtractingReportingOverflow(
            rhs._storage)
        precondition(!overflow, "FixedPointDecimal subtraction overflow")
        return Self(rawValue: result)
    }

    public static func -= (lhs: inout Self, rhs: Self) {
        lhs = lhs - rhs
    }

    @inlinable
    public static func * (lhs: Self, rhs: Self) -> Self {
        let negative = (lhs._storage ^ rhs._storage) < 0
        let (magnitude, overflow) = Self.scaledProductMagnitude(
            lhs._storage,
            rhs._storage)
        if negative {
            precondition(
                !overflow && magnitude <= UInt64(Int64.max) &+ 1,
                "FixedPointDecimal multiplication overflow")
            if magnitude == UInt64(Int64.max) &+ 1 {
                return Self(rawValue: .min)
            }
            return Self(rawValue: -Int64(magnitude))
        }
        precondition(
            !overflow && magnitude <= UInt64(Int64.max),
            "FixedPointDecimal multiplication overflow")
        return Self(rawValue: Int64(magnitude))
    }

    public static func *= (lhs: inout Self, rhs: Self) {
        lhs = lhs * rhs
    }

    @inlinable
    public static func / (lhs: Self, rhs: Self) -> Self {
        precondition(rhs._storage != 0, "FixedPointDecimal division by zero")
        let negative = (lhs._storage ^ rhs._storage) < 0
        let (magnitude, overflow) = Self.scaledQuotientMagnitude(
            lhs._storage,
            rhs._storage)
        if negative {
            precondition(
                !overflow && magnitude <= UInt64(Int64.max) &+ 1,
                "FixedPointDecimal division overflow")
            if magnitude == UInt64(Int64.max) &+ 1 {
                return Self(rawValue: .min)
            }
            return Self(rawValue: -Int64(magnitude))
        }
        precondition(
            !overflow && magnitude <= UInt64(Int64.max),
            "FixedPointDecimal division overflow")
        return Self(rawValue: Int64(magnitude))
    }

    public static func /= (lhs: inout Self, rhs: Self) {
        lhs = lhs / rhs
    }

    @inlinable
    public static func % (lhs: Self, rhs: Self) -> Self {
        precondition(rhs._storage != 0, "FixedPointDecimal division by zero")
        return Self(rawValue: lhs._storage % rhs._storage)
    }

    public static func %= (lhs: inout Self, rhs: Self) {
        lhs = lhs % rhs
    }

    @inlinable
    public static prefix func - (operand: Self) -> Self {
        precondition(operand._storage != .min, "FixedPointDecimal negation overflow")
        return Self(rawValue: -operand._storage)
    }

    public mutating func negate() {
        self = -self
    }

    public var magnitude: FixedPointDecimal {
        precondition(_storage != .min, "FixedPointDecimal magnitude overflow")
        return FixedPointDecimal(rawValue: abs(_storage))
    }
}

// MARK: - Overflow reporting

extension FixedPointDecimal {
    @inlinable
    public func addingReportingOverflow(
        _ other: Self
    ) -> (partialValue: Self, overflow: Bool) {
        let (result, overflow) = _storage.addingReportingOverflow(other._storage)
        return (Self(rawValue: result), overflow)
    }

    @inlinable
    public func subtractingReportingOverflow(
        _ other: Self
    ) -> (partialValue: Self, overflow: Bool) {
        let (result, overflow) = _storage.subtractingReportingOverflow(
            other._storage)
        return (Self(rawValue: result), overflow)
    }

    @inlinable
    public func multipliedReportingOverflow(
        by other: Self
    ) -> (partialValue: Self, overflow: Bool) {
        let negative = (_storage ^ other._storage) < 0
        let (magnitude, overflow64) = Self.scaledProductMagnitude(
            _storage,
            other._storage)
        let partial = Self.signed(magnitude: magnitude, negative: negative)
        if overflow64 {
            return (Self(rawValue: partial), true)
        }
        if let raw = Self.rawValue(magnitude: magnitude, negative: negative) {
            return (Self(rawValue: raw), false)
        }
        return (Self(rawValue: partial), true)
    }

    @inlinable
    public func dividedReportingOverflow(
        by other: Self
    ) -> (partialValue: Self, overflow: Bool) {
        guard other._storage != 0 else {
            return (.zero, true)
        }
        let negative = (_storage ^ other._storage) < 0
        let (magnitude, overflow64) = Self.scaledQuotientMagnitude(
            _storage,
            other._storage)
        if !overflow64,
            let raw = Self.rawValue(magnitude: magnitude, negative: negative)
        {
            return (Self(rawValue: raw), false)
        }
        let product = Int128(_storage) * Int128(Self.scaleFactor)
        let quotient = Self.bankersDiv(product, Int128(other._storage))
        return (
            Self(rawValue: Int64(truncatingIfNeeded: quotient)),
            true)
    }
}

// MARK: - Wrapping arithmetic

extension FixedPointDecimal {
    public static func &+ (lhs: Self, rhs: Self) -> Self {
        Self(rawValue: lhs._storage &+ rhs._storage)
    }

    public static func &- (lhs: Self, rhs: Self) -> Self {
        Self(rawValue: lhs._storage &- rhs._storage)
    }

    @inlinable
    public static func &* (lhs: Self, rhs: Self) -> Self {
        let negative = (lhs._storage ^ rhs._storage) < 0
        let (magnitude, _) = scaledProductMagnitude(lhs._storage, rhs._storage)
        return Self(rawValue: Self.signed(magnitude: magnitude, negative: negative))
    }
}

// MARK: - Numeric conformances

extension FixedPointDecimal: AdditiveArithmetic {}
extension FixedPointDecimal: Numeric {}
extension FixedPointDecimal: SignedNumeric {}
extension FixedPointDecimal: RawRepresentable {}
extension FixedPointDecimal: Strideable {
    public func distance(to other: Self) -> Self {
        other - self
    }

    public func advanced(by n: Self) -> Self {
        self + n
    }
}

extension FixedPointDecimal: Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs._storage == rhs._storage
    }
}

extension FixedPointDecimal: Comparable {
    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs._storage < rhs._storage
    }
}

extension FixedPointDecimal: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(_storage)
    }
}

extension FixedPointDecimal {
    public static func minimum(_ x: Self, _ y: Self) -> Self {
        x <= y ? x : y
    }

    public static func maximum(_ x: Self, _ y: Self) -> Self {
        x >= y ? x : y
    }
}
