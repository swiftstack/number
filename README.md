# Number

Number parsing in Swift, shared by `JSON` and `URL`.

## Package.swift

```swift
.package(url: "https://github.com/swiftstack/number.git", .branch("dev"))
```

## Usage

```swift
import Number

let number = Number.parse("1.5e3".utf8Span.span)
let integer = Number.parse("-42".utf8Span.span, as: Int.self)
```
