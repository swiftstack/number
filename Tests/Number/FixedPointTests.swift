import Testing
import UniqueString
@testable import Number

private func value(_ literal: StaticString) -> FixedPointDecimal {
    let result = FixedPointDecimal(literal)
    return result!
}

private func text(_ value: FixedPointDecimal) -> UniqueString {
    value.string()
}

private func equals(_ value: FixedPointDecimal, _ literal: StaticString) -> Bool {
    text(value).equals(UniqueString(literal))
}

@Test("ParsingAndFormatting")
private func parsingAndFormatting() {
    let price = value("123.45")
    #expect(price.rawValue == 12_345_000_000)
    #expect(equals(price, "123.45"))
    #expect(equals(value("-0.001"), "-0.001"))
    #expect(equals(value("1000"), "1000"))
    #expect(equals(value(".5"), "0.5"))
    #expect(equals(value("1.23456789"), "1.23456789"))
    #expect(equals(value("1.234567845"), "1.23456784"))
    #expect(equals(value("1.234567855"), "1.23456786"))
    #expect(FixedPointDecimal("abc") == nil)
    #expect(FixedPointDecimal("1.2.3") == nil)
    #expect(FixedPointDecimal(".") == nil)
    #expect(FixedPointDecimal("") == nil)
}

@Test("Arithmetic")
private func arithmetic() {
    let a = value("10.50")
    let b = value("3.25")
    #expect(equals(a + b, "13.75"))
    #expect(equals(a - b, "7.25"))
    #expect(equals(value("12.50") * value("3.0"), "37.5"))
    #expect(equals(value("10.0") / value("3.0"), "3.33333333"))
    #expect(equals(value("10.0") % value("3.0"), "1"))
    #expect(equals(-a, "-10.5"))
    #expect(equals(abs(-a), "10.5"))
}

@Test("Rounding")
private func rounding() {
    let v = value("123.456789")
    #expect(equals(v.rounded(scale: 2), "123.46"))
    #expect(equals(v.rounded(scale: 2, .towardZero), "123.45"))
    #expect(equals(value("1.235").rounded(scale: 2), "1.24"))
    #expect(equals(value("1.245").rounded(scale: 2), "1.24"))
    #expect(equals(value("123.5").rounded(), "124"))
    #expect(equals(value("124.5").rounded(), "124"))
    #expect(equals(value("123.5").rounded(.toNearestOrAwayFromZero), "124"))
}

@Test("OverflowReporting")
private func overflowReporting() {
    let max = FixedPointDecimal.max
    let (sum, addOverflow) = max.addingReportingOverflow(.leastNonzeroMagnitude)
    #expect(addOverflow)
    #expect(sum == .min)
    let (product, mulOverflow) = max.multipliedReportingOverflow(by: 2)
    #expect(mulOverflow)
    let (quotient, divOverflow) = value("1.0").dividedReportingOverflow(by: .zero)
    #expect(divOverflow)
    #expect(quotient == .zero)
    #expect(equals(max &+ .leastNonzeroMagnitude, "-92233720368.54775808"))
}

@Test("Conversions")
private func conversions() {
    let price = value("123.45")
    #expect(Double(price) == 123.45)
    #expect(Double(exactly: price) == 123.45)
    #expect(Int(FixedPointDecimal(rawValue: 4_200_000_000)) == 42)
    #expect(Int(exactly: value("42")) == 42)
    #expect(Int(exactly: value("42.5")) == nil)
    #expect(FixedPointDecimal(exactly: 123.45) != nil)
    #expect(equals(FixedPointDecimal(significand: 12345, exponent: -2), "123.45"))
    #expect(equals(FixedPointDecimal(significand: 5, exponent: -9), "0"))
    let literal: FixedPointDecimal = 12.5
    #expect(equals(literal, "12.5"))
}
