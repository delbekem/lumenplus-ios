# lumenplus voor iPhone/iPad: bouwen en publiceren zonder Mac

Bouwroute: broncode in een (private) GitHub-repo → **Codemagic** bouwt op een Mac in de cloud
(gratis: 500 min/maand op M2) → upload naar **App Store Connect** → testen via **TestFlight** op je iPad.

Project: SwiftUI, iOS 16+, iPhone + iPad, bundle ID `be.lumenplus.app`, versie 1.0.0.
Het Xcode-project wordt bij elke build aangemaakt uit `project.yml` (XcodeGen), je hebt dus nooit Xcode nodig.

---

## Stap 1 – Code op GitHub (eenmalig)
1. Maak een gratis account op github.com (als je er nog geen hebt).
2. **New repository** → naam `lumenplus-ios` → **Private** → Create.
3. "uploading an existing file" → sleep de *inhoud* van de map `lumenplus-ios` erin
   (dus `project.yml`, `codemagic.yaml`, map `Lumenplus`, …) → Commit.
   Let op: GitHub verbergt bestanden met een punt (`.gitignore`) soms bij slepen; niet erg.

## Stap 2 – Codemagic koppelen en testbuild (kan NU al, zonder Apple-account)
1. codemagic.io → **Sign up with GitHub** → persoonlijk account (niet "Team", anders geen gratis minuten).
2. **Add application** → GitHub → `lumenplus-ios` → type **iOS App / Other** → configuratie via `codemagic.yaml`.
3. **Start new build** → workflow **"iOS testbuild (zonder ondertekening)"**.
   Groen = de code compileert. Rood = stuur mij het log (of de laatste 50 regels), dan los ik het op.

## Stap 3 – Apple: bundle ID en app aanmaken (zodra je Developer-account actief is)
1. developer.apple.com → Account → **Certificates, IDs & Profiles → Identifiers → +**
   → App IDs → App → Description `lumenplus`, Bundle ID *Explicit* `be.lumenplus.app`.
   Capabilities: niets extra aanvinken.
2. appstoreconnect.apple.com → **Apps → + → Nieuwe app**
   - Platform iOS, naam (moet uniek zijn in de App Store, bv. "Lumen Plus domotica"),
   - Primaire taal Nederlands (België) of Nederlands, bundle ID `be.lumenplus.app`, SKU `lumenplus-ios`,
   - Volledige toegang.

## Stap 4 – API-sleutel voor Codemagic
1. App Store Connect → **Gebruikers en toegang → Integraties → App Store Connect API → Team-sleutels → +**
   - Naam `Codemagic`, toegang **App Manager** → Genereer.
2. Noteer **Issuer ID** en **Key ID**; download het `.p8`-bestand (kan maar één keer!).
3. Sleutel voor het distributiecertificaat maken (Windows PowerShell):
   ```
   ssh-keygen -t rsa -b 2048 -m PEM -f $HOME\Desktop\ios_distribution_private_key -q -N '""'
   ```
   (als dat een fout geeft: `ssh-keygen -t rsa -b 2048 -m PEM -f $HOME\Desktop\ios_distribution_private_key`
   en twee keer Enter bij de paswoordvraag).
