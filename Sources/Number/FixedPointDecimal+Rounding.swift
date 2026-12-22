extension FixedPointDecimal {
    public enum RoundingMode: Sendable {
        case down
        case up
        case towardZero
        case awayFromZero
        case toNearestOrEven
        case toNearestOrAwayFromZero
    }

    @inlinable
    public func rounded(
        scale: Int = 0,
        _ mode: RoundingMode = .toNearestOrEven
    ) -> Self {
        precondition(
            scale >= 0 && scale <= Self.fractionalDigitCount,
            "scale must be in 0...8")
        guard scale < Self.fractionalDigitCount else {
            return self
        }
        let divisor = Self.powerOf10(Self.fractionalDigitCount - scale)
        let (quotient, remainder) = _storage.quotientAndRemainder(
            dividingBy: divisor)
        if remainder == 0 {
            return Self(rawValue: quotient * divisor)
        }
        let rounded: Int64
        switch mode {
        case .towardZero:
            rounded = quotient
        case .awayFromZero:
            rounded = _storage > 0 ? quotient + 1 : quotient - 1
        case .down:
            rounded = remainder < 0 ? quotient - 1 : quotient
        case .up:
            rounded = remainder > 0 ? quotient + 1 : quotient
        case .toNearestOrEven:
            let magnitude = remainder.magnitude
            let half = UInt64(divisor / 2)
            if magnitude > half {
                rounded = _storage > 0 ? quotient + 1 : quotient - 1
            } else if magnitude < half {
                rounded = quotient
            } else {
                rounded = quotient.isMultiple(of: 2)
                    ? quotient
                    : (_storage > 0 ? quotient + 1 : quotient - 1)
            }
        case .toNearestOrAwayFromZero:
            let magnitude = remainder.magnitude
            let half = UInt64(divisor / 2)
            if magnitude >= half {
                rounded = _storage > 0 ? quotient + 1 : quotient - 1
            } else {
                rounded = quotient
            }
        }
        let (result, overflow) = rounded.multipliedReportingOverflow(
            by: divisor)
        precondition(!overflow, "FixedPointDecimal rounding overflow")
        return Self(rawValue: result)
    }

    public mutating func round(
        scale: Int = 0,
        _ mode: RoundingMode = .toNearestOrEven
    ) {
        self = rounded(scale: scale, mode)
    }

    @inlinable
    public func rounded(_ mode: RoundingMode = .toNearestOrEven) -> Self {
        rounded(scale: 0, mode)
    }

    public mutating func round(_ mode: RoundingMode = .toNearestOrEven) {
        self = rounded(scale: 0, mode)
    }
}

public func abs(_ value: FixedPointDecimal) -> FixedPointDecimal {
    value.magnitude
}
