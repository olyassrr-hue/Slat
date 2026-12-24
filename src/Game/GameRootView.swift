import SwiftUI
import SceneKit

struct GameRootView: View {
    @StateObject private var controller = GameController()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            SceneViewRepresentable(scene: controller.scene)
                .ignoresSafeArea()
            HUDView(controller: controller)
        }
        .onAppear {
            controller.startEngine()
        }
        .persistentSystemOverlays(.hidden)
    }
}

/// Hosts the native SceneKit renderer (Metal backed, 60 fps).
struct SceneViewRepresentable: UIViewRepresentable {
    let scene: SCNScene

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero, options: nil)
        view.scene = scene
        view.pointOfView = scene.rootNode.childNode(withName: "battleCamera", recursively: true)
        view.backgroundColor = .black
        view.isPlaying = true
        view.rendersContinuously = true
        view.preferredFramesPerSecond = 60
        view.antialiasingMode = .multisampling4X
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isUserInteractionEnabled = false
        view.contentMode = .scaleAspectFill
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}
}
