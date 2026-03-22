//
//  ios_medication_appApp.swift
//  ios_medication_app
//
//  Created by 김기헌 on 3/22/26.
//

import SwiftUI
import SwiftData // 1. 데이터 저장을 위해 꼭 필요합니다.

@main
struct ios_medication_appApp: App {
    var body: some Scene {
        WindowGroup {
            // 앱의 메인 화면인 MedicationsView를 실행합니다.
            MedicationsView()
        }
        // 2. Medication 모델을 위한 실제 저장소(Container)를 생성합니다.
        // 이 코드가 있어야 데이터가 휴대폰에 영구적으로 저장됩니다.
        .modelContainer(for: Medication.self)
    }
}
