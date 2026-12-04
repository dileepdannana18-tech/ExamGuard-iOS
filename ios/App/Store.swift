import Foundation
import SwiftUI
import ExamCore

@MainActor final class Store: ObservableObject {
    @Published var saved: SavedSession?
    @Published var exams: [Exam] = []
    @Published var records: [AttendanceRecord] = []
    @Published var draft: Draft?
    @Published var message = ""
    @Published var syncStatus = "Not connected"
    @Published var busy = false
    @Published var conflict: Attempt?
    @Published var attendanceSession: AttendanceSession?
    @Published var qr: AttendanceCode?
    @Published var qrExpires = Date.distantPast
    private var syncing = false
    private var generation = UUID()
    private var api: API? { saved.map { API(base: $0.endpoint, token: $0.session.token) } }
    init() { saved = Vault.load(); if let saved { draft = DraftStore(saved).load() } }
    func login(address: String, username: String, password: String) async {
        guard !busy, let endpoint = API.endpoint(address) else { message = "Enter a valid HTTPS or private LAN API URL ending in /api/"; return }
        busy = true; defer { busy = false }; message = ""
        struct Credentials: Encodable { let username: String; let password: String }
        do { let session: Session = try await API(base: endpoint).post("login/", Credentials(username: username, password: password)); let value = SavedSession(endpoint: endpoint, session: session); try Vault.save(value); saved = value; generation = UUID(); draft = DraftStore(value).load(); await refresh() } catch { message = error.localizedDescription }
    }
    func logout() { generation = UUID(); Vault.clear(); saved = nil; draft = nil; exams = []; records = []; qr = nil; attendanceSession = nil; conflict = nil; message = ""; syncStatus = "Not connected" }
    func refresh() async {
        guard let api else { return }; let g = generation
        do { let list: [Exam] = try await api.get("exams/"); let history: [AttendanceRecord] = try await api.get("attendance/history/"); guard g == generation else { return }; exams = list; records = history; message = "" } catch { if g == generation { message = error.localizedDescription } }
    }
    func openExam(_ exam: Exam) async -> Bool {
        guard let api, !busy, !syncing else { return false }; let g = generation
        if let draft, draft.attempt.examId != exam.id && !draft.attempt.submitted { message = "Resume and finish the existing exam first."; return false }
        busy = true; defer { busy = false }
        do { let server: Attempt = try await api.post("exams/\(exam.id)/start/", API.Empty()); guard g == generation else { return false }
            if let old = draft, old.attempt.id == server.id, old.pending, !server.submitted {
                if server.revision > old.attempt.revision && (server.revision != old.payload.revision || server.answers != old.payload.answers) { conflict = server; syncStatus = "Conflict: review server version" } else { syncStatus = "Local draft ready to sync" }
            } else { draft = Draft(server); conflict = nil }
            persist(); message = ""; return true
        } catch { if g == generation { message = error.localizedDescription }; return false }
    }
    private func persist() { guard let saved, let draft else { return }; do { try DraftStore(saved).save(draft) } catch { message = "Local save failed: \(error.localizedDescription)" } }
    func choose(_ question: Int, _ option: Int) { guard conflict == nil else { return }; draft?.select(question: question, option: option); persist() }
    func background() { draft?.background(); persist() }
    func submit() { guard conflict == nil else { return }; draft?.requestSubmit(); persist() }
    func acceptServer() { guard let conflict else { return }; draft = Draft(conflict); self.conflict = nil; persist(); syncStatus = "Server version restored" }
    func sync() async {
        guard let api, let current = draft, !syncing, conflict == nil, !current.attempt.submitted else { return }; syncing = true; defer { syncing = false }; let g = generation
        let sent = current.payload; let id = current.attempt.id
        do { let response: Attempt = try await api.post("attempts/\(id)/", sent); guard g == generation, draft?.attempt.id == id else { return }; draft?.acknowledge(response, sent: sent); persist(); syncStatus = draft?.pending == true ? "Changes queued" : (response.submitted ? "Submitted" : "Synced") }
        catch let error as APIError { guard g == generation else { return }; if let remote = error.conflict { conflict = remote; syncStatus = "Conflict: local draft retained" } else { syncStatus = "Sync rejected: \(error.message)" } }
        catch { if g == generation { syncStatus = "Not synced — local draft retained" } }
    }
    func createAttendance(_ title: String) async {
        guard let api, !busy else { return }; busy = true; defer { busy = false }; let g = generation
        struct Body: Encodable { let title: String }
        do { let session: AttendanceSession = try await api.post("attendance/sessions/", Body(title: title)); guard g == generation else { return }; attendanceSession = session; await refreshQR() } catch { if g == generation { message = error.localizedDescription } }
    }
    func refreshQR() async { guard let api, let session = attendanceSession else { return }; let g = generation; let started = Date(); do { let value: AttendanceCode = try await api.get("attendance/sessions/\(session.id)/code/"); guard g == generation, attendanceSession?.id == session.id else { return }; qr = value; qrExpires = started.addingTimeInterval(Double(value.validSeconds)); message = "" } catch { if g == generation { qr = nil; message = error.localizedDescription } } }
    func mark(_ code: String) async { guard let api, !busy else { return }; busy = true; defer { busy = false }; let g = generation
        struct Body: Encodable { let code: String }
        do { let result: MarkResult = try await api.post("attendance/mark/", Body(code: code)); guard g == generation else { return }; await refresh(); message = result.alreadyMarked ? "Already marked: \(result.title)" : "Attendance recorded: \(result.title)" } catch { if g == generation { message = error.localizedDescription } }
    }
}
