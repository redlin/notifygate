// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/notify_gate"
import topbar from "../vendor/topbar"
import Sortable from "sortablejs"
import hljs from "highlight.js"
import DateTime from "./datetime_hook"

// Chart.js Hooks
const Hooks = {}

// DateTime Hook for client-side timezone conversion
Hooks.DateTime = DateTime

// Syntax Highlighting Hook for code blocks
Hooks.SyntaxHighlight = {
  mounted() {
    this.highlightAll()
  },
  updated() {
    this.highlightAll()
  },
  highlightAll() {
    this.el.querySelectorAll('pre code').forEach((block) => {
      hljs.highlightElement(block)
    })
  }
}

// Highlight Hook for individual code elements
Hooks.Highlight = {
  mounted() {
    hljs.highlightElement(this.el)
  },
  updated() {
    hljs.highlightElement(this.el)
  }
}

// Server Curves Hook for connecting servers to route stage
Hooks.ServerCurves = {
  mounted() {
    // Wait for DOM to be ready
    setTimeout(() => {
      this.setupCanvas()
      this.startAnimation()
    }, 100)

    // Redraw on window resize
    this.resizeHandler = () => {
      this.setupCanvas()
    }
    window.addEventListener('resize', this.resizeHandler)
  },

  setupCanvas() {
    const routeBox = document.getElementById('stage-route')
    const serverItems = document.querySelectorAll('.server-item')
    const container = this.el
    const flowContainer = container.closest('.flow-diagram-container')

    if (!routeBox || serverItems.length === 0 || !flowContainer) return

    // Clear existing canvas
    const existingCanvas = container.querySelector('canvas')
    if (existingCanvas) existingCanvas.remove()

    // Create canvas that overlays the flow container
    const canvas = document.createElement('canvas')
    const flowRect = flowContainer.getBoundingClientRect()

    canvas.width = flowRect.width
    canvas.height = flowRect.height
    canvas.style.position = 'absolute'
    canvas.style.top = '0'
    canvas.style.left = '0'
    canvas.style.width = '100%'
    canvas.style.height = '100%'
    canvas.style.pointerEvents = 'none'
    container.appendChild(canvas)

    this.canvas = canvas
    this.ctx = canvas.getContext('2d')

    // Store layout info
    this.containerRect = flowRect
    this.routeRect = routeBox.getBoundingClientRect()
    this.servers = Array.from(serverItems).map(server => ({
      rect: server.getBoundingClientRect()
    }))

    // Initialize packet positions for each server
    if (!this.packets) {
      this.packets = this.servers.map((_, index) => ({
        progress: index * 0.25,
        index: index
      }))
    }
  },

  drawFrame() {
    if (!this.canvas || !this.ctx) return

    const ctx = this.ctx
    const containerRect = this.containerRect
    const routeRect = this.routeRect

    // Clear canvas
    ctx.clearRect(0, 0, this.canvas.width, this.canvas.height)

    // End point (left edge of route box)
    const endX = routeRect.left - containerRect.left
    const endY = (routeRect.top + routeRect.height / 2) - containerRect.top

    // Draw connections from each server to route stage
    this.servers.forEach((server) => {
      const serverRect = server.rect
      // Start from right edge of server item
      const startX = (serverRect.right) - containerRect.left
      const startY = (serverRect.top + serverRect.height / 2) - containerRect.top

      // Control points for smooth S-curves
      const distance = endX - startX
      const cp1X = startX + Math.abs(distance) * 0.4
      const cp1Y = startY
      const cp2X = endX - Math.abs(distance) * 0.4
      const cp2Y = endY

      // Draw the curved path
      ctx.beginPath()
      ctx.moveTo(startX, startY)
      ctx.bezierCurveTo(cp1X, cp1Y, cp2X, cp2Y, endX, endY)

      // Gradient stroke
      const gradient = ctx.createLinearGradient(startX, startY, endX, endY)
      gradient.addColorStop(0, 'rgba(98, 114, 255, 0.6)')
      gradient.addColorStop(1, 'rgba(0, 196, 154, 0.9)')

      ctx.strokeStyle = gradient
      ctx.lineWidth = 2.5
      ctx.lineCap = 'round'
      ctx.stroke()

      // Draw arrowhead at the end of the curve
      const arrowSize = 8
      // Calculate angle from the curve direction at the end
      const angle = Math.atan2(endY - cp2Y, endX - cp2X)

      ctx.fillStyle = 'rgba(0, 196, 154, 0.9)'
      ctx.beginPath()
      ctx.moveTo(endX, endY)
      ctx.lineTo(
        endX - arrowSize * Math.cos(angle - Math.PI / 6),
        endY - arrowSize * Math.sin(angle - Math.PI / 6)
      )
      ctx.lineTo(
        endX - arrowSize * Math.cos(angle + Math.PI / 6),
        endY - arrowSize * Math.sin(angle + Math.PI / 6)
      )
      ctx.closePath()
      ctx.fill()
    })

    // Draw animated packets
    this.packets.forEach((packet) => {
      const server = this.servers[packet.index]
      const serverRect = server.rect
      const startX = (serverRect.right) - containerRect.left
      const startY = (serverRect.top + serverRect.height / 2) - containerRect.top

      const distance = endX - startX
      const cp1X = startX + Math.abs(distance) * 0.4
      const cp1Y = startY
      const cp2X = endX - Math.abs(distance) * 0.4
      const cp2Y = endY

      // Bezier curve position calculation
      const t = packet.progress
      const x = Math.pow(1 - t, 3) * startX +
                3 * Math.pow(1 - t, 2) * t * cp1X +
                3 * (1 - t) * Math.pow(t, 2) * cp2X +
                Math.pow(t, 3) * endX
      const y = Math.pow(1 - t, 3) * startY +
                3 * Math.pow(1 - t, 2) * t * cp1Y +
                3 * (1 - t) * Math.pow(t, 2) * cp2Y +
                Math.pow(t, 3) * endY

      // Draw packet with glow
      ctx.save()
      ctx.shadowColor = 'rgba(0, 196, 154, 0.8)'
      ctx.shadowBlur = 10
      ctx.beginPath()
      ctx.arc(x, y, 4, 0, Math.PI * 2)
      ctx.fillStyle = '#00C49A'
      ctx.fill()
      ctx.restore()

      // Update progress
      packet.progress += 0.006
      if (packet.progress > 1) packet.progress = 0
    })
  },

  startAnimation() {
    const animate = () => {
      this.drawFrame()
      this.animationFrame = requestAnimationFrame(animate)
    }
    this.animationFrame = requestAnimationFrame(animate)
  },

  destroyed() {
    if (this.resizeHandler) {
      window.removeEventListener('resize', this.resizeHandler)
    }
    if (this.animationFrame) {
      cancelAnimationFrame(this.animationFrame)
    }
  }
}

