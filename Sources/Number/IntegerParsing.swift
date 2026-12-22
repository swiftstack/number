import ASCII

extension Number {
    /// Parses an integer of any fixed width from decimal text.
    ///
    /// Leading zeros are accepted: a form value is not JSON, and `007` is
    /// still the number seven. Negative values are only accepted by signed
    /// targets.
    public static func parse<Integer: FixedWidthInteger>(
        _ bytes: Span<UInt8>,
        as type: Integer.Type = Integer.self
    ) -> Integer? {
        guard bytes.count > 0 else {
            return nil
        }
        var index = 0
        var negative = false
        if bytes[0] == .hyphenMinus {
            guard Integer.isSigned else {
                return nil
            }
            negative = true
            index = 1
            guard index < bytes.count else {
                return nil
            }
        }
        var result: Integer = 0
        while index < bytes.count {
            let byte = bytes[index]
            guard byte >= .zero && byte <= .nine else {
                return nil
            }
            let digit = Integer(truncatingIfNeeded: byte &- .zero)
            if negative {
                let (multiplied, multiplyOverflow) =
                    result.multipliedReportingOverflow(by: 10)
                let (subtracted, subtractOverflow) =
                    multiplied.subtractingReportingOverflow(digit)
                guard !multiplyOverflow, !subtractOverflow else {
                    return nil
                }
                result = subtracted
            } else {
                let (multiplied, multiplyOverflow) =
                    result.multipliedReportingOverflow(by: 10)
                let (added, addOverflow) =
                    multiplied.addingReportingOverflow(digit)
                guard !multiplyOverflow, !addOverflow else {
                    return nil
                }
                result = added
            }
            index += 1
        }
        return result
    }
}
