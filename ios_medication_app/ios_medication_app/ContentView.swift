import SwiftUI
import SwiftData
import Vision
import VisionKit
import UserNotifications

// 1. [SwiftData 모델]
@Model
class Medication: Identifiable {
    @Attribute(.unique) var id: UUID
    var name: String
    var dosage: String
    var frequency: String
    var time: String
    var isTaken: Bool
    
    init(name: String, dosage: String, frequency: String, time: String) {
        self.id = UUID()
        self.name = name
        self.dosage = dosage
        self.frequency = frequency
        self.time = time
        self.isTaken = false
    }
}

struct MedicationsView: View {
    // SwiftData 엔진 연결
    @Query(sort: \Medication.name) private var medications: [Medication]
    @Environment(\.modelContext) private var modelContext
    
    @State private var showingScanner = false
    @State private var scannedMed: Medication?
    @State private var showingAddAlert = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
                
                List {
                    Section(header: Text("오늘의 일정").font(.headline).padding(.vertical, 5)) {
                        if medications.isEmpty {
                            Text("등록된 약이 없습니다. 카메라로 스캔해 보세요!")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .padding()
                        }
                        ForEach(medications) { med in
                            MedicationRow(medication: med)
                                .swipeActions {
                                    Button(role: .destructive) {
                                        triggerHaptic(style: .medium)
                                        modelContext.delete(med)
                                    } label: { Label("삭제", systemImage: "trash") }
                                }
                        }
                    }
                }
                .listStyle(InsetGroupedListStyle())
            }
            .navigationTitle("투여 약")
            .toolbar {
                Button(action: {
                    triggerHaptic(style: .medium)
                    #if targetEnvironment(simulator)
                    processText("유한메토트렉세이트 2.5mg 하루 2회 복용")
                    #else
                    showingScanner = true
                    #endif
                }) {
                    Image(systemName: "camera.viewfinder").font(.title2)
                }
            }
            .sheet(isPresented: $showingScanner) {
                ScannerView { scannedText in processText(scannedText) }
            }
            .alert("건강 앱에 투여 약을 추가할까요?", isPresented: $showingAddAlert) {
                Button("예") {
                    if let med = scannedMed {
                        modelContext.insert(med)
                        triggerNotificationHaptic(type: .success)
                        scheduleNotification(for: med)
                    }
                }
                Button("아니요", role: .cancel) { }
            } message: {
                if let med = scannedMed {
                    Text("인식 결과:\n\(med.name) (\(med.dosage))\n\(med.frequency)")
                }
            }
        }
        .onAppear { requestNotificationPermission() }
    }

    // [로직] 텍스트 추출 및 햅틱
    func processText(_ text: String) {
        let drugNames = ["메토트렉세이트", "스테로이드", "유한메토트렉세이트"]
        var detectedName = "알 수 없는 약물"
        for name in drugNames where text.contains(name) {
            detectedName = name
            break
        }
        
        let dosageRegex = #"\d+(?:\.\d+)?(?:mg|정|ml)"#
        let dosage = text.range(of: dosageRegex, options: .regularExpression).map { String(text[$0]) } ?? "1정"
        
        let freqRegex = #"하루\s*\d+회"#
        let frequency = text.range(of: freqRegex, options: .regularExpression).map { String(text[$0]) } ?? "하루 2회"

        scannedMed = Medication(name: detectedName, dosage: dosage, frequency: frequency, time: "아침, 저녁")
        showingAddAlert = true
        showingScanner = false
    }

    func triggerHaptic(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
    
    func triggerNotificationHaptic(type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }

    func scheduleNotification(for med: Medication) {
        let content = UNMutableNotificationContent()
        content.title = "💊 약 복용 알림"
        content.body = "\(med.name)을(를) 복용할 시간이에요."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let request = UNNotificationRequest(identifier: med.id.uuidString, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
    
    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
}

// 2. 개별 약물 행
struct MedicationRow: View {
    let medication: Medication

    var body: some View {
        Button(action: { openHealthKR(name: medication.name) }) {
            HStack {
                Image(systemName: "pill.fill").foregroundColor(.blue).font(.title2)
                VStack(alignment: .leading, spacing: 5) {
                    Text(medication.name).font(.headline).foregroundColor(.primary)
                    Text("\(medication.dosage) | \(medication.frequency)").font(.subheadline).foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "link").font(.caption).foregroundColor(.blue)
            }
            .padding(.vertical, 5)
        }
    }

    func openHealthKR(name: String) {
        let drugDatabase: [String: String] = [
            "메토트렉세이트": "A11A0450A0312",
            "유한메토트렉세이트": "A11A0450A0312"
        ]
        let pureName = name.components(separatedBy: " ").first ?? name
        let urlString: String
        if let drugCode = drugDatabase[pureName] {
            urlString = "https://www.health.kr/searchDrug/result_drug.asp?drug_cd=\(drugCode)"
        } else {
            let encodedName = pureName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            urlString = "https://www.health.kr/searchDrug/search_total_result.asp?show_searchword=\(encodedName)"
        }
        if let url = URL(string: urlString) { UIApplication.shared.open(url) }
    }
}

// 3. 카메라 스캔 뷰
struct ScannerView: UIViewControllerRepresentable {
    var onRecognized: (String) -> Void
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.text()], isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }
    func updateUIViewController(_ uiViewController: DataScannerViewController, context: Context) { }
    func makeCoordinator() -> Coordinator { Coordinator(onRecognized: onRecognized) }
    class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onRecognized: (String) -> Void
        init(onRecognized: @escaping (String) -> Void) { self.onRecognized = onRecognized }
        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case .text(let text) = item { onRecognized(text.transcript) }
        }
    }
}