// Flow Diagram Hook for animated curved connections
Hooks.FlowDiagram = {
  mounted() {
    // Wait for DOM to be ready
    setTimeout(() => {
      this.setupCanvas()
      this.startAnimation()
    }, 100)

    // Redraw on window resize
    this.resizeHandler = () => {
      this.setupCanvas()
    }
    window.addEventListener('resize', this.resizeHandler)
  },

  setupCanvas() {
    const routeBox = document.getElementById('stage-route')
    const destinations = document.querySelectorAll('.dest-item')
    const container = this.el
    const flowContainer = container.closest('.flow-diagram-container')

    if (!routeBox || destinations.length === 0 || !flowContainer) return

    // Clear existing canvas
    const existingCanvas = container.querySelector('canvas')
    if (existingCanvas) existingCanvas.remove()

    // Create canvas that overlays the flow container
    const canvas = document.createElement('canvas')
    const flowRect = flowContainer.getBoundingClientRect()

    // Calculate canvas width needed to reach the leftmost destination
    const firstDestRect = destinations[0].getBoundingClientRect()
    const canvasWidthNeeded = (firstDestRect.left - flowRect.left) + 20 // 20px extra for arrowheads
    const canvasWidthPercent = canvasWidthNeeded / flowRect.width

    canvas.width = canvasWidthNeeded
    canvas.height = flowRect.height
    canvas.style.position = 'absolute'
    canvas.style.top = '0'
    canvas.style.left = '0'
    canvas.style.width = (canvasWidthPercent * 100) + '%'
    canvas.style.height = '100%'
    canvas.style.pointerEvents = 'none'
    container.appendChild(canvas)

    this.canvas = canvas
    this.ctx = canvas.getContext('2d')

    // Store layout info - canvas now covers entire flow container
    this.containerRect = flowRect
    this.routeRect = routeBox.getBoundingClientRect()
    this.destinations = Array.from(destinations).map(dest => ({
      rect: dest.getBoundingClientRect()
    }))

    // Initialize packet positions
    if (!this.packets) {
      this.packets = this.destinations.map((_, index) => ({
        progress: index * 0.3,
        index: index
      }))
    }
  },

  drawFrame() {
    if (!this.canvas || !this.ctx) return

    const ctx = this.ctx
    const containerRect = this.containerRect
    const routeRect = this.routeRect

    // Clear canvas
    ctx.clearRect(0, 0, this.canvas.width, this.canvas.height)

    // Starting point (right edge of route box)
    const startX = routeRect.right - containerRect.left
    const startY = (routeRect.top + routeRect.height / 2) - containerRect.top

    // Draw connections to each destination
    this.destinations.forEach((dest) => {
      const destRect = dest.rect
      // Target just the left edge of the destination card for shorter curves
      const iconOffset = 0
      const endX = (destRect.left + iconOffset) - containerRect.left
      const endY = (destRect.top + destRect.height / 2) - containerRect.top

      // Control points for smooth S-curves
      const distance = endX - startX
      const cp1X = startX + distance * 0.6
      const cp1Y = startY
      const cp2X = startX + distance * 0.4
      const cp2Y = endY

      // Draw the curved path
      ctx.beginPath()
      ctx.moveTo(startX, startY)
      ctx.bezierCurveTo(cp1X, cp1Y, cp2X, cp2Y, endX, endY)

      // Gradient stroke
      const gradient = ctx.createLinearGradient(startX, startY, endX, endY)
      gradient.addColorStop(0, 'rgba(98, 114, 255, 0.6)')
      gradient.addColorStop(1, 'rgba(0, 196, 154, 0.9)')

      ctx.strokeStyle = gradient
      ctx.lineWidth = 2.5
      ctx.lineCap = 'round'
      ctx.stroke()

      // Draw arrowhead at the end of the curve
      const arrowSize = 8
      // Calculate angle from the curve direction at the end
      const angle = Math.atan2(endY - cp2Y, endX - cp2X)

      ctx.fillStyle = 'rgba(0, 196, 154, 0.9)'
      ctx.beginPath()
      ctx.moveTo(endX, endY)
      ctx.lineTo(
        endX - arrowSize * Math.cos(angle - Math.PI / 6),
        endY - arrowSize * Math.sin(angle - Math.PI / 6)
      )
      ctx.lineTo(
        endX - arrowSize * Math.cos(angle + Math.PI / 6),
        endY - arrowSize * Math.sin(angle + Math.PI / 6)
      )
      ctx.closePath()
      ctx.fill()
    })

    // Draw animated packets
    this.packets.forEach((packet) => {
      const dest = this.destinations[packet.index]
      const destRect = dest.rect
      // Match the curve endpoint: target left edge of destination card
      const iconOffset = 0
      const endX = (destRect.left + iconOffset) - containerRect.left
      const endY = (destRect.top + destRect.height / 2) - containerRect.top

      const distance = endX - startX
      const cp1X = startX + distance * 0.6
      const cp1Y = startY
      const cp2X = startX + distance * 0.4
      const cp2Y = endY

      // Bezier curve position calculation
      const t = packet.progress
      const x = Math.pow(1 - t, 3) * startX +
                3 * Math.pow(1 - t, 2) * t * cp1X +
                3 * (1 - t) * Math.pow(t, 2) * cp2X +
                Math.pow(t, 3) * endX
      const y = Math.pow(1 - t, 3) * startY +
                3 * Math.pow(1 - t, 2) * t * cp1Y +
                3 * (1 - t) * Math.pow(t, 2) * cp2Y +
                Math.pow(t, 3) * endY

      // Draw packet with glow
      ctx.save()
      ctx.shadowColor = 'rgba(0, 196, 154, 0.8)'
      ctx.shadowBlur = 10
      ctx.beginPath()
      ctx.arc(x, y, 4, 0, Math.PI * 2)
      ctx.fillStyle = '#00C49A'
      ctx.fill()
      ctx.restore()

      // Update progress
      packet.progress += 0.006
      if (packet.progress > 1) packet.progress = 0
    })
  },

  startAnimation() {
    const animate = () => {
      this.drawFrame()
      this.animationFrame = requestAnimationFrame(animate)
    }
    this.animationFrame = requestAnimationFrame(animate)
  },

  destroyed() {
    if (this.resizeHandler) {
      window.removeEventListener('resize', this.resizeHandler)
    }
    if (this.animationFrame) {
      cancelAnimationFrame(this.animationFrame)
    }
  }
}

