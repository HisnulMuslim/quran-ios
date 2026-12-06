//
//  ShareImageTests.swift
//

import AVFoundation
import NoorFont
import NoorUI
import QuranAudio
import QuranKit
import QuranResources
import QuranText
import ReciterService
import SwiftUI
import UIKit
import UIx
import XCTest
@testable import QuranViewFeature

@MainActor
final class ShareImageTests: XCTestCase {
    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        FontName.registerFonts()
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("share_img_test_\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    func testFontRegistrationRepeatedCallsAndRenderingAllFontsAndRatios() {
        for _ in 0..<25 {
            FontName.registerFonts()
        }

        let cardData = AyahCardData(
            suraName: "ಅಲ್-ಫಾತಿಹಾ",
            suraNumber: 1,
            ayahRangeString: "೧–೭",
            referenceText: "ಅಲ್-ಫಾತಿಹಾ : ೧–೭",
            arabicText: "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ ١ الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ ٢",
            translationText: "ಅನಂತ ದಯಾಮಯನೂ ಕರುಣಾಮಯನೂ ಆದ ಅಲ್ಲಾಹನ ನಾಮದಿಂದ.\nಎಲ್ಲ ಪ್ರಶಂಸೆಯೂ ಸಕಲ ಲೋಕಗಳ ಒಡೆಯನಾದ ಅಲ್ಲಾಹನಿಗೆ ಮೀಸಲು.",
            translationTextWithFootnotes: "ಅನಂತ ದಯಾಮಯನೂ ಕರುಣಾಮಯನೂ ಆದ ಅಲ್ಲಾಹನ ನಾಮದಿಂದ.[1]\nಎಲ್ಲ ಪ್ರಶಂಸೆಯೂ ಸಕಲ ಲೋಕಗಳ ಒಡೆಯನಾದ ಅಲ್ಲಾಹನಿಗೆ ಮೀಸಲು.",
            translator: "Hamzah",
            footnotes: ["[1] ಪರಮ ದಯಾಮಯ ಎಂಬ ಅರ್ಥವಿದೆ."],
            ayahSlides: []
        )

        let bgImage = UIGraphicsImageRenderer(size: CGSize(width: 1080, height: 1080)).image { ctx in
            UIColor.systemTeal.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 1080, height: 1080))
        }

        for ratio in AyahCardAspectRatio.allCases {
            for arabicFont in AyahCardArabicFont.allCases {
                let view = AyahShareCardView(
                    data: cardData,
                    theme: arabicFont == .uthmanic ? .customPhoto : .emerald,
                    aspectRatio: ratio,
                    showArabic: true,
                    showTranslation: true,
                    showFootnotes: true,
                    showQRCode: true,
                    showAppURL: true,
                    fontSizeScale: 1.5,
                    textColorScheme: .classicGold,
                    translationTextColorScheme: .pureWhite,
                    arabicFont: arabicFont,
                    translationFont: .notoSerif,
                    photoScale: 1.5,
                    customImage: bgImage,
                    transparentBackground: false,
                    isExport: true
                )
                let image = AyahCardRenderer.render(view: view, targetWidth: 1080, isOpaque: true)
                XCTAssertNotNil(image, "Failed rendering \(ratio.rawValue) with \(arabicFont.rawValue)")
                if let image {
                    XCTAssertEqual(Int(image.size.width * image.scale), 1080)
                    XCTAssertEqual(Int(round(image.size.height * image.scale)), Int(round(ratio.height(for: 1080))))
                    XCTAssertNotNil(image.pngData())
                }
            }
        }
    }

    func testShareViewControllerConfigurationAndSheetInteractionSafety() {
        let quran = Reading.tajweed.quran
        let firstVerse = quran.suras[0].verses[0]

        let shareVC = AyahShareImageViewController(
            verses: [firstVerse],
            databasesURL: tempDir,
            quranFileURL: QuranResources.quranUthmaniV2Database,
            appHost: URL(string: "https://quran-files.hisnulmuslimdua.com/")!,
            isVideoMode: false
        )
        if let sheet = shareVC.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.prefersScrollingExpandsWhenScrolledToEdge = false
            XCTAssertFalse(sheet.prefersScrollingExpandsWhenScrolledToEdge)
            XCTAssertEqual(sheet.detents, [.large()])
        }

        shareVC.loadViewIfNeeded()
        shareVC.view.frame = CGRect(x: 0, y: 0, width: 440, height: 956)
        shareVC.view.layoutIfNeeded()
        XCTAssertNotNil(shareVC.view)
    }

    func testShareViewModelLoadRenderAndGuards() async throws {
        let quran = Reading.tajweed.quran
        let verses = Array(quran.suras[0].verses.prefix(3))

        let vm = AyahShareImageViewModel(
            verses: verses,
            databasesURL: tempDir,
            quranFileURL: QuranResources.quranUthmaniV2Database,
            appHost: URL(string: "https://quran-files.hisnulmuslimdua.com/")!,
            isVideoMode: false
        )
        await vm.loadData()

        XCTAssertFalse(vm.isLoading)
        XCTAssertNotNil(vm.cardData)
        XCTAssertEqual(vm.cardData?.suraNumber, 1)

        // Generate export images in all aspect ratios
        for ratio in AyahCardAspectRatio.allCases {
            vm.selectedAspectRatio = ratio
            let exported = vm.generateExportImage()
            XCTAssertNotNil(exported)
            if let exported {
                let url = AyahCardRenderer.saveToTemporaryFile(image: exported, fileName: "test_\(ratio.shortLabel.replacingOccurrences(of: ":", with: "_")).png")
                XCTAssertNotNil(url)
            }
        }

        // Calling share from an unattached view controller must safely no-op and reset isExporting
        let detachedVC = UIViewController()
        vm.share(from: detachedVC, sourceView: nil)
        XCTAssertFalse(vm.isExporting)

        // Cached image check should reflect existence without full JPEG decoding crash
        let fakeItem = RemoteAyahBackgroundItem(
            id: "missing_bg_check",
            name: "Test",
            nameKn: nil,
            nameAr: nil,
            thumbnailUrl: "https://example.com/t.jpg",
            imageUrl: "https://example.com/f.jpg",
            type: "image",
            videoUrl: nil,
            durationSec: nil,
            sizeBytes: nil
        )
        XCTAssertFalse(vm.isPhotoDownloaded(fakeItem))
    }

    func testRemoteCatalogDecodingAndAtomicChecks() throws {
        let json = """
        {
          "version": 8,
          "backgrounds": [
            {
              "id": "bg_test",
              "name": "Test BG",
              "nameKn": "ಟೆಸ್ಟ್",
              "thumbnailUrl": "https://example.com/t.jpg",
              "imageUrl": "https://example.com/f.jpg"
            }
          ],
          "videos": [
            {
              "id": "vid_test",
              "name": "Test Video",
              "thumbnailUrl": "https://example.com/vt.jpg",
              "videoUrl": "https://example.com/v.mp4",
              "durationSec": 10.0
            }
          ]
        }
        """
        let catalog = try JSONDecoder().decode(RemoteAyahBackgroundCatalog.self, from: Data(json.utf8))
        XCTAssertEqual(catalog.backgrounds.count, 1)
        XCTAssertEqual(catalog.videos?.count, 1)
        XCTAssertEqual(catalog.allItems.count, 2)
        XCTAssertFalse(catalog.backgrounds[0].isVideo)
        XCTAssertTrue(catalog.videos?[0].isVideo ?? false)

        // Verify opaque = false video overlay render and canvas guard at 9:16
        let overlayCard = AyahShareCardView(
            data: AyahCardData(
                suraName: "ಅಲ್-ಫಾತಿಹಾ",
                suraNumber: 1,
                ayahRangeString: "1",
                referenceText: "1:1",
                arabicText: "بِسْمِ اللَّهِ ١",
                translationText: "In the name of Allah.",
                translator: nil
            ),
            theme: .emerald,
            aspectRatio: .story,
            photoScale: 2.0,
            transparentBackground: true,
            exportWidth: 720,
            isExport: true
        )
        let overlayImage = AyahCardRenderer.render(view: overlayCard, targetWidth: 720, isOpaque: false)
        XCTAssertNotNil(overlayImage)
        XCTAssertFalse(RemoteBackgroundService.shared.hasCachedImage(for: "non_existent_\(UUID().uuidString)"))

        // Verify opaque corner pixels on image export (square edges, zero rounded corner cutout)
        let squareImageCard = AyahShareCardView(
            data: overlayCard.data,
            theme: .emerald,
            aspectRatio: .square,
            transparentBackground: false,
            exportWidth: 330,
            isExport: true
        )
        let renderedSquare = AyahCardRenderer.render(view: squareImageCard, targetWidth: 330, isOpaque: false)
        XCTAssertNotNil(renderedSquare)
        if let cg = renderedSquare?.cgImage,
           let providerData = cg.dataProvider?.data,
           let bytes = CFDataGetBytePtr(providerData) {
            let alphaInfo = cg.alphaInfo
            let bpp = cg.bitsPerPixel / 8
            if bpp == 4 && (alphaInfo == .premultipliedLast || alphaInfo == .last) {
                XCTAssertEqual(bytes[3], 255)
            } else if bpp == 4 && (alphaInfo == .premultipliedFirst || alphaInfo == .first) {
                XCTAssertEqual(bytes[0], 255)
            }
        }
    }

    func testAdaptiveVideoQualitySelectionForPhonesMacsAndLongDurations() {
        // 4 GB+ iPhone / 8 GB+ Apple Silicon MacBook -> 1080p @ 6.2 Mbps
        let modernProfile = AyahVideoExporter.selectQualityProfile(
            hasVideoBackground: true,
            estimatedDurationSec: 20,
            physicalMemoryBytes: 8_000_000_000
        )
        XCTAssertEqual(modernProfile, AyahVideoQualityProfile(exportWidth: 1080, videoBitrate: 6_200_000))

        // Older < 4 GB device -> 720p @ 4.5 Mbps
        let olderProfile = AyahVideoExporter.selectQualityProfile(
            hasVideoBackground: true,
            estimatedDurationSec: 20,
            physicalMemoryBytes: 2_000_000_000
        )
        XCTAssertEqual(olderProfile, AyahVideoQualityProfile(exportWidth: 720, videoBitrate: 4_500_000))

        // Ultra-long 120s clip stays safely under ~55 MB ceiling by stepping to 720p
        let longClipProfile = AyahVideoExporter.selectQualityProfile(
            hasVideoBackground: true,
            estimatedDurationSec: 120,
            physicalMemoryBytes: 16_000_000_000
        )
        XCTAssertEqual(longClipProfile.exportWidth, 720)
        XCTAssertLessThan(longClipProfile.videoBitrate, 3_600_000)

        // Photo/solid background always stays 1080p unless explicitly set to Standard 720p
        let staticProfile = AyahVideoExporter.selectQualityProfile(
            hasVideoBackground: false,
            estimatedDurationSec: 20,
            physicalMemoryBytes: 2_000_000_000
        )
        XCTAssertEqual(staticProfile, AyahVideoQualityProfile(exportWidth: 1080, videoBitrate: 2_400_000))

        // Explicit 2-choice override: Standard 720p vs High 1080p
        let forced720p = AyahVideoExporter.selectQualityProfile(
            hasVideoBackground: true,
            estimatedDurationSec: 20,
            physicalMemoryBytes: 16_000_000_000,
            preferredQuality: .standard720p
        )
        XCTAssertEqual(forced720p, AyahVideoQualityProfile(exportWidth: 720, videoBitrate: 4_500_000))

        let forced1080p = AyahVideoExporter.selectQualityProfile(
            hasVideoBackground: true,
            estimatedDurationSec: 20,
            physicalMemoryBytes: 2_000_000_000,
            preferredQuality: .high1080p
        )
        XCTAssertEqual(forced1080p, AyahVideoQualityProfile(exportWidth: 1080, videoBitrate: 6_200_000))

        // HD catalog metadata & formatted size label
        let hdItem = RemoteAyahBackgroundItem(
            id: "hd_clip",
            name: "HD Mosque",
            thumbnailUrl: "https://example.com/t.jpg",
            videoUrl: "https://example.com/v_hd.mp4",
            sizeBytes: 5_400_000,
            resolution: "1080p"
        )
        let sdItem = RemoteAyahBackgroundItem(
            id: "sd_clip",
            name: "Clouds",
            thumbnailUrl: "https://example.com/t2.jpg",
            videoUrl: "https://example.com/v.mp4",
            sizeBytes: 2_680_000
        )
        XCTAssertTrue(hdItem.isHdVideo)
        XCTAssertEqual(hdItem.formattedSizeLabel, "5.4 MB")
        XCTAssertFalse(sdItem.isHdVideo)
        XCTAssertEqual(sdItem.formattedSizeLabel, "2.7 MB")
    }

    func testShareViewControllerTracksDarkAppearanceAndQuietTheme() {
        let originalAppearance = ThemeService.shared.appearanceMode
        let originalStyle = ThemeService.shared.themeStyle
        defer {
            ThemeService.shared.appearanceMode = originalAppearance
            ThemeService.shared.themeStyle = originalStyle
        }

        let quran = Reading.tajweed.quran
        let firstVerse = quran.suras[0].verses[0]

        ThemeService.shared.themeStyle = .paper
        ThemeService.shared.appearanceMode = .light

        let imageVC = AyahShareImageViewController(
            verses: [firstVerse],
            databasesURL: tempDir,
            quranFileURL: QuranResources.quranUthmaniV2Database,
            appHost: URL(string: "https://quran-files.hisnulmuslimdua.com/")!,
            isVideoMode: false
        )
        let videoVC = AyahShareImageViewController(
            verses: [firstVerse],
            databasesURL: tempDir,
            quranFileURL: QuranResources.quranUthmaniV2Database,
            appHost: URL(string: "https://quran-files.hisnulmuslimdua.com/")!,
            isVideoMode: true
        )
        imageVC.loadViewIfNeeded()
        videoVC.loadViewIfNeeded()

        XCTAssertEqual(imageVC.overrideUserInterfaceStyle, .light)
        XCTAssertEqual(videoVC.overrideUserInterfaceStyle, .light)

        ThemeService.shared.appearanceMode = .dark
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(imageVC.overrideUserInterfaceStyle, .dark)
        XCTAssertEqual(videoVC.overrideUserInterfaceStyle, .dark)
        XCTAssertEqual(imageVC.traitCollection.userInterfaceStyle, .dark)
        XCTAssertEqual(videoVC.traitCollection.userInterfaceStyle, .dark)

        // Quiet reading theme also forces dark UI even if appearance mode is .light
        ThemeService.shared.appearanceMode = .light
        ThemeService.shared.themeStyle = .quiet
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(imageVC.overrideUserInterfaceStyle, .dark)
        XCTAssertEqual(videoVC.overrideUserInterfaceStyle, .dark)
    }

    func testStandardizedExportFileNameAcrossSingleRangeAndFallback() {
        XCTAssertEqual(
            AyahCardRenderer.standardizedExportFileName(
                fileExtension: "png",
                startSura: 3,
                startAyah: 173,
                endSura: 3,
                endAyah: 173,
                timestampMs: 1_795_451_234_567
            ),
            "AlQuranStudio_3_173_1795451234567.png"
        )
        XCTAssertEqual(
            AyahCardRenderer.standardizedExportFileName(
                fileExtension: ".MP4",
                startSura: 110,
                startAyah: 1,
                endSura: 110,
                endAyah: 3,
                timestampMs: 1_795_451_234_567
            ),
            "AlQuranStudio_110_1-3_1795451234567.mp4"
        )
        XCTAssertEqual(
            AyahCardRenderer.standardizedExportFileName(
                fileExtension: "png",
                startSura: 2,
                startAyah: 285,
                endSura: 3,
                endAyah: 2,
                timestampMs: 1_795_451_234_567
            ),
            "AlQuranStudio_2_285-3_2_1795451234567.png"
        )
        XCTAssertEqual(
            AyahCardRenderer.standardizedExportFileName(
                fileExtension: "mp4",
                timestampMs: 1_795_451_234_567
            ),
            "AlQuranStudio_Ayah_1795451234567.mp4"
        )

        let tinyImage = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        let defaultSavedURL = AyahCardRenderer.saveToTemporaryFile(image: tinyImage)
        XCTAssertNotNil(defaultSavedURL)
        XCTAssertTrue(defaultSavedURL?.lastPathComponent.hasPrefix("AlQuranStudio_Ayah_") == true)
        XCTAssertEqual(defaultSavedURL?.pathExtension, "png")
        if let defaultSavedURL {
            try? FileManager.default.removeItem(at: defaultSavedURL)
        }
    }

    func testBackgroundTintScalesScrimOpacitiesAndDarkensCardRender() {
        let clearStops = AyahShareCardView.resolvedBackgroundScrimOpacities(for: 0.0)
        let defaultStops = AyahShareCardView.resolvedBackgroundScrimOpacities(for: 0.5)
        let darkStops = AyahShareCardView.resolvedBackgroundScrimOpacities(for: 1.0)

        XCTAssertEqual(clearStops.mid, 0.0, accuracy: 0.001)
        XCTAssertGreaterThan(defaultStops.mid, clearStops.mid)
        XCTAssertGreaterThan(darkStops.mid, defaultStops.mid)
        XCTAssertGreaterThanOrEqual(darkStops.mid, 0.85)

        let whiteImage = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 100)).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        }
        let blankData = AyahCardData(
            suraName: "",
            suraNumber: 1,
            ayahRangeString: "1",
            referenceText: "",
            arabicText: "",
            translationText: "",
            translator: nil
        )
        let lightCard = AyahShareCardView(
            data: blankData,
            theme: .customPhoto,
            aspectRatio: .square,
            showArabic: false,
            showTranslation: false,
            backgroundTint: 0.0,
            customImage: whiteImage,
            exportWidth: 200,
            isExport: true
        )
        let darkCard = AyahShareCardView(
            data: blankData,
            theme: .customPhoto,
            aspectRatio: .square,
            showArabic: false,
            showTranslation: false,
            backgroundTint: 1.0,
            customImage: whiteImage,
            exportWidth: 200,
            isExport: true
        )

        let lightRendered = AyahCardRenderer.render(view: lightCard, targetWidth: 200, isOpaque: true)
        let darkRendered = AyahCardRenderer.render(view: darkCard, targetWidth: 200, isOpaque: true)
        XCTAssertNotNil(lightRendered)
        XCTAssertNotNil(darkRendered)

        func centerRedByte(_ image: UIImage?) -> UInt8? {
            guard let cg = image?.cgImage,
                  let data = cg.dataProvider?.data,
                  let ptr = CFDataGetBytePtr(data) else { return nil }
            let offset = (cg.height / 2) * cg.bytesPerRow + (cg.width / 2) * (cg.bitsPerPixel / 8)
            return ptr[offset]
        }

        if let lightByte = centerRedByte(lightRendered), let darkByte = centerRedByte(darkRendered) {
            XCTAssertGreaterThan(lightByte, 230)
            XCTAssertLessThan(darkByte, 45)
        } else {
            XCTFail("Expected readable CGImage pixel buffers for tint comparison")
        }
    }

    func testShareVideoPreviewAutoPlayPolicyAndMutePersistence() {
        XCTAssertTrue(
            AyahVideoExporter.shouldAutoPlayShareVideo(
                isCachedLocally: true,
                isGapless: true,
                suras: [2],
                ayahCount: 1
            )
        )
        XCTAssertFalse(
            AyahVideoExporter.shouldAutoPlayShareVideo(
                isCachedLocally: false,
                isGapless: true,
                suras: [2],
                ayahCount: 1
            )
        )
        XCTAssertTrue(
            AyahVideoExporter.shouldAutoPlayShareVideo(
                isCachedLocally: false,
                isGapless: true,
                suras: [1],
                ayahCount: 7
            )
        )
        XCTAssertTrue(
            AyahVideoExporter.shouldAutoPlayShareVideo(
                isCachedLocally: false,
                isGapless: true,
                suras: [112],
                ayahCount: 4
            )
        )
        XCTAssertTrue(
            AyahVideoExporter.shouldAutoPlayShareVideo(
                isCachedLocally: false,
                isGapless: false,
                suras: [2],
                ayahCount: 3
            )
        )
        XCTAssertFalse(
            AyahVideoExporter.shouldAutoPlayShareVideo(
                isCachedLocally: false,
                isGapless: false,
                suras: [2],
                ayahCount: 5
            )
        )

        XCTAssertEqual(
            AyahShareImageViewModel.resolvedAudioSessionCategory(isAutoPlay: true, isMuted: false),
            .soloAmbient
        )
        XCTAssertEqual(
            AyahShareImageViewModel.resolvedAudioSessionCategory(isAutoPlay: false, isMuted: false),
            .playback
        )
        XCTAssertEqual(
            AyahShareImageViewModel.resolvedAudioSessionCategory(isAutoPlay: true, isMuted: true),
            .ambient
        )
        XCTAssertEqual(
            AyahShareImageViewModel.resolvedAudioSessionCategory(isAutoPlay: false, isMuted: true),
            .ambient
        )

        let suiteName = "ShareImagePreviewTest_\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let quran = Reading.tajweed.quran
        let verses = [quran.suras[0].verses[0]]
        let vm1 = AyahShareImageViewModel(
            verses: verses,
            databasesURL: tempDir,
            quranFileURL: QuranResources.quranUthmaniV2Database,
            isVideoMode: true,
            userDefaults: isolatedDefaults
        )
        XCTAssertFalse(vm1.isPreviewMuted)
        vm1.togglePreviewMute()
        XCTAssertTrue(vm1.isPreviewMuted)

        let vm2 = AyahShareImageViewModel(
            verses: verses,
            databasesURL: tempDir,
            quranFileURL: QuranResources.quranUthmaniV2Database,
            isVideoMode: true,
            userDefaults: isolatedDefaults
        )
        XCTAssertTrue(vm2.isPreviewMuted)
        // Explicit Play tap unmutes saved mute preference
        vm2.toggleAudioPreview()
        XCTAssertFalse(vm2.isPreviewMuted)
        XCTAssertFalse(isolatedDefaults.bool(forKey: AyahShareImageViewModel.previewMutedDefaultsKey))
        vm2.stopAudioPreview()
        XCTAssertFalse(vm2.isLoadingAudioPreview)
        XCTAssertFalse(vm2.isPlayingAudioPreview)
    }

    func testRemoteBackgroundServiceHonorsCacheTtlHoursAndForceRefresh() async throws {
        final class FakeClock: @unchecked Sendable {
            var now = Date(timeIntervalSince1970: 1_700_000_000)
        }
        final class Counter: @unchecked Sendable {
            var count = 0
        }

        let clock = FakeClock()
        let counter = Counter()
        let serviceDir = tempDir.appendingPathComponent("bg_ttl_test", isDirectory: true)
        let primaryURL = URL(string: "https://example.com/data/api/backgrounds.json")!
        let fallbackURL = URL(string: "https://example.com/data/api-test/backgrounds.json")!
        let json = """
        {
          "version": 13,
          "cacheTtlHours": 2,
          "backgrounds": [
            {
              "id": "bg_ttl_item",
              "name": "TTL Item",
              "thumbnailUrl": "https://example.com/thumb.jpg",
              "imageUrl": "https://example.com/full.jpg"
            }
          ],
          "videos": []
        }
        """

        let service = RemoteBackgroundService(
            cacheDirectory: serviceDir,
            primaryCatalogURL: primaryURL,
            fallbackCatalogURL: fallbackURL,
            dataLoader: { req in
                counter.count += 1
                let response = HTTPURLResponse(
                    url: req.url ?? primaryURL,
                    statusCode: 200,
                    httpVersion: "HTTP/1.1",
                    headerFields: nil
                )!
                return (Data(json.utf8), response)
            },
            nowProvider: { clock.now }
        )

        let items1 = try await service.fetchCatalog(forceRefresh: false)
        XCTAssertEqual(items1.count, 1)
        XCTAssertEqual(counter.count, 1)
        XCTAssertFalse(service.shouldAutoFetch())

        // Within 2h TTL -> skips network
        clock.now = clock.now.addingTimeInterval(3_600)
        let items2 = try await service.fetchCatalog(forceRefresh: false)
        XCTAssertEqual(items2.count, 1)
        XCTAssertEqual(counter.count, 1)

        // Past 2h TTL -> refreshes automatically
        clock.now = clock.now.addingTimeInterval(3_601)
        let items3 = try await service.fetchCatalog(forceRefresh: false)
        XCTAssertEqual(items3.count, 1)
        XCTAssertEqual(counter.count, 2)

        // Manual forceRefresh bypasses cooldown immediately
        _ = try await service.fetchCatalog(forceRefresh: true)
        XCTAssertEqual(counter.count, 3)
    }

    func testReciterCustomURLPatternDatabaseZipURLAndDefaultIdFallback() throws {
        let customReciter = Reciter(
            id: 9,
            nameKey: "qari_zahrani",
            directory: "abdulaziz_zahrani",
            audioURL: URL(string: "https://download.quranicaudio.com/qdc/zahrani/murattal/")!,
            audioType: .gapless(databaseName: "abdulaziz_zahrani"),
            hasGaplessAlternative: false,
            category: .arabic,
            customLocalizedName: "Abdulaziz Az-Zahrani",
            audioURLPattern: "https://download.quranicaudio.com/qdc/zahrani/murattal/%d.mp3",
            databaseZipURL: URL(string: "https://cdn.example.com/custom/abdulaziz_zahrani.zip")!
        )
        let firstReciter = Reciter(
            id: 0,
            nameKey: "qari_minshawi",
            directory: "minshawi_murattal",
            audioURL: URL(string: "https://download.quranicaudio.com/quran/minshawi/")!,
            audioType: .gapless(databaseName: "minshawi_murattal"),
            hasGaplessAlternative: false,
            category: .arabic
        )

        let sura2 = try XCTUnwrap(Quran.hafsMadani1405.suras.first(where: { $0.suraNumber == 2 }))
        XCTAssertEqual(
            customReciter.remoteURL(sura: sura2).absoluteString,
            "https://download.quranicaudio.com/qdc/zahrani/murattal/2.mp3"
        )
        XCTAssertEqual(
            customReciter.databaseRemoteURL(baseURL: URL(string: "https://fallback.example.com")!)?.absoluteString,
            "https://cdn.example.com/custom/abdulaziz_zahrani.zip"
        )

        let previousSelected = ReciterPreferences.shared.lastSelectedReciterId
        defer { ReciterPreferences.shared.lastSelectedReciterId = previousSelected }

        ReciterPreferences.shared.lastSelectedReciterId = 41
        let exporter = AyahVideoExporter(appHost: URL(string: "https://quran-files.hisnulmuslimdua.com/")!)
        let options = [
            AyahReciterOption(id: firstReciter.id, name: firstReciter.localizedName, isGapped: false, reciter: firstReciter),
            AyahReciterOption(id: customReciter.id, name: customReciter.localizedName, isGapped: false, reciter: customReciter),
        ]
        XCTAssertEqual(exporter.getDefaultReciterId(from: options), 9)
    }
}
