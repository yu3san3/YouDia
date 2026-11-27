public struct RGBColor: Hashable, Sendable {
    public static let black = RGBColor(red: 0, green: 0, blue: 0)

    public var red: UInt8
    public var green: UInt8
    public var blue: UInt8

    public init(
        red: UInt8,
        green: UInt8,
        blue: UInt8
    ) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}