// Helper function to get current text color based on theme
function getTextColor() {
  // Get the theme from data-theme attribute
  const theme = document.documentElement.getAttribute('data-theme')

  // If no theme set, check system preference
  if (!theme || theme === 'system') {
    const isDark = window.matchMedia('(prefers-color-scheme: dark)').matches
    return isDark ? '#e5e7eb' : '#1f2937'
  }

  // Return appropriate color based on theme
  return theme === 'dark' ? '#e5e7eb' : '#1f2937'
}

// Timezone Detection Hook
Hooks.TimezoneDetector = {
  mounted() {
    const timezone = Intl.DateTimeFormat().resolvedOptions().timeZone
    this.pushEvent("set_timezone", { timezone: timezone })
  }
}

// Sortable Hook for drag-and-drop reordering
Hooks.Sortable = {
  mounted() {
    const group = this.el.dataset.group

    this.sortable = Sortable.create(this.el, {
      group: group || "shared",
      animation: 150,
      handle: ".drag-handle",
      dragClass: "sortable-drag",
      ghostClass: "sortable-ghost",
      chosenClass: "sortable-chosen",
      forceFallback: true,
      onEnd: (evt) => {
        // Get all rule IDs in their new order
        const ids = Array.from(this.el.children).map(el => el.dataset.id)

        // Push the new order to the LiveView
        this.pushEvent("reorder", {
          ids: ids,
          old_index: evt.oldIndex,
          new_index: evt.newIndex
        })
      }
    })
  },

  destroyed() {
    if (this.sortable) {
      this.sortable.destroy()
    }
  }
}

