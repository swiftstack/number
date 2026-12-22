import UniqueString

// MARK: - Double

extension FixedPointDecimal {
    public init(_ value: Double) {
        precondition(value.isFinite, "FixedPointDecimal needs a finite Double")
        let scaled = (value * Double(Self.scaleFactor)).rounded(.toNearestOrEven)
        let upperBound = Double(sign: .plus, exponent: 63, significand: 1.0)
        precondition(
            scaled >= Double(Int64.min) && scaled < upperBound,
            "Double value out of FixedPointDecimal range")
        self._storage = Int64(scaled)
    }

    public init?(exactly value: Double) {
        guard value.isFinite else {
            return nil
        }
        let scaled = (value * Double(Self.scaleFactor)).rounded(.toNearestOrEven)
        let upperBound = Double(sign: .plus, exponent: 63, significand: 1.0)
        guard scaled >= Double(Int64.min), scaled < upperBound else {
            return nil
        }
        let storage = Int64(scaled)
        guard Double(storage) / Double(Self.scaleFactor) == value else {
            return nil
        }
        self._storage = storage
    }

    public var doubleValue: Double {
        Double(_storage) / Double(Self.scaleFactor)
    }
}

extension Double {
    public init(_ value: FixedPointDecimal) {
        self = value.doubleValue
    }

    public init?(exactly value: FixedPointDecimal) {
        let result = value.doubleValue
        let roundTrip = (result * Double(FixedPointDecimal.scaleFactor)).rounded()
        guard let raw = Int64(exactly: roundTrip),
            raw == value.rawValue else {
            return nil
        }
        self = result
    }
}

// MARK: - Integers

extension FixedWidthInteger {
    public init(_ value: FixedPointDecimal) {
        self = Self(value.rawValue / FixedPointDecimal.scaleFactor)
    }

    public init?(exactly value: FixedPointDecimal) {
        guard value.fractionalPart == 0 else {
            return nil
        }
        guard let integer = Self(
            exactly: value.rawValue / FixedPointDecimal.scaleFactor
        ) else {
            return nil
        }
        self = integer
    }
}

// MARK: - Literals

extension FixedPointDecimal: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int64) {
        self.init(value)
    }
}

extension FixedPointDecimal: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Double) {
        self.init(value)
    }
}
