import CoreGraphics

struct ScenePlacement {
    let target: CGPoint
    let protectedTarget: CGRect
    let scale: CGFloat
    let facing: CGFloat
    let stop: CGPoint
    let approachStop: CGPoint
    let start: CGPoint

    // Maximum reaches measured across the bundled sprites, relative to their draw origin.
    private static let frontReach: CGFloat = 0.33
    private static let backReach: CGFloat = 0.37
    private static let tipHeight: CGFloat = 0.465
    private static let gap: CGFloat = 12

    init(target: CGPoint, protectedTarget: CGRect, in bounds: CGRect,
         startDistance: CGFloat, startHeightOffset: CGFloat) {
        self.target = target
        self.protectedTarget = protectedTarget
        let roomOnLeft = protectedTarget.minX - bounds.minX
        let roomOnRight = bounds.maxX - protectedTarget.maxX
        let largerRoom = max(roomOnLeft, roomOnRight)
        let preferredScale = min(max(bounds.height * 0.16, 120), 176) / 0.73
        let horizontalScale = (largerRoom - Self.gap - 10) / (Self.frontReach + Self.backReach)
        let lowTargetScale = (target.y - bounds.minY + 22) / Self.tipHeight
        scale = max(68, min(preferredScale, horizontalScale, max(112, lowTargetScale)))

        // The source pose points to the right. Mirroring follows the selected side, as does the approach.
        facing = roomOnLeft >= roomOnRight ? 1 : -1
        let edge = facing > 0 ? protectedTarget.minX : protectedTarget.maxX
        let stopX = edge - facing * (Self.gap + Self.frontReach * scale)
        let maxFloor = bounds.maxY - scale * 0.79
        let minFloor = bounds.minY + 4
        let pointingRise = min(28, abs(target.x - stopX) * 0.21)
        let floor = min(max(target.y - Self.tipHeight * scale - pointingRise, minFloor), maxFloor)
        stop = CGPoint(x: stopX, y: floor)

        let availableRun = max(0, largerRoom - Self.gap - (Self.frontReach + Self.backReach) * scale)
        let run = min(startDistance, availableRun)
        approachStop = CGPoint(x: stopX - facing * min(scale * 0.13, run * 0.35), y: floor)
        start = CGPoint(x: stopX - facing * run,
                        y: min(max(floor + startHeightOffset, minFloor), maxFloor))
    }

    func confirmationFrame(size: CGSize, in bounds: CGRect) -> CGRect {
        let safe = bounds.insetBy(dx: 8, dy: 8)
        let x = min(max(stop.x - size.width / 2, safe.minX), safe.maxX - size.width)
        let aboveFrog = stop.y + scale * 0.79 + 12
        let belowFrog = stop.y - size.height - 12
        let aboveFile = protectedTarget.maxY + 12
        let belowFile = protectedTarget.minY - size.height - 12
        let candidates = [aboveFrog, belowFrog, aboveFile, belowFile].map { y in
            CGRect(x: x, y: min(max(y, safe.minY), safe.maxY - size.height),
                   width: size.width, height: size.height)
        }
        let body = CGRect(x: stop.x - scale * (facing > 0 ? Self.backReach : Self.frontReach),
                          y: stop.y, width: scale * (Self.frontReach + Self.backReach), height: scale * 0.79)
        let clearOfTarget = candidates.filter { !$0.intersects(protectedTarget) }
        return clearOfTarget.first { !$0.intersects(body) } ?? clearOfTarget.first ?? candidates[0]
    }
}
