import Foundation

extension Station {
    /// Voor onder een cover: het logo toont al dat het om Studio Brussel gaat.
    public var shortName: String {
        let prefix = "Studio Brussel "
        return name.hasPrefix(prefix) ? String(name.dropFirst(prefix.count)) : name
    }
}

/// Een horizontale rij op het startscherm, met de hand samengesteld.
public struct Shelf: Identifiable, Sendable {
    public let title: String
    public let stationIDs: [String]
    public var id: String { title }

    public static let home: [Shelf] = [
        Shelf("Vlaamse zenders", "vrt-stubru vrt-mnm dpg-qmusic vrt-radio1 dpg-joe vrt-radio2-ant dpg-willy vrt-klara nostalgie-vl nrj-vl topradio"),
        Shelf("Meer Studio Brussel", "vrt-tijdloze vrt-vuurland vrt-untz vrt-gitaren vrt-jarennul"),
        Shelf("Franstalige zenders", "rtbf-classic21 contact rtbf-tipik rtbf-lapremiere nrj-fr belrtl rtbf-viva-bxl nostalgie-fr rtbf-musiq3 funradio rtbf-tarmac cherie mint rtbf-jam rtbf-vivaplus lnradio bx1"),
        Shelf("Alleen maar hits", "vrt-mnmhits dpg-fout dpg-allstars dpg-joe8090 dpg-joegold nostalgie-plus vrt-r1classics dpg-classx vrt-ketnet"),
        Shelf("Dansen", "owr vrt-untz topradio versuz topretro funradio"),
        Shelf("Even rustig", "vrt-relax vrt-continuo dpg-joeeasy vrt-vuurland vrt-unwind vrt-klara"),
        Shelf("Nederlandstalig", "dpg-joell vrt-benebene vrt-bene"),
        Shelf("Nieuws en praat", "vrt-nws vrt-radio1 rtbf-lapremiere lnradio belrtl bx1 brf1"),
        Shelf("Radio 2 in je streek", "vrt-radio2-ant vrt-radio2-lim vrt-radio2-ovl vrt-radio2-vlb vrt-radio2-wvl"),
        Shelf("VivaCité in je streek", "rtbf-viva-bxl rtbf-viva-liege rtbf-viva-namur rtbf-viva-charleroi rtbf-viva-hainaut rtbf-viva-lux"),
        Shelf("Duitstalig", "brf1 brf2"),
    ]

    private init(_ title: String, _ ids: String) {
        self.title = title
        stationIDs = ids.split(separator: " ").map(String.init)
    }

    public func stations(in catalog: [String: Station]) -> [Station] { stationIDs.compactMap { catalog[$0] } }
}