Hooks.LevelChart = {
  mounted() {
    this.createChart()

    // Listen for theme changes
    this.themeObserver = new MutationObserver(() => {
      if (this.chart) {
        this.updateChartColors()
      }
    })

    // Observe theme changes on html element
    this.themeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['class', 'data-theme']
    })
  },

  createChart() {
    const levelCounts = JSON.parse(this.el.dataset.levelCounts)
    const labels = Object.keys(levelCounts)
    const data = Object.values(levelCounts)

    // Color mapping for each level
    const colorMap = {
      'debug': '#6B7280',    // Gray
      'info': '#3B82F6',     // Blue
      'notice': '#06B6D4',   // Cyan
      'warn': '#F59E0B',     // Amber
      'error': '#EF4444',    // Red
      'critical': '#DC2626', // Dark Red
      'alert': '#B91C1C',    // Darker Red
      'emergency': '#7F1D1D' // Darkest Red
    }

    const colors = labels.map(label => colorMap[label.toLowerCase()] || '#6B7280')

    const ctx = this.el.getContext('2d')
    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: labels.map(l => l.charAt(0).toUpperCase() + l.slice(1)),
        datasets: [{
          data: data,
          backgroundColor: colors,
          borderWidth: 2,
          borderColor: '#1e293b'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom',
            labels: {
              color: getTextColor(),
              padding: 10,
              font: {
                size: 11
              },
              usePointStyle: true,
              pointStyle: 'circle'
            }
          }
        }
      }
    })
  },

  updateChartColors() {
    if (this.chart) {
      this.chart.options.plugins.legend.labels.color = getTextColor()
      this.chart.update('none') // Update without animation
    }
  },
  updated() {
    const levelCounts = JSON.parse(this.el.dataset.levelCounts)
    const labels = Object.keys(levelCounts)
    const data = Object.values(levelCounts)

    // Destroy and recreate chart for complete refresh
    if (this.chart) {
      this.chart.destroy()
    }

    // Color mapping for each level
    const colorMap = {
      'debug': '#6B7280',    // Gray
      'info': '#3B82F6',     // Blue
      'notice': '#06B6D4',   // Cyan
      'warn': '#F59E0B',     // Amber
      'error': '#EF4444',    // Red
      'critical': '#DC2626', // Dark Red
      'alert': '#B91C1C',    // Darker Red
      'emergency': '#7F1D1D' // Darkest Red
    }

    const colors = labels.map(label => colorMap[label.toLowerCase()] || '#6B7280')

    const ctx = this.el.getContext('2d')
    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: labels.map(l => l.charAt(0).toUpperCase() + l.slice(1)),
        datasets: [{
          data: data,
          backgroundColor: colors,
          borderWidth: 2,
          borderColor: '#1e293b'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom',
            labels: {
              color: getTextColor(),
              padding: 10,
              font: {
                size: 11
              },
              usePointStyle: true,
              pointStyle: 'circle'
            }
          }
        }
      }
    })
  },
  destroyed() {
    if (this.themeObserver) {
      this.themeObserver.disconnect()
    }
    if (this.chart) {
      this.chart.destroy()
    }
  }
}

