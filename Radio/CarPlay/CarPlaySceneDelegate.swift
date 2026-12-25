import CarPlay
import Observation
import RadioCore

final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private let services = Services.shared
    private var interface: CPInterfaceController?

    private let favoritesTab = CPListTemplate(title: "Favorieten", sections: [])
    private let featuredTab = CPListTemplate(title: "Grote zenders", sections: [])
    private let communityTab = CPListTemplate(title: "Lokaal", sections: [])
    private lazy var tabs: [CPListTemplate] = [favoritesTab, featuredTab, communityTab]

    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController) {
        interface = interfaceController
        favoritesTab.tabImage = UIImage(systemName: "heart.fill")
        featuredTab.tabImage = UIImage(systemName: "antenna.radiowaves.left.and.right")
        communityTab.tabImage = UIImage(systemName: "mappin.and.ellipse")
        favoritesTab.emptyViewTitleVariants = ["Nog geen favorieten"]
        favoritesTab.emptyViewSubtitleVariants = ["Voeg ze toe met het hartje op je iPhone."]
        interfaceController.setRootTemplate(CPTabBarTemplate(templates: tabs), animated: false, completion: nil)

        observeLists()
        observePlayback()
        // De auto kan de app starten zonder dat het telefoonscherm ooit opent.
        Task { await services.start() }
    }

    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        interface = nil
    }

    // MARK: - Lijsten

    private func observeLists() {
        guard interface != nil else { return }
        withObservationTracking {
            let catalog = services.catalog
            favoritesTab.updateSections([section(services.favorites.stations)])
            featuredTab.updateSections([section(catalog.featured)])
            // CarPlay beperkt de lijstlengte; per taal blijft alles bereikbaar.
            communityTab.updateSections([CPListSection(items: languageItems(catalog.community))])
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeLists() }
        }
        markPlaying()
    }

    private func languageItems(_ stations: [Station]) -> [CPListItem] {
        let groups = Language.allCases.map { language in
            (language.label, stations.filter { $0.languages.contains(language) })
        } + [("Overige", stations.filter(\.languages.isEmpty))]
        return groups.filter { !$0.1.isEmpty }.map { title, stations in
            let item = CPListItem(text: title, detailText: "\(stations.count) zenders")
            item.accessoryType = .disclosureIndicator
            item.handler = { [weak self] _, done in
                self?.showAlphabet(title, stations)
                done()
            }
            return item
        }
    }

    /// Knipt een lange lijst in stukken die in de auto passen, bv. "Radio A – Radio M".
    private func showAlphabet(_ title: String, _ stations: [Station]) {
        let limit = max(1, Int(CPListTemplate.maximumItemCount))
        guard stations.count > limit else {
            push(CPListTemplate(title: title, sections: [section(stations)]))
            return
        }
        let size = max(limit, Int((Double(stations.count) / Double(limit)).rounded(.up)))
        let items = stride(from: 0, to: stations.count, by: size).map { start -> CPListItem in
            let part = Array(stations[start..<min(start + size, stations.count)])
            let item = CPListItem(text: "\(part[0].name) – \(part[part.count - 1].name)", detailText: nil)
            item.accessoryType = .disclosureIndicator
            item.handler = { [weak self] _, done in
                self?.showAlphabet(title, part)
                done()
            }
            return item
        }
        push(CPListTemplate(title: title, sections: [CPListSection(items: items)]))
    }

    private func section(_ stations: [Station]) -> CPListSection {
        let visible = stations.prefix(Int(CPListTemplate.maximumItemCount))
        return CPListSection(items: visible.map { station in
            let side = CPListItem.maximumImageSize.width
            let item = CPListItem(text: station.name, detailText: station.subtitle,
                                  image: StationArtwork.cachedLogo(for: station).map { StationArtwork.framed($0, side: side * 3) }
                                      ?? StationArtwork.tile(for: station, side: side))
            if StationArtwork.cachedLogo(for: station) == nil, station.artworkURL != nil {
                Task { [weak item] in
                    guard let logo = await StationArtwork.logo(for: station) else { return }
                    item?.setImage(StationArtwork.framed(logo, side: side * 3))
                }
            }
            item.userInfo = station.id
            item.playingIndicatorLocation = .trailing
            item.handler = { [weak self] _, done in
                self?.services.player.play(station, in: stations)
                self?.showNowPlaying()
                done()
            }
            return item
        })
    }

    private func push(_ template: CPTemplate) {
        interface?.pushTemplate(template, animated: true, completion: nil)
    }

    private func showNowPlaying() {
        guard let interface, interface.topTemplate !== CPNowPlayingTemplate.shared else { return }
        push(CPNowPlayingTemplate.shared)
    }

    // MARK: - Nu speelt

    private func observePlayback() {
        guard interface != nil else { return }
        withObservationTracking {
            let station = services.player.station
            let isFavorite = station.map(services.favorites.contains) ?? false
            _ = services.player.state
            let heart = UIImage(systemName: isFavorite ? "heart.fill" : "heart") ?? UIImage()
            CPNowPlayingTemplate.shared.updateNowPlayingButtons([
                CPNowPlayingImageButton(image: heart) { [weak self] _ in
                    guard let self, let station = services.player.station else { return }
                    services.favorites.toggle(station)
                },
            ])
        } onChange: { [weak self] in
            Task { @MainActor in self?.observePlayback() }
        }
        markPlaying()
    }

    private func markPlaying() {
        let current = services.player.isActive ? services.player.station?.id : nil
        for case let item as CPListItem in tabs.flatMap(\.sections).flatMap(\.items) {
            item.isPlaying = current != nil && item.userInfo as? String == current
        }
    }
}
