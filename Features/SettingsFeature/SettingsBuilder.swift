//
//  SettingsBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 3/31/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import AppDependencies
import AudioDownloadsFeature
import Localization
import QuranProfileService
import ReadingSelectorFeature
import SettingsService
import SwiftUI
import TranslationsFeature
import UIKit

@MainActor
public struct SettingsBuilder {
    // MARK: Lifecycle

    /// - Parameter myVideosBuilder: the shared My Videos gallery (from QuranViewFeature), shown as a
    ///   Settings row when provided.
    public init(container: AppDependencies, myVideosBuilder: (() -> UIViewController)? = nil) {
        self.container = container
        self.myVideosBuilder = myVideosBuilder
    }

    // MARK: Public

    public func build(navigationController: UINavigationController) -> UIViewController {
        let viewModel = SettingsRootViewModel(
            analytics: container.analytics,
            reviewService: ReviewService(analytics: container.analytics),
            quranProfileService: QuranProfileService(authenticationClient: container.authenticationClient),
            audioDownloadsBuilder: AudioDownloadsBuilder(container: container),
            translationsListBuilder: TranslationsListBuilder(container: container),
            readingSelectorBuilder: ReadingSelectorBuilder(container: container),
            diagnosticsBuilder: DiagnosticsBuilder(container: container),
            myVideosBuilder: myVideosBuilder,
            navigationController: navigationController
        )
        let view = SettingsRootView(viewModel: viewModel)
        let viewController = UIHostingController(rootView: view)
        viewController.title = lAndroid("menu_settings")
        return viewController
    }

    // MARK: Internal

    let container: AppDependencies
    let myVideosBuilder: (() -> UIViewController)?
}
