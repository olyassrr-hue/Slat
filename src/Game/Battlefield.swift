import SceneKit
import UIKit
import simd

extension SCNVector3 {
    static func + (lhs: SCNVector3, rhs: SCNVector3) -> SCNVector3 {
        SCNVector3(lhs.x + rhs.x, lhs.y + rhs.y, lhs.z + rhs.z)
    }
}

// MARK: - Rig blueprint (loaded from assets/characters/placeholder_rigs.json)

struct RigBlueprint: Codable {
    let key: String
    let heightScale: Float
    let coatLength: Float
    let hair: String
    let ghost: Bool

    static let fallback = RigBlueprint(key: "default", heightScale: 1.0, coatLength: 0.7, hair: "cap", ghost: true)

    private struct BlueprintFile: Codable {
        let rigs: [RigBlueprint]
    }

    static let all: [String: RigBlueprint] = {
        guard let url = Bundle.main.url(forResource: "placeholder_rigs", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(BlueprintFile.self, from: data) else {
            return [:]
        }
        var map: [String: RigBlueprint] = [:]
        for rig in file.rigs {
            map[rig.key] = rig
        }
        return map
    }()

    static func blueprint(for key: String) -> RigBlueprint {
        all[key] ?? fallback
    }
}

// MARK: - Material library (pure SceneKit shading, no runtime shader modifiers)

/// Every material in the game is a standard SceneKit material (PBR / Blinn / constant).
/// No `shaderModifiers` are attached, which removes the magenta rendering bug.
/// Lighting comes from the warm key light, the cool rim light and the soft ambient fill,
/// plus a small self-emission tint so dark fabrics never crush to black.
final class MaterialLibrary {
    static let shared = MaterialLibrary()

    private var registered: [SCNMaterial] = []
    private var baseEmission: [ObjectIdentifier: (contents: Any?, intensity: CGFloat)] = [:]
    private var timeStopped = false

    private init() {}

    func register(_ material: SCNMaterial) {
        let key = ObjectIdentifier(material)
        if baseEmission[key] == nil {
            baseEmission[key] = (material.emission.contents, material.emission.intensity)
            registered.append(material)
        }
        if timeStopped {
            applyTimeStop(to: material, on: true)
        }
    }

    /// Neutral PBR material for unknown GLB materials.
    func fallback(_ color: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.metalness.contents = NSNumber(value: 0.1)
        m.roughness.contents = NSNumber(value: 0.65)
        register(m)
        return m
    }

    /// Stylized two-tone material made from SceneKit primitives only (procedural fallback figures).
    func cel(_ color: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = color
        m.specular.contents = UIColor(white: 0.22, alpha: 1)
        m.shininess = 0.3
        m.emission.contents = color.dimmed(0.16)
        register(m)
        return m
    }

    /// Unlit material for emissive arena pieces, sparks and decals.
    func constant(_ color: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = color
        m.isDoubleSided = true
        register(m)
        return m
    }

    /// Swaps the inverted / cold blue grade on every registered material while time is frozen.
    func setTimeStop(_ on: Bool) {
        guard on != timeStopped else { return }
        timeStopped = on
        for m in registered {
            applyTimeStop(to: m, on: on)
        }
    }

    private func applyTimeStop(to m: SCNMaterial, on: Bool) {
        if on {
            m.multiply.contents = UIColor(red: 0.52, green: 0.68, blue: 1.0, alpha: 1)
            m.emission.contents = UIColor(red: 0.09, green: 0.20, blue: 0.68, alpha: 1)
            m.emission.intensity = 0.95
        } else {
            m.multiply.contents = UIColor.white
            if let base = baseEmission[ObjectIdentifier(m)] {
                m.emission.contents = base.contents
                m.emission.intensity = base.intensity
            }
        }
    }
}

// MARK: - Procedural textures for VFX, sky, floor and contact shadows

enum VFXFactory {
    private static var cache: [String: UIImage] = [:]

    static func burst(color: UIColor) -> UIImage {
        cached("burst:\(color.description)") {
            let size = CGSize(width: 256, height: 256)
            return UIGraphicsImageRenderer(size: size).image { ctx in
                let cg = ctx.cgContext
                let center = CGPoint(x: 128, y: 128)
                for i in 0..<10 {
                    let angle = CGFloat(i) * .pi * 2 / 10
                    let outer: CGFloat = i % 2 == 0 ? 124 : 82
                    let inner: CGFloat = 16
                    let path = UIBezierPath()
                    path.move(to: CGPoint(x: center.x + cos(angle - 0.1) * inner, y: center.y + sin(angle - 0.1) * inner))
                    path.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
                    path.addLine(to: CGPoint(x: center.x + cos(angle + 0.1) * inner, y: center.y + sin(angle + 0.1) * inner))
                    path.close()
                    color.setFill()
                    path.fill()
                }
                let colors = [UIColor.white.cgColor, color.withAlphaComponent(0.85).cgColor, color.withAlphaComponent(0).cgColor]
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.35, 1]) {
                    cg.drawRadialGradient(grad, startCenter: center, startRadius: 2, endCenter: center, endRadius: 98, options: [])
                }
            }
        }
    }

    static func slash(color: UIColor) -> UIImage {
        cached("slash:\(color.description)") {
            let size = CGSize(width: 256, height: 256)
            return UIGraphicsImageRenderer(size: size).image { ctx in
                let cg = ctx.cgContext
                let path = UIBezierPath(arcCenter: CGPoint(x: 128, y: 150), radius: 118, startAngle: -2.35, endAngle: -0.79, clockwise: false)
                path.lineCapStyle = .round
                cg.setLineCap(.round)
                cg.setStrokeColor(color.withAlphaComponent(0.45).cgColor)
                cg.setLineWidth(42)
                cg.addPath(path.cgPath)
                cg.strokePath()
                cg.setStrokeColor(color.cgColor)
                cg.setLineWidth(26)
                cg.addPath(path.cgPath)
                cg.strokePath()
                cg.setStrokeColor(UIColor.white.cgColor)
                cg.setLineWidth(8)
                cg.addPath(path.cgPath)
                cg.strokePath()
            }
        }
    }

    static func contactShadow() -> UIImage {
        cached("contactShadow") {
            let size = CGSize(width: 256, height: 256)
            return UIGraphicsImageRenderer(size: size).image { ctx in
                let cg = ctx.cgContext
                let colors = [
                    UIColor.black.withAlphaComponent(0.68).cgColor,
                    UIColor.black.withAlphaComponent(0.3).cgColor,
                    UIColor.black.withAlphaComponent(0).cgColor
                ]
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.55, 1]) {
                    cg.saveGState()
                    cg.translateBy(x: 128, y: 128)
                    cg.scaleBy(x: 1.0, y: 0.52)
                    cg.drawRadialGradient(grad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 120, options: [])
                    cg.restoreGState()
                }
            }
        }
    }

    static func mote(color: UIColor) -> UIImage {
        cached("mote:\(color.description)") {
            let size = CGSize(width: 64, height: 64)
            return UIGraphicsImageRenderer(size: size).image { ctx in
                let cg = ctx.cgContext
                let center = CGPoint(x: 32, y: 32)
                let colors = [UIColor.white.cgColor, color.withAlphaComponent(0.8).cgColor, color.withAlphaComponent(0).cgColor]
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.4, 1]) {
                    cg.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: 30, options: [])
                }
            }
        }
    }

    static func sky(top: UIColor, bottom: UIColor) -> UIImage {
        cached("sky:\(top.description):\(bottom.description)") {
            let size = CGSize(width: 128, height: 256)
            return UIGraphicsImageRenderer(size: size).image { ctx in
                let cg = ctx.cgContext
                let colors = [top.cgColor, bottom.cgColor]
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1]) {
                    cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
                }
                let glow = [bottom.withAlphaComponent(0.75).cgColor, bottom.withAlphaComponent(0).cgColor]
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glow as CFArray, locations: [0, 1]) {
                    cg.drawRadialGradient(grad, startCenter: CGPoint(x: 64, y: 168), startRadius: 0, endCenter: CGPoint(x: 64, y: 168), endRadius: 120, options: [])
                }
            }
        }
    }

    static func floor(base: UIColor, line: UIColor) -> UIImage {
        cached("floor:\(base.description):\(line.description)") {
            let size = CGSize(width: 256, height: 256)
            return UIGraphicsImageRenderer(size: size).image { ctx in
                let cg = ctx.cgContext
                base.setFill()
                cg.fill(CGRect(origin: .zero, size: size))
                let ink = line.withAlphaComponent(0.22)
                ink.setStroke()
                cg.setLineWidth(1.5)
                for i in stride(from: 0, through: 256, by: 32) {
                    cg.move(to: CGPoint(x: i, y: 0))
                    cg.addLine(to: CGPoint(x: i, y: 256))
                    cg.move(to: CGPoint(x: 0, y: i))
                    cg.addLine(to: CGPoint(x: 256, y: i))
                }
                cg.strokePath()
                let edge = [UIColor.black.withAlphaComponent(0).cgColor, UIColor.black.withAlphaComponent(0.4).cgColor]
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: edge as CFArray, locations: [0, 1]) {
                    cg.drawRadialGradient(grad, startCenter: CGPoint(x: 128, y: 128), startRadius: 30, endCenter: CGPoint(x: 128, y: 128), endRadius: 190, options: [])
                }
            }
        }
    }

    private static func cached(_ key: String, _ build: () -> UIImage) -> UIImage {
        if let image = cache[key] { return image }
        let image = build()
        cache[key] = image
        return image
    }
}

