import Foundation

public struct Session: Codable { public let token: String; public let username: String; public let role: String }
public struct Exam: Codable, Identifiable { public let id: Int; public let title: String; public let durationMinutes: Int; public let attemptId: Int? }
public struct Question: Codable, Identifiable { public let id: Int; public let prompt: String; public let options: [String] }
public struct Attempt: Codable, Identifiable {
    public let id: Int; public let examId: Int; public let title: String; public let deadline: String; public let serverNow: String
    public let submitted: Bool; public let score: Int?; public let total: Int; public let answers: [String: Int]; public let revision: Int; public let backgroundEvents: Int; public let questions: [Question]
    public static func date(_ string: String) -> Date? {
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: string) { return date }
        formatter.formatOptions = [.withInternetDateTime]; return formatter.date(from: string)
    }
}
public struct SyncPayload: Codable, Equatable {
    public var answers: [String: Int]; public var revision: Int; public var backgroundEvents: Int; public var submit: Bool
}
public struct Draft: Codable {
    public private(set) var attempt: Attempt
    public private(set) var payload: SyncPayload
    public private(set) var serverOffset: TimeInterval
    public init(_ attempt: Attempt, receivedAt: Date = Date()) {
        self.attempt = attempt
        payload = SyncPayload(answers: attempt.answers, revision: attempt.revision, backgroundEvents: attempt.backgroundEvents, submit: false)
        serverOffset = Attempt.date(attempt.serverNow)?.timeIntervalSince(receivedAt) ?? 0
    }
    public func remaining(at now: Date = Date()) -> Int {
        guard let deadline = Attempt.date(attempt.deadline) else { return 0 }
        return max(0, Int(ceil(deadline.timeIntervalSince(now) - serverOffset)))
    }
    public var pending: Bool { payload.revision != attempt.revision || payload.backgroundEvents != attempt.backgroundEvents || payload.submit }
    public mutating func select(question: Int, option: Int, now: Date = Date()) {
        guard !attempt.submitted, !payload.submit, remaining(at: now) > 0, attempt.questions.contains(where: { $0.id == question && $0.options.indices.contains(option) }), payload.answers[String(question)] != option else { return }
        payload.answers[String(question)] = option; payload.revision += 1
    }
    public mutating func background() { if !attempt.submitted && !payload.submit { payload.backgroundEvents += 1; payload.revision += 1 } }
    public mutating func requestSubmit() { if !attempt.submitted { payload.submit = true } }
    // A response to an older request must not erase edits made while it was in flight.
    public mutating func acknowledge(_ response: Attempt, sent: SyncPayload, receivedAt: Date = Date()) {
        guard response.id == attempt.id else { return }
        if response.submitted || payload == sent { self = Draft(response, receivedAt: receivedAt); return }
        attempt = response
        serverOffset = Attempt.date(response.serverNow)?.timeIntervalSince(receivedAt) ?? serverOffset
    }
}
public struct AttendanceRecord: Codable { public let title: String; public let markedAt: String }
public struct AttendanceSession: Codable { public let id: Int; public let title: String; public let expiresAt: String }
public struct AttendanceCode: Codable { public let code: String; public let validSeconds: Int; public let count: Int }
public struct MarkResult: Codable { public let title: String; public let markedAt: String; public let alreadyMarked: Bool }
