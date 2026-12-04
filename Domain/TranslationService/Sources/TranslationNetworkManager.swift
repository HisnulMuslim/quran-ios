//
//  TranslationNetworkManager.swift
//
//
//  Created by Afifi, Mohamed on 10/30/21.
//

import NetworkSupport
import QuranText

struct TranslationNetworkManager {
    #if DEBUG
        static let path = "/data/api-test/translations.json"
        static let paths = ["/data/api-test/translations.json", "/data/api/translations.json"]
    #else
        static let path = "/data/api/translations.json"
        static let paths = ["/data/api/translations.json"]
    #endif

    let networkManager: NetworkManager
    let parser: TranslationsParser

    func getTranslations() async throws -> [Translation] {
        try await getTranslationsPayload().translations
    }

    func getTranslationsPayload() async throws -> (translations: [Translation], cacheTtlHours: Int?) {
        let data = try await networkManager.requestWithFallbackPaths(Self.paths)
        let response = try parser.parseResponse(data)
        return (response.translations, response.cacheTtlHours)
    }
}
