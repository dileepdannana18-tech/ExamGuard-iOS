import XCTest
@testable import ExamCore
final class DraftTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1767225600)
    func attempt(revision: Int = 0, answers: [String:Int] = [:], submitted: Bool = false) -> Attempt {
        Attempt(id: 1, examId: 1, title: "Quiz", deadline: "2026-01-01T00:05:00.000000+00:00", serverNow: "2026-01-01T00:00:00+00:00", submitted: submitted, score: submitted ? 1 : nil, total: 1, answers: answers, revision: revision, backgroundEvents: 0, questions: [Question(id: 9, prompt: "2+2?", options: ["4","5"])])
    }
    func testServerClockAndExpiry() { var d = Draft(attempt(), receivedAt: now); XCTAssertEqual(d.remaining(at: now), 300); d.select(question: 9, option: 0, now: now.addingTimeInterval(301)); XCTAssertFalse(d.pending) }
    func testEditValidation() { var d = Draft(attempt(), receivedAt: now); d.select(question: 99, option: 0, now: now); d.select(question: 9, option: 8, now: now); XCTAssertFalse(d.pending); d.select(question: 9, option: 0, now: now); XCTAssertEqual(d.payload.revision, 1); d.select(question: 9, option: 0, now: now); XCTAssertEqual(d.payload.revision, 1) }
    func testInFlightEditsSurvive() { var d = Draft(attempt(), receivedAt: now); d.select(question: 9, option: 0, now: now); let sent = d.payload; d.select(question: 9, option: 1, now: now); d.acknowledge(attempt(revision: 1, answers: ["9":0]), sent: sent, receivedAt: now); XCTAssertEqual(d.payload.answers["9"], 1); XCTAssertTrue(d.pending) }
    func testServerSubmissionWins() { var d = Draft(attempt(), receivedAt: now); d.requestSubmit(); let sent = d.payload; d.acknowledge(attempt(submitted: true), sent: sent, receivedAt: now); XCTAssertTrue(d.attempt.submitted); XCTAssertFalse(d.pending) }
    func testDraftRoundTrip() throws { var d = Draft(attempt(), receivedAt: now); d.background(); d.select(question: 9, option: 1, now: now); d.requestSubmit(); let restored = try JSONDecoder().decode(Draft.self, from: JSONEncoder().encode(d)); XCTAssertEqual(restored.payload, d.payload); XCTAssertTrue(restored.pending) }
    func testSubmitLocksAnswers() { var d = Draft(attempt(), receivedAt: now); d.requestSubmit(); d.select(question: 9, option: 1, now: now); XCTAssertTrue(d.payload.answers.isEmpty) }
}