// MARK: - Manga decal factory

enum DecalFactory {
    /// Draws bold, italic manga text with a bright fill and a thick black outline.
    static func image(text: String, color: UIColor) -> UIImage {
        let fontSize: CGFloat
        switch text.count {
        case 0...4: fontSize = 132
        case 5...8: fontSize = 104
        case 9...14: fontSize = 78
        default: fontSize = 58
        }
        let size = CGSize(width: 720, height: 360)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let baseFont = UIFont(name: "HiraginoSans-W9", size: fontSize) ?? UIFont.systemFont(ofSize: fontSize, weight: .black)
            let font: UIFont
            if let italic = baseFont.fontDescriptor.withSymbolicTraits(.traitItalic) {
                font = UIFont(descriptor: italic, size: fontSize)
            } else {
                font = baseFont
            }
            let string = text as NSString
            let bounds = string.size(withAttributes: [.font: font])
            let rect = CGRect(x: 0, y: (size.height - bounds.height) / 2.0, width: size.width, height: bounds.height)

            // Pass 1: thick black outline + black fill.
            let outlineAttributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor.black,
                .strokeColor: UIColor.black,
                .strokeWidth: -20.0,
                .paragraphStyle: paragraph
            ]
            string.draw(in: rect, withAttributes: outlineAttributes)

            // Pass 2: bright fill on top, so the glyph reads against any background.
            let fillAttributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: color,
                .strokeColor: color,
                .strokeWidth: -3.0,
                .paragraphStyle: paragraph
            ]
            string.draw(in: rect, withAttributes: fillAttributes)
        }
    }
}

// MARK: - Procedural fighter figure (fallback when a model file is missing)

struct FigureParts {
    let body: SCNNode
    let head: SCNNode
    let leftArm: SCNNode
    let rightArm: SCNNode
    let leftLeg: SCNNode?
    let rightLeg: SCNNode?
    let bodyMaterials: [SCNMaterial]
    let coatMaterials: [SCNMaterial]
    let accentMaterials: [SCNMaterial]
    let auraMaterials: [SCNMaterial]
}

/// Builds placeholder characters from SceneKit primitives (capsules, spheres, cones, cylinders).
/// Each fighter body is ~2.1 units tall at scale 1.0 and faces -Z.
enum ProceduralFigure {
    static func build(
        blueprint: RigBlueprint,
        body: UIColor,
        coat: UIColor,
        accent: UIColor,
        skin: UIColor,
        hair: UIColor,
        aura: UIColor,
        ghost: Bool
    ) -> FigureParts {
        let lib = MaterialLibrary.shared

        let bodyMat = lib.cel(ghost ? aura : body)
        let coatMat = lib.cel(ghost ? aura : coat)
        let accentMat = lib.cel(ghost ? aura : accent)
        let skinMat = lib.cel(ghost ? aura : skin)
        let hairMat = lib.cel(ghost ? aura : hair)
        let auraMat = lib.cel(aura)

        if ghost {
            for m in [bodyMat, coatMat, accentMat, skinMat, hairMat, auraMat] {
                m.transparency = 0.62
                m.writesToDepthBuffer = false
                m.blendMode = .add
            }
        }

        let scale = blueprint.heightScale
        let bodyNode = SCNNode()
        bodyNode.name = "body"
        bodyNode.scale = SCNVector3(scale, scale, scale)

        func capsuleNode(radius: CGFloat, height: CGFloat, material: SCNMaterial, at offset: SCNVector3) -> SCNNode {
            let geo = SCNCapsule(capRadius: radius, height: height)
            geo.materials = [material]
            let node = SCNNode(geometry: geo)
            node.position = offset
            return node
        }

        func pivot(at position: SCNVector3, child: SCNNode) -> SCNNode {
            let node = SCNNode()
            node.position = position
            node.addChildNode(child)
            return node
        }

        var leftLeg: SCNNode?
        var rightLeg: SCNNode?
        if !ghost {
            let l = pivot(at: SCNVector3(-0.15, 0.88, 0), child: capsuleNode(radius: 0.105, height: 0.88, material: coatMat, at: SCNVector3(0, -0.44, 0)))
            let r = pivot(at: SCNVector3(0.15, 0.88, 0), child: capsuleNode(radius: 0.105, height: 0.88, material: coatMat, at: SCNVector3(0, -0.44, 0)))
            bodyNode.addChildNode(l)
            bodyNode.addChildNode(r)
            leftLeg = l
            rightLeg = r
        }

        bodyNode.addChildNode(capsuleNode(radius: 0.235, height: 0.8, material: bodyMat, at: SCNVector3(0, 1.3, 0)))

        let coatLength = max(0.2, blueprint.coatLength)
        let coatGeo = SCNCone(topRadius: 0.25, bottomRadius: 0.37, height: CGFloat(coatLength))
        coatGeo.materials = [coatMat]
        let coatNode = SCNNode(geometry: coatGeo)
        coatNode.position = SCNVector3(0, 1.62 - coatLength / 2, 0)
        bodyNode.addChildNode(coatNode)

        let beltGeo = SCNTorus(ringRadius: 0.25, pipeRadius: 0.035)
        beltGeo.materials = [auraMat]
        let belt = SCNNode(geometry: beltGeo)
        belt.position = SCNVector3(0, 1.02, 0)
        bodyNode.addChildNode(belt)

        let shoulderGeo = SCNSphere(radius: 0.12)
        shoulderGeo.materials = [bodyMat]
        let leftArm = pivot(at: SCNVector3(-0.34, 1.62, 0), child: capsuleNode(radius: 0.075, height: 0.72, material: coatMat, at: SCNVector3(0, -0.36, 0)))
        let rightArm = pivot(at: SCNVector3(0.34, 1.62, 0), child: capsuleNode(radius: 0.075, height: 0.72, material: coatMat, at: SCNVector3(0, -0.36, 0)))
        leftArm.addChildNode(SCNNode(geometry: shoulderGeo))
        let rightShoulderGeo = SCNSphere(radius: 0.12)
        rightShoulderGeo.materials = [bodyMat]
        rightArm.addChildNode(SCNNode(geometry: rightShoulderGeo))

        let leftFistGeo = SCNSphere(radius: 0.12)
        leftFistGeo.materials = [accentMat]
        let leftFist = SCNNode(geometry: leftFistGeo)
        leftFist.position = SCNVector3(0, -0.78, 0)
        leftArm.addChildNode(leftFist)

        let rightFistGeo = SCNSphere(radius: 0.12)
        rightFistGeo.materials = [accentMat]
        let rightFist = SCNNode(geometry: rightFistGeo)
        rightFist.position = SCNVector3(0, -0.78, 0)
        rightArm.addChildNode(rightFist)

        bodyNode.addChildNode(leftArm)
        bodyNode.addChildNode(rightArm)

        let head = SCNNode()
        head.position = SCNVector3(0, 1.92, 0)
        let headGeo = SCNSphere(radius: 0.205)
        headGeo.materials = [skinMat]
        head.addChildNode(SCNNode(geometry: headGeo))

        switch blueprint.hair {
        case "tower":
            let towerGeo = SCNCone(topRadius: 0.1, bottomRadius: 0.225, height: 0.52)
            towerGeo.materials = [hairMat]
            let tower = SCNNode(geometry: towerGeo)
            tower.position = SCNVector3(0, 0.3, 0.01)
            head.addChildNode(tower)
            let capGeo = SCNSphere(radius: 0.218)
            capGeo.materials = [hairMat]
            let cap = SCNNode(geometry: capGeo)
            cap.position = SCNVector3(0, 0.05, 0.02)
            head.addChildNode(cap)

        case "long":
            let longGeo = SCNSphere(radius: 0.235)
            longGeo.materials = [hairMat]
            let longHair = SCNNode(geometry: longGeo)
            longHair.position = SCNVector3(0, 0.05, 0.03)
            longHair.scale = SCNVector3(1.0, 1.08, 1.0)
            head.addChildNode(longHair)

        case "spiky":
            let baseGeo = SCNSphere(radius: 0.22)
            baseGeo.materials = [hairMat]
            let base = SCNNode(geometry: baseGeo)
            base.position = SCNVector3(0, 0.06, 0.02)
            head.addChildNode(base)
            let spots: [(Float, Float, Float, Float)] = [(-0.1, 0.2, 0.0, 0.25), (0.1, 0.22, 0.02, -0.25), (0.0, 0.24, 0.1, 0.0)]
            for spot in spots {
                let coneGeo = SCNCone(topRadius: 0.0, bottomRadius: 0.1, height: 0.36)
                coneGeo.materials = [hairMat]
                let cone = SCNNode(geometry: coneGeo)
                cone.position = SCNVector3(spot.0, spot.1, spot.2)
                cone.eulerAngles = SCNVector3(spot.3 * 0.6, 0, spot.3)
                head.addChildNode(cone)
            }

        default:
            let capGeo = SCNCylinder(radius: 0.22, height: 0.14)
            capGeo.materials = [hairMat]
            let cap = SCNNode(geometry: capGeo)
            cap.position = SCNVector3(0, 0.13, 0)
            head.addChildNode(cap)
            let brimGeo = SCNBox(width: 0.36, height: 0.035, length: 0.22, chamferRadius: 0.015)
            brimGeo.materials = [accentMat]
            let brim = SCNNode(geometry: brimGeo)
            brim.position = SCNVector3(0, 0.085, -0.2)
            head.addChildNode(brim)
        }
        bodyNode.addChildNode(head)

        return FigureParts(
            body: bodyNode,
            head: head,
            leftArm: leftArm,
            rightArm: rightArm,
            leftLeg: leftLeg,
            rightLeg: rightLeg,
            bodyMaterials: [bodyMat],
            coatMaterials: [coatMat],
            accentMaterials: [accentMat],
            auraMaterials: [auraMat]
        )
    }
}

