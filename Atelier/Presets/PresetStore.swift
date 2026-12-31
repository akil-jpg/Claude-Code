import Foundation

/// Built-in presets plus the ones the user has made or imported.
final class PresetStore: ObservableObject {
    @Published private(set) var custom: [Preset] = []

    private let key = "customPresets"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode([Preset].self, from: data) {
            custom = saved
        }
    }

    var all: [Preset] { Preset.builtIn + custom }

    /// Adds a custom preset, or replaces the one with the same id.
    func save(_ preset: Preset) {
        var preset = preset
        preset.isCustom = true
        if let index = custom.firstIndex(where: { $0.id == preset.id }) {
            custom[index] = preset
        } else {
            custom.append(preset)
        }
        persist()
    }

    func delete(_ preset: Preset) {
        custom.removeAll { $0.id == preset.id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(custom) {
            defaults.set(data, forKey: key)
        }
    }

    // MARK: Sharing

    /// A link such as `atelier://preset?d=...` that carries the whole preset.
    static func shareURL(for preset: Preset) -> URL? {
        guard let data = try? JSONEncoder().encode(preset) else { return nil }
        let payload = data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        var components = URLComponents()
        components.scheme = "atelier"
        components.host = "preset"
        components.queryItems = [URLQueryItem(name: "d", value: payload)]
        return components.url
    }

    /// Reads a shared link, saves the preset and returns it.
    func importPreset(from url: URL) -> Preset? {
        guard url.scheme == "atelier", url.host == "preset",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              var payload = components.queryItems?.first(where: { $0.name == "d" })?.value else {
            return nil
        }
        payload = payload
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 { payload += "=" }
        guard let data = Data(base64Encoded: payload),
              var preset = try? JSONDecoder().decode(Preset.self, from: data) else {
            return nil
        }
        if !preset.id.hasPrefix("custom-") { preset.id = "custom-" + preset.id }
        preset.isCustom = true
        // Keep shared values inside the ranges the editor allows.
        preset.name = String(preset.name.prefix(40))
        preset.exposureBias = min(max(preset.exposureBias, -2), 2)
        preset.recipe.warmth = min(max(preset.recipe.warmth, -1500), 1500)
        preset.recipe.contrast = min(max(preset.recipe.contrast, 0.5), 1.5)
        preset.recipe.saturation = min(max(preset.recipe.saturation, 0), 1.5)
        preset.recipe.vignette = min(max(preset.recipe.vignette, 0), 2)
        save(preset)
        return preset
    }
}
