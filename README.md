# OpenSAB for iOS (iPhone)

Porting nativo **Swift / SwiftUI** per iPhone di [OpenSAB](https://github.com/subenoeva/OpenSAB) v1.2.0 (protocollo Bluetooth Honda SAB per scooter e moto Honda con cruscotto TFT/LCD).

## Funzionalità incluse
- **Protocollo Honda SAB completo (`OpenSABCore`)**:
  - Scansione e connessione BLE CoreBluetooth ai servizi GATT SAB.
  - Handshake crittografico **RSA-1024 + AES-128-ECB** con verifica CRC-16/ARC e salvataggio chiave nel Portachiavi iOS (Keychain).
  - Lettura identità veicolo (Series Code, Market, SwitchType, Firmware).
  - Registrazione comandi manubrio e palette colori (27 record Assignment).
  - Proiezione schermate `LiveScreen`, `MenuScreen`, `PopUp` e indicatori attivi, con adattamento automatico per display **Color TFT** e **Monochrome / Segment LCD**.
- **Funzionalità iOS**:
  - **Bike**: specchio live del cruscotto + pulsanti manubrio + log BLE.
  - **Navigate**: ricerca destinazioni e turn-by-turn tramite **Apple MapKit** + importazione tracce **.gpx** inviate al cruscotto.
  - **Rides & Garage**: registrazione giri GPS in background con esportazione **GPX**, meteo **Open-Meteo**, webhook apertura garage (manuale e prossimità).
  - **Audio & Sicurezza**: controllo **Apple Music**, sintesi vocale nel casco (`AVSpeechSynthesizer`), rilevamento caduta con conto alla rovescia SOS cancellabile dal manubrio.

> **Limiti di iOS**: Apple non consente ad app di terze parti di leggere le notifiche di Google Maps, WhatsApp/Telegram o di rispondere alle chiamate cellulari; per la navigazione su cruscotto usa la tab **Navigate** (MapKit o GPX) integrata.

## Come compilare e installare su iPhone

### Opzione A — Con Xcode su questo Mac (consigliata)
1. Installa **Xcode** dal Mac App Store.
2. Apri `/Users/mba/Work/OpenSAB-iOS/OpenSAB.xcodeproj`.
3. Seleziona il target **OpenSAB** › **Signing & Capabilities** › imposta il tuo **Team** (va bene anche un Apple ID gratuito).
4. Collega l'iPhone via USB, selezionalo come destinazione e premi **Run (⌘R)**.

### Opzione B — Senza Xcode locale (GitHub Actions + Sideload)
1. Carica questa cartella su un repository GitHub.
2. Vai su **Actions** › **Build iOS** › scarica l'artifact `OpenSAB-unsigned-ipa`.
3. Installa `OpenSAB-unsigned.ipa` su iPhone con **AltStore**, **SideStore** o **Sideloadly**.