// MARK: - Camera mode

enum CameraMode {
    case normal
    case hha
    case gha
    case ko
    case victory
}

// MARK: - Fighter animation states

enum FighterAnim: Equatable {
    case idle
    case walk
    case dash
    case sidestep
    case light
    case medium
    case heavy
    case flourish
    case barrage
    case guard
    case guardCrush
    case hitstun
    case ko
    case victory
    case hha
    case gha
}

// MARK: - Animated fighter rig (real GLB models + procedural animation)

/// One fighter: GLB body and Stand from `ModelCache`, driven by embedded GLB clips
/// (when the file has them) plus a procedural fighting-game animation system.
final class FighterRig {
    let root = SCNNode()
    private let body = SCNNode()
    private let modelHolder = SCNNode()
    private let standPivot = SCNNode()
    private let ringMaterial: SCNMaterial
    private let ringNode: SCNNode
    private let shadowNode: SCNNode

    private var blueprint: RigBlueprint = .fallback
    private var skinColor = UIColor(red: 0.96, green: 0.80, blue: 0.68, alpha: 1)
    private var hairColor = UIColor(red: 0.05, green: 0.05, blue: 0.10, alpha: 1)
    private var palette: (body: UIColor, coat: UIColor, accent: UIColor, aura: UIColor) =
        (UIColor.white, UIColor.white, UIColor.white, UIColor.white)
    private let withGhost: Bool

    private var parts: FigureParts?
    private var standParts: FigureParts?
    private var modelNode: SCNNode?
    private var standModel: SCNNode?
    private var standMaterials: [SCNMaterial] = []
    private var userKey: String = ""
    private var standKey: String = ""
    private var embedded: EmbeddedClipPlayer?

    var standGlow: Float = 1.0
    private(set) var anim: FighterAnim = .idle
    private var animTime: Float = 0
    private var animDuration: Float = 0
    private var movingSign: Float = 0
    private var leanDir: Float = 1
    private var twistSign: Float = 1
    private let phaseOffset: Float = Float.random(in: 0..<6.28)

    /// Stand offset behind the user (+Z) and to the shoulder (+X) so meshes never clip.
    private let standBaseX: Float = 0.62
    private let standBaseZ: Float = 0.86

    init(
        blueprint: RigBlueprint,
        body bodyColor: UIColor,
        coat: UIColor,
        accent: UIColor,
        skin: UIColor,
        hair: UIColor,
        aura: UIColor,
        ringColor: UIColor,
        withGhost: Bool
    ) {
        self.blueprint = blueprint
        self.skinColor = skin
        self.hairColor = hair
        self.palette = (bodyColor, coat, accent, aura)
        self.withGhost = withGhost
        self.ringMaterial = MaterialLibrary.shared.constant(ringColor)
        let ringGeo = SCNTorus(ringRadius: 0.52, pipeRadius: 0.022)
        ringGeo.materials = [ringMaterial]
        let ring = SCNNode(geometry: ringGeo)
        ring.position = SCNVector3(0, 0.035, 0)
        self.ringNode = ring

        let shadowGeo = SCNPlane(width: 1.5, height: 1.5)
        let shadowMat = SCNMaterial()
        shadowMat.lightingModel = .constant
        shadowMat.diffuse.contents = VFXFactory.contactShadow()
        shadowMat.blendMode = .alpha
        shadowMat.writesToDepthBuffer = false
        shadowMat.readsFromDepthBuffer = false
        shadowMat.isDoubleSided = true
        shadowGeo.materials = [shadowMat]
        let shadow = SCNNode(geometry: shadowGeo)
        shadow.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        shadow.position = SCNVector3(0, 0.018, 0)
        shadow.renderingOrder = -10
        self.shadowNode = shadow

        root.name = "fighter"
        body.name = "body"
        modelHolder.name = "modelHolder"
        standPivot.name = "stand"
        root.addChildNode(shadowNode)
        root.addChildNode(body)
        body.addChildNode(modelHolder)
        root.addChildNode(ringNode)
        root.addChildNode(standPivot)
        standPivot.opacity = 0
        standPivot.isHidden = true

        rebuildProcedural()
    }

    // MARK: Character / model setup

    /// Loads the exact GLB files for the given fighter definition (never another character's model).
    func setFighter(_ def: FighterDef, role: String = "fighter") {
        blueprint = RigBlueprint.blueprint(for: def.rigKey)
        hairColor = def.hairColor
        palette = (def.bodyColor, def.coatColor, def.accentColor, def.auraColor)
        skinColor = UIColor(red: 0.96, green: 0.80, blue: 0.68, alpha: 1)
        userKey = def.rigKey
        standKey = def.standKey ?? ""

        modelNode?.removeFromParentNode()
        modelNode = nil
        embedded = nil
        if def.rigKey != "boss", let loaded = ModelCache.model(userKey: def.rigKey, role: role) {
            modelHolder.addChildNode(loaded.node)
            modelNode = loaded.node
            let file = ModelCatalog.character(for: def.rigKey)?.fighter?.file ?? "?"
            embedded = EmbeddedClipPlayer(model: loaded, characterID: def.rigKey, file: file, preferred: ["idle", "stand", "breath"])
            if embedded == nil {
                print("[AnimationLoad] characterID=\(def.rigKey) file=\(file) clipCount=0 (no embedded clip; procedural animation only)")
            }
            print("[FighterRig] userKey=\(def.rigKey) fighterModel=GLB")
        } else {
            print("[FighterRig] userKey=\(def.rigKey) fighterModel=PROCEDURAL (no GLB loaded)")
        }

        standModel?.removeFromParentNode()
        standModel = nil
        standMaterials = []
        if let sk = def.standKey, let loaded = ModelCache.standModel(standKey: sk, role: "stand") {
            loaded.node.enumerateHierarchy { n, _ in
                guard let geometry = n.geometry else { return }
                for m in geometry.materials {
                    self.standMaterials.append(m)
                }
            }
            standPivot.addChildNode(loaded.node)
            standModel = loaded.node
            let file = ModelCatalog.character(for: sk)?.stand?.file ?? "?"
            print("[FighterRig] standKey=\(sk) standModel=GLB file=\(file) clips=\(loaded.clips.count)")
        } else {
            print("[FighterRig] standKey=\(def.standKey ?? "") standModel=PROCEDURAL (no GLB file for this Stand)")
        }

        rebuildProcedural()
        applyColors()
    }

    private func rebuildProcedural() {
        parts?.body.removeFromParentNode()
        standParts?.body.removeFromParentNode()
        parts = nil
        standParts = nil

        let p = ProceduralFigure.build(
            blueprint: blueprint,
            body: palette.body,
            coat: palette.coat,
            accent: palette.accent,
            skin: skinColor,
            hair: hairColor,
            aura: palette.aura,
            ghost: false
        )
        p.body.isHidden = modelNode != nil
        modelHolder.addChildNode(p.body)
        parts = p

        if withGhost {
            let g = ProceduralFigure.build(
                blueprint: blueprint,
                body: palette.aura,
                coat: palette.aura,
                accent: palette.aura,
                skin: palette.aura,
                hair: palette.aura,
                aura: palette.aura,
                ghost: true
            )
            g.body.isHidden = standModel != nil
            standPivot.addChildNode(g.body)
            standParts = g
        }
    }

    private func applyColors() {
        if let p = parts {
            for m in p.bodyMaterials { m.diffuse.contents = palette.body }
            for m in p.coatMaterials { m.diffuse.contents = palette.coat }
            for m in p.accentMaterials { m.diffuse.contents = palette.accent }
            for m in p.auraMaterials { m.diffuse.contents = palette.aura }
        }
        if let g = standParts {
            for m in g.bodyMaterials + g.coatMaterials + g.accentMaterials + g.auraMaterials {
                m.diffuse.contents = palette.aura
            }
        }
        ringMaterial.diffuse.contents = palette.aura
        ringMaterial.emission.contents = palette.aura
        for m in standMaterials {
            m.emission.contents = palette.aura.dimmed(0.2)
        }
    }

    // MARK: Animation control

    func play(_ next: FighterAnim, duration: Float = 0) {
        if next == .light || next == .medium || next == .flourish || next == .barrage {
            twistSign = -twistSign
        }
        anim = next
        animTime = 0
        if duration > 0 {
            animDuration = duration
        } else {
            switch next {
            case .idle, .barrage, .guard, .guardCrush, .ko, .victory:
                animDuration = 0
            case .dash, .sidestep:
                animDuration = 0.26
            default:
                animDuration = 0.35
            }
        }
    }

    func setAnimIfDifferent(_ next: FighterAnim, duration: Float = 0) {
        if anim != next {
            play(next, duration: duration)
        } else if duration > 0 {
            animDuration = duration
        }
    }

