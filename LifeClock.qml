// Life Clock: Game of Life desktop background.
// Port of an Arduino (Matrix Portal S3) LED-matrix sketch — every 10 seconds the current
// time (HH:MM:SS) is stamped into the grid as live cells, highlighted for a
// moment, and then left to evolve with the rest of the colony.
import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.Commons

Item {
  id: root

  property var shell: null

  // ---------- tweakables ----------
  property int cellSize: 18            // logical px per cell (incl. gap)
  property int cellGap: 3              // px between cells
  property int tickMs: 1000            // one generation per second, like the sketch
  property int stampEverySec: 10       // inject time at :00, :10, :20 ...
  property int highlightMs: 1000       // how long the digits stay highlighted
  property real seedDensity: 0.20      // 20% alive at start, like random(100) < 20
  property real reseedBelow: 0.02      // reseed if population drops below 2%
  property int fadeGenerations: 4      // dead cells leave a fading trail
  property real backgroundOpacity: 0.92

  // ---------- colors (follow the Omarchy theme) ----------
  readonly property color bgColor: Color.background
  readonly property color aliveColor: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.22)
  readonly property color timeColor: Color.accent

  // ---------- 5x3 digit font from the sketch ----------
  readonly property var glyphs: ({
    "0": ["111","101","101","101","111"],
    "1": ["010","110","010","010","111"],
    "2": ["111","001","111","100","111"],
    "3": ["111","001","111","001","111"],
    "4": ["101","101","111","001","001"],
    "5": ["111","100","111","001","111"],
    "6": ["111","100","111","101","111"],
    "7": ["111","001","001","001","001"],
    "8": ["111","101","111","101","111"],
    "9": ["111","101","111","001","111"],
    ":": ["000","010","000","010","000"]
  })

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData
      screen: modelData

      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      // Clicks fall through to the regular background below.
      mask: Region {}

      WlrLayershell.namespace: "vgasparovic-lifeclock"
      // Bottom sits above Omarchy's wallpaper layer and below all windows.
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      property int cols: Math.max(1, Math.floor(width / root.cellSize))
      property int rows: Math.max(1, Math.floor(height / root.cellSize))
      property var grid: null      // Uint8Array, 1 = alive
      property var fade: null      // Uint8Array, generations since death
      property var timeMask: null      // Uint8Array, 1 = belongs to the time stamp
      property bool showingTime: false
      property int lastSecond: -1

      onColsChanged: seed()
      onRowsChanged: seed()
      Component.onCompleted: seed()

      function seed() {
        var n = cols * rows
        grid = new Uint8Array(n)
        fade = new Uint8Array(n).fill(255)
        timeMask = new Uint8Array(n)
        sprinkle(root.seedDensity)
        canvas.requestPaint()
      }

      function sprinkle(density) {
        for (var i = 0; i < grid.length; i++)
          if (Math.random() < density) grid[i] = 1
      }

      function step() {
        var c = cols, r = rows
        var next = new Uint8Array(c * r)
        var alive = 0
        for (var y = 0; y < r; y++) {
          var up = ((y - 1 + r) % r) * c, mid = y * c, dn = ((y + 1) % r) * c
          for (var x = 0; x < c; x++) {
            var l = (x - 1 + c) % c, rr = (x + 1) % c
            var n = grid[up + l] + grid[up + x] + grid[up + rr]
                  + grid[mid + l]                + grid[mid + rr]
                  + grid[dn + l] + grid[dn + x] + grid[dn + rr]
            var i = mid + x
            var live = grid[i] ? (n === 2 || n === 3) : (n === 3)
            if (live) { next[i] = 1; fade[i] = 0; alive++ }
            else if (fade[i] < 255) fade[i]++
          }
        }
        grid = next
        if (alive < grid.length * root.reseedBelow) sprinkle(root.seedDensity / 2)
      }

      function stampTime() {
        timeMask.fill(0)
        var text = Qt.formatTime(new Date(), "HH:mm:ss")
        // Scale the 3x5 font to ~60% of the grid width (sketch: 6x10 on 64px).
        var unitsWide = text.length * 3 + (text.length - 1)
        var s = Math.max(1, Math.min(Math.floor(cols * 0.6 / unitsWide), Math.floor(rows * 0.4 / 5)))
        var total = unitsWide * s
        var top = Math.floor((rows - 5 * s) / 2)
        var left = Math.floor((cols - total) / 2)
        for (var k = 0; k < text.length; k++) {
          var g = root.glyphs[text[k]]
          if (g) {
            for (var gy = 0; gy < 5 * s; gy++) {
              for (var gx = 0; gx < 3 * s; gx++) {
                if (g[Math.floor(gy / s)][Math.floor(gx / s)] !== "1") continue
                var yy = top + gy, xx = left + gx
                if (xx < 0 || xx >= cols || yy < 0 || yy >= rows) continue
                var i = yy * cols + xx
                grid[i] = 1; fade[i] = 0; timeMask[i] = 1
              }
            }
          }
          left += 4 * s
        }
        showingTime = true
        highlightTimer.restart()
        canvas.requestPaint()
      }

      Timer {
        // Polls the clock; evolution is paused while the time is highlighted.
        interval: 100
        running: true
        repeat: true
        property real lastGen: Date.now()
        onTriggered: {
          var now = new Date()
          var sec = now.getSeconds()
          if (sec !== panel.lastSecond) {
            panel.lastSecond = sec
            if (sec % root.stampEverySec === 0 && !panel.showingTime) panel.stampTime()
          }
          if (!panel.showingTime && Date.now() - lastGen >= root.tickMs) {
            lastGen = Date.now()
            panel.step()
            canvas.requestPaint()
          }
        }
      }

      Timer {
        id: highlightTimer
        interval: root.highlightMs
        onTriggered: {
          panel.showingTime = false
          panel.timeMask.fill(0)   // digits keep living, just lose their color
          canvas.requestPaint()
        }
      }

      Canvas {
        id: canvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative

        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          ctx.globalAlpha = root.backgroundOpacity
          ctx.fillStyle = root.bgColor
          ctx.fillRect(0, 0, width, height)
          if (!panel.grid) return

          var cs = root.cellSize, sz = cs - root.cellGap
          var ox = Math.floor((width - panel.cols * cs) / 2) + root.cellGap / 2
          var oy = Math.floor((height - panel.rows * cs) / 2) + root.cellGap / 2
          var c = panel.cols, g = panel.grid, f = panel.fade, m = panel.timeMask
          var fadeN = root.fadeGenerations

          // Fading trails of recently dead cells.
          ctx.fillStyle = root.aliveColor
          for (var a = 1; a <= fadeN; a++) {
            ctx.globalAlpha = 0.5 * (1 - a / (fadeN + 1))
            for (var i = 0; i < g.length; i++)
              if (!g[i] && f[i] === a) ctx.fillRect(ox + (i % c) * cs, oy + Math.floor(i / c) * cs, sz, sz)
          }

          // Living cells.
          ctx.globalAlpha = 1
          for (var j = 0; j < g.length; j++)
            if (g[j] && !m[j]) ctx.fillRect(ox + (j % c) * cs, oy + Math.floor(j / c) * cs, sz, sz)

          // Highlighted time digits.
          if (panel.showingTime) {
            ctx.fillStyle = root.timeColor
            for (var k = 0; k < g.length; k++)
              if (m[k]) ctx.fillRect(ox + (k % c) * cs, oy + Math.floor(k / c) * cs, sz, sz)
          }
        }
      }
    }
  }
}
