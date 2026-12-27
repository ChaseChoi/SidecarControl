//
//  LaunchSoundPicker.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import AppKit
import SwiftUI

struct LaunchSoundPicker: View {
    @AppStorage(LaunchSound.preferenceKey) private var selectedSound = ""

    private static let soundNames = [
        "Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero",
        "Morse", "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink",
    ]

    var body: some View {
        HStack {
            Text("Launch Sound", comment: "Label for the picker that chooses the sound played when the app launches.")
                .foregroundStyle(.secondary)
            Picker("Launch Sound", selection: $selectedSound) {
                Text("None").tag("")
                ForEach(Self.soundNames, id: \.self) { name in
                    Text(name).tag(name)
                }
            }
            .labelsHidden()
            .onChange(of: selectedSound) { _, name in
                LaunchSound.play(name)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

enum LaunchSound {
    static let preferenceKey = "launchSoundName"

    static func play(_ name: String) {
        guard !name.isEmpty else { return }
        NSSound(named: NSSound.Name(name))?.play()
    }

    static func playSavedSound(defaults: UserDefaults = .standard) {
        guard let name = defaults.string(forKey: preferenceKey) else { return }
        play(name)
    }
}

#Preview {
    LaunchSoundPicker()
        .frame(width: 440)
}