    func setMoving(_ signed: Float, lean: Float = 1) {
        movingSign = signed
        leanDir = lean
    }

    func resetPose() {
        anim = .idle
        animTime = 0
        animDuration = 0
        body.simdPosition = SIMD3<Float>(repeating: 0)
        body.simdOrientation = simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0))
        body.simdScale = SIMD3<Float>(repeating: 1)
        standPivot.isHidden = false
        standGlow = 1
        ringNode.opacity = 1
        shadowNode.opacity = 1
    }

    // MARK: World helpers

    func fistWorldPosition(left: Bool) -> SCNVector3 {
        if standGlow > 0.35 && !standPivot.isHidden {
            return standPivot.convertPosition(SCNVector3(left ? -0.26 : 0.26, 1.26, -0.85), to: nil)
        }
        return body.convertPosition(SCNVector3(left ? -0.24 : 0.24, 1.24, -0.72), to: nil)
    }

    func standFistWorldPosition(left: Bool) -> SCNVector3 {
        return standPivot.convertPosition(SCNVector3(left ? -0.26 : 0.26, 1.26, -0.85), to: nil)
    }

    func headWorldPosition() -> SCNVector3 {
        if modelNode != nil {
            return body.convertPosition(SCNVector3(0, 1.86, 0), to: nil)
        }
        if let head = parts?.head {
            return head.convertPosition(SCNVector3(0, 0.3, 0), to: nil)
        }
        return body.convertPosition(SCNVector3(0, 1.9, 0), to: nil)
    }

    // MARK: Per-frame pose

    private var progress: Float {
        guard animDuration > 0.0001 else { return 0 }
        return max(0, min(1, animTime / animDuration))
    }

    private func pulse(_ p: Float) -> Float {
        let local = (p - 0.22) / 0.46
        if local <= 0 { return 0 }
        return sin(min(1, local) * .pi)
    }

    func tick(dt: Float, time: Float) {
        if dt > 0 {
            animTime += dt
        }
        if let clip = embedded, anim == .idle || anim == .victory {
            clip.tick(dt: dt)
        }

        let t = time + phaseOffset
        let breath = sin(t * 3.0) * 0.022
        let sway = sin(t * 1.3) * 0.035

        // Idle base: fighting stance breathing + micro sway.
        var pos = SIMD3<Float>(0, breath, 0)
        var eul = SIMD3<Float>(-0.055 + sin(t * 3.0 + 0.5) * 0.016, sway, sin(t * 1.1) * 0.018)
        var scl = SIMD3<Float>(1.0 + 0.016 - breath * 0.2, 1.0 - 0.016 + breath * 0.25, 1.0)

        switch anim {
        case .idle:
            break
        case .walk:
            let m = movingSign
            let stride = abs(sin(t * 9.0))
            pos.y = stride * 0.055 + breath * 0.4
            pos.z = -0.05 * m
            eul.x = -0.13 * m - 0.03
            eul.z = sin(t * 9.0) * 0.055 * (m >= 0 ? 1 : -0.5)
            eul.y = sway * 1.2
        case .dash:
            let burst = sin(min(1, progress) * .pi)
            pos.z = -0.55 * burst
            pos.y = 0.12 * burst
            eul.x = -0.45 * burst
            scl.z = 1.0 + 0.12 * burst
        case .sidestep:
            let arc = sin(progress * .pi)
            pos.x = leanDir * 0.32 * arc
            pos.z = 0.08 * arc
            pos.y = 0.06 * arc
            eul.z = leanDir * 0.34 * arc
            eul.y = leanDir * 0.25 * arc
        case .light, .medium, .heavy, .flourish, .hha, .gha:
            let p = progress
            let k: Float
            let isBig: Bool
            switch anim {
            case .light: k = 1.0; isBig = false
            case .medium: k = 1.35; isBig = false
            case .heavy: k = 1.7; isBig = true
            case .flourish: k = 1.5; isBig = true
            case .hha: k = 2.0; isBig = true
            default: k = 2.2; isBig = true
            }
            let wind = p < 0.22 ? p / 0.22 : max(0, 1 - (p - 0.22) / 0.22)
            let strike = pulse(p)
            pos.z = 0.17 * k * wind - 0.44 * k * strike
            pos.x = twistSign * 0.10 * k * strike
            pos.y = 0.02 * wind + 0.11 * k * strike * (isBig ? 0.8 : 0.35)
            eul.x = 0.13 * wind - 0.24 * strike * min(1.6, k)
            eul.y = twistSign * (0.42 * wind - 0.64 * strike) * min(1.5, k)
            eul.z = twistSign * 0.26 * strike * (isBig ? 1.0 : 0.4)
            scl.z = 1.0 + 0.07 * strike * min(1.8, k)
            scl.y = 1.0 - 0.05 * wind * (isBig ? 1.4 : 0.8)
        case .barrage:
            let vib = sin(t * 62.0)
            let vib2 = sin(t * 47.0 + 1.3)
            pos.z = -0.20 + vib * 0.11
            pos.y = vib2 * 0.035
            eul.x = -0.15 + vib * 0.03
            eul.y = vib * 0.24
            eul.z = vib2 * 0.05
            scl.z = 1.0 + 0.04 * abs(vib)
        case .guard:
            pos.z = 0.10 + sin(t * 2.2) * 0.012
            pos.y = -0.02 + breath
            eul.x = 0.10
            eul.y = sway * 0.6
            scl.y = 0.94
        case .guardCrush:
            let w = t * 8.5
            pos.x = sin(w) * 0.10
            pos.y = abs(cos(w * 1.3)) * 0.05
            eul.x = 0.13 + cos(w * 1.1) * 0.10
            eul.y = sin(w * 0.9) * 0.30
            eul.z = sin(w) * 0.24
        case .hitstun:
            let k = max(0, animDuration > 0 ? 1 - animTime / animDuration : 0.5)
            pos.z = 0.34 * k
            pos.y = 0.03 * k
            eul.x = 0.35 * k
            eul.y = -0.18 * k
            eul.z = sin(t * 40.0) * 0.07 * k
        case .ko:
            let raw = animDuration > 0 ? min(1, animTime / animDuration) : 1
            let fall = raw * raw * (3 - 2 * raw)
            pos.y = 0.05 * (1 - fall) + 0.17 * fall
            pos.z = 0.58 * fall
            eul.x = 1.42 * fall
            eul.y = 0.18 * fall
            eul.z = 0.16 * fall
            scl = SIMD3<Float>(1, 1, 1)
        case .victory:
            let raw = animDuration > 0 ? min(1, animTime / animDuration) : 1
            pos.y = 0.07 * (1 - raw) + sin(t * 2.6) * 0.03
            eul.x = -0.08 + sin(t * 2.6) * 0.02
            eul.y = sin(t * 1.4) * 0.32
            scl = SIMD3<Float>(1.02, 1.03, 1.02)
        }

        body.simdPosition = pos
        body.simdOrientation = simd_quatf(eulerAngles: SCNVector3(eul.x, eul.y, eul.z))
        body.simdScale = scl

        // Procedural fallback limbs (used when a character has no GLB body).
        if let p = parts, !p.body.isHidden {
            var lx: Float = 0.38 + 0.06 * sin(t * 2.6)
            var rx: Float = 0.38 - 0.06 * sin(t * 2.6)
            var lz: Float = -0.22
            var rz: Float = 0.22
            var legSwing: Float = 0
            var headX: Float = 0
            switch anim {
            case .walk:
                legSwing = sin(t * 10.0) * 0.55 * abs(movingSign)
            case .dash:
                legSwing = 0.7
                lx = 0.8; rx = 0.8
            case .light, .medium, .heavy, .flourish, .hha, .gha:
                let strike = pulse(progress)
                if twistSign >= 0 {
                    rx = 0.7 + 1.15 * strike
                    lx = 0.5
                } else {
                    lx = 0.7 + 1.15 * strike
                    rx = 0.5
                }
            case .barrage:
                let b = sin(t * 46.0)
                if b > 0 { rx = 1.35 + b * 0.2; lx = 0.6 } else { lx = 1.35 - b * 0.2; rx = 0.6 }
            case .guard:
                lx = 0.95; rx = 0.95; lz = 0.15; rz = -0.15
            case .guardCrush:
                lx = 0.5; rx = 0.5; lz = -0.75; rz = 0.75
            case .hitstun, .ko:
                lx = 0.45; rx = 0.45; lz = -0.65; rz = 0.65
            case .victory:
                lx = -0.15; rx = -0.15; lz = -1.35; rz = 1.35
                headX = -0.12
            default:
                break
            }
            p.leftArm.eulerAngles = SCNVector3(lx, 0, lz)
            p.rightArm.eulerAngles = SCNVector3(rx, 0, rz)
            p.leftLeg?.eulerAngles = SCNVector3(legSwing, 0, 0)
            p.rightLeg?.eulerAngles = SCNVector3(-legSwing, 0, 0)
            p.head.eulerAngles = SCNVector3(headX, sway * 2, 0)
        }

        // Stand: hovers and sways behind the shoulder, lunges on attacks.
        let glow = max(0, min(1, standGlow))
        standPivot.isHidden = glow < 0.01
        standPivot.opacity = CGFloat(glow)
        let gs = 1.1 * (0.84 + 0.16 * glow)
        standPivot.scale = SCNVector3(gs, gs, gs)

        var sp = SIMD3<Float>(standBaseX, 0.22 + sin(t * 2.0) * 0.085, standBaseZ + sin(t * 1.3) * 0.04)
        var se = SIMD3<Float>(-0.05, 0.10 + sin(t * 0.8) * 0.12, 0)

        switch anim {
        case .barrage:
            let vib = sin(t * 62.0)
            sp = SIMD3<Float>(0.14, 0.34 + sin(t * 47.0) * 0.04, 0.04 + vib * 0.10)
            se = SIMD3<Float>(-0.18 + vib * 0.04, vib * 0.22, 0)
        case .light, .medium, .heavy, .flourish, .hha, .gha:
            let strike = pulse(progress)
            let reach: Float = (anim == .hha || anim == .gha) ? 1.35 : 1.0
            sp.z = standBaseZ - 0.88 * reach * strike
            sp.x = standBaseX - 0.42 * strike
            sp.y = 0.22 + 0.28 * strike
            se = SIMD3<Float>(-0.15 - 0.12 * strike, 0.38 * twistSign * strike, 0)
        case .guard:
            sp = SIMD3<Float>(0.18, 0.20 + sin(t * 2.0) * 0.03, -0.12)
            se = SIMD3<Float>(0.05, 0.05, 0)
        case .guardCrush, .hitstun:
            spzOffset(&sp, amount: 0.35)
            sp.y = 0.10
            se = SIMD3<Float>(0.24, 0, sin(t * 9.0) * 0.15)
        case .ko:
            let fade = animDuration > 0 ? max(0, 1 - animTime / 0.45) : 0
            standPivot.opacity = CGFloat(glow * fade)
            sp.z = standBaseZ + 0.35 * min(1, animTime / 0.5)
            sp.y = 0.06
        case .victory:
            sp.y = 0.30 + sin(t * 2.0) * 0.06
            sp.z = standBaseZ + 0.15
            se = SIMD3<Float>(-0.10, sin(t * 1.2) * 0.25, 0)
        default:
            break
        }
        standPivot.position = SCNVector3(sp.x, sp.y, sp.z)
        standPivot.eulerAngles = SCNVector3(se.x, se.y, se.z)

        if let g = standParts, !g.body.isHidden {
            let attacking = anim == .barrage
            g.leftArm.eulerAngles = SCNVector3(attacking ? 1.3 + 0.2 * sin(t * 44.0) : 0.55, 0, -0.3)
            g.rightArm.eulerAngles = SCNVector3(attacking ? 1.3 - 0.2 * sin(t * 44.0) : 0.55, 0, 0.3)
            g.head.eulerAngles = SCNVector3(-0.05, 0, 0)
        }
    }

    private func spzOffset(_ p: inout SIMD3<Float>, amount: Float) {
        p.z += amount
    }
}

