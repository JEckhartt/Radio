# Radio België

Native iPhone-app (SwiftUI, iOS 17+) met de Belgische radiozenders: VRT, RTBF, BRF, Qmusic, Joe, Willy, Nostalgie, NRJ, Bel RTL, Radio Contact en honderden lokale en online zenders.

- Speelt door op de achtergrond, met bediening op het vergrendelscherm
- Toont artiest en titel als de zender die meestuurt
- Zoeken, filteren op taal en genre, favorieten
- Herverbindt vanzelf en schakelt over op een reservestream
- CarPlay

## Starten

Open `Radio.xcodeproj` in Xcode 16 of nieuwer, kies een iPhone-simulator en druk op ⌘R.

Op een echt toestel: kies eerst je team onder *Radio → Signing & Capabilities*. Een gratis Apple-account volstaat (de app verloopt dan na zeven dagen). Is de bundle-ID bezet, kies dan een eigen.

Zonder Mac: [download de IPA](https://github.com/JEckhartt/Radio/releases/latest/download/Radio-Belgie.ipa) en onderteken hem met je eigen sideload-dienst. GitHub maakt een nieuwe als `[release]` in de commitboodschap staat.

## CarPlay

In de simulator werkt CarPlay meteen: *I/O → External Displays → CarPlay*.

In een echte auto is toestemming van Apple nodig:

1. Vraag met een betaald developeraccount de *CarPlay Audio App*-entitlement aan via <https://developer.apple.com/contact/carplay/>.
2. Maak een provisioning profile met die entitlement.
3. Zet in de build settings `CODE_SIGN_ENTITLEMENTS` op `Config/CarPlay.entitlements` voor alle SDK's. Nu geldt dat enkel voor de simulator, omdat signeren voor een toestel anders mislukt.

## Waar de zenders vandaan komen

| Bron | Wat |
| --- | --- |
| `curated.json` | De grote zenders en hun themakanalen, met de hand samengesteld |
| [radio-browser.info](https://www.radio-browser.info) | Al de rest; de app ververst die lijst hoogstens één keer per dag |
| `snapshot.json` | Meegeleverde kopie daarvan, voor de eerste start en zonder netwerk |
| `languages.json` | Taal van zenders waar de database die niet kent |

Logo's zitten niet in deze repo: `curated.json` verwijst ernaar en de app laadt ze zelf in. Ze blijven eigendom van de zenders.

De lijsten staan in `Packages/RadioCore/Sources/RadioCore/Resources`. `CatalogBuilder` voegt ze samen en ontdubbelt.

```sh
python3 Tools/check_streams.py    # werken alle streams en logo's uit curated.json nog?
python3 Tools/update_snapshot.py  # ververs snapshot.json
swift test --package-path Packages/RadioCore
```
