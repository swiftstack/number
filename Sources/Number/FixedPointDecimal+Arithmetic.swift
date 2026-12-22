extension FixedPointDecimal {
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

    internal static func checked(
        _ value: Int128
    ) -> Int64 {
        precondition(
            value >= Int128(Int64.min) && value <= Int128(Int64.max),
            "FixedPointDecimal overflow")
        return Int64(value)
    }
}

// MARK: - Trapping arithmetic

extension FixedPointDecimal {
    public static func + (lhs: Self, rhs: Self) -> Self {
        let (result, overflow) = lhs._storage.addingReportingOverflow(
            rhs._storage)
        precondition(!overflow, "FixedPointDecimal addition overflow")
        return Self(rawValue: result)
    }

    public static func += (lhs: inout Self, rhs: Self) {
        lhs = lhs + rhs
    }

    public static func - (lhs: Self, rhs: Self) -> Self {
        let (result, overflow) = lhs._storage.subtractingReportingOverflow(
            rhs._storage)
        precondition(!overflow, "FixedPointDecimal subtraction overflow")
        return Self(rawValue: result)
    }

    public static func -= (lhs: inout Self, rhs: Self) {
        lhs = lhs - rhs
    }

    public static func * (lhs: Self, rhs: Self) -> Self {
        let product = Int128(lhs._storage) * Int128(rhs._storage)
        let quotient = bankersDiv(product, Int128(Self.scaleFactor))
        return Self(rawValue: checked(quotient))
    }

    public static func *= (lhs: inout Self, rhs: Self) {
        lhs = lhs * rhs
    }

    public static func / (lhs: Self, rhs: Self) -> Self {
        precondition(rhs._storage != 0, "FixedPointDecimal division by zero")
        let product = Int128(lhs._storage) * Int128(Self.scaleFactor)
        let quotient = bankersDiv(product, Int128(rhs._storage))
        return Self(rawValue: checked(quotient))
    }

    public static func /= (lhs: inout Self, rhs: Self) {
        lhs = lhs / rhs
    }

    public static func % (lhs: Self, rhs: Self) -> Self {
        precondition(rhs._storage != 0, "FixedPointDecimal division by zero")
        return Self(rawValue: lhs._storage % rhs._storage)
    }

    public static func %= (lhs: inout Self, rhs: Self) {
        lhs = lhs % rhs
    }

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
    public func addingReportingOverflow(
        _ other: Self
    ) -> (partialValue: Self, overflow: Bool) {
        let (result, overflow) = _storage.addingReportingOverflow(other._storage)
        return (Self(rawValue: result), overflow)
    }

    public func subtractingReportingOverflow(
        _ other: Self
    ) -> (partialValue: Self, overflow: Bool) {
        let (result, overflow) = _storage.subtractingReportingOverflow(
            other._storage)
        return (Self(rawValue: result), overflow)
    }

    public func multipliedReportingOverflow(
        by other: Self
    ) -> (partialValue: Self, overflow: Bool) {
        let product = Int128(_storage) * Int128(other._storage)
        let quotient = Self.bankersDiv(product, Int128(Self.scaleFactor))
        let overflow = quotient < Int128(Int64.min) || quotient > Int128(Int64.max)
        return (
            Self(rawValue: Int64(truncatingIfNeeded: quotient)),
            overflow)
    }

    public func dividedReportingOverflow(
        by other: Self
    ) -> (partialValue: Self, overflow: Bool) {
        guard other._storage != 0 else {
            return (.zero, true)
        }
        let product = Int128(_storage) * Int128(Self.scaleFactor)
        let quotient = Self.bankersDiv(product, Int128(other._storage))
        let overflow = quotient < Int128(Int64.min) || quotient > Int128(Int64.max)
        return (
            Self(rawValue: Int64(truncatingIfNeeded: quotient)),
            overflow)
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

    public static func &* (lhs: Self, rhs: Self) -> Self {
        let product = Int128(lhs._storage) * Int128(rhs._storage)
        let quotient = bankersDiv(product, Int128(Self.scaleFactor))
        return Self(rawValue: Int64(truncatingIfNeeded: quotient))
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
