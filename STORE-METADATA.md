# App Store Connect – teksten voor lumenplus 1.0.0

Kopieer per veld. Taal: Nederlands. Teken­limieten van Apple tussen haakjes.

## App-informatie
- **Naam** (30): `Lumen Plus Domotica`  ← voorstel; moet uniek zijn in de App Store
- **Subtitel** (30): `Uw woning op één scherm`
- **Categorie**: primair *Hulpprogramma's*, secundair *Lifestyle*
- **Privacybeleid-URL**: https://lumenplus.be/privacy-app.html
- **Support-URL**: https://www.lumenplus.be
- **Marketing-URL** (optioneel): https://www.lumenplus.be
- **Copyright**: `2026 Lumenplus BV`
- **Leeftijdsclassificatie**: vragenlijst overal "Nee" / "Geen" → 4+
- **Prijs**: Gratis

## App-privacy
"Verzamelt u gegevens van deze app?" → **Nee, we verzamelen geen gegevens.**
(Alle instellingen en paswoorden blijven op het toestel; geen analytics, geen server van Lumen Plus.)

## Versie 1.0.0
**Promotietekst** (170):
Bedien uw domotica, muziek en andere apps vanaf één overzichtelijk scherm, door Lumen Plus ingesteld voor uw woning.

**Beschrijving** (4000):
Lumen Plus Domotica is de app voor klanten van Lumen Plus (Deerlijk) – sinds 1999 gespecialiseerd in domotica en beveiliging.

Uw installateur stelt de app voor u in: tot acht grote knoppen die meteen openen wat u nodig hebt.

• Domotica thuis en onderweg: de webbediening van uw installatie, lokaal in uw netwerk of extern via internet. Uw login wordt veilig onthouden, zodat u niet telkens opnieuw hoeft aan te melden.
• Andere apps openen: bijvoorbeeld uw Sonos-app, rechtstreeks vanaf het startscherm.
• Veilig: paswoorden versleuteld in de iOS-sleutelhanger, certificaten van uw controller worden vastgepind, de instellingen zijn afgeschermd met een pincode of Face ID / Touch ID.
• Eenvoudig: grote knoppen, altijd zichtbare terug- en sluitknoppen, geschikt voor iPhone en iPad.

Nog geen installatie? Tik op "Demo bekijken" voor een voorbeeld.

Vragen? info@lumenplus.be

**Trefwoorden** (100, komma's zonder spaties):
`domotica,smart home,woning,verlichting,rolluiken,sonos,bediening,installateur,beveiliging,thuis`

**Wat is er nieuw**: `Eerste versie.`

## App Review-informatie
- Aanmelden vereist: **Nee** (de app heeft geen account; de demo werkt zonder login)
- Contact: (voornaam + naam invullen), telefoon +32 476 39 37 68, info@lumenplus.be
- **Notities** (Engels, voor de reviewer):

```
This app is a launcher for customers of Lumen Plus, a home-automation installer in Belgium.
The installer configures up to eight buttons per customer: the web interface of the customer's
home-automation controller (local IP or external address, with stored login), or another app
such as Sonos (opened via its URL scheme, with an App Store fallback).

HOW TO TEST WITHOUT A HOME-AUTOMATION SYSTEM
1. Launch the app. On first start no buttons are configured.
2. Tap "Demo bekijken" (= "View demo"). Three buttons appear:
   - "Domotica (demo)": a built-in demo control panel (lights, shutters, heating), bundled in the app.
   - "Lumen Plus": our website.
   - "Sonos": opens the Sonos app, or its App Store page if not installed.
3. Settings: tap the gear icon (no PIN is set by default). Here buttons can be edited,
   a PIN / Face ID lock can be enabled, and the "About Lumen Plus" text can be changed.

NOTES
- Local network access is requested because customers' controllers are on their home network.
- NSAllowsArbitraryLoadsInWebContent is used because these controllers often use plain HTTP or
  self-signed certificates on a local IP. On first connection the certificate is pinned (SHA-256);
  the user is warned if it changes.
- Passwords are stored in the iOS Keychain. No data is collected or sent to us.
```

## Screenshots
Workflow **"App Store-screenshots (simulator)"** in Codemagic → artefact `screenshots.zip`.
- `iphone69-*.png` → iPhone 6,9-inch-scherm
- `ipad13-*.png` → iPad 13-inch-scherm
Volgorde: main, web, about, settings.
