import SwiftUI
import ExamCore
import CoreImage.CIFilterBuiltins

@main struct ExamGuardApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Group { if store.saved == nil { LoginView() } else { Dashboard() } }
                .environmentObject(store)
                .onChange(of: phase) { value in
                    if value == .background { store.background() }
                    if value == .active { Task { await store.sync() } }
                }
        }
    }
}
struct LoginView: View {
    @EnvironmentObject var store: Store
    @State private var address = "http://127.0.0.1:8000/api/"
    @State private var username = ""
    @State private var password = ""
    var body: some View {
        NavigationStack {
            Form {
                Section { VStack(alignment: .leading, spacing: 12) { Image(systemName: "checkmark.shield.fill").font(.system(size: 44)).foregroundStyle(.blue); Text("ExamGuard").font(.largeTitle.bold()); Text("Native iOS · Exams & attendance").foregroundStyle(.secondary) }.padding(.vertical, 16) }
                Section("Server") { TextField("API URL", text: $address).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled(); Text("On iPhone, enter your laptop's private Wi-Fi IP. HTTP is for a trusted local demo only.").font(.caption) }
                Section("Sign in") { TextField("Username", text: $username).textInputAutocapitalization(.never).autocorrectionDisabled(); SecureField("Password", text: $password); Button { Task { await store.login(address: address, username: username, password: password) } } label: { if store.busy { ProgressView() } else { Text("Sign in").frame(maxWidth: .infinity) } }.buttonStyle(.borderedProminent).disabled(store.busy || username.isEmpty || password.isEmpty) }
                if !store.message.isEmpty { Section { Text(store.message).foregroundStyle(.red) } }
            }.navigationTitle("Welcome").navigationBarTitleDisplayMode(.inline)
        }
    }
}
struct Dashboard: View {
    @EnvironmentObject var store: Store
    @State private var showExam = false
    @State private var showScanner = false
    @State private var code = ""
    @State private var title = "Computer Networks Lab"
    var teacher: Bool { store.saved?.session.role == "teacher" }
    var body: some View {
        NavigationStack {
            List {
                Section { VStack(alignment: .leading, spacing: 5) { Text("Hello, \(store.saved?.session.username ?? "")").font(.title2.bold()); Text(teacher ? "Teacher workspace" : "Student workspace").foregroundStyle(.secondary) }.padding(.vertical, 5) }
                if !store.message.isEmpty { Section { Text(store.message).font(.callout).foregroundStyle(.secondary) } }
                if !teacher, let draft = store.draft { Section("Saved on this device") { Button { showExam = true } label: { Label(draft.attempt.submitted ? "View result: \(draft.attempt.title)" : "Resume: \(draft.attempt.title)", systemImage: "clock.arrow.circlepath") } } }
                Section(teacher ? "Your published and draft exams" : "Available exams") {
                    if store.exams.isEmpty { Text("No exams loaded. Pull to refresh.").foregroundStyle(.secondary) }
                    ForEach(store.exams) { exam in
                        if teacher { VStack(alignment: .leading) { Text(exam.title); Text("\(exam.durationMinutes) min · Edit in Django admin").font(.caption).foregroundStyle(.secondary) } }
                        else { Button { Task { if await store.openExam(exam) { showExam = true } } } label: { HStack { VStack(alignment: .leading) { Text(exam.title).font(.headline); Text("\(exam.durationMinutes) min").font(.caption).foregroundStyle(.secondary) }; Spacer(); Image(systemName: "chevron.right").font(.caption) } }.disabled(store.busy) }
                    }
                }
                if teacher {
                    Section("Attendance session") {
                        TextField("Class title", text: $title)
                        Button("Create 10-minute session") { Task { await store.createAttendance(title) } }.disabled(store.busy || title.trimmingCharacters(in: .whitespaces).isEmpty)
                        if let session = store.attendanceSession { Text(session.title).font(.headline); Button("Refresh 60-second QR") { Task { await store.refreshQR() } } }
                        if let qr = store.qr { TimelineView(.periodic(from: .now, by: 1)) { context in VStack(spacing: 10) { let seconds = max(0, Int(ceil(store.qrExpires.timeIntervalSince(context.date)))); if seconds > 0 { QRImage(value: qr.code).frame(width: 200, height: 200).accessibilityLabel("Attendance QR code"); Text("Expires in \(seconds)s").monospacedDigit(); ShareLink(item: qr.code) { Label("Share demo code", systemImage: "square.and.arrow.up") } } else { Text("Code expired. Refresh to generate another.") }; Text("\(qr.count) marked when last refreshed").font(.caption) }.frame(maxWidth: .infinity) } }
                    }
                } else {
                    Section("Attendance") { Button { showScanner = true } label: { Label("Scan classroom QR", systemImage: "qrcode.viewfinder") }; TextField("Or paste code", text: $code).textInputAutocapitalization(.never).autocorrectionDisabled(); Button("Mark attendance") { Task { await store.mark(code); code = "" } }.disabled(code.isEmpty || store.busy) }
                    Section("Attendance history") { if store.records.isEmpty { Text("No records loaded").foregroundStyle(.secondary) }; ForEach(Array(store.records.enumerated()), id: \.offset) { _, record in VStack(alignment: .leading) { Text(record.title); Text(Attempt.date(record.markedAt)?.formatted(date: .abbreviated, time: .shortened) ?? record.markedAt).font(.caption).foregroundStyle(.secondary) } } }
                }
            }.navigationTitle("ExamGuard")
                .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Sign out") { store.logout() } } }
                .refreshable { await store.refresh() }
                .task { await store.refresh(); while !Task.isCancelled { await store.sync(); do { try await Task.sleep(nanoseconds: 2_000_000_000) } catch { break } } }
                .navigationDestination(isPresented: $showExam) { ExamView() }
                .sheet(isPresented: $showScanner) { ScannerSheet { value in showScanner = false; Task { await store.mark(value) } } }
        }
    }
}
struct ExamView: View {
    @EnvironmentObject var store: Store
    @State private var index = 0
    @State private var confirm = false
    @State private var confirmConflict = false
    var body: some View {
        Group {
            if let draft = store.draft {
                if draft.attempt.submitted {
                    VStack(spacing: 18) { Image(systemName: "checkmark.seal.fill").font(.system(size: 60)).foregroundStyle(.green); Text("Exam submitted").font(.title.bold()); Text("\(draft.attempt.score ?? 0) / \(draft.attempt.total)").font(.system(size: 52, weight: .bold, design: .rounded)); Text("Score verified by the server").foregroundStyle(.secondary); Text("Background events: \(draft.attempt.backgroundEvents)").font(.caption) }.padding()
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let remaining = draft.remaining(at: context.date)
                        ScrollView { VStack(alignment: .leading, spacing: 18) {
                            HStack { Label(String(format: "%02d:%02d", remaining/60, remaining%60), systemImage: "timer").font(.title2.monospacedDigit().bold()).foregroundStyle(remaining < 60 ? Color.red : Color.primary); Spacer(); Text("\(draft.payload.answers.count)/\(draft.attempt.total) answered").font(.caption) }
                            ProgressView(value: Double(draft.payload.answers.count), total: Double(max(1,draft.attempt.total)))
                            Label(store.syncStatus, systemImage: "arrow.triangle.2.circlepath").font(.caption).foregroundStyle(.secondary)
                            if draft.pending { Label("Saved locally; server acknowledgement pending", systemImage: "externaldrive").font(.caption).foregroundStyle(.orange) }
                            if let _ = store.conflict { Text("Another version exists on the server. Local draft is retained until you choose to replace it.").foregroundStyle(.orange); Button("Use server version") { confirmConflict = true } }
                            if remaining == 0 || draft.payload.submit { Text("Waiting for server confirmation. Reconnect to verify your final score. The server will not accept late answers.").foregroundStyle(.orange) }
                            if !draft.attempt.questions.isEmpty {
                                let current = min(index, draft.attempt.questions.count-1); let q = draft.attempt.questions[current]
                                Text("QUESTION \(current+1) OF \(draft.attempt.questions.count)").font(.caption.bold()).foregroundStyle(.secondary)
                                Text(q.prompt).font(.title2.bold())
                                ForEach(q.options.indices, id: \.self) { i in
                                    let selected = draft.payload.answers[String(q.id)] == i
                                    Button { store.choose(q.id, i) } label: { HStack { Image(systemName: selected ? "largecircle.fill.circle" : "circle"); Text(q.options[i]); Spacer() }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(selected ? Color.blue.opacity(0.12) : Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12)) }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : []).disabled(remaining == 0 || draft.payload.submit || store.conflict != nil)
                                }
                                HStack { Button("Previous") { index = max(0,current-1) }.disabled(current == 0); Spacer(); Button("Next") { index = min(draft.attempt.questions.count-1,current+1) }.disabled(current == draft.attempt.questions.count-1) }.buttonStyle(.bordered)
                            }
                            Button("Submit exam") { confirm = true }.buttonStyle(.borderedProminent).frame(maxWidth: .infinity).disabled(remaining == 0 || draft.payload.submit || store.conflict != nil)
                            Button("Sync now") { Task { await store.sync() } }.frame(maxWidth: .infinity)
                            if !store.message.isEmpty { Text(store.message).font(.caption).foregroundStyle(.red) }
                        }.padding() }
                    }
                }
            } else { Text("No exam selected") }
        }.navigationTitle(store.draft?.attempt.title ?? "Exam").navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Submit your exam?", isPresented: $confirm, titleVisibility: .visible) { Button("Submit", role: .destructive) { store.submit(); Task { await store.sync() } }; Button("Cancel", role: .cancel) {} } message: { Text("Your answers will lock. Final submission requires server confirmation.") }
            .confirmationDialog("Discard your local draft?", isPresented: $confirmConflict, titleVisibility: .visible) { Button("Replace with server version", role: .destructive) { store.acceptServer() }; Button("Cancel", role: .cancel) {} }
    }
}
struct QRImage: View {
    let value: String
    var body: some View {
        let filter = CIFilter.qrCodeGenerator(); let _ = { filter.message = Data(value.utf8) }()
        if let image = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)), let cg = CIContext().createCGImage(image, from: image.extent) { Image(uiImage: UIImage(cgImage: cg)).interpolation(.none).resizable().scaledToFit().padding(12).background(.white) } else { Text("Unable to render QR") }
    }
}
