//
//  Reciter+Localization.swift
//
//
//  Created by Mohamed Afifi on 2023-06-04.
//

import Localization
import QuranAudio

extension Reciter {
    public var localizedName: String {
        if let customLocalizedName, !customLocalizedName.isEmpty {
            return customLocalizedName
        }
        return l(nameKey, table: .readers)
    }
}
