import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct ContentView: View {
    @EnvironmentObject private var player: PlayerViewModel
    @State private var showingImporter = false
    @State private var search = ""

    private var visibleTracks: [Track] {
        search.isEmpty ? player.tracks : player.tracks.filter {
            $0.title.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if player.tracks.isEmpty {
                    ContentUnavailableView(
                        "Brak muzyki",
                        systemImage: "music.note.list",
                        description: Text("Zaimportuj rozpakowany folder Audio z aplikacji Pliki.")
                    )
                } else {
                    List(visibleTracks) { track in
                        Button { player.play(track) } label: {
                            HStack {
                                Image(systemName: player.current == track && player.isPlaying ? "speaker.wave.2.fill" : "music.note")
                                    .foregroundStyle(.pink)
                                Text(track.title)
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .searchable(text: $search, prompt: "Szukaj utworu")
                }

                if !player.message.isEmpty {
                    Text(player.message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }

                playerBar
            }
            .navigationTitle("k_ubik Music")
            .toolbar {
                Button {
                    showingImporter = true
                } label: {
                    Label("Importuj z Plików", systemImage: "folder.badge.plus")
                }
                .disabled(player.importing)
            }
            .sheet(isPresented: $showingImporter) {
                FolderPicker { folder in
                    showingImporter = false
                    if let folder { player.importFolder(folder) }
                }
            }
        }
    }

    private var playerBar: some View {
        VStack(spacing: 10) {
            Text(player.current?.title ?? "Wybierz utwór")
                .font(.headline)
                .lineLimit(1)
            Slider(
                value: Binding(
                    get: { player.progress },
                    set: { player.seek(to: $0) }
                ),
                in: 0...max(player.duration, 1)
            )
            HStack {
                Text(time(player.progress))
                Spacer()
                Text(time(player.duration))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)

            HStack(spacing: 34) {
                Button { player.shuffle.toggle() } label: {
                    Image(systemName: "shuffle")
                        .foregroundStyle(player.shuffle ? .pink : .secondary)
                }
                Button { player.previous() } label: {
                    Image(systemName: "backward.fill").font(.title2)
                }
                Button { player.toggle() } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 58))
                        .foregroundStyle(.pink)
                }
                Button { player.next() } label: {
                    Image(systemName: "forward.fill").font(.title2)
                }
                Spacer().frame(width: 18)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
    }

    private func time(_ seconds: Double) -> String {
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct FolderPicker: UIViewControllerRepresentable {
    let completion: (URL?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let completion: (URL?) -> Void
        init(completion: @escaping (URL?) -> Void) { self.completion = completion }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            completion(urls.first)
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            completion(nil)
        }
    }
}
