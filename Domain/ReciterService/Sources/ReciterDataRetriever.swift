//
//  ReciterDataRetriever.swift
//  Quran
//
//  Created by Mohamed Afifi on 4/27/16.
//
//  Quran for iOS is a Quran reading application for iOS.
//  Copyright (C) 2017  Quran.com
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//

import Foundation
import QuranAudio
import SystemDependencies
import Utilities

public struct ReciterDataRetriever: Sendable {
    // MARK: Lifecycle

    public init(
        bundle: SystemBundle = DefaultSystemBundle(),
        catalog: DynamicReciterCatalog? = nil
    ) {
        self.bundle = bundle
        self.catalog = catalog ?? (bundle is DefaultSystemBundle ? .shared : nil)
    }

    // MARK: Public

    public func getReciters() async -> [Reciter] {
        let array = bundle.readArray(resource: "reciters", withExtension: "plist")
        // swiftlint:disable force_cast
        let recitersArray = array as! [NSDictionary]
        let baseReciters: [Reciter] = recitersArray.map { item in
            Reciter(
                id: item["id"] as! Int,
                nameKey: item["name"] as! String,
                directory: item["path"] as! String,
                audioURL: URL(validURL: item["url"] as! String),
                audioType: Self.audioType(item["databaseName"] as! String),
                hasGaplessAlternative: item["hasGaplessAlternative"] as! Bool,
                category: Reciter.Category(rawValue: item["category"] as! String)!
            )
        }
        // swiftlint:enable force_cast

        let reciters = catalog?.applyCachedCatalog(to: baseReciters) ?? baseReciters

        return reciters.filter { reciter in
            !reciter.hasGaplessAlternative || reciter.localFolder().isReachable
        }
        .sorted {
            $0.localizedName.localizedCaseInsensitiveCompare($1.localizedName) == .orderedAscending
        }
    }

    public func resolveSelectedReciter(
        in reciters: [Reciter],
        savedId: Int = ReciterPreferences.shared.lastSelectedReciterId
    ) -> Reciter? {
        if let exact = reciters.first(where: { $0.id == savedId }) {
            return exact
        }
        if let defaultId = getDefaultReciterId(in: reciters),
           let preferred = reciters.first(where: { $0.id == defaultId })
        {
            return preferred
        }
        return reciters.first
    }

    public func getDefaultReciterId(in reciters: [Reciter]) -> Int? {
        if let dynamicDefaultId = catalog?.preferredDefaultReciterId(from: reciters) {
            return dynamicDefaultId
        }
        if reciters.contains(where: { $0.id == 9 }) {
            return 9
        }
        return reciters.first?.id
    }

    // MARK: Private

    private let bundle: SystemBundle
    private let catalog: DynamicReciterCatalog?

    private static func audioType(_ db: String) -> AudioType {
        if db.isEmpty {
            return .gapped
        }
        return .gapless(databaseName: db)
    }
}
