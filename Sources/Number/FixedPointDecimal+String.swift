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
        var integerDigits = 0
        while index < bytes.count, bytes[index] != .period {
            let digit = bytes[index] &- .zero
            guard digit <= 9 else {
                return nil
            }
            if integerDigits < 10 {
                integerPart = integerPart &* 10 &+ UInt64(digit)
            } else {
                let (multiplied, overflow1) = integerPart
                    .multipliedReportingOverflow(by: 10)
                guard !overflow1 else {
                    return nil
                }
                let (added, overflow2) = multiplied.addingReportingOverflow(
                    UInt64(digit))
                guard !overflow2 else {
                    return nil
                }
                integerPart = added
            }
            integerDigits += 1
            index += 1
        }

        var fractionPart: UInt64 = 0
        var fractionInputDigits = 0
        if index < bytes.count, bytes[index] == .period {
            index += 1
            while index < bytes.count, fractionInputDigits < 8 {
                let digit = bytes[index] &- .zero
                guard digit <= 9 else {
                    return nil
                }
                fractionPart = fractionPart &* 10 &+ UInt64(digit)
                fractionInputDigits += 1
                index += 1
            }
            if fractionInputDigits < 8 {
                fractionPart &*= UInt64(
                    Self.powerOf10(8 - fractionInputDigits))
            }
            var roundingDigit: UInt8 = 0
            var hasTrailingNonZero = false
            if index < bytes.count {
                let digit = bytes[index] &- .zero
                guard digit <= 9 else {
                    return nil
                }
                roundingDigit = digit
                index += 1
                while index < bytes.count {
                    let rest = bytes[index] &- .zero
                    guard rest <= 9 else {
                        return nil
                    }
                    if rest != 0 {
                        hasTrailingNonZero = true
                    }
                    index += 1
                }
            }
            if roundingDigit > 5
                || (roundingDigit == 5
                    && (hasTrailingNonZero || fractionPart & 1 != 0))
            {
                fractionPart &+= 1
            }
        }
        guard integerDigits > 0 || fractionInputDigits > 0 else {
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
    @inlinable
    internal func writeDescription(into buffer: UnsafeMutablePointer<UInt8>) -> Range<Int> {
        let pairs: StaticString = """
        0001020304050607080910111213141516171819202122232425262728293031323334353637383940414243444546474849\
        5051525354555657585960616263646566676869707172737475767778798081828384858687888990919293949596979899
        """
        let table = pairs.utf8Start
        let magnitude = _storage.magnitude
        var intPart = magnitude / UInt64(Self.scaleFactor)
        var fracPart = UInt32(truncatingIfNeeded: magnitude % UInt64(Self.scaleFactor))
        var end = 15
        if fracPart != 0 {
            var index = 24
            for _ in 0..<4 {
                let quotient = fracPart / 100
                let twoDigits = Int(truncatingIfNeeded: fracPart &- quotient &* 100)
                index &-= 2
                buffer[index] = table[2 &* twoDigits]
                buffer[index &+ 1] = table[2 &* twoDigits &+ 1]
                fracPart = quotient
            }
            end = 24
            while buffer[end &- 1] == .zero {
                end &-= 1
            }
            buffer[15] = .period
        }
        var start = 15
        while intPart >= 100 {
            let quotient = intPart / 100
            let twoDigits = Int(truncatingIfNeeded: intPart &- quotient &* 100)
            start &-= 2
            buffer[start] = table[2 &* twoDigits]
            buffer[start &+ 1] = table[2 &* twoDigits &+ 1]
            intPart = quotient
        }
        if intPart >= 10 {
            let twoDigits = Int(truncatingIfNeeded: intPart)
            start &-= 2
            buffer[start] = table[2 &* twoDigits]
            buffer[start &+ 1] = table[2 &* twoDigits &+ 1]
        } else {
            start &-= 1
            buffer[start] = .zero &+ UInt8(truncatingIfNeeded: intPart)
        }
        if _storage < 0 {
            start &-= 1
            buffer[start] = .hyphenMinus
        }
        return start..<end
    }

    @inlinable
    internal func withDescription<R: ~Copyable>(
        _ body: (UnsafePointer<UInt8>, Int) -> R
    ) -> R {
        var scratch = InlineArray<24, UInt8>(repeating: 0)
        return withUnsafeMutableBytes(of: &scratch) { raw in
            let pointer = raw.baseAddress!.assumingMemoryBound(to: UInt8.self)
            let range = writeDescription(into: pointer)
            return body(UnsafePointer(pointer) + range.lowerBound, range.count)
        }
    }

    @inlinable
    public func write(to output: inout UniqueArray<UInt8>) {
        withDescription { pointer, count in
            let bytes = UnsafeBufferPointer(start: pointer, count: count)
            output.append(copying: bytes.span)
        }
    }

    @inlinable
    public func string() -> UniqueString {
        withDescription { pointer, count in
            let bytes = UnsafeBufferPointer(start: pointer, count: count)
            return UniqueString(copying: bytes.span)
        }
    }
}
