//
//  AyahShareImageViewController.swift
//  Quran
//
//  Created for Kannada Quran App.
//

import Combine
import NoorUI
import QuranKit
import SwiftUI
import UIKit

public final class AyahShareImageViewController: UIHostingController<AnyView> {
    private var cancellables: Set<AnyCancellable> = []

    public init(
        verses: [AyahNumber],
        databasesURL: URL,
        quranFileURL: URL,
        appHost: URL = URL(string: "https://quran-files.hisnulmuslimdua.com/")!,
        isVideoMode: Bool = false,
        initialReciterId: Int? = nil,
        initialBackgroundId: String? = nil,
        onVideoExported: ((URL) -> Void)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        let viewModel = AyahShareImageViewModel(
            verses: verses,
            databasesURL: databasesURL,
            quranFileURL: quranFileURL,
            appHost: appHost,
            isVideoMode: isVideoMode,
            initialReciterId: initialReciterId,
            initialBackgroundId: initialBackgroundId
        )
        viewModel.onVideoExported = onVideoExported

        var dismissHandler: (() -> Void)?
        let rootView = AnyView(
            AyahShareImageView(
                viewModel: viewModel,
                onDismiss: {
                    dismissHandler?()
                }
            )
            .populateThemeStyle()
            .appearanceModeColorSchema()
            .themedColorScheme()
        )
        super.init(rootView: rootView)

        modalPresentationStyle = .pageSheet
        preferredContentSize = CGSize(width: 920, height: 760)
        overrideUserInterfaceStyle = ThemeService.shared.userInterfaceStyle

        viewModel.onRequestDismiss = { dismissHandler?() }
        dismissHandler = { [weak self] in
            self?.dismiss(animated: true) {
                onDismiss?()
            }
        }
    }

    @available(*, unavailable)
    @MainActor
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override public func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        overrideUserInterfaceStyle = ThemeService.shared.userInterfaceStyle

        ThemeService.shared.appearanceModePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.overrideUserInterfaceStyle = ThemeService.shared.userInterfaceStyle
            }
            .store(in: &cancellables)

        ThemeService.shared.themeStylePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.overrideUserInterfaceStyle = ThemeService.shared.userInterfaceStyle
            }
            .store(in: &cancellables)
    }
}