extension simd_quatf {
    /// Builds a quaternion from SceneKit-style Euler angles (pitch X, yaw Y, roll Z).
    init(eulerAngles e: SCNVector3) {
        let qx = simd_quatf(angle: Float(e.x), axis: SIMD3<Float>(1, 0, 0))
        let qy = simd_quatf(angle: Float(e.y), axis: SIMD3<Float>(0, 1, 0))
        let qz = simd_quatf(angle: Float(e.z), axis: SIMD3<Float>(0, 0, 1))
        self = simd_mul(simd_mul(qy, qx), qz)
    }
}

// MARK: - Battlefield (camera, arena, lights, effects)

final class Battlefield {
    let scene: SCNScene
    let player: FighterRig
    let boss: FighterRig

    private let cameraNode = SCNNode()
    private let camera = SCNCamera()

    private var playerTarget = CombatRules.startPlayer
    private var bossTarget = CombatRules.startOpponent
    private var playerDisplay = CombatRules.startPlayer
    private var bossDisplay = CombatRules.startOpponent
    private var playerYaw: Float = 0
    private var bossYaw: Float = .pi
    private var elapsed: Float = 0
    private var shakeAmount: Float = 0
    private var drama: Float = 0
    private var dramaTarget: Float = 0
    private var focusOnPlayer: Bool = true
    private var breakables: [SCNNode] = []

    private var cameraMode: CameraMode = .normal
    private var modeTime: Float = 0
    private var camPos = SIMD3<Float>(0, 1.9, 6.2)
    private var camLook = SIMD3<Float>(0, 1.15, 0)
    private var camFov: Float = 44
    private var currentTheme: StageTheme = .void

