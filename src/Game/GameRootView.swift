import SwiftUI
import SceneKit
import UIKit

struct GameRootView: View {
    @StateObject private var controller = GameController()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Live 3D arena behind both the menus and the battle HUD.
            SceneViewRepresentable(scene: controller.scene)
                .ignoresSafeArea()

            switch controller.screen {
            case .battle:
                HUDView(controller: controller)
            case .menu:
                MainMenuView(controller: controller)
            case .modes:
                ModesView(controller: controller)
            case .story:
                StorySelectView(controller: controller)
            case .training:
                TrainingSetupView(controller: controller)
            case .team:
                TeamSelectView(controller: controller)
            case .disk:
                DiskView(controller: controller)
            case .settings:
                SettingsView(controller: controller)
            }
        }
        .onAppear {
            controller.startEngine()
        }
        .persistentSystemOverlays(.hidden)
    }
}

/// Hosts the native SceneKit renderer (Metal backed; 120 fps on ProMotion, 60 fps otherwise).
struct SceneViewRepresentable: UIViewRepresentable {
    let scene: SCNScene

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero, options: nil)
        view.scene = scene
        view.pointOfView = scene.rootNode.childNode(withName: "battleCamera", recursively: true)
        view.backgroundColor = .black
        view.isPlaying = true
        view.rendersContinuously = true
        view.preferredFramesPerSecond = UIScreen.main.maximumFramesPerSecond >= 120 ? 120 : 60
        view.antialiasingMode = .multisampling4X
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isUserInteractionEnabled = false
        view.contentMode = .scaleAspectFill
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}
}
