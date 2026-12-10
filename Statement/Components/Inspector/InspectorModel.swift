//
//  InspectorModel.swift
//  Statement
//
//  Created by Stef Kors on 06/07/2023.
//

import SwiftUI

final class InspectorModel: ObservableObject {
    @Published var sepiaToneIntensity: CGFloat = 0
    @Published var vibranceAmount: CGFloat = 0
    @Published var selectedFilter: CubeData

    let filters: [CubeData] = FilterLibrary.all

    init() {
        self.selectedFilter = FilterLibrary.all[0]
    }

    var settings: EditSettings {
        EditSettings(sepia: sepiaToneIntensity, vibrance: vibranceAmount, filter: selectedFilter)
    }

    func makeEditedImage(ciImage: CIImage) -> CIImage {
        EditPipeline.apply(ciImage, settings: settings)
    }
}