Hooks.StatusChart = {
  mounted() {
    this.createChart()

    // Listen for theme changes
    this.themeObserver = new MutationObserver(() => {
      if (this.chart) {
        this.updateChartColors()
      }
    })

    // Observe theme changes on html element
    this.themeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['class', 'data-theme']
    })
  },

  createChart() {
    const statusCounts = JSON.parse(this.el.dataset.statusCounts)
    const labels = Object.keys(statusCounts)
    const data = Object.values(statusCounts)

    // Color mapping for each status
    const colorMap = {
      'open': '#3B82F6',        // Blue
      'acknowledged': '#F59E0B', // Amber
      'silenced': '#6B7280',    // Gray
      'resolved': '#10B981'     // Green
    }

    const colors = labels.map(label => colorMap[label.toLowerCase()] || '#6B7280')

    const ctx = this.el.getContext('2d')
    this.chart = new Chart(ctx, {
      type: 'pie',
      data: {
        labels: labels.map(l => l.charAt(0).toUpperCase() + l.slice(1)),
        datasets: [{
          data: data,
          backgroundColor: colors,
          borderWidth: 2,
          borderColor: '#1e293b'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom',
            labels: {
              color: getTextColor(),
              padding: 10,
              font: {
                size: 11
              },
              usePointStyle: true,
              pointStyle: 'circle'
            }
          }
        }
      }
    })
  },

  updateChartColors() {
    if (this.chart) {
      this.chart.options.plugins.legend.labels.color = getTextColor()
      this.chart.update('none') // Update without animation
    }
  },
  updated() {
    const statusCounts = JSON.parse(this.el.dataset.statusCounts)
    const labels = Object.keys(statusCounts)
    const data = Object.values(statusCounts)

    // Destroy and recreate chart for complete refresh
    if (this.chart) {
      this.chart.destroy()
    }

    // Color mapping for each status
    const colorMap = {
      'open': '#3B82F6',        // Blue
      'acknowledged': '#F59E0B', // Amber
      'silenced': '#6B7280',    // Gray
      'resolved': '#10B981'     // Green
    }

    const colors = labels.map(label => colorMap[label.toLowerCase()] || '#6B7280')

    const ctx = this.el.getContext('2d')
    this.chart = new Chart(ctx, {
      type: 'pie',
      data: {
        labels: labels.map(l => l.charAt(0).toUpperCase() + l.slice(1)),
        datasets: [{
          data: data,
          backgroundColor: colors,
          borderWidth: 2,
          borderColor: '#1e293b'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom',
            labels: {
              color: getTextColor(),
              padding: 10,
              font: {
                size: 11
              },
              usePointStyle: true,
              pointStyle: 'circle'
            }
          }
        }
      }
    })
  },
  destroyed() {
    if (this.themeObserver) {
      this.themeObserver.disconnect()
    }
    if (this.chart) {
      this.chart.destroy()
    }
  }
}

