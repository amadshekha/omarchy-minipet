import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons

// Mini Pet's world: a strip as wide as the bar, with the ground at groundY.
// Holds his brain (a small state machine with eased pose weights and real
// walking physics), his speech bubble, hearts and Zzz, and his job.
Item {
  id: pit

  // Where his feet touch, and how tall he stands.
  property real groundY: height
  property real catHeight: 20
  property bool bubbleBelow: true
  property bool showInlineBubble: true
  property bool active: true
  property bool interactive: true
  property color inkColor: Commons.Color.foreground
  // Freezes him in one pose (walk, run, sit, groom, stretch, sleep, love,
  // clean, meow) for looking at him in a preview.
  property string previewPose: ""
  property string previewBubble: ""

  readonly property real u: catHeight / 25.0
  readonly property real walkSpeed: 21 * u
  readonly property real runSpeed: 82 * u
  readonly property real margin: 22 * u

  // Hit box, in this item's coordinates.
  readonly property real hitX: Math.round(posX - 15 * u)
  readonly property real hitY: Math.round(Math.max(0, groundY - 24 * u))
  readonly property real hitW: Math.round(30 * u)
  readonly property real hitH: Math.round(Math.min(height, 24 * u))

  readonly property bool bubbleShown: bubbleUntil > clock && bubbleText !== ""

  readonly property bool motion: !Commons.Style.reduceMotion

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------- state
  property real posX: width * 0.72
  property real vel: 0
  property real targetX: posX
  property int dir: -1
  property real turnP: 1
  property int turnFrom: -1
  property string mode: "sit"
  property real modeT: 0
  property real modeDur: 3
  property string lastMode: ""
  property real clock: 0
  property real gaitPhase: 0
  property real sinceSleep: 0
  property bool cleaning: false
  property bool cleanJobDone: false
  property string cleanResult: ""
  property bool hovered: false
  property var cur: ({ sit: 1, sleep: 0, stretch: 0, run: 0, groom: 0, scratch: 0, headFront: 0,
                       headTilt: 0, yawn: 0, tailUp: 0, tailAmp: 8, tailSpeed: 0.45, blush: 0,
                       lookX: 0, pupil: 0.36, lick: 0 })
  property real nextBlink: 2
  property real blinkT: -1
  property real blinkLen: 0.16
  property real nextTwitch: 4
  property real twitchT: -1
  property real nextGlance: 3
  property real glanceT: -1
  property real heartT: -1
  property real bubbleUntil: -1
  property string bubbleText: ""

  function rand(a, b) { return a + Math.random() * (b - a) }
  function pick(list) { return list[Math.floor(Math.random() * list.length)] }
  function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

  function say(text, seconds) {
    pit.bubbleText = text
    pit.bubbleUntil = pit.clock + seconds
  }

  function setMode(name, duration) {
    pit.lastMode = pit.mode
    pit.mode = name
    pit.modeT = 0
    pit.modeDur = duration
  }

  function faceTowards(x) {
    var want = x < pit.posX ? -1 : 1
    if (want !== pit.dir) {
      pit.turnFrom = pit.dir
      pit.dir = want
      pit.turnP = 0
    }
  }

  function goTo(running) {
    let lo = pit.margin, hi = Math.max(lo + 1, pit.width - pit.margin)
    let span = hi - lo
    let x = pit.posX
    let minHop = running ? span * 0.35 : Math.min(span * 0.12, 160 * pit.u)
    for (let i = 0; i < 8 && Math.abs(x - pit.posX) < minHop; i++) x = pit.rand(lo, hi)
    pit.targetX = x
    pit.faceTowards(x)
    pit.setMode(running ? "run" : "walk", 999)
  }

  function chooseNext() {
    if (!pit.motion) { pit.setMode("sit", 9999); return }
    let afterMove = pit.mode === "walk" || pit.mode === "run"
    let options = afterMove
      ? [["sit", 30], ["groom", 15], ["stretch", 9], ["sleep", pit.sinceSleep > 90 ? 12 : 0], ["meow", 7], ["walk", 22], ["run", 5]]
      : [["walk", 58], ["run", 11], ["sit", 9], ["groom", 9], ["stretch", 6], ["sleep", pit.sinceSleep > 90 ? 6 : 0], ["meow", 4]]
    let total = 0
    for (let i = 0; i < options.length; i++) if (options[i][0] !== pit.mode || afterMove) total += options[i][1]
    let r = Math.random() * total
    let choice = "walk"
    for (let j = 0; j < options.length; j++) {
      if (options[j][0] === pit.mode && !afterMove) continue
      r -= options[j][1]
      if (r <= 0) { choice = options[j][0]; break }
    }
    pit.start(choice)
  }

  function start(choice) {
    switch (choice) {
    case "walk": pit.goTo(false); break
    case "run": pit.goTo(true); break
    case "sit": pit.setMode("sit", pit.rand(4, 9)); break
    case "groom": pit.setMode("groom", pit.rand(4.5, 7.5)); break
    case "stretch": pit.setMode("stretch", 3.4); break
    case "sleep": pit.setMode("sleep", pit.rand(18, 40)); break
    case "meow":
      pit.setMode("meow", 3.2)
      pit.say(strings.t("meow." + Math.floor(Math.random() * 4)), 2.6)
      break
    }
  }

  // ----------------------------------------------------------- clicks
  property int reactionKind: 0

  function pet() {
    if (pit.cleaning) return
    if (pit.mode === "sleep" && pit.cur.sleep > 0.5) {
      pit.setMode("wake", 2.8)
      pit.say(strings.t("wake"), 2.6)
      return
    }
    pit.vel = 0
    pit.reactionKind = Math.floor(Math.random() * 4)
    pit.heartT = 0
    pit.twitchT = 0
    if (pit.reactionKind === 1) {
      pit.setMode("meow", 3.2)
      pit.say(strings.t("meow." + Math.floor(Math.random() * 4)), 2.8)
    } else if (pit.reactionKind === 2) {
      pit.setMode("stretch", 3.4)
      pit.say(strings.t("love." + Math.floor(Math.random() * 5)), 2.8)
    } else {
      pit.setMode("love", 3.8)
      pit.say(strings.t("love." + Math.floor(Math.random() * 5)), 2.8)
    }
  }

  function cleanTrash() {
    if (pit.cleaning) { pit.say(strings.t("clean.busy"), 1.6); return }
    pit.cleaning = true
    pit.cleanJobDone = false
    pit.cleanResult = ""
    pit.setMode("clean", 2.8)
    pit.say(strings.t("clean.start"), 3.2)
    pit.notify(strings.t("name"), strings.t("clean.start"))
    cleaner.running = true
  }

  function notify(title, body) {
    Quickshell.execDetached(["omarchy-notification-send", "--app-name", "Mini Pet", "-g", "\u{F0A79}", title, body])
  }

  function finishClean() {
    var text = pit.cleanResult
    var n = parseInt(text, 10)
    if (text === "ERR" || isNaN(n)) {
      pit.say(strings.t("clean.failed"), 3.2)
      pit.notify(strings.t("name"), strings.t("clean.failed"))
    } else if (n === 0) {
      pit.say(strings.t("clean.empty"), 3.2)
      pit.notify(strings.t("name"), strings.t("notify.empty"))
    } else {
      let msg = strings.tn("clean.done", n).arg(Commons.I18n.formatNumber(n))
      pit.say(msg, 3.4)
      pit.notify(strings.t("notify.done"), msg)
    }
    pit.cleaning = false
    pit.heartT = 0
    pit.setMode("proud", 3.6)
  }

  Process {
    id: cleaner
    command: ["bash", decodeURIComponent(Qt.resolvedUrl("clean-trash.sh").toString().replace(/^file:\/\//, ""))]
    stdout: StdioCollector {
      onStreamFinished: pit.cleanResult = String(text || "").trim().split("\n").pop().slice(0, 16)
    }
    onExited: function(code) {
      if (code !== 0 && pit.cleanResult === "") pit.cleanResult = "ERR"
      pit.cleanJobDone = true
    }
  }

  // ------------------------------------------------------------ brain
  function approach(key, target, rate, dt) {
    var c = pit.cur[key]
    pit.cur[key] = c + (target - c) * (1 - Math.exp(-dt * rate))
  }

  function step(dt) {
    dt = Math.min(dt, 0.05)
    pit.clock += dt
    pit.modeT += dt
    pit.sinceSleep += dt
    var c = pit.cur
    var tg = { sit: 0, sleep: 0, stretch: 0, run: 0, groom: 0, scratch: 0, headFront: 0, headTilt: 0,
               yawn: 0, tailUp: 0, tailAmp: 7, tailSpeed: 0.42, blush: 0, lookX: 0, pupil: 0.36, lick: 0 }
    var desired = 0
    var m = pit.mode
    var T = pit.modeT

    if (pit.previewPose !== "") m = pit.previewPose

    switch (m) {
    case "walk":
    case "run": {
      let running = m === "run"
      tg.run = running ? 1 : 0
      tg.tailUp = running ? 0 : 0.55
      tg.tailAmp = running ? 4 : 6
      tg.tailSpeed = running ? 1.2 : 0.7
      if (pit.previewPose === "") {
        let dist = pit.targetX - pit.posX
        let ready = c.sit < 0.12 && c.sleep < 0.05 && c.stretch < 0.12 && pit.turnP >= 1
        let top = running ? pit.runSpeed : pit.walkSpeed
        let decel = running ? 140 * pit.u : 26 * pit.u
        desired = ready ? Math.sign(dist) * Math.min(top, Math.sqrt(2 * decel * Math.abs(dist))) : 0
        if (Math.abs(dist) < 0.6 * pit.u && Math.abs(pit.vel) < 4 * pit.u) {
          pit.vel = 0
          pit.chooseNext()
        }
      }
      break
    }
    case "sit":
    case "meow":
      tg.sit = 1
      tg.tailAmp = 10
      tg.tailSpeed = 0.35
      if (m === "meow") {
        tg.headFront = T < 2.6 ? 0.85 : 0
        tg.yawn = T > 0.25 && T < 0.75 ? 0.45 : 0
        tg.tailUp = 0.4
      }
      break
    case "groom": {
      tg.sit = 1
      let licking = pit.previewPose !== "" || (T > 0.7 && T < pit.modeDur - 0.6)
      tg.groom = licking ? 1 : 0
      tg.lick = licking ? 1 : 0
      tg.headTilt = licking ? 0.05 + 0.06 * Math.sin(pit.clock * 2.3) : 0
      tg.tailAmp = 5
      tg.tailSpeed = 0.3
      break
    }
    case "stretch":
      tg.stretch = (pit.previewPose !== "" || T < 2.3) ? 1 : 0
      tg.yawn = (pit.previewPose !== "" || (T > 0.8 && T < 1.9)) ? 1 : 0
      tg.tailAmp = 4
      tg.tailSpeed = 0.5
      break
    case "sleep": {
      let lying = pit.previewPose !== "" || (T > 1.2 && T < pit.modeDur - 1.4)
      tg.sit = lying ? 0 : 1
      tg.sleep = lying ? 1 : 0
      tg.tailAmp = lying ? 2 : 6
      tg.tailSpeed = 0.15
      if (lying) pit.sinceSleep = 0
      break
    }
    case "wake":
      tg.sit = 1
      tg.yawn = T > 0.3 && T < 1.5 ? 1 : 0
      tg.headFront = T > 1.6 ? 0.7 : 0
      break
    case "love":
    case "proud":
      tg.sit = 1
      tg.headFront = T < pit.modeDur - 0.5 || pit.previewPose !== "" ? 1 : 0
      tg.blush = 1
      tg.tailUp = 1
      tg.tailAmp = 12
      tg.tailSpeed = 0.55
      tg.pupil = 0.55
      tg.headTilt = pit.reactionKind === 3 ? 0.14 : -0.12
      break
    case "clean":
      tg.scratch = 1
      tg.tailAmp = 10
      tg.tailSpeed = 0.9
      break
    }

    // Hover: he notices you and glances over when he isn't busy.
    var idle = m === "sit" || m === "groom" || m === "walk"
    if (pit.hovered && idle && tg.groom < 0.5) tg.headFront = Math.max(tg.headFront, 0.75)
    // Now and then he looks up at you on his own.
    if (pit.glanceT >= 0) {
      pit.glanceT += dt
      if (pit.glanceT < 1.6 && (m === "sit" || m === "walk")) tg.headFront = Math.max(tg.headFront, 0.8)
      if (pit.glanceT > 1.6) pit.glanceT = -1
    } else if (pit.clock > pit.nextGlance) {
      pit.glanceT = 0
      pit.nextGlance = pit.clock + pit.rand(6, 14)
    }
    if (m === "sit") tg.lookX = Math.sin(pit.clock * 0.6) * 0.6

    // Ease every weight towards its target. Lying down and getting up take
    // longer than the rest.
    var rates = { sit: 3.2, sleep: 1.5, stretch: 2.6, run: 3.5, groom: 3.0, scratch: 4, headFront: 5,
                  headTilt: 4, yawn: 3.5, tailUp: 2.5, tailAmp: 2, tailSpeed: 2, blush: 3, lookX: 3,
                  pupil: 3, lick: 4 }
    var snap = pit.previewPose !== ""
    for (let k in tg) {
      if (snap) c[k] = tg[k]
      else pit.approach(k, tg[k], rates[k], dt)
    }

    // Physics: ease velocity, move, and advance the gait by the distance
    // covered so the planted feet never skate.
    if (pit.previewPose === "") {
      pit.vel += (desired - pit.vel) * (1 - Math.exp(-dt * 3.2))
      if (Math.abs(desired) < 0.01 && Math.abs(pit.vel) < 0.5 * pit.u) pit.vel = 0
      pit.posX = pit.clamp(pit.posX + pit.vel * dt, 12 * pit.u, Math.max(12 * pit.u, pit.width - 12 * pit.u))
    }
    var speed = pit.previewPose === "" ? Math.abs(pit.vel)
      : (m === "run" ? pit.runSpeed : m === "walk" ? pit.walkSpeed : 0)
    var strideUnits = 11 + 9 * c.run
    pit.gaitPhase += speed * dt / (strideUnits * pit.u)
    var moveAmt = pit.clamp(speed / (pit.walkSpeed * 0.4), 0, 1)

    // Turning round: the body narrows through side-on to face the other way.
    if (pit.turnP < 1) pit.turnP = Math.min(1, pit.turnP + dt / 0.34)

    // Blinks, ear twitches, the heart and the end of each mode.
    if (pit.blinkT >= 0) {
      pit.blinkT += dt
      if (pit.blinkT > pit.blinkLen) pit.blinkT = -1
    } else if (pit.clock > pit.nextBlink) {
      pit.blinkT = 0
      pit.blinkLen = (m === "love" || m === "proud") ? 1.1 : 0.17
      pit.nextBlink = pit.clock + (m === "love" || m === "proud" ? pit.rand(1.2, 1.8) : pit.rand(2.2, 6.5))
    }
    if (pit.twitchT >= 0) {
      pit.twitchT += dt
      if (pit.twitchT > 0.42) pit.twitchT = -1
    } else if (pit.clock > pit.nextTwitch) {
      pit.twitchT = 0
      pit.nextTwitch = pit.clock + pit.rand(3.5, 11)
    }
    if (pit.heartT >= 0) {
      pit.heartT += dt
      if (pit.previewPose === "love") {
        if (pit.heartT > 1.2) pit.heartT = 0.35
      } else if (pit.heartT > 1.6) {
        pit.heartT = -1
      }
    }

    if (pit.previewPose === "" && m !== "walk" && m !== "run" && T > pit.modeDur) {
      if (m === "clean") {
        if (pit.cleanJobDone) pit.finishClean()
      } else if (m === "wake") {
        pit.start("stretch")
      } else if (m === "sleep") {
        pit.setMode("wake", 2.2)
      } else {
        pit.chooseNext()
      }
    }

    // ---------------------------------------------------- hand to the cat
    var blink = 0
    if (pit.blinkT >= 0) blink = Math.sin(Math.PI * pit.clamp(pit.blinkT / pit.blinkLen, 0, 1))
    var twitch = pit.twitchT >= 0 ? Math.sin(pit.twitchT / 0.42 * Math.PI * 2) * Math.max(0, 1 - pit.twitchT / 0.42) : 0
    var turnBump = Math.sin(Math.PI * pit.turnP)
    cat.sit = c.sit
    cat.sleep = c.sleep
    cat.stretch = c.stretch
    cat.run = c.run
    cat.move = moveAmt
    cat.groom = c.groom
    cat.scratch = c.scratch
    cat.headFront = Math.max(c.headFront, turnBump * 0.9)
    cat.headTilt = c.headTilt
    cat.blink = blink
    cat.yawn = c.yawn
    cat.earTwitch = twitch
    cat.tailUp = c.tailUp
    cat.tailAmp = c.tailAmp
    cat.tailSpeed = c.tailSpeed
    cat.blush = c.blush
    cat.lookX = c.lookX
    cat.pupil = c.pupil
    cat.lick = c.lick
    cat.phase = pit.gaitPhase
    cat.time = pit.clock
    var cosT = Math.cos(Math.PI * pit.turnP)
    var side = pit.turnP < 0.5 ? pit.turnFrom : pit.dir
    pit.faceScale = pit.turnP >= 1 ? pit.dir : side * Math.max(0.28, Math.abs(cosT))
    cat.requestPaint()
  }

  property real faceScale: dir

  FrameAnimation {
    running: pit.visible && pit.active && pit.width > 0
    onTriggered: pit.step(frameTime)
  }

  Component.onCompleted: {
    if (pit.previewPose !== "") {
      pit.posX = pit.width * 0.5
      pit.dir = 1
      pit.faceScale = 1
      if (pit.previewPose === "love") pit.heartT = 0.45
      if (pit.previewBubble !== "") pit.say(pit.previewBubble, 999)
      pit.step(0.016)
    } else {
      pit.posX = pit.width > 0 ? pit.rand(pit.width * 0.3, pit.width * 0.8) : 0
      pit.nextBlink = pit.rand(1, 3)
      pit.step(0.016)
    }
  }
  onPreviewPoseChanged: {
    if (pit.previewPose !== "") {
      pit.posX = pit.width * 0.5
      pit.dir = 1
      pit.faceScale = 1
      pit.modeT = 1.2
      pit.heartT = pit.previewPose === "love" ? 0.45 : -1
      pit.step(0.016)
    }
  }
  onPreviewBubbleChanged: {
    if (pit.previewBubble !== "") pit.say(pit.previewBubble, 999)
  }
  onWidthChanged: {
    if (pit.previewPose !== "") pit.posX = pit.width * 0.5
    else if (pit.posX < pit.margin && pit.width > pit.margin * 3) pit.posX = pit.rand(pit.width * 0.25, pit.width * 0.75)
    else if (pit.posX > pit.width - pit.margin) pit.posX = Math.max(pit.margin, pit.width - pit.margin)
  }

  // ------------------------------------------------------------- him
  Cat {
    id: cat
    height: Math.ceil(28 * pit.u)
    width: Math.ceil(48 * pit.u)
    x: pit.posX - 23 * pit.u
    y: pit.groundY - 26.4 * pit.u
    transform: Scale { origin.x: 23 * pit.u; xScale: pit.faceScale }
  }

  // Where his head is, roughly, for the heart and the Zzz.
  readonly property real headWorldX: pit.posX + pit.faceScale * ((25.4 - 20) * (1 - cat.sleep) + (29.9 - 20) * cat.sleep) * pit.u
  readonly property real headWorldY: pit.groundY - 23.2 * pit.u + (6.6 * (1 - cat.sleep) + 18.4 * cat.sleep) * pit.u

  // ------------------------------------------------------------- heart
  Canvas {
    id: heart
    readonly property real p: pit.heartT < 0 ? 1 : pit.heartT / 1.6
    width: Math.round(9 * pit.u)
    height: width
    x: pit.headWorldX + pit.faceScale * (6 + p * 4) * pit.u - width / 2
    y: Math.max(1, pit.headWorldY - 1.5 * pit.u - p * 4 * pit.u)
    visible: pit.heartT >= 0
    opacity: p < 0.15 ? p / 0.15 : 1 - Math.max(0, (p - 0.55) / 0.45)
    scale: 0.96 + Math.min(1, p / 0.2) * 0.04 + Math.sin(Math.min(1, p / 0.3) * Math.PI) * 0.18
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width, h = height
      ctx.beginPath()
      ctx.moveTo(w / 2, h * 0.9)
      ctx.bezierCurveTo(w * 0.05, h * 0.55, w * 0.05, h * 0.12, w * 0.3, h * 0.12)
      ctx.bezierCurveTo(w * 0.42, h * 0.12, w / 2, h * 0.22, w / 2, h * 0.3)
      ctx.bezierCurveTo(w / 2, h * 0.22, w * 0.58, h * 0.12, w * 0.7, h * 0.12)
      ctx.bezierCurveTo(w * 0.95, h * 0.12, w * 0.95, h * 0.55, w / 2, h * 0.9)
      var g = ctx.createLinearGradient(0, 0, 0, h)
      g.addColorStop(0, "#ff8fb1")
      g.addColorStop(1, "#ff3d77")
      ctx.fillStyle = g
      ctx.fill()
      ctx.beginPath()
      ctx.arc(w * 0.32, h * 0.3, w * 0.07, 0, Math.PI * 2)
      ctx.fillStyle = "rgba(255,255,255,0.8)"
      ctx.fill()
    }
    onWidthChanged: requestPaint()
  }

  // -------------------------------------------------------------- Zzz
  Repeater {
    model: 3
    Text {
      required property int index
      readonly property real p: (pit.clock * 0.32 + index / 3) % 1
      textFormat: Text.PlainText
      text: "z"
      visible: cat.sleep > 0.6
      color: pit.inkColor
      font.family: Commons.Style.font.family
      font.bold: true
      font.pixelSize: Math.round((6 + p * 5) * pit.u)
      x: pit.headWorldX + pit.faceScale * (3 + p * 9) * pit.u - width / 2
      y: Math.max(1, pit.headWorldY - (4 + p * 10) * pit.u - height / 2)
      opacity: (cat.sleep - 0.6) / 0.4 * (p < 0.2 ? p / 0.2 : 1 - (p - 0.2) / 0.8)
    }
  }

  // ------------------------------------------------------- the bubble
  Item {
    id: bubble
    readonly property bool shown: pit.showInlineBubble && pit.bubbleShown
    readonly property real pad: Commons.Style.space(8)
    width: label.implicitWidth + pad * 2
    height: label.implicitHeight + Commons.Style.space(6) * 2
    x: pit.clamp(pit.posX - width / 2, 4, Math.max(4, pit.width - width - 4))
    y: pit.bubbleBelow ? pit.groundY + Commons.Style.space(9) : pit.groundY - 24 * pit.u - height - Commons.Style.space(9)
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.96
    transformOrigin: pit.bubbleBelow ? Item.Top : Item.Bottom
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: bubble.shown ? Commons.Style.duration(180) : Commons.Style.duration(120); easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Commons.Style.easeOut } }

    // The little point towards him.
    Rectangle {
      width: Commons.Style.space(9)
      height: width
      rotation: 45
      color: box.color
      border.color: box.border.color
      border.width: box.border.width
      x: pit.clamp(pit.posX - bubble.x - width / 2, box.radius, bubble.width - box.radius - width)
      y: pit.bubbleBelow ? -height / 2 + 1 : bubble.height - height / 2 - 1
    }
    Rectangle {
      id: box
      anchors.fill: parent
      radius: Math.min(height / 2, Commons.Style.space(10))
      color: Commons.Color.popups.background
      border.color: Commons.Color.popups.border
      border.width: 1
    }
    // Covers the point's inner border so the bubble reads as one shape.
    Rectangle {
      width: Commons.Style.space(9)
      height: Commons.Style.space(5)
      color: box.color
      x: pit.clamp(pit.posX - bubble.x - width / 2, box.radius, bubble.width - box.radius - width)
      y: pit.bubbleBelow ? 1 : bubble.height - height - 1
    }
    Text {
      id: label
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: pit.bubbleText
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.body
    }
  }

  // ------------------------------------------------------------ input
  MouseArea {
    x: pit.hitX
    y: pit.hitY
    width: pit.hitW
    height: pit.hitH
    enabled: pit.interactive
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onContainsMouseChanged: pit.hovered = containsMouse
    onClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) pit.cleanTrash()
      else pit.pet()
    }
  }
}
