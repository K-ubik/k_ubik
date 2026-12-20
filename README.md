# k_ubik Music — iOS

Własny odtwarzacz muzyki na iPhone'a. Importuje folder z MP3 z aplikacji Pliki, kopiuje utwory do własnej biblioteki i odtwarza je w tle, z obsługą ekranu blokady.

## Ważne

Apple nie udostępnia aplikacji firm trzecich API do dodawania lokalnych plików MP3 do biblioteki aplikacji Muzyka. Ta aplikacja jest więc osobnym odtwarzaczem, a nie wtyczką do Apple Music.

## Zbudowanie

1. W Xcode utwórz projekt iOS App, SwiftUI, nazwa `k_ubik Music`, minimum iOS 16.
2. Podmień pliki aplikacji na `k_ubikMusicApp.swift`, `ContentView.swift` i `PlayerViewModel.swift`.
3. W targetcie aplikacji włącz Signing & Capabilities → Background Modes → Audio, AirPlay and Picture in Picture.
4. Zbuduj IPA i zainstaluj przez AltStore, SideStore albo Sideloadly własnym Apple ID.
5. W aplikacji Pliki rozpakuj ZIP z muzyką.
6. W k_ubik Music kliknij Importuj z Plików i wybierz folder `Audio`.

## Funkcje

- import całego folderu z podfolderami
- MP3, M4A, AAC, WAV, FLAC, AIFF
- lista i wyszukiwarka
- play/pauza, następny/poprzedni, shuffle
- pasek postępu
- odtwarzanie w tle
- sterowanie z ekranu blokady i słuchawek