4. Codemagic → je app → **Environment variables** → groep **`appstore_credentials`**, alle vier *Secret*:
   | Naam | Waarde |
   |---|---|
   | `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID |
   | `APP_STORE_CONNECT_KEY_IDENTIFIER` | Key ID |
   | `APP_STORE_CONNECT_PRIVATE_KEY` | volledige inhoud van het `.p8`-bestand (Kladblok, alles kopiëren) |
   | `CERTIFICATE_PRIVATE_KEY` | volledige inhoud van `ios_distribution_private_key` (incl. BEGIN/END-regels) |

   Bewaar `.p8` en `ios_distribution_private_key` veilig: het zijn je ondertekeningssleutels
   (zoals de keystore bij Android). Niet in GitHub zetten.

## Stap 5 – Bouwen en naar TestFlight
1. Codemagic → **Start new build** → workflow **"iOS naar TestFlight"**.
   Codemagic maakt zelf het distributiecertificaat en het provisioning profile aan, bouwt de .ipa
   en uploadt naar App Store Connect.
2. Na ±10–30 min verwerking: App Store Connect → je app → **TestFlight**.
   Bij "Exportnaleving" is al ingevuld dat de app geen eigen versleuteling gebruikt.
3. TestFlight → **Interne tests → +** groep → jezelf toevoegen.
4. Op de iPad: app **TestFlight** installeren (App Store), uitnodiging openen → installeren.
   iPadOS 17 is ok (app vraagt iOS 16+).

## Stap 6 – Publiceren in de App Store
Invullen in App Store Connect (versie 1.0.0):
- **Privacybeleid-URL**: https://lumenplus.be/privacy-app.html
- **App-privacy**: "Gegevens worden niet verzameld" (alles blijft op het toestel; geen analytics).
- **Categorie**: Hulpprogramma's (of Lifestyle). **Leeftijd**: vragenlijst, alles "nee" → 4+.
- **Screenshots**: verplicht voor iPhone 6,9" (of 6,5") en iPad 13". Die kan ik laten maken in de
  simulator op Codemagic; zeg maar wanneer.
- **Prijs**: gratis. **Beschikbaarheid**: België (of meer).
- **App Review-info**: contactgegevens + notitie voor de reviewer (zie hieronder) → *Ter beoordeling indienen*.

### Belangrijk: App Review
De app is een launcher voor een domotica-webinterface. Apple test elke app en wijst af als ze niets
kunnen testen (richtlijn 2.1) of als het "alleen een website in een kader" lijkt (4.2).
- Geef in de reviewnotities een **demo**: een extern bereikbare UWP/demopagina met testlogin, of minstens
  een video van de app met een echte installatie.
- Leg uit: app voor klanten van Lumen Plus om hun eigen domotica (Carlo Gavazzi UWP), Sonos e.d. vanaf
  één scherm te bedienen; instellingen achter pincode/Face ID; zelf-ondertekende certificaten van lokale
  controllers worden vastgepind (daarom `NSAllowsArbitraryLoadsInWebContent` + lokaal netwerk).
- Alternatief als de app alleen voor je eigen klanten is: na goedkeuring **Unlisted App Distribution**
  aanvragen; dan is de app enkel via een directe link te vinden.

---

## Verschillen met Android (iOS-beperkingen)
| Functie | Android | iPhone/iPad |
|---|---|---|
| 8 knoppen, rooster, banner, "Over Lumen Plus" | ✔ | ✔ zelfde |
| Webknop met HTTP-login, formulier invullen/verzenden, cookies | ✔ | ✔ zelfde (WKWebView) |
| Zelf-ondertekend certificaat vastpinnen + waarschuwing bij wijziging | ✔ | ✔ zelfde |
| Paswoord versleuteld | Android Keystore | iOS-sleutelhanger |
| Instellingen achter pincode + biometrie | vingerafdruk/gezicht | Face ID / Touch ID |
| Zichtbare terug/herladen/sluiten-knoppen | ✔ | ✔ |
| **Andere app openen** | kiezen uit geïnstalleerde apps | **enkel via URL-scheme** (bv. `sonos://`), met App Store-link als reserve. iOS geeft géén lijst van geïnstalleerde apps en géén app-iconen; de knop toont een symbool. Niet elke app heeft een (gedocumenteerde) scheme: per app testen. |
| Lokaal netwerk | vrij | iOS vraagt bij eerste gebruik "toegang tot lokaal netwerk" → **Sta toe** kiezen, anders werkt het lokale IP niet. |
| Crashmelder | eigen bestand | via TestFlight/App Store Connect (automatisch) |

## Bestanden
- `project.yml` – projectdefinitie (XcodeGen)
- `codemagic.yaml` – twee workflows: testbuild en TestFlight
- `Lumenplus/*.swift` – de app (Store = instellingen, MainView = hoofdscherm, WebScreen = webknop,
  SettingsView/TileEditView = instellingen, AboutView = Over Lumen Plus, Lock = pincode/Face ID)
- `Lumenplus/Info.plist`, `PrivacyInfo.xcprivacy`, `Assets.xcassets` (icoon = lamp+, zelfde als Android)

Nieuwe versie: `MARKETING_VERSION` in `project.yml` verhogen (bv. 1.0.1), uploaden naar GitHub,
workflow "iOS naar TestFlight" starten. Het buildnummer verhoogt automatisch.
