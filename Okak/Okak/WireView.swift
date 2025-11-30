import SwiftUI

struct GlassWireView: View {
    let from: CGPoint
    let to: CGPoint
    let color: Color

    // Внешний вид
    var lineWidth: CGFloat = 2.2
    var glowRadius: CGFloat = 5.5

    // Анимация “тока”
    @State private var phase: CGFloat = 0
    var flowSpeed: CGFloat = 60 // пикселей в секунду, влияет на скорость движения штриха

    private var wirePath: Path {
        var path = Path()

        // Нормализуем контрольные точки: аккуратно, без перегибов
        let dx = to.x - from.x
        let dy = to.y - from.y
        let adx = abs(dx)
        let ady = abs(dy)

        // Базовая протяжка по X
        // Ограничиваем влияние расстояния: не меньше 40, не больше 160
        let pull = max(40, min(160, adx * 0.6))

        // “Автопрямые” для очень близких по Y узлов — меньше вертикальных изломов
        let verticalAdjust: CGFloat = ady < 6 ? 0 : dy

        let c1 = CGPoint(x: from.x + (dx >= 0 ? pull : -pull), y: from.y + verticalAdjust * 0.15)
        let c2 = CGPoint(x: to.x - (dx >= 0 ? pull : -pull), y: to.y - verticalAdjust * 0.15)

        path.move(to: from)
        path.addCurve(to: to, control1: c1, control2: c2)
        return path
    }

    private var flowDash: [CGFloat] {
        // Длина штриха и разрывов — под “бегущую волну”
        // Пропорционально толщине линии
        let seg = max(6, lineWidth * 3.2)
        let gap = seg * 1.2
        return [seg, gap]
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            // Двигаем фазу в зависимости от времени
            let time = timeline.date.timeIntervalSinceReferenceDate
            // Скорость: чем больше flowSpeed, тем быстрее сдвиг штриха
            let localPhase = CGFloat(time).truncatingRemainder(dividingBy: 10_000) * (flowSpeed / 120)

            ZStack {
                // Свечение под проводом
                wirePath
                    .stroke(color.opacity(0.5), lineWidth: lineWidth + 4)
                    .blur(radius: glowRadius)
                    .opacity(0.65)

                // Основной стеклянный штрих
                wirePath
                    .stroke(
                        LinearGradient(
                            colors: [
                                color.opacity(0.95),
                                color.opacity(0.85)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )

                // Блик сверху
                wirePath
                    .stroke(Color.white.opacity(0.35), lineWidth: 0.7)
                    .blur(radius: 0.6)
                    .offset(y: -0.35)
                    .opacity(0.6)

                // Бегущий “ток” — светлый штрих поверх
                wirePath
                    .trim(from: 0, to: 1)
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [
                                Color.white.opacity(0.90),
                                Color.white.opacity(0.30),
                                Color.white.opacity(0.90)
                            ]),
                            center: .center
                        ),
                        style: StrokeStyle(
                            lineWidth: max(1.2, lineWidth - 0.6),
                            lineCap: .round,
                            lineJoin: .round,
                            miterLimit: 2,
                            dash: flowDash,
                            dashPhase: -localPhase * flowDash.reduce(0, +)
                        )
                    )
                    .opacity(0.7)
                    .blendMode(.screen)
            }
            .drawingGroup() // сглаживание
        }
    }
}