    private let floorMaterial = SCNMaterial()
    private let discMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.11, green: 0.09, blue: 0.24, alpha: 1))
    private let ringMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.55, green: 0.35, blue: 1.0, alpha: 1))
    private let innerRingMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.25, green: 0.7, blue: 0.95, alpha: 1))
    private let glowMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.5, green: 0.3, blue: 1.0, alpha: 1))
    private let windowMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.95, green: 0.3, blue: 0.6, alpha: 1))
    private let haloMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.95, green: 0.75, blue: 0.35, alpha: 1))

    private let keyLight = SCNLight()
    private let rimLight = SCNLight()

    private var motes: [SCNNode] = []
    private var moteSpeeds: [Float] = []
    private var moteMaterials: [SCNMaterial] = []

    init(playerDef: FighterDef) {
        let skin = UIColor(red: 0.96, green: 0.80, blue: 0.68, alpha: 1)
        scene = SCNScene()
        scene.background.contents = UIColor(red: 0.02, green: 0.02, blue: 0.06, alpha: 1)
        scene.fogStartDistance = 20
        scene.fogEndDistance = 48
        scene.fogColor = UIColor(red: 0.04, green: 0.03, blue: 0.12, alpha: 1)

        camera.fieldOfView = 44
        camera.zNear = 0.1
        camera.zFar = 120
        camera.wantsHDR = false
        cameraNode.camera = camera
        cameraNode.name = "battleCamera"

        boss = FighterRig(
            blueprint: RigBlueprint.blueprint(for: "boss"),
            body: UIColor(red: 0.16, green: 0.05, blue: 0.09, alpha: 1),
            coat: UIColor(red: 0.08, green: 0.02, blue: 0.05, alpha: 1),
            accent: UIColor(red: 0.95, green: 0.78, blue: 0.25, alpha: 1),
            skin: UIColor(red: 0.86, green: 0.78, blue: 0.74, alpha: 1),
            hair: UIColor(red: 0.95, green: 0.85, blue: 0.4, alpha: 1),
            aura: UIColor(red: 1.0, green: 0.2, blue: 0.28, alpha: 1),
            ringColor: UIColor(red: 1.0, green: 0.2, blue: 0.28, alpha: 1),
            withGhost: true
        )
        boss.setFighter(FighterCatalog.vampireDIO, role: "opponent")

        player = FighterRig(
            blueprint: RigBlueprint.blueprint(for: playerDef.rigKey),
            body: playerDef.bodyColor,
            coat: playerDef.coatColor,
            accent: playerDef.accentColor,
            skin: skin,
            hair: playerDef.hairColor,
            aura: playerDef.auraColor,
            ringColor: playerDef.auraColor,
            withGhost: true
        )
        player.setFighter(playerDef, role: "fighter")

        floorMaterial.lightingModel = .blinn
        floorMaterial.diffuse.contents = UIColor(red: 0.09, green: 0.08, blue: 0.15, alpha: 1)
        floorMaterial.specular.contents = UIColor(white: 0.18, alpha: 1)
        floorMaterial.shininess = 0.25

        scene.rootNode.addChildNode(cameraNode)
        buildArena()
        buildLights()
        buildMotes()
        scene.rootNode.addChildNode(player.root)
        scene.rootNode.addChildNode(boss.root)
        snapCameraToDefault()
        resetActors(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startOpponent)
    }

    // MARK: Scene construction

    private func buildArena() {
        let lib = MaterialLibrary.shared

        let floorGeo = SCNPlane(width: 40, height: 30)
        floorGeo.materials = [floorMaterial]
        let floor = SCNNode(geometry: floorGeo)
        floor.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        floor.position = SCNVector3(0, -0.02, -2)
        scene.rootNode.addChildNode(floor)

        let discGeo = SCNCylinder(radius: 5.6, height: 0.05)
        discGeo.materials = [discMaterial]
        let disc = SCNNode(geometry: discGeo)
        disc.scale = SCNVector3(1.0, 1.0, 0.42)
        disc.position = SCNVector3(0, 0.01, -0.2)
        scene.rootNode.addChildNode(disc)

        let ringGeo = SCNTorus(ringRadius: 5.6, pipeRadius: 0.045)
        ringGeo.materials = [ringMaterial]
        let ring = SCNNode(geometry: ringGeo)
        ring.scale = SCNVector3(1.0, 1.0, 0.42)
        ring.position = SCNVector3(0, 0.06, -0.2)
        scene.rootNode.addChildNode(ring)

        let innerRingGeo = SCNTorus(ringRadius: 3.1, pipeRadius: 0.02)
        innerRingGeo.materials = [innerRingMaterial]
        let innerRing = SCNNode(geometry: innerRingGeo)
        innerRing.scale = SCNVector3(1.0, 1.0, 0.42)
        innerRing.position = SCNVector3(0, 0.06, -0.2)
        scene.rootNode.addChildNode(innerRing)

        let pillarGeo = SCNCylinder(radius: 0.16, height: 4.2)
        pillarGeo.materials = [lib.constant(UIColor(red: 0.09, green: 0.08, blue: 0.2, alpha: 1))]
        let glowGeo = SCNBox(width: 0.06, height: 3.0, length: 0.06, chamferRadius: 0.02)
        glowGeo.materials = [glowMaterial]
        let pillarSpots: [(Float, Float)] = [(-6.2, -1.6), (6.2, -1.6), (-5.6, -4.4), (5.6, -4.4)]
        for spot in pillarSpots {
            let pillar = SCNNode(geometry: pillarGeo)
            pillar.position = SCNVector3(spot.0, 2.1, spot.1)
            scene.rootNode.addChildNode(pillar)
            let glow = SCNNode(geometry: glowGeo)
            glow.position = SCNVector3(spot.0, 2.1, spot.1 + 0.19)
            scene.rootNode.addChildNode(glow)
        }

        let towerGeo = SCNBox(width: 1.1, height: 7.5, length: 1.1, chamferRadius: 0.05)
        towerGeo.materials = [lib.constant(UIColor(red: 0.05, green: 0.05, blue: 0.13, alpha: 1))]
        let windowGeo = SCNBox(width: 0.18, height: 5.2, length: 0.06, chamferRadius: 0.02)
        windowGeo.materials = [windowMaterial]
        let towers: [(Float, Float, Float)] = [(-7.0, -8.5, 8.0), (-3.2, -10.5, 9.0), (2.8, -11.0, 8.0), (7.2, -9.0, 7.0)]
        for towerSpot in towers {
            let tower = SCNNode(geometry: towerGeo)
            tower.position = SCNVector3(towerSpot.0, 3.75, towerSpot.1)
            scene.rootNode.addChildNode(tower)
            let windowNode = SCNNode(geometry: windowGeo)
            windowNode.position = SCNVector3(towerSpot.0, 4.2, towerSpot.1 + 0.57)
            windowNode.scale = SCNVector3(1, towerSpot.2 / 7.0, 1)
            scene.rootNode.addChildNode(windowNode)
        }

        let haloGeo = SCNTorus(ringRadius: 3.2, pipeRadius: 0.06)
        haloGeo.materials = [haloMaterial]
        let halo = SCNNode(geometry: haloGeo)
        halo.position = SCNVector3(0, 3.8, -7.5)
        halo.eulerAngles = SCNVector3(1.2, 0, 0)
        scene.rootNode.addChildNode(halo)

        let crateGeo = SCNBox(width: 0.4, height: 0.4, length: 0.4, chamferRadius: 0.04)
        crateGeo.materials = [lib.cel(UIColor(red: 0.32, green: 0.28, blue: 0.52, alpha: 1))]
        let crateSpots: [(Float, Float)] = [(-5.0, 0.7), (5.0, 0.7), (-5.2, -1.8), (5.2, -1.8)]
        for spot in crateSpots {
            let crate = SCNNode(geometry: crateGeo)
            crate.position = SCNVector3(spot.0, 0.2, spot.1)
            scene.rootNode.addChildNode(crate)
            breakables.append(crate)
        }
    }

    private func buildLights() {
        keyLight.type = .directional
        keyLight.color = UIColor(red: 1.0, green: 0.86, blue: 0.66, alpha: 1)
        keyLight.intensity = 1150
        keyLight.castsShadow = true
        keyLight.shadowRadius = 4
        keyLight.shadowColor = UIColor(white: 0, alpha: 0.62)
        keyLight.shadowMapSize = CGSize(width: 2048, height: 2048)
        keyLight.shadowSampleCount = 8
        keyLight.orthographicScale = 10
        keyLight.automaticallyAdjustsShadowProjection = false
        keyLight.zNear = 0.5
        keyLight.zFar = 46
        let keyNode = SCNNode()
        keyNode.light = keyLight
        keyNode.position = SCNVector3(4.0, 8.0, 7.0)
        keyNode.look(at: SCNVector3(0, 0.9, -0.2))
        scene.rootNode.addChildNode(keyNode)

        rimLight.type = .directional
        rimLight.color = UIColor(red: 0.42, green: 0.58, blue: 1.0, alpha: 1)
        rimLight.intensity = 760
        rimLight.castsShadow = false
        let rimNode = SCNNode()
        rimNode.light = rimLight
        rimNode.position = SCNVector3(-4.5, 4.0, -6.5)
        rimNode.look(at: SCNVector3(0, 1.1, 0))
        scene.rootNode.addChildNode(rimNode)

        let fill = SCNLight()
        fill.type = .directional
        fill.color = UIColor(red: 0.86, green: 0.82, blue: 1.0, alpha: 1)
        fill.intensity = 420
        fill.castsShadow = false
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.position = SCNVector3(1.0, 2.6, 9.0)
        fillNode.look(at: SCNVector3(0, 1.2, 0))
        scene.rootNode.addChildNode(fillNode)

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = UIColor(red: 0.42, green: 0.42, blue: 0.66, alpha: 1)
        ambient.intensity = 300
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)
    }

    private func buildMotes() {
        for _ in 0..<24 {
            let mat = SCNMaterial()
            mat.lightingModel = .constant
            mat.diffuse.contents = VFXFactory.mote(color: UIColor(red: 1.0, green: 0.85, blue: 0.45, alpha: 1))
            mat.blendMode = .add
            mat.writesToDepthBuffer = false
            mat.readsFromDepthBuffer = false
            mat.isDoubleSided = true
            let geo = SCNPlane(width: 0.085, height: 0.085)
            geo.materials = [mat]
            let node = SCNNode(geometry: geo)
            node.position = SCNVector3(
                Float.random(in: -6.0...6.0),
                Float.random(in: 0.2...4.0),
                Float.random(in: -5.0...2.0)
            )
            node.constraints = [SCNBillboardConstraint()]
            node.renderingOrder = 20
            node.opacity = CGFloat(Float.random(in: 0.35...0.85))
            scene.rootNode.addChildNode(node)
            motes.append(node)
            moteSpeeds.append(Float.random(in: 0.08...0.3))
            moteMaterials.append(mat)
        }
    }

    // MARK: State injection

    private func snapCameraToDefault() {
        let midpoint = (playerDisplay + bossDisplay) * 0.5
        camPos = SIMD3<Float>(min(max(midpoint.x + 0.7, -1.4), 1.4), 1.85, 6.2)
        camLook = SIMD3<Float>(midpoint.x * 0.7, 1.12, 0)
        camFov = 44
        cameraNode.simdPosition = camPos
        cameraNode.look(at: SCNVector3(camLook.x, camLook.y, camLook.z))
        camera.fieldOfView = CGFloat(camFov)
    }

    func configureOpponent(_ def: FighterDef) {
        print("[Battlefield] configureOpponent fighterID=\(def.id) rigKey=\(def.rigKey) standKey=\(def.standKey ?? "none")")
        boss.setFighter(def, role: "opponent")
        boss.standGlow = 1.0
    }

    func configurePlayer(_ def: FighterDef) {
        print("[Battlefield] configurePlayer fighterID=\(def.id) rigKey=\(def.rigKey) standKey=\(def.standKey ?? "none")")
        player.setFighter(def, role: "fighter")
        player.standGlow = 1.0
    }

    func resetActors(playerPos: SIMD3<Float>, bossPos: SIMD3<Float>) {
        playerTarget = playerPos
        bossTarget = bossPos
        playerDisplay = playerPos
        bossDisplay = bossPos
        shakeAmount = 0
        playerYaw = yawFacing(from: playerPos, to: bossPos)
        bossYaw = yawFacing(from: bossPos, to: playerPos)
        player.resetPose()
        boss.resetPose()
        player.root.simdPosition = playerPos
        boss.root.simdPosition = bossPos
        player.root.eulerAngles = SCNVector3(0, playerYaw, 0)
        boss.root.eulerAngles = SCNVector3(0, bossYaw, 0)
        drama = 0
        dramaTarget = 0
        cameraMode = .normal
        modeTime = 0
        snapCameraToDefault()
        for crate in breakables where crate.parent == nil {
            scene.rootNode.addChildNode(crate)
        }
    }

    /// Retints the arena, lights and particles for the stage theme.
    func applyStage(_ spec: StageSpec) {
        let theme = spec.theme
        currentTheme = theme
        floorMaterial.diffuse.contents = VFXFactory.floor(base: theme.floorColor, line: theme.ringColor.dimmed(0.4))
        discMaterial.diffuse.contents = theme.floorColor.dimmed(1.4)
        ringMaterial.diffuse.contents = theme.ringColor
        ringMaterial.emission.contents = theme.ringColor.dimmed(0.45)
        innerRingMaterial.diffuse.contents = theme.accentColor
        glowMaterial.diffuse.contents = theme.ringColor
        windowMaterial.diffuse.contents = theme.accentColor
        haloMaterial.diffuse.contents = theme.accentColor
        scene.fogColor = theme.fogColor
        scene.background.contents = VFXFactory.sky(top: theme.fogColor.dimmed(1.1), bottom: theme.accentColor.dimmed(0.35))

        switch theme {
        case .cairo, .void:
            keyLight.color = UIColor(red: 1.0, green: 0.8, blue: 0.5, alpha: 1)
            rimLight.color = UIColor(red: 0.5, green: 0.62, blue: 1.0, alpha: 1)
        case .florida, .morioh:
            keyLight.color = UIColor(red: 0.9, green: 0.95, blue: 1.0, alpha: 1)
            rimLight.color = UIColor(red: 0.7, green: 0.45, blue: 1.0, alpha: 1)
        default:
            keyLight.color = UIColor(red: 1.0, green: 0.9, blue: 0.78, alpha: 1)
            rimLight.color = UIColor(red: 0.4, green: 0.62, blue: 1.0, alpha: 1)
        }

        let moteImage = VFXFactory.mote(color: theme.accentColor)
        for m in moteMaterials {
            m.diffuse.contents = moteImage
        }
    }

    func setTimeStop(_ on: Bool) {
        MaterialLibrary.shared.setTimeStop(on)
    }

    func setDrama(_ value: Float) {
        dramaTarget = max(0, min(1, value))
    }

    func setFocus(player isPlayer: Bool) {
        focusOnPlayer = isPlayer
    }

    func setCameraMode(_ mode: CameraMode) {
        guard mode != cameraMode else { return }
        cameraMode = mode
        modeTime = 0
    }

    func setPlayerStandGlow(_ value: Float) {
        player.standGlow = max(0, min(1, value))
    }

    func setBossStandGlow(_ value: Float) {
        boss.standGlow = max(0, min(1, value))
    }

    func setActorsVisible(_ visible: Bool) {
        player.root.isHidden = !visible
        boss.root.isHidden = !visible
    }

    func setActorTargets(playerPos: SIMD3<Float>, bossPos: SIMD3<Float>) {
        playerTarget = playerPos
        bossTarget = bossPos
    }

    func shake(_ amount: Float) {
        shakeAmount = max(shakeAmount, amount)
    }

    func fistImpactPoint(left: Bool) -> SCNVector3 {
        player.fistWorldPosition(left: left)
    }

    func standFistPoint(left: Bool) -> SCNVector3 {
        player.standFistWorldPosition(left: left)
    }

    func playerHeadPosition() -> SCNVector3 {
        player.headWorldPosition()
    }

    func bossHeadPosition() -> SCNVector3 {
        boss.headWorldPosition()
    }

    // MARK: Per-frame update

    func tick(dt: Double, time: Float) {
        let fdt = Float(dt)
        elapsed += fdt

        let follow = min(1, fdt * 22)
        playerDisplay = simd_mix(playerDisplay, playerTarget, SIMD3<Float>(repeating: follow))
        bossDisplay = simd_mix(bossDisplay, bossTarget, SIMD3<Float>(repeating: follow))
        player.root.simdPosition = playerDisplay
        boss.root.simdPosition = bossDisplay

        let playerTargetYaw = yawFacing(from: playerDisplay, to: bossDisplay)
        playerYaw = lerpAngle(playerYaw, playerTargetYaw, min(1, fdt * 14))
        player.root.eulerAngles = SCNVector3(0, playerYaw, 0)
        let bossTargetYaw = yawFacing(from: bossDisplay, to: playerDisplay)
        bossYaw = lerpAngle(bossYaw, bossTargetYaw, min(1, fdt * 14))
        boss.root.eulerAngles = SCNVector3(0, bossYaw, 0)

        player.tick(dt: fdt, time: elapsed)
        boss.tick(dt: fdt, time: elapsed)

        drama += (dramaTarget - drama) * min(1, fdt * 4)
        updateCamera(fdt: fdt)
        updateMotes(fdt: fdt)
    }

    private func updateMotes(fdt: Float) {
        for (i, mote) in motes.enumerated() {
            var p = mote.simdPosition
            p.y += moteSpeeds[i] * fdt
            p.x += sin(elapsed * 0.6 + Float(i)) * 0.06 * fdt
            if p.y > 4.2 {
                p = SIMD3<Float>(Float.random(in: -6.0...6.0), 0.15, Float.random(in: -5.0...2.0))
            }
            mote.simdPosition = p
        }
    }

    private func updateCamera(fdt: Float) {
        modeTime += fdt
        let pPos = playerDisplay
        let oPos = bossDisplay
        let midpoint = (pPos + oPos) * 0.5
        let focus = focusOnPlayer ? pPos : oPos
        let other = focusOnPlayer ? oPos : pPos
        let toOther = other - focus
        let sep = max(simd_length(toOther), 0.001)
        let dir = toOther / sep

        var desiredPos: SIMD3<Float>
        var desiredLook: SIMD3<Float>
        var desiredFov: Float = 44

        switch cameraMode {
        case .normal:
            let spread = abs(pPos.x - oPos.x)
            let back: Float = 5.5 + min(spread, 6.0) * 0.26 - drama * 1.3
            let cx = min(max(midpoint.x + 0.85, -1.4), 1.4)
            desiredPos = SIMD3<Float>(cx, 1.82 - drama * 0.2 + min(spread, 5.0) * 0.04, back)
            desiredLook = SIMD3<Float>(midpoint.x * 0.82, 1.12, 0)
            desiredFov = 44 - drama * 7
        case .hha:
            desiredPos = focus + SIMD3<Float>(0, 1.42, 3.0) + dir * 1.05
            desiredLook = focus + SIMD3<Float>(0, 1.22, 0) + dir * 0.55
            desiredFov = 31
        case .gha:
            let angle = modeTime * 2.1
            let radius: Float = 3.3
            desiredPos = midpoint + SIMD3<Float>(cos(angle) * radius, 1.55 + sin(angle * 0.7) * 0.35, 2.6 + sin(angle) * 1.2)
            desiredLook = midpoint + SIMD3<Float>(0, 1.18, 0)
            desiredFov = 34
        case .ko:
            let push = min(1.2, modeTime * 0.7)
            desiredPos = focus + SIMD3<Float>(0, 1.15 - push * 0.2, 3.5 - push * 0.5)
            desiredLook = focus + SIMD3<Float>(0, 0.75, 0)
            desiredFov = 37
        case .victory:
            let angle = modeTime * 0.9
            let radius: Float = 3.4
            desiredPos = focus + SIMD3<Float>(cos(angle) * radius * 0.6, 1.85, 2.8 + sin(angle) * 0.8)
            desiredLook = focus + SIMD3<Float>(0, 1.15, 0)
            desiredFov = 38
        }

        let blend = min(1, fdt * (cameraMode == .normal ? 5.5 : 3.4))
        camPos = simd_mix(camPos, desiredPos, SIMD3<Float>(repeating: blend))
        camLook = simd_mix(camLook, desiredLook, SIMD3<Float>(repeating: blend))
        camFov += (desiredFov - camFov) * blend

        var finalPos = camPos
        if shakeAmount > 0.001 {
            shakeAmount = max(0, shakeAmount - fdt * 2.6)
            finalPos += SIMD3<Float>(
                Float.random(in: -1...1),
                Float.random(in: -1...1) * 0.75,
                Float.random(in: -1...1) * 0.4
            ) * (shakeAmount * 0.16)
        }
        cameraNode.simdPosition = finalPos
        cameraNode.look(at: SCNVector3(camLook.x, camLook.y, camLook.z))
        camera.fieldOfView = CGFloat(camFov)
    }

    // MARK: Effects

    private func billboardMaterial(image: UIImage, add: Bool) -> SCNMaterial {
        let mat = SCNMaterial()
        mat.lightingModel = .constant
        mat.diffuse.contents = image
        mat.blendMode = add ? .add : .alpha
        mat.writesToDepthBuffer = false
        mat.readsFromDepthBuffer = false
        mat.isDoubleSided = true
        return mat
    }

    func spawnSpark(at position: SCNVector3, color: UIColor, heavy: Bool) {
        spawnBurst(at: position, color: color, heavy: heavy)
        spawnShockwave(at: SCNVector3(position.x, 0.06, position.z), color: color, scale: heavy ? 1.0 : 0.65)
        spawnDebris(at: position, color: color, count: heavy ? 6 : 3)
    }

    func spawnBurst(at position: SCNVector3, color: UIColor, heavy: Bool = false) {
        let plane = SCNPlane(width: 1.0, height: 1.0)
        plane.materials = [billboardMaterial(image: VFXFactory.burst(color: color), add: true)]
        let node = SCNNode(geometry: plane)
        node.position = position
        node.constraints = [SCNBillboardConstraint()]
        node.renderingOrder = 40
        node.scale = SCNVector3(0.3, 0.3, 0.3)
        scene.rootNode.addChildNode(node)
        let target: CGFloat = heavy ? 2.0 : 1.15
        let pop = SCNAction.group([
            SCNAction.scale(to: target, duration: 0.11),
            SCNAction.sequence([SCNAction.wait(duration: 0.04), SCNAction.fadeOut(duration: 0.16)])
        ])
        node.runAction(SCNAction.sequence([pop, SCNAction.removeFromParentNode()]))
    }

    func spawnSlash(at position: SCNVector3, color: UIColor, angle: Float = 0) {
        let plane = SCNPlane(width: 1.9, height: 1.9)
        plane.materials = [billboardMaterial(image: VFXFactory.slash(color: color), add: true)]
        let node = SCNNode(geometry: plane)
        node.position = position
        node.eulerAngles = SCNVector3(0, 0, angle)
        node.constraints = [SCNBillboardConstraint()]
        node.renderingOrder = 45
        node.scale = SCNVector3(0.5, 0.5, 0.5)
        scene.rootNode.addChildNode(node)
        let act = SCNAction.group([
            SCNAction.sequence([SCNAction.scale(to: 1.3, duration: 0.09), SCNAction.scale(to: 1.45, duration: 0.13)]),
            SCNAction.sequence([SCNAction.wait(duration: 0.07), SCNAction.fadeOut(duration: 0.15)])
        ])
        node.runAction(SCNAction.sequence([act, SCNAction.removeFromParentNode()]))
    }

    /// Small radial punch trail used by Stand Barrage.
    func spawnPunchTrail(at position: SCNVector3, color: UIColor) {
        let plane = SCNPlane(width: 0.75, height: 0.75)
        plane.materials = [billboardMaterial(image: VFXFactory.burst(color: color), add: true)]
        let node = SCNNode(geometry: plane)
        node.position = position
        node.constraints = [SCNBillboardConstraint()]
        node.renderingOrder = 44
        node.scale = SCNVector3(0.15, 0.15, 0.15)
        scene.rootNode.addChildNode(node)
        let jitter = SCNVector3(Float.random(in: -0.22...0.22), Float.random(in: -0.18...0.18), 0.12)
        let act = SCNAction.group([
            SCNAction.moveBy(x: CGFloat(jitter.x), y: CGFloat(jitter.y), z: CGFloat(jitter.z), duration: 0.16),
            SCNAction.sequence([SCNAction.scale(to: 0.9, duration: 0.08), SCNAction.fadeOut(duration: 0.1)])
        ])
        node.runAction(SCNAction.sequence([act, SCNAction.removeFromParentNode()]))
    }

    /// Dust puffs kicked up by dashes and sidesteps.
    func spawnDust(at position: SCNVector3, color: UIColor = UIColor(white: 0.85, alpha: 1)) {
        for _ in 0..<5 {
            let plane = SCNPlane(width: 0.3, height: 0.3)
            plane.materials = [billboardMaterial(image: VFXFactory.mote(color: color), add: false)]
            let node = SCNNode(geometry: plane)
            node.position = SCNVector3(position.x + Float.random(in: -0.18...0.18), 0.08, position.z + Float.random(in: -0.1...0.1))
            node.constraints = [SCNBillboardConstraint()]
            node.renderingOrder = 30
            node.scale = SCNVector3(0.3, 0.3, 0.3)
            scene.rootNode.addChildNode(node)
            let dx = CGFloat(Float.random(in: -0.35...0.35))
            let act = SCNAction.group([
                SCNAction.moveBy(x: dx, y: 0.35, z: 0, duration: 0.3),
                SCNAction.sequence([SCNAction.scale(to: 1.0, duration: 0.18), SCNAction.fadeOut(duration: 0.14)])
            ])
            node.runAction(SCNAction.sequence([act, SCNAction.removeFromParentNode()]))
        }
    }

    func spawnShockwave(at position: SCNVector3, color: UIColor, scale: Float = 1.0) {
        let torus = SCNTorus(ringRadius: 0.32, pipeRadius: 0.022)
        let mat = MaterialLibrary.shared.constant(color)
        mat.blendMode = .add
        mat.writesToDepthBuffer = false
        torus.materials = [mat]
        let node = SCNNode(geometry: torus)
        node.position = position
        node.renderingOrder = 35
        node.scale = SCNVector3(0.4 * scale, 0.4 * scale, 0.4 * scale)
        scene.rootNode.addChildNode(node)
        let grow = SCNAction.scale(to: 2.1 * CGFloat(scale), duration: 0.28)
        let fade = SCNAction.fadeOut(duration: 0.28)
        node.runAction(SCNAction.sequence([SCNAction.group([grow, fade]), SCNAction.removeFromParentNode()]))
    }

    private func spawnDebris(at position: SCNVector3, color: UIColor, count: Int) {
        for _ in 0..<count {
            let geo = SCNBox(width: 0.06, height: 0.06, length: 0.06, chamferRadius: 0.01)
            let mat = MaterialLibrary.shared.constant(color)
            mat.blendMode = .add
            mat.writesToDepthBuffer = false
            geo.materials = [mat]
            let node = SCNNode(geometry: geo)
            node.position = position
            node.renderingOrder = 42
            scene.rootNode.addChildNode(node)
            let dx = Float.random(in: -0.9...0.9)
            let dy = Float.random(in: 0.3...1.3)
            let dz = Float.random(in: -0.5...0.7)
            let fly = SCNAction.moveBy(x: CGFloat(dx), y: CGFloat(dy), z: CGFloat(dz), duration: 0.34)
            fly.timingMode = .easeOut
            let spin = SCNAction.rotateBy(x: 3.0, y: 2.0, z: 1.0, duration: 0.34)
            let fade = SCNAction.fadeOut(duration: 0.34)
            node.runAction(SCNAction.sequence([SCNAction.group([fly, spin, fade]), SCNAction.removeFromParentNode()]))
        }
    }

    func spawnLightning(at position: SCNVector3, color: UIColor) {
        let mat = MaterialLibrary.shared.constant(color)
        mat.blendMode = .add
        mat.writesToDepthBuffer = false
        for i in 0..<3 {
            let bolt = SCNBox(width: 0.055, height: 2.6, length: 0.055, chamferRadius: 0.01)
            bolt.materials = [mat]
            let node = SCNNode(geometry: bolt)
            let angle = Float(i) * 2.1 + Float.random(in: 0...0.6)
            node.position = SCNVector3(position.x + cos(angle) * 0.35, position.y + 0.4, position.z + sin(angle) * 0.35)
            node.eulerAngles = SCNVector3(Float.random(in: -0.35...0.35), angle, Float.random(in: -0.4...0.4))
            node.renderingOrder = 55
            node.opacity = 0
            scene.rootNode.addChildNode(node)
            let flash = SCNAction.sequence([
                SCNAction.fadeOpacity(to: 1.0, duration: 0.04),
                SCNAction.wait(duration: 0.10),
                SCNAction.fadeOpacity(to: 0.25, duration: 0.05),
                SCNAction.fadeOpacity(to: 0.9, duration: 0.04),
                SCNAction.fadeOut(duration: 0.16)
            ])
            node.runAction(SCNAction.sequence([flash, SCNAction.removeFromParentNode()]))
        }
        spawnBurst(at: position, color: color, heavy: true)
    }

    func spawnProjectile(from: SIMD3<Float>, to: SIMD3<Float>, color: UIColor, duration: Double = 0.2, completion: (() -> Void)? = nil) {
        let start = SCNVector3(from.x, 1.3, from.z)
        let end = SCNVector3(to.x, 1.3, to.z)
        let geo = SCNSphere(radius: 0.09)
        geo.segmentCount = 8
        let mat = MaterialLibrary.shared.constant(color)
        mat.blendMode = .add
        mat.writesToDepthBuffer = false
        geo.materials = [mat]
        let node = SCNNode(geometry: geo)
        node.position = start
        node.renderingOrder = 50
        scene.rootNode.addChildNode(node)
        let trailPlane = SCNPlane(width: 0.24, height: 0.24)
        trailPlane.materials = [billboardMaterial(image: VFXFactory.burst(color: color), add: true)]
        let trail = SCNNode(geometry: trailPlane)
        trail.constraints = [SCNBillboardConstraint()]
        trail.renderingOrder = 49
        trail.scale = SCNVector3(0.9, 0.9, 0.9)
        node.addChildNode(trail)

        let move = SCNAction.move(to: end, duration: duration)
        move.timingMode = .easeIn
        let finish = SCNAction.run { _ in
            completion?()
        }
        node.runAction(SCNAction.sequence([move, finish, SCNAction.removeFromParentNode()]))
    }

    func spawnDecal(text: String, at position: SCNVector3, color: UIColor, width: CGFloat, hold: Double = 0.3) {
        let plane = SCNPlane(width: width, height: width * 0.5)
        let mat = MaterialLibrary.shared.constant(UIColor.white)
        mat.diffuse.contents = DecalFactory.image(text: text, color: color)
        mat.blendMode = .alpha
        mat.writesToDepthBuffer = false
        mat.readsFromDepthBuffer = false
        mat.isDoubleSided = true
        plane.materials = [mat]

        let node = SCNNode(geometry: plane)
        node.position = position
        node.constraints = [SCNBillboardConstraint()]
        node.renderingOrder = 60
        node.opacity = 0
        node.scale = SCNVector3(0.35, 0.35, 0.35)
        scene.rootNode.addChildNode(node)

        let popIn = SCNAction.group([
            SCNAction.scale(to: 1.0, duration: 0.11),
            SCNAction.fadeOpacity(to: 1.0, duration: 0.08)
        ])
        let wait = SCNAction.wait(duration: hold)
        let fadeOut = SCNAction.group([
            SCNAction.fadeOpacity(to: 0.0, duration: 0.26),
            SCNAction.moveBy(x: 0, y: 0.3, z: 0, duration: 0.26),
            SCNAction.scale(to: 1.25, duration: 0.26)
        ])
        node.runAction(SCNAction.sequence([popIn, wait, fadeOut, SCNAction.removeFromParentNode()]))
    }

    // MARK: Math

    /// Yaw that turns the figure's front (-Z) toward `to`.
    private func yawFacing(from: SIMD3<Float>, to: SIMD3<Float>) -> Float {
        let dx = to.x - from.x
        let dz = to.z - from.z
        return atan2(-dx, -dz)
    }

    private func lerpAngle(_ a: Float, _ b: Float, _ t: Float) -> Float {
        var delta = b - a
        while delta > .pi { delta -= 2 * .pi }
        while delta < -.pi { delta += 2 * .pi }
        return a + delta * t
    }
}
