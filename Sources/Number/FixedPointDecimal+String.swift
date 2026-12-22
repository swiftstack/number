import ASCII
import UniqueString

// MARK: - Parsing

extension FixedPointDecimal {
    /// Parses `[-]digits[.digits]` from UTF-8 bytes.
    ///
    /// Digits past the eighth fractional place are rounded half to even.
    public init?(_ bytes: Span<UInt8>) {
        guard bytes.count > 0 else {
            return nil
        }
        var index = 0
        var negative = false
        switch bytes[0] {
        case .hyphenMinus:
            negative = true
            index = 1
        case .plus:
            index = 1
        default:
            break
        }
        guard index < bytes.count else {
            return nil
        }

        var integerPart: UInt64 = 0
        var digits = 0
        while index < bytes.count, bytes[index] != .period {
            let byte = bytes[index]
            guard byte >= .zero && byte <= .nine else {
                return nil
            }
            let (multiplied, overflow1) = integerPart
                .multipliedReportingOverflow(by: 10)
            let (added, overflow2) = multiplied.addingReportingOverflow(
                UInt64(byte &- .zero))
            guard !overflow1, !overflow2 else {
                return nil
            }
            integerPart = added
            digits += 1
            index += 1
        }

        var fractionPart: UInt64 = 0
        var fractionDigits = 0
        var fractionInputDigits = 0
        if index < bytes.count, bytes[index] == .period {
            index += 1
            while index < bytes.count, fractionDigits < 8 {
                let byte = bytes[index]
                guard byte >= .zero && byte <= .nine else {
                    return nil
                }
                fractionPart = fractionPart &* 10 &+ UInt64(byte &- .zero)
                fractionDigits += 1
                fractionInputDigits += 1
                index += 1
            }
            var roundingDigit: UInt8 = 0
            var hasTrailingNonZero = false
            if index < bytes.count {
                let byte = bytes[index]
                guard byte >= .zero && byte <= .nine else {
                    return nil
                }
                roundingDigit = byte &- .zero
                index += 1
                while index < bytes.count {
                    let rest = bytes[index]
                    guard rest >= .zero && rest <= .nine else {
                        return nil
                    }
                    if rest != .zero {
                        hasTrailingNonZero = true
                    }
                    index += 1
                }
            }
            while fractionDigits < 8 {
                fractionPart &*= 10
                fractionDigits += 1
            }
            if roundingDigit > 5
                || (roundingDigit == 5 && hasTrailingNonZero)
                || (roundingDigit == 5 && !hasTrailingNonZero
                    && fractionPart % 2 != 0)
            {
                fractionPart &+= 1
            }
        }
        guard digits > 0 || fractionInputDigits > 0 else {
            return nil
        }
        if fractionPart >= UInt64(Self.scaleFactor) {
            fractionPart &-= UInt64(Self.scaleFactor)
            let (next, overflow) = integerPart.addingReportingOverflow(1)
            guard !overflow else {
                return nil
            }
            integerPart = next
        }
        let (scaled, overflow1) = integerPart.multipliedReportingOverflow(
            by: UInt64(Self.scaleFactor))
        guard !overflow1 else {
            return nil
        }
        let (magnitude, overflow2) = scaled.addingReportingOverflow(
            fractionPart)
        guard !overflow2 else {
            return nil
        }
        guard let raw = Self.rawValue(
            magnitude: magnitude,
            negative: negative
        ) else {
            return nil
        }
        self._storage = raw
    }

    public init?(_ string: borrowing UniqueString) {
        var result: FixedPointDecimal?
        string.withUTF8Span { result = FixedPointDecimal($0) }
        guard let result else {
            return nil
        }
        self = result
    }

    public init?(_ string: StaticString) {
        var result: FixedPointDecimal?
        string.withUTF8Buffer { result = FixedPointDecimal($0.span) }
        guard let result else {
            return nil
        }
        self = result
    }
}

// MARK: - Formatting

extension FixedPointDecimal {
    public func write(to output: inout UniqueArray<UInt8>) {
        let negative = _storage < 0
        let magnitude = _storage.magnitude
        let integer = magnitude / UInt64(Self.scaleFactor)
        let fraction = UInt32(magnitude % UInt64(Self.scaleFactor))
        if negative {
            output.append(.hyphenMinus)
        }
        if integer == 0 {
            output.append(.zero)
        } else {
            var digits = InlineArray<20, UInt8>(repeating: 0)
            var count = 0
            var remaining = integer
            while remaining > 0 {
                digits[count] = .zero &+ UInt8(remaining % 10)
                count += 1
                remaining /= 10
            }
            while count > 0 {
                count -= 1
                output.append(digits[count])
            }
        }
        guard fraction != 0 else {
            return
        }
        output.append(.period)
        var digits = InlineArray<8, UInt8>(repeating: 0)
        var remaining = fraction
        for index in stride(from: 7, through: 0, by: -1) {
            digits[index] = .zero &+ UInt8(remaining % 10)
            remaining /= 10
        }
        var end = 8
        while end > 0 && digits[end &- 1] == .zero {
            end &-= 1
        }
        for index in 0..<end {
            output.append(digits[index])
        }
    }

    public func string() -> UniqueString {
        var output = UniqueArray<UInt8>()
        write(to: &output)
        return UniqueString(taking: output)
    }
}
