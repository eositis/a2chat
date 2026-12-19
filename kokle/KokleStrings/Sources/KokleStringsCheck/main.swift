import Foundation
import KokleStringsCore

do {
    try PhysicsChecks.runAll()
} catch {
    fputs("\(error)\n", stderr)
    exit(1)
}