Hooks.TimelineChart = {
  mounted() {
    this.createChart()

    // Listen for theme changes
    this.themeObserver = new MutationObserver(() => {
      if (this.chart) {
        this.updateChartColors()
      }
    })

    // Observe theme changes on html element
    this.themeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['class', 'data-theme']
    })
  },

  createChart() {
    const timeline = JSON.parse(this.el.dataset.timeline)
    const labels = Object.keys(timeline)
    const data = Object.values(timeline)

    const ctx = this.el.getContext('2d')
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: labels,
        datasets: [{
          label: 'Events',
          data: data,
          borderColor: '#3B82F6',
          backgroundColor: 'rgba(59, 130, 246, 0.2)',
          fill: true,
          tension: 0.4,
          borderWidth: 2,
          pointRadius: 4,
          pointHoverRadius: 6,
          pointBackgroundColor: '#3B82F6',
          pointBorderColor: '#1e293b',
          pointBorderWidth: 2
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: false
          }
        },
        scales: {
          y: {
            beginAtZero: true,
            ticks: {
              color: getTextColor(),
              font: {
                size: 11
              }
            },
            grid: {
              color: 'rgba(255, 255, 255, 0.1)'
            }
          },
          x: {
            ticks: {
              color: getTextColor(),
              font: {
                size: 11
              }
            },
            grid: {
              color: 'rgba(255, 255, 255, 0.1)'
            }
          }
        }
      }
    })
  },

  updateChartColors() {
    if (this.chart) {
      this.chart.options.scales.y.ticks.color = getTextColor()
      this.chart.options.scales.x.ticks.color = getTextColor()
      this.chart.update('none') // Update without animation
    }
  },
  updated() {
    const timeline = JSON.parse(this.el.dataset.timeline)
    const labels = Object.keys(timeline)
    const data = Object.values(timeline)

    // Destroy and recreate chart for complete refresh
    if (this.chart) {
      this.chart.destroy()
    }

    const ctx = this.el.getContext('2d')
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: labels,
        datasets: [{
          label: 'Events',
          data: data,
          borderColor: '#3B82F6',
          backgroundColor: 'rgba(59, 130, 246, 0.2)',
          fill: true,
          tension: 0.4,
          borderWidth: 2,
          pointRadius: 4,
          pointHoverRadius: 6,
          pointBackgroundColor: '#3B82F6',
          pointBorderColor: '#1e293b',
          pointBorderWidth: 2
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: false
          }
        },
        scales: {
          y: {
            beginAtZero: true,
            ticks: {
              color: getTextColor(),
              font: {
                size: 11
              }
            },
            grid: {
              color: 'rgba(255, 255, 255, 0.1)'
            }
          },
          x: {
            ticks: {
              color: getTextColor(),
              font: {
                size: 11
              }
            },
            grid: {
              color: 'rgba(255, 255, 255, 0.1)'
            }
          }
        }
      }
    })
  },
  destroyed() {
    if (this.themeObserver) {
      this.themeObserver.disconnect()
    }
    if (this.chart) {
      this.chart.destroy()
    }
  }
}

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {...colocatedHooks, ...Hooks},
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#29d"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}

