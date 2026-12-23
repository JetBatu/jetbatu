import SharedFlightState
import SwiftUI
import WidgetKit

struct FlightWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: ActiveFlightSnapshot?

    var isIdle: Bool { snapshot == nil }
}

struct FlightWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> FlightWidgetEntry {
        FlightWidgetEntry(date: Date(), snapshot: ActiveFlightSnapshot.sample())
    }

    func getSnapshot(in context: Context, completion: @escaping (FlightWidgetEntry) -> Void) {
        completion(entry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FlightWidgetEntry>) -> Void) {
        let now = Date()
        let entry = entry(at: now)
        let refresh = entry.isIdle ? now.addingTimeInterval(1_800) : now.addingTimeInterval(120)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }

    private func entry(at date: Date) -> FlightWidgetEntry {
        let snapshot = ActiveFlightAppGroupStore().load()
        guard let snapshot, snapshot.remainingSeconds(now: date) > 0 else {
            return FlightWidgetEntry(date: date, snapshot: nil)
        }
        return FlightWidgetEntry(date: date, snapshot: snapshot)
    }
}

struct FlightTimerRow: View {
    let snapshot: ActiveFlightSnapshot

    var body: some View {
        if snapshot.isPaused {
            Text(L10n.formatted(L10n.plannerMinutes, snapshot.remainingMinutes(now: Date())))
                .font(.system(.title2, design: .rounded).monospacedDigit())
        } else {
            Text(timerInterval: snapshot.startedAt...snapshot.targetEndDate, countsDown: true)
                .font(.system(.title2, design: .rounded).monospacedDigit())
        }
    }
}

struct FlightProgressRow: View {
    let snapshot: ActiveFlightSnapshot

    var body: some View {
        if snapshot.isPaused {
            ProgressView(value: snapshot.progress(now: Date()))
        } else {
            ProgressView(
                timerInterval: snapshot.startedAt...snapshot.targetEndDate,
                countsDown: false,
                label: { EmptyView() },
                currentValueLabel: { EmptyView() }
            )
        }
    }
}
