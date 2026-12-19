import XCTest
@testable import KokleStringsCore

final class TensionTests: XCTestCase {
    func testPhysicsChecks() throws {
        try PhysicsChecks.runAll()
    }
}
