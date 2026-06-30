import SwiftUI

struct RadarView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                drawRadar(ctx: ctx, size: size)
            }
            .contentShape(Rectangle())
            .onTapGesture { point in
                handleTap(point: point, size: geo.size)
            }
        }
        .background(AppColors.radarBg)
    }

    // MARK: – Drawing

    private func drawRadar(ctx: GraphicsContext, size: CGSize) {
        let cx = size.width  / 2
        let cy = size.height / 2
        let radarR = min(cx, cy) * 0.90
        let scale  = radarR / state.radiusKm

        // Cardinal grid lines
        ctx.stroke(Path { p in
            p.move(to:    CGPoint(x: cx - radarR, y: cy))
            p.addLine(to: CGPoint(x: cx + radarR, y: cy))
        }, with: .color(AppColors.grid), lineWidth: 0.5)
        ctx.stroke(Path { p in
            p.move(to:    CGPoint(x: cx, y: cy - radarR))
            p.addLine(to: CGPoint(x: cx, y: cy + radarR))
        }, with: .color(AppColors.grid), lineWidth: 0.5)

        // Range rings + labels
        for ring in 1...3 {
            let r = radarR * Double(ring) / 3
            let ringPath = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            let color = ring == 3 ? AppColors.ring : AppColors.grid
            ctx.stroke(ringPath, with: .color(color), lineWidth: ring == 3 ? 1 : 0.5)

            let distKm = state.radiusKm * Double(ring) / 3
            let label  = state.distanceLabel(distKm)
            ctx.draw(Text(label).font(.system(size: 9)).foregroundColor(AppColors.ringDim),
                     at: CGPoint(x: cx + r + 4, y: cy - 6), anchor: .topLeading)
        }

        // Compass labels
        let compassPts: [(String, CGPoint)] = [
            ("N", CGPoint(x: cx,      y: cy - radarR - 2)),
            ("S", CGPoint(x: cx,      y: cy + radarR + 2)),
            ("E", CGPoint(x: cx + radarR + 2, y: cy)),
            ("W", CGPoint(x: cx - radarR - 2, y: cy)),
        ]
        for (label, pt) in compassPts {
            ctx.draw(Text(label).font(.system(size: 9, weight: .semibold)).foregroundColor(AppColors.ringDim),
                     at: pt, anchor: .center)
        }

        // User position crosshair
        let crossLen: CGFloat = 8
        ctx.stroke(Path { p in
            p.move(to:    CGPoint(x: cx - crossLen, y: cy))
            p.addLine(to: CGPoint(x: cx + crossLen, y: cy))
        }, with: .color(AppColors.userMarker), lineWidth: 1.5)
        ctx.stroke(Path { p in
            p.move(to:    CGPoint(x: cx, y: cy - crossLen))
            p.addLine(to: CGPoint(x: cx, y: cy + crossLen))
        }, with: .color(AppColors.userMarker), lineWidth: 1.5)

        // Aircraft
        let visible = state.visibleFlights(elevationFt: state.elevationFt)
        for flight in visible {
            let bearing  = flight.bearing
            let dist     = flight.distKm
            let bRad     = bearing * .pi / 180
            let sx = cx + sin(bRad) * dist * scale
            let sy = cy - cos(bRad) * dist * scale

            guard sx > 2 && sx < size.width - 2 && sy > 2 && sy < size.height - 2 else { continue }

            let isSelected = flight.id == state.selectedID
            let color = flight.accentColor(elevationFt: state.elevationFt)
            let dotR: CGFloat = isSelected ? 5 : 3

            // Selection ring
            if isSelected {
                let ringR: CGFloat = 10
                ctx.stroke(Path(ellipseIn: CGRect(x: sx - ringR, y: sy - ringR,
                                                   width: ringR * 2, height: ringR * 2)),
                           with: .color(.white.opacity(0.6)), lineWidth: 1)
            }

            // Aircraft dot
            ctx.fill(Path(ellipseIn: CGRect(x: sx - dotR, y: sy - dotR,
                                             width: dotR * 2, height: dotR * 2)),
                     with: .color(color))

            // Heading vector line
            if !flight.onGround {
                let tRad = flight.track * .pi / 180
                let hx = sx + sin(tRad) * 12
                let hy = sy - cos(tRad) * 12
                ctx.stroke(Path { p in
                    p.move(to: CGPoint(x: sx, y: sy))
                    p.addLine(to: CGPoint(x: hx, y: hy))
                }, with: .color(color), lineWidth: 1.5)
            }

            // Callsign label (within 50% of radius and when enabled)
            if state.showLabels && dist <= state.radiusKm * 0.6 {
                ctx.draw(Text(flight.callsign).font(.system(size: 9)).foregroundColor(color),
                         at: CGPoint(x: sx + 6, y: sy - 4), anchor: .topLeading)
            }
        }

        // "No aircraft" message
        if visible.isEmpty && state.lastFetchDate != nil {
            ctx.draw(Text("No aircraft in range").font(.system(size: 13)).foregroundColor(AppColors.dim),
                     at: CGPoint(x: cx, y: cy + 20), anchor: .center)
        }
    }

    // MARK: – Hit test

    private func handleTap(point: CGPoint, size: CGSize) {
        let cx = size.width  / 2
        let cy = size.height / 2
        let radarR = min(cx, cy) * 0.90
        let scale  = radarR / state.radiusKm

        var bestID: String? = nil
        var bestDist: CGFloat = 16   // tap radius in points

        for flight in state.visibleFlights(elevationFt: state.elevationFt) {
            let bRad   = flight.bearing * .pi / 180
            let dist   = flight.distKm
            let sx = cx + sin(bRad) * dist * scale
            let sy = cy - cos(bRad) * dist * scale

            let d = hypot(point.x - sx, point.y - sy)
            if d < bestDist {
                bestDist = d
                bestID   = flight.id
            }
        }

        if let id = bestID {
            state.selectedID = (state.selectedID == id) ? nil : id
        } else {
            state.selectedID = nil
        }
    }
}
