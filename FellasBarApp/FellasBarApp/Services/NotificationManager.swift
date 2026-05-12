//
//  NotificationManager.swift
//  FellasBarApp
//

import UserNotifications
import Foundation

@MainActor
class NotificationManager: ObservableObject {
    static let shared = NotificationManager()

    @Published var scheduledIDs: Set<String> = []

    private let defaultsKey = "scheduledNotificationIDs"

    private init() {
        loadScheduledIDs()
    }

    // MARK: - Permission

    func requestPermission() async {
        do {
            try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            // Permission denied or unavailable — no action needed
        }
    }

    // MARK: - Schedule / Cancel

    func scheduleReminder(for special: Special, venue: Venue, minutesBefore: Int = 15) {
        guard let startTime = special.startTime else { return }

        let notifID = notificationID(for: special, venue: venue)

        // Parse start time
        let lowered = startTime.trimmingCharacters(in: .whitespaces).lowercased()
        let isPM = lowered.hasSuffix("pm")
        let isAM = lowered.hasSuffix("am")
        guard isPM || isAM else { return }

        let timePart = lowered
            .replacingOccurrences(of: "pm", with: "")
            .replacingOccurrences(of: "am", with: "")
            .trimmingCharacters(in: .whitespaces)

        let components = timePart.split(separator: ":").map { String($0) }
        guard let hourStr = components.first, let hour = Int(hourStr) else { return }
        let minute = components.count > 1 ? (Int(components[1]) ?? 0) : 0

        var hour24 = hour % 12
        if isPM { hour24 += 12 }

        // Subtract minutesBefore
        var totalMinutes = hour24 * 60 + minute - minutesBefore
        if totalMinutes < 0 { totalMinutes += 24 * 60 }
        let reminderHour = totalMinutes / 60
        let reminderMinute = totalMinutes % 60

        // Build trigger date components
        var dateComponents = DateComponents()
        dateComponents.hour = reminderHour
        dateComponents.minute = reminderMinute

        // For day-specific specials add the weekday component
        if special.dayOfWeek != "Daily" {
            let dayMap: [String: Int] = [
                "Sunday": 1, "Monday": 2, "Tuesday": 3, "Wednesday": 4,
                "Thursday": 5, "Friday": 6, "Saturday": 7
            ]
            dateComponents.weekday = dayMap[special.dayOfWeek]
        }

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: dateComponents,
            repeats: true
        )

        let content = UNMutableNotificationContent()
        content.title = "Happy Hour at \(venue.name)"
        content.body = "\(special.name) starts in \(minutesBefore) min · \(special.description)"
        content.sound = .default

        let request = UNNotificationRequest(identifier: notifID, content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { [weak self] error in
            if error == nil {
                Task { @MainActor in
                    self?.scheduledIDs.insert(notifID)
                    self?.saveScheduledIDs()
                }
            }
        }
    }

    func cancelReminder(for special: Special, venue: Venue) {
        let notifID = notificationID(for: special, venue: venue)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notifID])
        scheduledIDs.remove(notifID)
        saveScheduledIDs()
    }

    func isReminderSet(for special: Special, venue: Venue) -> Bool {
        scheduledIDs.contains(notificationID(for: special, venue: venue))
    }

    // MARK: - Helpers

    private func notificationID(for special: Special, venue: Venue) -> String {
        "happyhour-\(venue.id.uuidString)-\(special.id.uuidString)"
    }

    private func saveScheduledIDs() {
        UserDefaults.standard.set(Array(scheduledIDs), forKey: defaultsKey)
    }

    private func loadScheduledIDs() {
        let saved = UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []
        scheduledIDs = Set(saved)
    }
}
