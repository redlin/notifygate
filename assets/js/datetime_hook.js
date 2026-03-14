/**
 * DateTime Hook - Client-side timezone conversion for datetime elements
 *
 * This hook automatically converts UTC datetimes to the user's local timezone
 * and formats them in a readable format.
 *
 * Usage in templates:
 * <time phx-hook="DateTime" data-datetime={@event.inserted_at}></time>
 *
 * The hook will:
 * 1. Read the UTC datetime from data-datetime attribute
 * 2. Convert it to the user's browser timezone
 * 3. Display it in a readable format
 */

const DateTime = {
  mounted() {
    this.updateDateTime()
  },

  updated() {
    this.updateDateTime()
  },

  updateDateTime() {
    const utcDatetime = this.el.dataset.datetime

    if (!utcDatetime) {
      this.el.textContent = 'N/A'
      return
    }

    try {
      // Parse the UTC datetime (handles ISO format and Elixir's NaiveDateTime format)
      const date = new Date(utcDatetime)

      // Check if date is valid
      if (isNaN(date.getTime())) {
        this.el.textContent = 'Invalid date'
        return
      }

      // Get format preference from data attribute (default to 'long')
      const format = this.el.dataset.format || 'long'

      // Format the datetime based on preference
      const formatted = this.formatDateTime(date, format)

      // Update the element
      this.el.textContent = formatted

      // Add tooltip with full datetime
      this.el.title = date.toLocaleString(undefined, {
        dateStyle: 'full',
        timeStyle: 'long'
      })

    } catch (error) {
      console.error('Error formatting datetime:', error)
      this.el.textContent = utcDatetime
    }
  },

  formatDateTime(date, format) {
    switch (format) {
      case 'short':
        // Short format: "Jan 15, 3:45 PM"
        return date.toLocaleString(undefined, {
          month: 'short',
          day: 'numeric',
          hour: 'numeric',
          minute: '2-digit',
          hour12: true
        })

      case 'date-only':
        // Date only: "Jan 15, 2025"
        return date.toLocaleDateString(undefined, {
          year: 'numeric',
          month: 'short',
          day: 'numeric'
        })

      case 'time-only':
        // Time only: "3:45 PM"
        return date.toLocaleTimeString(undefined, {
          hour: 'numeric',
          minute: '2-digit',
          hour12: true
        })

      case 'relative':
        // Relative time: "2 hours ago", "in 3 days"
        return this.formatRelativeTime(date)

      case 'iso':
        // ISO format: "2025-01-15T15:45:30"
        return date.toLocaleString(undefined, {
          year: 'numeric',
          month: '2-digit',
          day: '2-digit',
          hour: '2-digit',
          minute: '2-digit',
          second: '2-digit',
          hour12: false
        })

      case 'long':
      default:
        // Long format: "2025-01-15 3:45 PM"
        return date.toLocaleString(undefined, {
          year: 'numeric',
          month: '2-digit',
          day: '2-digit',
          hour: 'numeric',
          minute: '2-digit',
          hour12: true
        })
    }
  },

  formatRelativeTime(date) {
    const now = new Date()
    const diffMs = now - date
    const diffSec = Math.floor(diffMs / 1000)
    const diffMin = Math.floor(diffSec / 60)
    const diffHour = Math.floor(diffMin / 60)
    const diffDay = Math.floor(diffHour / 24)
    const diffWeek = Math.floor(diffDay / 7)
    const diffMonth = Math.floor(diffDay / 30)
    const diffYear = Math.floor(diffDay / 365)

    // Future dates
    if (diffMs < 0) {
      const absDiffSec = Math.abs(diffSec)
      const absDiffMin = Math.abs(diffMin)
      const absDiffHour = Math.abs(diffHour)
      const absDiffDay = Math.abs(diffDay)

      if (absDiffSec < 60) return 'in a few seconds'
      if (absDiffMin < 60) return `in ${absDiffMin} ${absDiffMin === 1 ? 'minute' : 'minutes'}`
      if (absDiffHour < 24) return `in ${absDiffHour} ${absDiffHour === 1 ? 'hour' : 'hours'}`
      if (absDiffDay < 7) return `in ${absDiffDay} ${absDiffDay === 1 ? 'day' : 'days'}`
      return date.toLocaleDateString()
    }

    // Past dates
    if (diffSec < 60) return 'just now'
    if (diffMin < 60) return `${diffMin} ${diffMin === 1 ? 'minute' : 'minutes'} ago`
    if (diffHour < 24) return `${diffHour} ${diffHour === 1 ? 'hour' : 'hours'} ago`
    if (diffDay < 7) return `${diffDay} ${diffDay === 1 ? 'day' : 'days'} ago`
    if (diffWeek < 4) return `${diffWeek} ${diffWeek === 1 ? 'week' : 'weeks'} ago`
    if (diffMonth < 12) return `${diffMonth} ${diffMonth === 1 ? 'month' : 'months'} ago`
    if (diffYear < 2) return 'last year'
    return `${diffYear} years ago`
  }
}

export default DateTime
