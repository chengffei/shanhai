import Foundation
import simd

/// 环绕相机：盯住地表一点，从上方一定高度看下去，可倾斜、旋转。长度单位为地球半径。
struct Camera: Equatable {
    var lat: Double = 30          // 度
    var lon: Double = 110
    var altitude: Double = 3.2    // 视点到目标点的距离
    var tilt: Double = 0          // 弧度，0 = 垂直俯视
    var heading: Double = 0       // 弧度，0 = 北朝上

    static let minAltitude = 0.035
    static let maxAltitude = 6.0
    static let fovY = 35.0 * Double.pi / 180
    /// 低于这个高度才进入「省级」：省界淡入过半、省名出现、点击选省。高于它只认国家
    static let provinceAltitude = 1.2

    var showsProvinces: Bool { altitude < Camera.provinceAltitude }

    /// 高度 1.5 以下开始允许倾斜，0.6 以下可到 60°
    var maxTilt: Double {
        let t = (log(1.5) - log(altitude)) / (log(1.5) - log(0.6))
        return max(0, min(1, t)) * (60 * .pi / 180)
    }

    /// 地形起伏放大倍数：近处 6 倍，远处到 50 倍，像实体浮雕地球仪那样在大尺度下也看得出山脉
    var reliefExaggeration: Double {
        let t = max(0, min(1, (altitude - 0.05) / (1.0 - 0.05)))
        let s = t * t * (3 - 2 * t)
        return 6 + 44 * s
    }

    mutating func clamp() {
        altitude = min(Camera.maxAltitude, max(Camera.minAltitude, altitude))
        lat = min(85, max(-85, lat))
        lon = remainder(lon, 360)
        tilt = min(maxTilt, max(0, tilt))
    }

    struct Frame {
        let eye: SIMD3<Double>, target: SIMD3<Double>, up: SIMD3<Double>
        let normal: SIMD3<Double>, east: SIMD3<Double>, north: SIMD3<Double>
    }

    var frame: Frame {
        let la = lat * .pi / 180, lo = lon * .pi / 180
        let n = SIMD3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))
        let east = SIMD3(cos(lo), 0, -sin(lo))
        let north = simd_cross(n, east)
        let fwd = north * cos(heading) + east * sin(heading)
        let eye = n + (n * cos(tilt) - fwd * sin(tilt)) * altitude
        let up = simd_normalize(fwd * cos(tilt) + n * sin(tilt))
        return Frame(eye: eye, target: n, up: up, normal: n, east: east, north: north)
    }

    func matrices(aspect: Double) -> (view: simd_double4x4, proj: simd_double4x4) {
        let f = frame
        let near = max(altitude * 0.04, 1e-4)
        let far = simd_length(f.eye) + 1.2
        return (lookAt(eye: f.eye, target: f.target, up: f.up), perspective(fovY: Camera.fovY, aspect: aspect, near: near, far: far))
    }

    /// 屏幕上一单位像素对应的地表角度（度），用于拖拽
    func degreesPerPixel(viewHeight: Double) -> Double {
        let span = 2 * altitude * tan(Camera.fovY / 2)
        return min(span, 2.2) * 180 / .pi / viewHeight
    }
}

func lookAt(eye: SIMD3<Double>, target: SIMD3<Double>, up: SIMD3<Double>) -> simd_double4x4 {
    let z = simd_normalize(eye - target)
    let x = simd_normalize(simd_cross(up, z))
    let y = simd_cross(z, x)
    return simd_double4x4(columns: (
        SIMD4(x.x, y.x, z.x, 0), SIMD4(x.y, y.y, z.y, 0), SIMD4(x.z, y.z, z.z, 0),
        SIMD4(-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(z, eye), 1)))
}

/// Metal 裁剪空间 z ∈ [0,1]
func perspective(fovY: Double, aspect: Double, near: Double, far: Double) -> simd_double4x4 {
    let ys = 1 / tan(fovY / 2), xs = ys / aspect, zs = far / (near - far)
    return simd_double4x4(columns: (SIMD4(xs, 0, 0, 0), SIMD4(0, ys, 0, 0), SIMD4(0, 0, zs, -1), SIMD4(0, 0, zs * near, 0)))
}

extension simd_double4x4 {
    var float: simd_float4x4 {
        simd_float4x4(columns: (SIMD4<Float>(columns.0), SIMD4<Float>(columns.1), SIMD4<Float>(columns.2), SIMD4<Float>(columns.3)))
    }
}

/// 射线与地面求交，返回经纬度（度）。relief 是地形放大倍数（半径/米），0 时地面就是单位球；
/// 有起伏时沿射线从最高的山顶高度往下走，取第一次碰到地面的位置，与屏幕上看到的一致
func pickLatLon(ndc: SIMD2<Double>, invViewProj: simd_double4x4, eye: SIMD3<Double>,
                relief: Double = 0, height: (_ lat: Double, _ lon: Double) -> Double = { _, _ in 0 }) -> (lat: Double, lon: Double)? {
    let a = invViewProj * SIMD4(ndc.x, ndc.y, 0, 1)
    let b = invViewProj * SIMD4(ndc.x, ndc.y, 1, 1)
    let p0 = SIMD3(a.x, a.y, a.z) / a.w, p1 = SIMD3(b.x, b.y, b.z) / b.w
    let d = simd_normalize(p1 - p0)
    let bq = simd_dot(eye, d)
    /// 射线与半径 r 的球的两个交点
    func hits(_ r: Double) -> (near: Double, far: Double)? {
        let disc = bq * bq - (simd_dot(eye, eye) - r * r)
        guard disc >= 0 else { return nil }
        return (-bq - disc.squareRoot(), -bq + disc.squareRoot())
    }
    func latLon(_ t: Double) -> (lat: Double, lon: Double) {
        let p = simd_normalize(eye + d * t)
        return (asin(p.y) * 180 / .pi, atan2(p.x, p.z) * 180 / .pi)
    }
    let sea = hits(1)
    if relief > 0 {
        guard let shell = hits(1 + 9000 * relief), shell.far > 0 else { return nil }
        func below(_ t: Double) -> Bool {
            let g = latLon(t)
            return simd_length(eye + d * t) <= 1 + height(g.lat, g.lon) * relief
        }
        // 走到海平面为止；擦过地球边缘的射线走到穿出为止（可能碰到边缘的山）
        var t0 = max(0, shell.near)
        let end = sea.map { $0.near } ?? shell.far
        guard end > t0 else { return nil }
        let steps = min(400, max(1, Int((end - t0) / 0.0015)) + 1)   // 半个网格一步
        let dt = (end - t0) / Double(steps)
        for _ in 0..<steps {
            var lo = t0, hi = t0 + dt
            if below(hi) {
                for _ in 0..<16 { let m = (lo + hi) / 2; if below(m) { hi = m } else { lo = m } }
                return latLon(hi)
            }
            t0 = hi
        }
    }
    guard let sea, sea.near > 0 else { return nil }
    return latLon(sea.near)
}
