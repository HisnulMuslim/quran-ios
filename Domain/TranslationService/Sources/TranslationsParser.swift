//
//  TranslationsParser.swift
//  Quran
//
//  Created by Mohamed Afifi on 2/23/17.
//

import Foundation
import QuranText

protocol TranslationsParser {
    func parse(_ data: Data) throws -> [Translation]
    func parseResponse(_ data: Data) throws -> TranslationsResponse
}

extension TranslationsParser {
    func parseResponse(_ data: Data) throws -> TranslationsResponse {
        let translations = try parse(data)
        return TranslationsResponse(data: translations.map {
            TranslationResponse(
                id: $0.id,
                displayName: $0.displayName,
                translator: $0.translator,
                translatorForeign: $0.translatorForeign,
                fileUrl: $0.fileURL,
                fileName: $0.fileName,
                languageCode: $0.languageCode,
                currentVersion: $0.version
            )
        })
    }
}

struct JSONTranslationsParser: TranslationsParser {
    func parse(_ data: Data) throws -> [Translation] {
        let decodedResponse = try parseResponse(data)
        return decodedResponse.data.map { Translation($0) }
    }

    func parseResponse(_ data: Data) throws -> TranslationsResponse {
        let decoder = JSONDecoder()
        return try decoder.decode(TranslationsResponse.self, from: data)
    }
}

struct TranslationsResponse: Codable {
    let data: [TranslationResponse]
    let cacheTtlHours: Int?

    var translations: [Translation] {
        data.map { Translation($0) }
    }

    init(data: [TranslationResponse], cacheTtlHours: Int? = nil) {
        self.data = data
        self.cacheTtlHours = cacheTtlHours
    }
}

struct TranslationResponse: Codable {
    let id: Int
    let displayName: String
    let translator: String?
    let translatorForeign: String?
    let fileUrl: URL
    let fileName: String
    let languageCode: String
    let currentVersion: Int
}

private extension Translation {
    init(_ response: TranslationResponse) {
        self.init(
            id: response.id,
            displayName: response.displayName,
            translator: response.translator,
            translatorForeign: response.translatorForeign,
            fileURL: response.fileUrl,
            fileName: response.fileName,
            languageCode: response.languageCode,
            version: response.currentVersion,
            installedVersion: nil
        )
    }
}
