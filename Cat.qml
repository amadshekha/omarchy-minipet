import QtQuick

// Mini Pet himself: a procedurally rigged orange tabby, drawn side-on facing
// right (the parent mirrors him to walk left). Every pose is a set of key
// points; the brain (MiniPet.qml) eases the blend weights below, so moving
// between standing, sitting, sleeping and stretching never snaps. Legs are
// two-bone IK chains whose feet are planted on the ground while in stance,
// so they never skate. Draws in a 40 x 24 unit grid; the ground is y = 23.2.
Canvas {
  id: cat

  // ------------------------------------------------------------ pose blend
  property real sit: 0
  property real sleep: 0
  property real stretch: 0
  property real run: 0        // 0 walk gait, 1 gallop
  property real move: 0       // how much the gait shows, 0 standing still
  property real groom: 0      // near front paw raised to the mouth
  property real scratch: 0    // digging with the front paws (cleaning)
  property real phase: 0      // gait cycles, advanced by distance walked
  property real time: 0       // seconds, for breathing, tail and licking

  // ------------------------------------------------------------- the face
  property real headFront: 0  // 0 profile, 1 looking at you
  property real headTilt: 0
  property real blink: 0
  property real yawn: 0
  property real earTwitch: 0
  property real lookX: 0
  property real blush: 0
  property real pupil: 0.36
  property real lick: 0

  // ------------------------------------------------------------- the tail
  property real tailUp: 0
  property real tailAmp: 8    // degrees
  property real tailSpeed: 0.45

  // ------------------------------------------------------------ the coat
  property color fur: "#ec9a45"
  property color furLight: "#f8c98a"
  property color furDark: "#c46a28"
  property color stripe: "#a24d17"
  property color cream: "#fde9cc"
  property color nosePink: "#e7848c"
  property color earPink: "#f3aaa3"
  property color irisLight: "#e9f27a"
  property color iris: "#a6c83c"
  property color irisDark: "#5f8320"
  property color lineDark: "#4a2a12"

  readonly property real unit: height / 28
  readonly property real ground: 23.2
  readonly property real padX: 3.0
  readonly property real padY: 3.2

  antialiasing: true
  renderStrategy: Canvas.Cooperative
  onPaint: draw()

  // Key points per pose, in grid units. fJ/rJ are where the front elbow and
  // the rear hock rest when the leg is folded (fFold/rFold say how folded).
  readonly property var poseStand: ({
    hipX: 13.4, hipY: 12.7, shX: 25.4, shY: 12.5, headX: 30.7, headY: 8.1, tilt: 0,
    thick: 6.6, tbX: 10.8, tbY: 11.0, ta0: 205, tbend: 80, tlen: 12.5,
    hauX: 13.6, hauY: 13.8, hauRx: 4.2, hauRy: 4.6,
    fnX: 26.4, fnY: 23.2, ffX: 24.9, ffY: 23.2, rnX: 13.4, rnY: 23.2, rfX: 11.8, rfY: 23.2,
    fJX: 26.0, fJY: 22.2, rJX: 11.6, rJY: 22.3, fFold: 0, rFold: 0
  })
  readonly property var poseSit: ({
    hipX: 16.0, hipY: 18.4, shX: 22.4, shY: 12.9, headX: 25.4, headY: 6.6, tilt: 0,
    thick: 7.0, tbX: 12.2, tbY: 21.0, ta0: 155, tbend: -178, tlen: 12.5,
    hauX: 16.3, hauY: 18.5, hauRx: 5.0, hauRy: 4.8,
    fnX: 24.0, fnY: 23.2, ffX: 22.9, ffY: 23.2, rnX: 20.2, rnY: 23.2, rfX: 19.0, rfY: 23.2,
    fJX: 23.4, fJY: 18.6, rJX: 14.6, rJY: 22.4, fFold: 0, rFold: 1
  })
  readonly property var poseSleep: ({
    hipX: 16.4, hipY: 18.6, shX: 25.0, shY: 18.8, headX: 29.9, headY: 18.4, tilt: 0.16,
    thick: 8.0, tbX: 11.0, tbY: 20.2, ta0: 118, tbend: -196, tlen: 13.5,
    hauX: 15.8, hauY: 19.0, hauRx: 5.1, hauRy: 4.2,
    fnX: 29.4, fnY: 23.2, ffX: 28.2, ffY: 23.2, rnX: 19.6, rnY: 23.2, rfX: 18.4, rfY: 23.2,
    fJX: 25.4, fJY: 22.4, rJX: 14.8, rJY: 22.5, fFold: 1, rFold: 1
  })
  readonly property var poseStretch: ({
    hipX: 13.6, hipY: 11.4, shX: 25.4, shY: 17.4, headX: 31.0, headY: 14.6, tilt: -0.12,
    thick: 6.0, tbX: 10.8, tbY: 9.6, ta0: 248, tbend: 46, tlen: 12.5,
    hauX: 13.8, hauY: 12.4, hauRx: 4.2, hauRy: 4.6,
    fnX: 34.0, fnY: 23.2, ffX: 32.4, ffY: 23.2, rnX: 14.4, rnY: 23.2, rfX: 12.8, rfY: 23.2,
    fJX: 27.2, fJY: 22.3, rJX: 12.0, rJY: 22.3, fFold: 1, rFold: 0
  })

  function lerp(a, b, t) { return a + (b - a) * t }
  function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
  function smoothstep(t) { t = clamp(t, 0, 1); return t * t * (3 - 2 * t) }
  function frac(v) { return v - Math.floor(v) }

  function mixPose(a, b, t) {
    if (t <= 0) return a
    let out = {}
    for (let k in a) out[k] = a[k] + (b[k] - a[k]) * t
    return out
  }

  // Two-bone IK: the joint between a and f, bent backwards (behind the line).
  function ik(ax, ay, fx, fy, l1, l2) {
    let dx = fx - ax, dy = fy - ay
    let d = Math.sqrt(dx * dx + dy * dy)
    d = clamp(d, Math.abs(l1 - l2) + 0.01, l1 + l2 - 0.001)
    let base = Math.atan2(dy, dx)
    let c = clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
    let ang = base + Math.acos(c)
    return { x: ax + Math.cos(ang) * l1, y: ay + Math.sin(ang) * l1 }
  }

  function draw() {
    let ctx = getContext("2d")
    if (!ctx) return
    ctx.reset()
    let u = cat.unit
    if (u <= 0) return
    ctx.save()
    ctx.scale(u, u)
    ctx.translate(cat.padX, cat.padY)
    ctx.lineCap = "round"
    ctx.lineJoin = "round"

    let G = cat.ground
    let t = cat.time

    function oval(x, y, rx, ry) {
      ctx.save()
      ctx.translate(x, y)
      ctx.scale(Math.max(0.001, rx), Math.max(0.001, ry))
      ctx.beginPath()
      ctx.arc(0, 0, 1, 0, Math.PI * 2)
      ctx.restore()
    }
    function fillOval(x, y, rx, ry, style) { oval(x, y, rx, ry); ctx.fillStyle = style; ctx.fill() }
    function line(x1, y1, x2, y2, w, style) {
      ctx.beginPath(); ctx.moveTo(x1, y1); ctx.lineTo(x2, y2)
      ctx.lineWidth = w; ctx.strokeStyle = style; ctx.stroke()
    }

    // ---------------------------------------------------------- the pose
    let P = cat.mixPose(cat.poseStand, cat.poseSit, cat.smoothstep(cat.sit))
    P = cat.mixPose(P, cat.poseSleep, cat.smoothstep(cat.sleep))
    P = cat.mixPose(P, cat.poseStretch, cat.smoothstep(cat.stretch))
    let standW = (1 - cat.sit) * (1 - cat.sleep) * (1 - cat.stretch)
    let m = cat.move * standW
    let run = cat.run
    let ph = cat.phase
    let sc = cat.scratch * standW
    let g = cat.groom * cat.sit

    // Breathing: a slow swell, slower and deeper asleep.
    let breathRate = cat.lerp(0.42, 0.24, cat.sleep)
    let breath = Math.sin(t * Math.PI * 2 * breathRate)
    let thick = P.thick * (1 + breath * cat.lerp(0.025, 0.05, cat.sleep))

    // Gait body motion: two soft bobs per stride walking, a rocking spine
    // galloping.
    let bob = (-0.32 * Math.cos(ph * Math.PI * 4) * (1 - run) - 1.0 * Math.abs(Math.sin(ph * Math.PI * 2)) * run) * m
    let flex = Math.sin(ph * Math.PI * 2) * 1.5 * run * m
    let hipX = P.hipX - flex * 0.5, hipY = P.hipY + bob + 0.5 * run * m
    let shX = P.shX + flex * 0.5 + 0.6 * run * m, shY = P.shY + bob * 0.8 + 0.8 * run * m + 1.4 * sc
    let headX = P.headX + (0.3 * (1 - run) + 1.8 * run) * m + 0.6 * sc + 0.4 * g
    let headY = P.headY + bob * 0.4 + (0.5 * (1 - run) + 2.0 * run) * m + 3.2 * sc + breath * 0.12 * cat.sleep
    let tilt = P.tilt + cat.headTilt + 0.28 * sc + 0.2 * g
    let R = 4.5
    let lickOut = cat.lick * Math.max(0, Math.sin(t * Math.PI * 2 * 2.1))
    headY += lickOut * 0.35 * g

    // ---------------------------------------------------------- legs
    let duty = cat.lerp(0.62, 0.4, run)
    let stride = cat.lerp(11, 20, run)
    let liftH = cat.lerp(1.7, 2.9, run)
    function gait(offset) {
      let lp = cat.frac(ph + offset)
      let reach = duty * stride
      let dx, lift = 0
      if (lp < duty) {
        dx = reach / 2 - (lp / duty) * reach
      } else {
        let s = (lp - duty) / (1 - duty)
        dx = -reach / 2 + (1 - Math.cos(Math.PI * s)) / 2 * reach
        lift = Math.sin(Math.PI * s) * liftH
      }
      return { x: dx * m, y: -lift * m }
    }
    let fAx = shX + 0.3, fAy = shY + 1.8
    let rAx = hipX + 0.6, rAy = hipY + 2.0
    function legInfo(front, near, offWalk, offRun) {
      let g0 = gait(cat.lerp(offWalk, offRun, run))
      let fx = front ? (near ? P.fnX : P.ffX) : (near ? P.rnX : P.rfX)
      let fy = front ? (near ? P.fnY : P.ffY) : (near ? P.rnY : P.rfY)
      fx += g0.x; fy += g0.y
      // Shift the planted foot with the spine flex so feet track the body.
      fx += front ? flex * 0.5 : -flex * 0.5
      let ax = front ? fAx : rAx, ay = front ? fAy : rAy
      if (!near) ax -= 1.2
      if (front && sc > 0) {
        // Digging: paws scrape the ground towards the chest, alternating.
        let dp = t * 5.2 + (near ? 0 : 0.5)
        let dig = Math.sin(dp * Math.PI * 2)
        fx = cat.lerp(fx, fx + 1.6 - (dig + 1) * 1.6, sc)
        fy = cat.lerp(fy, fy - Math.max(0, Math.cos(dp * Math.PI * 2)) * 2.2, sc)
      }
      if (front && near && g > 0) {
        let mx = headX + R * 0.85, my = headY + R * 0.78
        fx = cat.lerp(fx, mx + 0.3, g)
        fy = cat.lerp(fy, my + 0.8 + Math.sin(t * Math.PI * 2 * 2.1) * 0.35, g)
      }
      let l1 = front ? 4.5 : 4.7, l2 = front ? 5.4 : 4.7
      let j = cat.ik(ax, ay, fx, fy, l1, l2)
      let fold = front ? P.fFold : P.rFold
      if (front && near) fold *= (1 - g)
      if (fold > 0) {
        let jx = (front ? P.fJX : P.rJX) - (near ? 0 : 1.2)
        let jy = front ? P.fJY : P.rJY
        j = { x: cat.lerp(j.x, jx, fold), y: cat.lerp(j.y, jy, fold) }
      }
      return { ax: ax, ay: ay, jx: j.x, jy: j.y, fx: fx, fy: fy, front: front, near: near }
    }
    let legRF = legInfo(false, false, 0.0, 0.0)
    let legFF = legInfo(true, false, 0.25, 0.55)
    let legRN = legInfo(false, true, 0.5, 0.12)
    let legFN = legInfo(true, true, 0.75, 0.67)

    function drawLeg(L) {
      let col = L.near ? cat.fur : cat.furDark
      let w1 = L.front ? 2.4 : 2.7
      let w2 = 1.55
      line(L.ax, L.ay, L.jx, L.jy, w1, col)
      line(L.jx, L.jy, L.fx, L.fy, w2, col)
      // Two tabby bands across the lower leg.
      let dx = L.fx - L.jx, dy = L.fy - L.jy
      let len = Math.sqrt(dx * dx + dy * dy) || 1
      let nx = -dy / len, ny = dx / len
      ctx.globalAlpha = L.near ? 0.7 : 0.45
      for (let k = 1; k <= 2; k++) {
        let px = L.jx + dx * (0.22 + k * 0.22), py = L.jy + dy * (0.22 + k * 0.22)
        line(px - nx * 0.62, py - ny * 0.62, px + nx * 0.62, py + ny * 0.62, 0.42, cat.stripe)
      }
      ctx.globalAlpha = 1
      // The paw.
      let pawCol = L.near ? cat.furLight : cat.furDark
      fillOval(L.fx + 0.45, L.fy - 0.55, 1.2, 0.72, pawCol)
    }

    // ---------------------------------------------------- ground shadow
    let midX = (hipX + shX) / 2 + 1.5
    let shW = 11 + 2 * cat.sleep + 3 * cat.stretch
    let sg = ctx.createRadialGradient(midX, G, 0, midX, G, shW)
    sg.addColorStop(0, "rgba(0,0,0,0.30)")
    sg.addColorStop(1, "rgba(0,0,0,0)")
    ctx.save()
    ctx.translate(0, G)
    ctx.scale(1, 0.12)
    ctx.translate(0, -G)
    ctx.beginPath()
    ctx.arc(midX, G, shW, 0, Math.PI * 2)
    ctx.fillStyle = sg
    ctx.fill()
    ctx.restore()

    // ---------------------------------------------------------- far legs
    drawLeg(legRF)
    drawLeg(legFF)

    // ---------------------------------------------------------- body
    let bdx = shX - hipX, bdy = shY - hipY
    let blen = Math.sqrt(bdx * bdx + bdy * bdy) || 1
    let ux = bdx / blen, uy = bdy / blen
    let nx = uy, ny = -ux
    function bp(a, b) { return { x: hipX + ux * a + nx * b, y: hipY + uy * a + ny * b } }
    function bodyPath() {
      let T = thick
      let p0 = bp(-3.6, 0.4)
      ctx.beginPath()
      ctx.moveTo(p0.x, p0.y)
      let c1 = bp(-3.7, T * 0.56), c2 = bp(-1.4, T * 0.64), e = bp(2.0, T * 0.55)
      ctx.bezierCurveTo(c1.x, c1.y, c2.x, c2.y, e.x, e.y)
      c1 = bp(blen * 0.4, T * 0.44); c2 = bp(blen * 0.72, T * 0.44); e = bp(blen + 0.6, T * 0.52)
      ctx.bezierCurveTo(c1.x, c1.y, c2.x, c2.y, e.x, e.y)
      c1 = bp(blen + 3.8, T * 0.5); c2 = bp(blen + 4.3, -T * 0.32); e = bp(blen + 1.8, -T * 0.56)
      ctx.bezierCurveTo(c1.x, c1.y, c2.x, c2.y, e.x, e.y)
      c1 = bp(blen * 0.62, -T * 0.56 - 0.5); c2 = bp(blen * 0.3, -T * 0.62 - 0.4); e = bp(0.4, -T * 0.52)
      ctx.bezierCurveTo(c1.x, c1.y, c2.x, c2.y, e.x, e.y)
      c1 = bp(-2.6, -T * 0.48); c2 = bp(-3.8, -T * 0.12)
      ctx.bezierCurveTo(c1.x, c1.y, c2.x, c2.y, p0.x, p0.y)
      ctx.closePath()
    }
    let gTop = bp(blen / 2, thick * 0.62), gBot = bp(blen / 2, -thick * 0.66)
    let bodyGrad = ctx.createLinearGradient(gTop.x, gTop.y, gBot.x, gBot.y)
    bodyGrad.addColorStop(0, cat.furDark)
    bodyGrad.addColorStop(0.3, cat.fur)
    bodyGrad.addColorStop(0.72, cat.furLight)
    bodyGrad.addColorStop(1, cat.cream)
    bodyPath()
    ctx.fillStyle = bodyGrad
    ctx.fill()

    // Neck: a fur bridge from the shoulders to the back of the skull.
    let nb1 = bp(blen - 1.4, thick * 0.5), nb2 = bp(blen + 2.6, -thick * 0.1)
    let cs = Math.cos(tilt), sn = Math.sin(tilt)
    function hp(a, b) { return { x: headX + a * cs - b * sn, y: headY + a * sn + b * cs } }
    let nh1 = hp(-R * 0.6, -R * 0.3), nh2 = hp(R * 0.15, R * 0.85)
    ctx.beginPath()
    ctx.moveTo(nb1.x, nb1.y)
    ctx.quadraticCurveTo((nb1.x + nh1.x) / 2 - 0.4, (nb1.y + nh1.y) / 2 - 0.3, nh1.x, nh1.y)
    ctx.lineTo(nh2.x, nh2.y)
    ctx.quadraticCurveTo((nb2.x + nh2.x) / 2 + 0.6, (nb2.y + nh2.y) / 2 + 0.3, nb2.x, nb2.y)
    ctx.closePath()
    let neckGrad = ctx.createLinearGradient(nh1.x, nh1.y, nh2.x, nh2.y)
    neckGrad.addColorStop(0, cat.fur)
    neckGrad.addColorStop(1, cat.cream)
    ctx.fillStyle = neckGrad
    ctx.fill()

    // Tabby stripes and the cream bib, clipped to the body.
    ctx.save()
    bodyPath()
    ctx.clip()
    ctx.globalAlpha = 0.78
    let n = 6
    for (let i = 0; i < n; i++) {
      let sx = -1.2 + i * (blen + 1.6) / (n - 0.6)
      let a = bp(sx, thick * 0.75), c = bp(sx - 0.9, thick * 0.25), b = bp(sx + 0.5, -thick * 0.12)
      ctx.beginPath()
      ctx.moveTo(a.x, a.y)
      ctx.quadraticCurveTo(c.x, c.y, b.x, b.y)
      ctx.lineWidth = 0.95
      ctx.strokeStyle = cat.stripe
      ctx.stroke()
    }
    ctx.globalAlpha = 0.4
    let s1 = bp(-1.5, thick * 0.5), s2 = bp(blen * 0.5, thick * 0.47), s3 = bp(blen + 0.5, thick * 0.52)
    ctx.beginPath()
    ctx.moveTo(s1.x, s1.y)
    ctx.quadraticCurveTo(s2.x, s2.y, s3.x, s3.y)
    ctx.lineWidth = 1.3
    ctx.strokeStyle = cat.stripe
    ctx.stroke()
    ctx.globalAlpha = 0.9
    let bib = bp(blen + 1.6, -thick * 0.22)
    fillOval(bib.x, bib.y, 2.3, 2.8, cat.cream)
    ctx.restore()
    ctx.globalAlpha = 1

    // ---------------------------------------------- near rear leg, haunch
    drawLeg(legRN)
    let hauX = P.hauX - flex * 0.5, hauY = P.hauY + bob
    let hg = ctx.createRadialGradient(hauX - 1.2, hauY - 1.8, 0.5, hauX, hauY, P.hauRy * 1.1)
    hg.addColorStop(0, cat.furLight)
    hg.addColorStop(0.55, cat.fur)
    hg.addColorStop(1, cat.furDark)
    fillOval(hauX, hauY, P.hauRx, P.hauRy, hg)
    ctx.save()
    oval(hauX, hauY, P.hauRx, P.hauRy)
    ctx.clip()
    ctx.globalAlpha = 0.65
    for (let hs = 0; hs < 3; hs++) {
      ctx.beginPath()
      let hr = P.hauRx * (0.45 + hs * 0.28)
      ctx.arc(hauX + 1.6, hauY + 0.6, hr, Math.PI * 1.05, Math.PI * 1.55)
      ctx.lineWidth = 0.75
      ctx.strokeStyle = cat.stripe
      ctx.stroke()
    }
    ctx.restore()
    ctx.globalAlpha = 1

    // ---------------------------------------------------------- tail
    let standish = (1 - cat.sit) * (1 - cat.sleep)
    let ta0 = cat.lerp(P.ta0, 262, cat.tailUp * standish)
    let tbend = cat.lerp(P.tbend, 58, cat.tailUp * standish)
    ta0 = cat.lerp(ta0, 192, run * m)
    tbend = cat.lerp(tbend, 14, run * m)
    let N = 16
    let seg = P.tlen / N
    let tx = P.tbX - flex * 0.5, ty = P.tbY + bob
    let pts = [{ x: tx, y: ty }]
    for (let k = 1; k <= N; k++) {
      let f = k / N
      let wave = cat.tailAmp * Math.sin(Math.PI * 2 * cat.tailSpeed * t - k * 0.42) * (0.2 + 0.8 * f)
      let ang = (ta0 + tbend * f + wave) * Math.PI / 180
      tx += Math.cos(ang) * seg
      ty += Math.sin(ang) * seg
      ty = Math.min(ty, G - 0.95)
      pts.push({ x: tx, y: ty })
    }
    for (let q = 0; q < N; q++) {
      let wq = cat.lerp(2.2, 1.45, q / N)
      let dark = q >= N - 2
      line(pts[q].x, pts[q].y, pts[q + 1].x, pts[q + 1].y, wq, dark ? cat.stripe : cat.fur)
    }
    ctx.globalAlpha = 0.85
    for (let r = 3; r < N - 2; r += 2) {
      let p1 = pts[r], p2 = pts[r + 1]
      let ddx = p2.x - p1.x, ddy = p2.y - p1.y
      let dl = Math.sqrt(ddx * ddx + ddy * ddy) || 1
      let wr = cat.lerp(2.2, 1.45, r / N) * 0.5
      let mx2 = (p1.x + p2.x) / 2, my2 = (p1.y + p2.y) / 2
      ctx.beginPath()
      ctx.moveTo(mx2 - ddy / dl * wr, my2 + ddx / dl * wr)
      ctx.lineTo(mx2 + ddy / dl * wr, my2 - ddx / dl * wr)
      ctx.lineWidth = 0.7
      ctx.lineCap = "butt"
      ctx.strokeStyle = cat.stripe
      ctx.stroke()
      ctx.lineCap = "round"
    }
    ctx.globalAlpha = 1

    // ---------------------------------------------------- near front leg
    drawLeg(legFN)

    // ---------------------------------------------------------- head
    let hf = cat.headFront * (1 - cat.sleep)
    ctx.save()
    ctx.translate(headX, headY)
    ctx.rotate(tilt)

    function ear(angDeg, alpha, shade, innerAlpha) {
      let tw = cat.earTwitch * 9
      let a = (angDeg + tw) * Math.PI / 180
      let aL = a - 0.36, aR = a + 0.36
      let tipR = R * 1.68
      let bLx = Math.cos(aL) * R * 0.78, bLy = Math.sin(aL) * R * 0.78
      let bRx = Math.cos(aR) * R * 0.78, bRy = Math.sin(aR) * R * 0.78
      let tipX = Math.cos(a) * tipR, tipY = Math.sin(a) * tipR
      ctx.globalAlpha = alpha
      ctx.beginPath()
      ctx.moveTo(bLx, bLy)
      ctx.quadraticCurveTo(Math.cos(a - 0.2) * R * 1.32, Math.sin(a - 0.2) * R * 1.32, tipX, tipY)
      ctx.quadraticCurveTo(Math.cos(a + 0.2) * R * 1.32, Math.sin(a + 0.2) * R * 1.32, bRx, bRy)
      ctx.closePath()
      ctx.fillStyle = shade
      ctx.fill()
      if (innerAlpha > 0.02) {
        ctx.globalAlpha = alpha * innerAlpha
        let iL = a - 0.2, iR = a + 0.2
        ctx.beginPath()
        ctx.moveTo(Math.cos(iL) * R * 0.95, Math.sin(iL) * R * 0.95)
        ctx.quadraticCurveTo(Math.cos(a - 0.1) * R * 1.3, Math.sin(a - 0.1) * R * 1.3, Math.cos(a) * R * 1.5, Math.sin(a) * R * 1.5)
        ctx.quadraticCurveTo(Math.cos(a + 0.1) * R * 1.3, Math.sin(a + 0.1) * R * 1.3, Math.cos(iR) * R * 0.95, Math.sin(iR) * R * 0.95)
        ctx.closePath()
        ctx.fillStyle = cat.earPink
        ctx.fill()
      }
      ctx.globalAlpha = 1
    }
    let sleepFlat = cat.sleep * 8
    ear(cat.lerp(-64, -56, hf) + sleepFlat, 1, cat.furDark, cat.lerp(0.25, 0.9, hf))
    ear(cat.lerp(-104, -124, hf) + sleepFlat, 1, cat.fur, cat.lerp(0.55, 0.9, hf))

    // Skull and cheek fluff.
    let hgrad = ctx.createRadialGradient(-R * 0.25, -R * 0.45, R * 0.2, 0, 0, R * 1.15)
    hgrad.addColorStop(0, cat.furLight)
    hgrad.addColorStop(0.55, cat.fur)
    hgrad.addColorStop(1, cat.furDark)
    fillOval(0, 0, R * 1.02, R * 0.93, hgrad)
    fillOval(cat.lerp(-R * 0.12, 0, hf), R * 0.33, cat.lerp(R * 0.92, R * 1.1, hf), R * 0.6, hgrad)

    // Forehead "M" and cheek stripes.
    ctx.globalAlpha = 0.8
    let fx0 = cat.lerp(R * 0.18, 0, hf)
    for (let mk = -1; mk <= 1; mk++) {
      line(fx0 + mk * R * 0.32, -R * 0.88, fx0 + mk * R * 0.22, -R * 0.42, 0.5, cat.stripe)
    }
    line(-R * 0.25, R * 0.05, -R * 0.8, -R * 0.06, 0.45, cat.stripe)
    line(-R * 0.22, R * 0.3, -R * 0.75, R * 0.3, 0.45, cat.stripe)
    if (hf > 0.05) {
      ctx.globalAlpha = 0.8 * hf
      line(R * 0.25, R * 0.05, R * 0.8, -R * 0.06, 0.45, cat.stripe)
      line(R * 0.22, R * 0.3, R * 0.75, R * 0.3, 0.45, cat.stripe)
    }
    ctx.globalAlpha = 1

    // Muzzle: cream whisker pads, then the chin.
    let muzX = cat.lerp(R * 0.8, 0, hf), muzY = cat.lerp(R * 0.32, R * 0.42, hf)
    let lobe = R * 0.24 * hf
    fillOval(muzX - lobe, muzY, cat.lerp(R * 0.44, R * 0.3, hf), R * 0.32, cat.cream)
    fillOval(muzX + lobe, muzY, cat.lerp(R * 0.44, R * 0.3, hf), R * 0.32, cat.cream)
    fillOval(muzX - cat.lerp(R * 0.1, 0, hf), muzY + R * 0.3, R * 0.26, R * 0.16, cat.cream)

    let noseX = cat.lerp(R * 1.13, 0, hf), noseY = cat.lerp(R * 0.1, R * 0.2, hf)

    // Blush when loved.
    if (cat.blush > 0.02) {
      ctx.globalAlpha = 0.5 * cat.blush
      fillOval(cat.lerp(R * 0.3, -R * 0.55, hf), R * 0.36, R * 0.22, R * 0.12, "#ff7f9c")
      if (hf > 0.05) {
        ctx.globalAlpha = 0.5 * cat.blush * hf
        fillOval(R * 0.55, R * 0.36, R * 0.22, R * 0.12, "#ff7f9c")
      }
      ctx.globalAlpha = 1
    }

    // Yawn and the licking tongue.
    let mouthX = noseX - cat.lerp(R * 0.12, 0, hf), mouthY = noseY + R * 0.28
    if (cat.yawn > 0.02) {
      fillOval(mouthX, mouthY + R * 0.22 * cat.yawn, R * 0.24, R * 0.34 * cat.yawn, "#7d2a35")
      fillOval(mouthX, mouthY + R * 0.44 * cat.yawn, R * 0.17, R * 0.12 * cat.yawn, "#ff93a6")
    }
    if (lickOut > 0.02) {
      fillOval(mouthX + cat.lerp(R * 0.08, 0, hf), mouthY + R * 0.14, R * 0.12, R * 0.18 * lickOut, "#ff8aa0")
    }

    // Nose and mouth.
    ctx.beginPath()
    let nw = cat.lerp(R * 0.12, R * 0.17, hf)
    ctx.moveTo(noseX - nw, noseY - R * 0.06)
    ctx.lineTo(noseX + nw, noseY - R * 0.06)
    ctx.lineTo(noseX, noseY + R * 0.1)
    ctx.closePath()
    ctx.fillStyle = cat.nosePink
    ctx.fill()
    if (cat.yawn < 0.3) {
      ctx.globalAlpha = 0.75
      ctx.beginPath()
      ctx.moveTo(noseX, noseY + R * 0.1)
      ctx.lineTo(noseX, noseY + R * 0.22)
      ctx.quadraticCurveTo(noseX - R * 0.1, noseY + R * 0.32, noseX - R * 0.22, noseY + R * 0.24)
      if (hf > 0.2) {
        ctx.moveTo(noseX, noseY + R * 0.22)
        ctx.quadraticCurveTo(noseX + R * 0.1, noseY + R * 0.32, noseX + R * 0.22, noseY + R * 0.24)
      }
      ctx.lineWidth = 0.22
      ctx.strokeStyle = cat.lineDark
      ctx.stroke()
      ctx.globalAlpha = 1
    }

    // Eyes. The near eye slides back across the face as the head turns to
    // you; the far one comes round from behind the bridge of the nose.
    let open = (1 - cat.clamp(cat.blink, 0, 1)) * (1 - cat.sleep) * (1 - 0.85 * cat.yawn)
    if (g > 0) open *= 1 - 0.5 * g
    function eye(cx, cy, rx, ry, alpha) {
      if (alpha <= 0.02) return
      ctx.globalAlpha = alpha
      if (open > 0.18) {
        let oy = ry * open
        ctx.save()
        oval(cx, cy, rx, oy)
        ctx.clip()
        let ig = ctx.createRadialGradient(cx, cy + oy * 0.2, 0, cx, cy, Math.max(rx, ry))
        ig.addColorStop(0, cat.irisLight)
        ig.addColorStop(0.55, cat.iris)
        ig.addColorStop(1, cat.irisDark)
        ctx.fillStyle = ig
        ctx.fillRect(cx - rx, cy - ry, rx * 2, ry * 2)
        fillOval(cx + cat.lookX * rx * 0.3, cy, rx * cat.pupil * 1.6, ry * 0.86, "#15110d")
        fillOval(cx - rx * 0.28 + cat.lookX * rx * 0.2, cy - ry * 0.34, rx * 0.24, rx * 0.24, "rgba(255,255,255,0.95)")
        fillOval(cx + rx * 0.25, cy + ry * 0.28, rx * 0.1, rx * 0.1, "rgba(255,255,255,0.7)")
        ctx.restore()
        oval(cx, cy, rx, oy)
        ctx.lineWidth = 0.3
        ctx.strokeStyle = cat.lineDark
        ctx.stroke()
      } else {
        // Closed: the contented downward curve of a sleeping or loving cat.
        ctx.beginPath()
        ctx.moveTo(cx - rx, cy - ry * 0.05)
        ctx.quadraticCurveTo(cx, cy + ry * 0.75, cx + rx, cy - ry * 0.05)
        ctx.lineWidth = 0.38
        ctx.strokeStyle = cat.lineDark
        ctx.stroke()
      }
      ctx.globalAlpha = 1
    }
    let eyeY = -R * 0.1
    eye(cat.lerp(R * 0.44, -R * 0.4, hf), eyeY, cat.lerp(R * 0.22, R * 0.29, hf), R * 0.31, 1)
    eye(cat.lerp(R * 0.98, R * 0.4, hf), eyeY, cat.lerp(R * 0.06, R * 0.29, hf), R * 0.31, cat.smoothstep(hf * 1.6))

    // Whiskers.
    ctx.globalAlpha = 0.85
    let wsx = cat.lerp(R * 0.82, -R * 0.3, hf), wsy = muzY
    let wdir = cat.lerp(1, -1, hf)
    for (let wk = 0; wk < 3; wk++) {
      let wy = (wk - 1) * R * 0.2
      line(wsx, wsy + wy * 0.4, wsx + wdir * R * 1.15, wsy + wy * 1.4 - R * 0.08, 0.16, "rgba(255,250,240,0.9)")
      if (hf > 0.1) {
        ctx.globalAlpha = 0.85 * hf
        line(R * 0.3, wsy + wy * 0.4, R * 1.45, wsy + wy * 1.4 - R * 0.08, 0.16, "rgba(255,250,240,0.9)")
        ctx.globalAlpha = 0.85
      }
    }
    ctx.globalAlpha = 1
    ctx.restore()

    // --------------------------------------------------- digging dust
    if (sc > 0.05) {
      for (let d = 0; d < 7; d++) {
        let pp = cat.frac(t * 1.3 + d / 7)
        let px = legFN.fx - pp * 13 - (d % 3) * 0.8
        let py = G - 0.8 - Math.sin(pp * Math.PI) * (3 + (d % 3) * 1.4)
        ctx.globalAlpha = sc * (1 - pp) * 0.85
        fillOval(px, py, 0.45 + (d % 2) * 0.2, 0.45 + (d % 2) * 0.2, d % 2 ? "#9a8f86" : "#c8bfb4")
      }
      ctx.globalAlpha = 1
    }

    ctx.restore()
  }
}
