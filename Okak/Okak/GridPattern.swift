import SwiftUI

struct GridPattern: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let step: CGFloat = 24
        let minor = step
        let major = step * 5

        // Minor lines
        var x: CGFloat = 0
        while x <= rect.maxX {
            p.move(to: CGPoint(x: x, y: rect.minY))
            p.addLine(to: CGPoint(x: x, y: rect.maxY))
            x += minor
        }
        var y: CGFloat = 0
        while y <= rect.maxY {
            p.move(to: CGPoint(x: rect.minX, y: y))
            p.addLine(to: CGPoint(x: rect.maxX, y: y))
            y += minor
        }

        // Major lines thicker
        var p2 = Path()
        x = 0
        while x <= rect.maxX {
            p2.move(to: CGPoint(x: x, y: rect.minY))
            p2.addLine(to: CGPoint(x: x, y: rect.maxY))
            x += major
        }
        y = 0
        while y <= rect.maxY {
            p2.move(to: CGPoint(x: rect.minX, y: y))
            p2.addLine(to: CGPoint(x: rect.maxX, y: y))
            y += major
        }

        p.addPath(p2.strokedPath(.init(lineWidth: 0.6)))
        return p
    }
}
