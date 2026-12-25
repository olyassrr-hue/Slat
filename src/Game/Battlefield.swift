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

// MARK: - Animated fighter rig (real GLB models + procedural fallback)

final class FighterRig {
    let root = SCNNode()
    private let body = SCNNode()
    private let standPivot = SCNNode()
    private let ringMaterial: SCNMaterial
    private let ringNode: SCNNode
    private let shadowNode: SCNNode

    private var blueprint: RigBlueprint
    private var skinColor: UIColor
    private var hairColor: UIColor
    private var palette: (body: UIColor, coat: UIColor, accent: UIColor, aura: UIColor)
    private var withGhost: Bool

    private var parts: FigureParts?
    private var standParts: FigureParts?
    private var modelNode: SCNNode?
    private var standModel: SCNNode?
    private var standMaterials: [SCNMaterial] = []
    private var userKey: String = ""
    private var standKey: String = ""

    var standGlow: Float = 1.0
    var windup: Float = 0.0
    var staggerTimer: Float = 0.0

    private var punchTimer: Float = 0.0
    private var punchLeft = false
    private var hitTimer: Float = 0.0
    private var collapsed = false
    private let phaseOffset: Float
    private let punchDuration: Float = 0.18

    /// Stand offset: behind the user (+Z) and to the shoulder (+X) so meshes never clip.
    private let standBaseX: Float = 0.62
    private let standBaseZ: Float = 0.88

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
        self.phaseOffset = Float.random(in: 0..<6.28)
        self.ringMaterial = MaterialLibrary.shared.constant(ringColor)
        let ringGeo = SCNTorus(ringRadius: 0.52, pipeRadius: 0.022)
        ringGeo.materials = [ringMaterial]
        let ring = SCNNode(geometry: ringGeo)
        ring.position = SCNVector3(0, 0.035, 0)
        self.ringNode = ring

        let shadowGeo = SCNPlane(width: 1.4, height: 1.4)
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
        standPivot.name = "stand"
        root.addChildNode(shadowNode)
        root.addChildNode(body)
        root.addChildNode(ringNode)
        root.addChildNode(standPivot)
        standPivot.opacity = 0
        standPivot.isHidden = true

        rebuildProcedural()
    }

    // MARK: Character / model setup

    func applyUnit(_ unit: SquadUnit) {
        let desiredUser = unit.rigKey
        let desiredStand = unit.standModelKey ?? ""
        if desiredUser != userKey || desiredStand != standKey {
            setCharacter(
                userKey: desiredUser,
                standKey: unit.standModelKey,
                blueprint: RigBlueprint.blueprint(for: unit.rigKey),
                body: unit.bodyColor,
                coat: unit.coatColor,
                accent: unit.accentColor,
                skin: UIColor(red: 0.96, green: 0.80, blue: 0.68, alpha: 1),
                hair: unit.hairColor,
                aura: unit.auraColor
            )
        } else {
            applyPalette(body: unit.bodyColor, coat: unit.coatColor, accent: unit.accentColor, aura: unit.auraColor)
        }
    }

    /// Replaces the user model and the Stand model for the given keys (procedural fallback when missing).
    func setCharacter(
        userKey: String,
        standKey: String?,
        blueprint: RigBlueprint,
        body bodyColor: UIColor,
        coat: UIColor,
        accent: UIColor,
        skin: UIColor,
        hair: UIColor,
        aura: UIColor
    ) {
        self.blueprint = blueprint
        self.skinColor = skin
        self.hairColor = hair
        self.palette = (bodyColor, coat, accent, aura)
        self.userKey = userKey
        self.standKey = standKey ?? ""

        modelNode?.removeFromParentNode()
        modelNode = nil
        if userKey != "boss", let node = ModelCache.node(userKey: userKey, role: "fighter") {
            body.addChildNode(node)
            modelNode = node
            print("[FighterRig] userKey=\(userKey) fighterModel=GLB")
        } else {
            print("[FighterRig] userKey=\(userKey) fighterModel=PROCEDURAL (no GLB loaded)")
        }

        standModel?.removeFromParentNode()
        standModel = nil
        standMaterials = []
        if let key = standKey, let node = ModelCache.node(standKey: key, role: "stand") {
            node.enumerateHierarchy { n, _ in
                guard let geometry = n.geometry else { return }
                for m in geometry.materials {
                    self.standMaterials.append(m)
                }
            }
            standPivot.addChildNode(node)
            standModel = node
            print("[FighterRig] standKey=\(key) standModel=GLB")
        } else {
            print("[FighterRig] standKey=\(standKey ?? "" ) standModel=PROCEDURAL (no GLB file for this Stand)")
        }

        rebuildProcedural()
        applyPalette(body: bodyColor, coat: coat, accent: accent, aura: aura)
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
        body.addChildNode(p.body)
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

    func applyPalette(body bodyColor: UIColor, coat coatColor: UIColor, accent accentColor: UIColor, aura auraColor: UIColor) {
        palette = (bodyColor, coatColor, accentColor, auraColor)
        if let p = parts {
            for m in p.bodyMaterials { m.diffuse.contents = bodyColor }
            for m in p.coatMaterials { m.diffuse.contents = coatColor }
            for m in p.accentMaterials { m.diffuse.contents = accentColor }
            for m in p.auraMaterials { m.diffuse.contents = auraColor }
        }
        if let g = standParts {
            for m in g.bodyMaterials + g.coatMaterials + g.accentMaterials + g.auraMaterials {
                m.diffuse.contents = auraColor
            }
        }
        ringMaterial.diffuse.contents = auraColor
        ringMaterial.emission.contents = auraColor
        for (i, m) in standMaterials.enumerated() where i < standMaterials.count {
            // Subtle aura fill so each Stand pops from the background without losing its textures.
            m.emission.contents = auraColor.dimmed(0.2)
        }
    }

    // MARK: Event triggers

    func triggerPunch(left: Bool) {
        punchLeft = left
        punchTimer = punchDuration
    }

    func flinch() {
        if staggerTimer <= 0 && !collapsed {
            hitTimer = max(hitTimer, 0.16)
        }
    }

    func stagger() {
        staggerTimer = Float(CombatRules.clashStagger)
        hitTimer = 0.2
    }

    func collapse() {
        collapsed = true
        staggerTimer = 0
        hitTimer = 0
        punchTimer = 0
        windup = 0
    }

    func revive() {
        collapsed = false
        staggerTimer = 0
        hitTimer = 0
        punchTimer = 0
        windup = 0
        standGlow = 1
        body.position = SCNVector3Zero
        body.eulerAngles = SCNVector3Zero
        standPivot.isHidden = false
        standPivot.scale = SCNVector3(1.1, 1.1, 1.1)
        ringNode.opacity = 1
    }

    // MARK: World helpers

    var staggerTotal: Float { Float(CombatRules.clashStagger) }

    func fistWorldPosition(left: Bool) -> SCNVector3 {
        if standGlow > 0.35 && !standPivot.isHidden {
            return standPivot.convertPosition(SCNVector3(left ? -0.26 : 0.26, 1.26, -0.85), to: nil)
        }
        if modelNode != nil {
            return body.convertPosition(SCNVector3(left ? -0.24 : 0.24, 1.24, -0.72), to: nil)
        }
        let arm = left ? (parts?.leftArm ?? body) : (parts?.rightArm ?? body)
        return arm.convertPosition(SCNVector3(0, -0.82, 0), to: nil)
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

    func tick(dt: Double, time: Float, move: Float, attacking: Bool) {
        let fdt = Float(dt)

        if collapsed {
            body.position = SCNVector3(0, 0.14, 0.32)
            body.eulerAngles = SCNVector3(1.32, 0, 0.22)
            if let p = parts {
                p.leftArm.eulerAngles = SCNVector3(0.4, 0, -0.7)
                p.rightArm.eulerAngles = SCNVector3(0.3, 0, 0.7)
                p.leftLeg?.eulerAngles = SCNVector3(-0.2, 0, 0)
                p.rightLeg?.eulerAngles = SCNVector3(0.2, 0, 0)
                p.head.eulerAngles = SCNVector3(0.4, 0, 0)
            }
            standPivot.isHidden = true
            standPivot.opacity = 0
            ringNode.opacity = 0.25
            return
        }

        punchTimer = max(0, punchTimer - fdt)
        hitTimer = max(0, hitTimer - fdt)
        staggerTimer = max(0, staggerTimer - fdt)

        // Anticipation: pull back on wind-up, lean into movement and attacks.
        let bob = sin(time * 2.2 + phaseOffset) * 0.024
        var pitch: Float = -0.07 * move + windup * 0.16
        var lunge: Float = 0
        var twist: Float = 0
        var roll: Float = 0
        if staggerTimer > 0 {
            pitch += 0.4
            lunge += 0.28
        } else if hitTimer > 0 {
            let k = hitTimer / 0.16
            pitch += 0.2 * k
            lunge += 0.12 * k
        }
        if attacking {
            pitch -= 0.06
            lunge -= 0.08
            roll = sin(time * 26.0) * 0.03
        }
        if punchTimer > 0 {
            let k = 1 - punchTimer / punchDuration
            let reach = sin(k * .pi)
            lunge -= reach * 0.36
            twist = (punchLeft ? 1 : -1) * reach * 0.32
        }
        body.position = SCNVector3(0, bob, lunge)
        body.eulerAngles = SCNVector3(pitch, twist + sin(time * 0.8 + phaseOffset) * 0.035, sin(time * 1.1 + phaseOffset) * 0.02 + roll)

        if let p = parts {
            let swing = sin(time * 10.0) * 0.55 * move
            p.leftLeg?.eulerAngles = SCNVector3(swing, 0, 0)
            p.rightLeg?.eulerAngles = SCNVector3(-swing, 0, 0)
            var leftX: Float = 0.3 + 0.05 * sin(time * 2.4 + phaseOffset)
            var rightX: Float = 0.3 - 0.05 * sin(time * 2.4 + phaseOffset)
            var leftZ: Float = -0.22
            var rightZ: Float = 0.22
            leftX -= windup * 0.9
            rightX -= windup * 0.9
            if staggerTimer > 0 {
                leftX = 0.5
                rightX = 0.5
                leftZ = -0.6
                rightZ = 0.6
            } else if attacking {
                let beat = sin(time * 30.0 + phaseOffset)
                if beat > 0 {
                    rightX = 1.5 + 0.16 * sin(time * 46.0)
                    leftX = 0.7
                } else {
                    leftX = 1.5 + 0.16 * sin(time * 46.0)
                    rightX = 0.7
                }
                leftZ = -0.05
                rightZ = 0.05
            }
            if punchTimer > 0 {
                let k = 1 - punchTimer / punchDuration
                let reach = 0.6 + 1.0 * sin(k * .pi)
                if punchLeft {
                    leftX = reach
                    leftZ = -0.05
                } else {
                    rightX = reach
                    rightZ = 0.05
                }
            }
            p.leftArm.eulerAngles = SCNVector3(leftX, 0, leftZ)
            p.rightArm.eulerAngles = SCNVector3(rightX, 0, rightZ)
            p.head.eulerAngles = SCNVector3(-windup * 0.12 + sin(time * 1.6 + phaseOffset) * 0.03, sin(time * 0.8 + phaseOffset) * 0.05, 0)
        }

        // Stand: floats behind the shoulder, hovers, and lunges out when the user punches.
        let glow = max(0, min(1, standGlow))
        standPivot.isHidden = glow < 0.01
        standPivot.opacity = CGFloat(glow)
        let gs = 1.1 * (0.84 + 0.16 * glow)
        standPivot.scale = SCNVector3(gs, gs, gs)
        var sx = standBaseX
        var sy: Float = 0.2 + sin(time * 1.9 + phaseOffset) * 0.075
        var sz = standBaseZ + sin(time * 1.2 + phaseOffset) * 0.03
        var sPitch: Float = -0.05
        var sYaw: Float = 0.1 + sin(time * 0.7 + phaseOffset) * 0.1
        if attacking {
            sz -= 0.7 + sin(time * 38.0) * 0.08
            sx -= 0.4
            sPitch = -0.14
        }
        if punchTimer > 0 {
            let k = 1 - punchTimer / punchDuration
            let reach = sin(k * .pi)
            sz -= reach * 1.25
            sx -= reach * 0.34
            sYaw = (punchLeft ? 0.4 : -0.4) * reach
        }
        standPivot.position = SCNVector3(sx, sy, sz)
        standPivot.eulerAngles = SCNVector3(sPitch, sYaw, 0)

        if let g = standParts {
            g.leftArm.eulerAngles = SCNVector3(attacking ? 1.3 + 0.2 * sin(time * 44.0) : 0.55, 0, -0.3)
            g.rightArm.eulerAngles = SCNVector3(attacking ? 1.3 - 0.2 * sin(time * 44.0) : 0.55, 0, 0.3)
            g.head.eulerAngles = SCNVector3(-0.05, 0, 0)
        }
    }
}

// MARK: - Camera mode

enum CameraMode {
    case normal
    case clash
    case ultimate
    case timeStop
    case victory
}

// MARK: - Battlefield (camera, arena, lights, effects)

final class Battlefield {
    let scene: SCNScene
    let player: FighterRig
    let boss: FighterRig

    private let cameraNode = SCNNode()
    private let camera = SCNCamera()

    private var playerTarget = CombatRules.startPlayer
    private var bossTarget = CombatRules.startBoss
    private var playerDisplay = CombatRules.startPlayer
    private var bossDisplay = CombatRules.startBoss
    private var playerYaw: Float = 0
    private var bossYaw: Float = .pi
    private var elapsed: Float = 0
    private var bossClock: Float = 0
    private var shakeAmount: Float = 0
    private var lastBossTarget = CombatRules.startBoss
    private var bossMove: Float = 0
    private var drama: Float = 0
    private var dramaTarget: Float = 0
    private var breakables: [SCNNode] = []

    private var cameraMode: CameraMode = .normal
    private var modeTime: Float = 0
    private var camPos = SIMD3<Float>(0, 2.3, 4.9)
    private var camLook = SIMD3<Float>(0, 1.2, 0)
    private var camFov: Float = 44
    private var currentTheme: StageTheme = .cairo

    // Stage materials (retinted per stage theme)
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

    init(unit: SquadUnit) {
        let skin = UIColor(red: 0.96, green: 0.80, blue: 0.68, alpha: 1)
        scene = SCNScene()
        scene.background.contents = UIColor(red: 0.02, green: 0.02, blue: 0.06, alpha: 1)
        scene.fogStartDistance = 18
        scene.fogEndDistance = 44
        scene.fogColor = UIColor(red: 0.04, green: 0.03, blue: 0.12, alpha: 1)

        camera.fieldOfView = 44
        camera.zNear = 0.1
        camera.zFar = 120
        camera.wantsHDR = false
        cameraNode.camera = camera
        cameraNode.name = "battleCamera"

        let bossBlueprint = RigBlueprint.blueprint(for: "boss")
        boss = FighterRig(
            blueprint: bossBlueprint,
            body: UIColor(red: 0.16, green: 0.05, blue: 0.09, alpha: 1),
            coat: UIColor(red: 0.08, green: 0.02, blue: 0.05, alpha: 1),
            accent: UIColor(red: 0.95, green: 0.78, blue: 0.25, alpha: 1),
            skin: UIColor(red: 0.86, green: 0.78, blue: 0.74, alpha: 1),
            hair: UIColor(red: 0.95, green: 0.85, blue: 0.4, alpha: 1),
            aura: UIColor(red: 1.0, green: 0.2, blue: 0.28, alpha: 1),
            ringColor: UIColor(red: 1.0, green: 0.2, blue: 0.28, alpha: 1),
            withGhost: false
        )

        let blueprint = RigBlueprint.blueprint(for: unit.rigKey)
        player = FighterRig(
            blueprint: blueprint,
            body: unit.bodyColor,
            coat: unit.coatColor,
            accent: unit.accentColor,
            skin: skin,
            hair: unit.hairColor,
            aura: unit.auraColor,
            ringColor: unit.auraColor,
            withGhost: true
        )
        player.applyUnit(unit)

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
        resetActors(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startBoss)
    }

    // MARK: Scene construction

    private func buildArena() {
        let lib = MaterialLibrary.shared

        // Textured stone floor with a soft vignette (bigger arena for landscape play).
        let floorGeo = SCNPlane(width: 36, height: 36)
        floorGeo.materials = [floorMaterial]
        let floor = SCNNode(geometry: floorGeo)
        floor.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        floor.position = SCNVector3(0, -0.02, -2)
        scene.rootNode.addChildNode(floor)

        let discGeo = SCNCylinder(radius: 4.0, height: 0.05)
        discGeo.materials = [discMaterial]
        let disc = SCNNode(geometry: discGeo)
        disc.position = SCNVector3(0, 0.01, -0.45)
        scene.rootNode.addChildNode(disc)

        let ringGeo = SCNTorus(ringRadius: 4.0, pipeRadius: 0.04)
        ringGeo.materials = [ringMaterial]
        let ring = SCNNode(geometry: ringGeo)
        ring.position = SCNVector3(0, 0.06, -0.45)
        scene.rootNode.addChildNode(ring)

        let innerRingGeo = SCNTorus(ringRadius: 2.55, pipeRadius: 0.02)
        innerRingGeo.materials = [innerRingMaterial]
        let innerRing = SCNNode(geometry: innerRingGeo)
        innerRing.position = SCNVector3(0, 0.06, -0.45)
        scene.rootNode.addChildNode(innerRing)

        // Arena pillars with glow strips
        let pillarGeo = SCNCylinder(radius: 0.16, height: 3.6)
        pillarGeo.materials = [lib.constant(UIColor(red: 0.09, green: 0.08, blue: 0.2, alpha: 1))]
        let glowGeo = SCNBox(width: 0.06, height: 2.6, length: 0.06, chamferRadius: 0.02)
        glowGeo.materials = [glowMaterial]
        let pillarSpots: [(Float, Float)] = [(-5.0, -2.3), (5.0, -2.3), (-4.7, -5.6), (4.7, -5.6)]
        for spot in pillarSpots {
            let pillar = SCNNode(geometry: pillarGeo)
            pillar.position = SCNVector3(spot.0, 1.8, spot.1)
            scene.rootNode.addChildNode(pillar)
            let glow = SCNNode(geometry: glowGeo)
            glow.position = SCNVector3(spot.0, 1.8, spot.1 + 0.19)
            scene.rootNode.addChildNode(glow)
        }

        // Backdrop skyline
        let towerGeo = SCNBox(width: 1.1, height: 7.0, length: 1.1, chamferRadius: 0.05)
        towerGeo.materials = [lib.constant(UIColor(red: 0.05, green: 0.05, blue: 0.13, alpha: 1))]
        let windowGeo = SCNBox(width: 0.18, height: 5.0, length: 0.06, chamferRadius: 0.02)
        windowGeo.materials = [windowMaterial]
        let towers: [(Float, Float, Float)] = [(-6.2, -9.5, 8.0), (-2.8, -12.0, 9.0), (2.4, -12.5, 8.0), (6.4, -10.0, 7.0)]
        for towerSpot in towers {
            let tower = SCNNode(geometry: towerGeo)
            tower.position = SCNVector3(towerSpot.0, 3.5, towerSpot.1)
            scene.rootNode.addChildNode(tower)
            let windowNode = SCNNode(geometry: windowGeo)
            windowNode.position = SCNVector3(towerSpot.0, 4.0, towerSpot.1 + 0.57)
            windowNode.scale = SCNVector3(1, towerSpot.2 / 7.0, 1)
            scene.rootNode.addChildNode(windowNode)
        }

        // Golden halo behind the boss
        let haloGeo = SCNTorus(ringRadius: 2.8, pipeRadius: 0.055)
        haloGeo.materials = [haloMaterial]
        let halo = SCNNode(geometry: haloGeo)
        halo.position = SCNVector3(0, 3.4, -8.2)
        halo.eulerAngles = SCNVector3(1.2, 0, 0)
        scene.rootNode.addChildNode(halo)

        // Breakable stage props
        let crateGeo = SCNBox(width: 0.4, height: 0.4, length: 0.4, chamferRadius: 0.04)
        crateGeo.materials = [lib.cel(UIColor(red: 0.32, green: 0.28, blue: 0.52, alpha: 1))]
        let crateSpots: [(Float, Float)] = [(-3.5, 0.9), (3.5, 0.9), (-3.6, -2.6), (3.6, -2.6), (-2.2, 1.4), (2.2, 1.4)]
        for spot in crateSpots {
            let crate = SCNNode(geometry: crateGeo)
            crate.position = SCNVector3(spot.0, 0.2, spot.1)
            scene.rootNode.addChildNode(crate)
            breakables.append(crate)
        }
    }

    private func buildLights() {
        // Warm key light with real shadows.
        keyLight.type = .directional
        keyLight.color = UIColor(red: 1.0, green: 0.86, blue: 0.66, alpha: 1)
        keyLight.intensity = 1150
        keyLight.castsShadow = true
        keyLight.shadowRadius = 4
        keyLight.shadowColor = UIColor(white: 0, alpha: 0.62)
        keyLight.shadowMapSize = CGSize(width: 2048, height: 2048)
        keyLight.shadowSampleCount = 8
        keyLight.orthographicScale = 9
        keyLight.automaticallyAdjustsShadowProjection = false
        keyLight.zNear = 0.5
        keyLight.zFar = 42
        let keyNode = SCNNode()
        keyNode.light = keyLight
        keyNode.position = SCNVector3(4.0, 8.0, 6.0)
        keyNode.look(at: SCNVector3(0, 0.9, -0.3))
        scene.rootNode.addChildNode(keyNode)

        // Cool rim light from behind for silhouette pop.
        rimLight.type = .directional
        rimLight.color = UIColor(red: 0.42, green: 0.58, blue: 1.0, alpha: 1)
        rimLight.intensity = 760
        rimLight.castsShadow = false
        let rimNode = SCNNode()
        rimNode.light = rimLight
        rimNode.position = SCNVector3(-4.5, 4.0, -6.5)
        rimNode.look(at: SCNVector3(0, 1.1, 0))
        scene.rootNode.addChildNode(rimNode)

        // Soft front fill so faces and textures stay readable.
        let fill = SCNLight()
        fill.type = .directional
        fill.color = UIColor(red: 0.86, green: 0.82, blue: 1.0, alpha: 1)
        fill.intensity = 420
        fill.castsShadow = false
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.position = SCNVector3(1.0, 2.6, 8.0)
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
        let plane = SCNPlane(width: 0.085, height: 0.085)
        for i in 0..<26 {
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
                Float.random(in: -5.2...5.2),
                Float.random(in: 0.2...4.0),
                Float.random(in: -6.5...2.4)
            )
            node.constraints = [SCNBillboardConstraint()]
            node.renderingOrder = 20
            node.opacity = CGFloat(Float.random(in: 0.35...0.85))
            scene.rootNode.addChildNode(node)
            motes.append(node)
            moteSpeeds.append(Float.random(in: 0.08...0.3))
            moteMaterials.append(mat)
        }
        _ = plane
    }

    // MARK: State injection

    private func snapCameraToDefault() {
        let playerPos = playerDisplay
        let bossPos = bossDisplay
        let midpoint = (playerPos + bossPos) * 0.5
        let toBoss = bossPos - playerPos
        let dir = simd_normalize(toBoss)
        let right = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), dir))
        camPos = playerPos - dir * 4.6 + right * 1.15 + SIMD3<Float>(0, 1.95, 0)
        camLook = midpoint + SIMD3<Float>(0, 1.15, 0)
        camFov = 46
        cameraNode.simdPosition = camPos
        cameraNode.look(at: SCNVector3(camLook.x, camLook.y, camLook.z))
        camera.fieldOfView = CGFloat(camFov)
    }

    func resetActors(playerPos: SIMD3<Float>, bossPos: SIMD3<Float>) {
        playerTarget = playerPos
        bossTarget = bossPos
        playerDisplay = playerPos
        bossDisplay = bossPos
        lastBossTarget = bossPos
        bossMove = 0
        shakeAmount = 0
        playerYaw = yawFacing(from: playerPos, to: bossPos)
        bossYaw = yawFacing(from: bossPos, to: playerPos)
        player.revive()
        boss.revive()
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

    func applyUnit(_ unit: SquadUnit) {
        player.applyUnit(unit)
    }

    /// Retints the arena, lights and particles for the current stage theme and picks the boss model.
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

        // Warm / cool contrast: golden twilight for Cairo and the Over Heaven raid, cooler for other parts.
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
        configureBoss(for: spec)
    }

    private func configureBoss(for spec: StageSpec) {
        // Exact boss ID -> character ID mapping from ModelCatalog. Stages without a matching
        // GLB use the procedural boss only; no other character's model is borrowed.
        let entry = ModelCatalog.bossEntry(forStageID: spec.id, mode: spec.mode)
        let key = entry?.characterID ?? "boss"
        let standKey: String? = (entry?.stand != nil) ? entry?.characterID : nil
        print("[Battlefield] configureBoss stage=\(spec.id) mode=\(spec.mode.rawValue) bossID=\(entry.map { $0.characterID == ModelCatalog.vampireDIO.characterID ? "boss_dio" : "boss_dio_over_heaven" } ?? "procedural_boss") userKey=\(key) standKey=\(standKey ?? "none")")
        boss.setCharacter(
            userKey: key,
            standKey: standKey,
            blueprint: RigBlueprint.blueprint(for: "boss"),
            body: UIColor(red: 0.14, green: 0.05, blue: 0.10, alpha: 1),
            coat: UIColor(red: 0.07, green: 0.02, blue: 0.06, alpha: 1),
            accent: spec.theme.accentColor,
            skin: UIColor(red: 0.86, green: 0.78, blue: 0.74, alpha: 1),
            hair: UIColor(red: 0.95, green: 0.85, blue: 0.4, alpha: 1),
            aura: spec.theme.bossAura
        )
        boss.standGlow = standKey != nil ? 1.0 : 0.0
    }

    /// 0 = normal over-the-shoulder camera, 1 = tight dramatic zoom (clash / ultimate).
    func setDrama(_ value: Float) {
        dramaTarget = max(0, min(1, value))
    }

    /// Switches the cinematic camera state (normal, clash, ultimate orbit, tight Time Stop, victory).
    func setCameraMode(_ mode: CameraMode) {
        guard mode != cameraMode else { return }
        cameraMode = mode
        modeTime = 0
    }

    /// Destroys one breakable stage prop with sparks and a manga decal.
    func shatterBreakable() {
        guard let node = breakables.first(where: { $0.parent != nil }) else { return }
        let pos = node.position
        let gold = UIColor(red: 1.0, green: 0.85, blue: 0.4, alpha: 1)
        spawnSpark(at: SCNVector3(pos.x, 0.45, pos.z), color: gold, bossHit: true)
        spawnSpark(at: SCNVector3(pos.x + 0.15, 0.3, pos.z + 0.1), color: UIColor(red: 0.8, green: 0.5, blue: 1.0, alpha: 1), bossHit: false)
        spawnDecal(text: "バキッ", at: SCNVector3(pos.x, 1.0, pos.z), color: gold, width: 1.1, hold: 0.2)
        node.removeFromParentNode()
    }

    func setPlayerStandGlow(_ value: Float) {
        player.standGlow = max(0, min(1, value))
    }

    func setTimeStop(_ on: Bool) {
        MaterialLibrary.shared.setTimeStop(on)
    }

    func setActorTargets(playerPos: SIMD3<Float>, bossPos: SIMD3<Float>) {
        playerTarget = playerPos
        bossTarget = bossPos
    }

    func shake(_ amount: Float) {
        shakeAmount = max(shakeAmount, amount)
    }

    // MARK: Positions for effects

    func fistImpactPoint(left: Bool) -> SCNVector3 {
        player.fistWorldPosition(left: left)
    }

    func playerHeadPosition() -> SCNVector3 {
        player.headWorldPosition()
    }

    func bossHeadPosition() -> SCNVector3 {
        boss.headWorldPosition()
    }

    // MARK: Per-frame update

    func tick(dt: Double, playerMoving: Float, playerBarraging: Bool, bossFrozen: Bool) {
        let fdt = Float(dt)
        elapsed += fdt
        if !bossFrozen {
            bossClock += fdt
        }

        let follow = min(1, fdt * 20)
        playerDisplay = simd_mix(playerDisplay, playerTarget, SIMD3<Float>(repeating: follow))
        bossDisplay = simd_mix(bossDisplay, bossTarget, SIMD3<Float>(repeating: follow))
        player.root.simdPosition = playerDisplay
        boss.root.simdPosition = bossDisplay

        let playerTargetYaw = yawFacing(from: playerDisplay, to: bossDisplay)
        playerYaw = lerpAngle(playerYaw, playerTargetYaw, min(1, fdt * 12))
        player.root.eulerAngles = SCNVector3(0, playerYaw, 0)
        if !bossFrozen {
            let bossTargetYaw = yawFacing(from: bossDisplay, to: playerDisplay)
            bossYaw = lerpAngle(bossYaw, bossTargetYaw, min(1, fdt * 8))
        }
        boss.root.eulerAngles = SCNVector3(0, bossYaw, 0)

        let bossStep = simd_distance(bossTarget, lastBossTarget)
        lastBossTarget = bossTarget
        let bossSpeed = fdt > 0 ? bossStep / fdt : 0
        let bossMoveTarget: Float = bossFrozen ? 0 : min(1, bossSpeed * 0.9)
        bossMove += (bossMoveTarget - bossMove) * min(1, fdt * 8)

        player.tick(dt: dt, time: elapsed, move: min(1, playerMoving), attacking: playerBarraging)
        boss.tick(dt: bossFrozen ? 0 : dt, time: bossClock, move: bossMove, attacking: false)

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
                p = SIMD3<Float>(Float.random(in: -5.2...5.2), 0.15, Float.random(in: -6.5...2.4))
            }
            mote.simdPosition = p
        }
    }

    private func updateCamera(fdt: Float) {
        modeTime += fdt
        let playerPos = playerDisplay
        let bossPos = bossDisplay
        let midpoint = (playerPos + bossPos) * 0.5
        let toBoss = bossPos - playerPos
        let dist = max(simd_length(toBoss), 0.001)
        let dir = toBoss / dist
        let right = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), dir))

        var desiredPos: SIMD3<Float>
        var desiredLook: SIMD3<Float>
        var desiredFov: Float = 46

        switch cameraMode {
        case .normal:
            let tight = drama
            let back: Float = 4.6 - tight * 1.5
            let side: Float = 1.15 - tight * 0.5
            let height: Float = 1.95 - tight * 0.3
            desiredPos = playerPos - dir * back + right * side + SIMD3<Float>(0, height, 0)
            desiredLook = midpoint + dir * (dist * 0.14) + SIMD3<Float>(0, 1.15, 0)
            desiredFov = 46 - tight * 8
        case .clash:
            let side = simd_cross(SIMD3<Float>(0, 1, 0), dir)
            desiredPos = midpoint + side * 2.6 + SIMD3<Float>(0, 1.2, 0) + dir * 0.25
            desiredLook = midpoint + SIMD3<Float>(0, 1.18, 0)
            desiredFov = 36
        case .ultimate:
            let angle = modeTime * 1.9
            let radius: Float = 3.3
            desiredPos = midpoint + SIMD3<Float>(cos(angle) * radius, 1.35 + sin(angle * 0.7) * 0.4, sin(angle) * radius)
            desiredLook = midpoint + SIMD3<Float>(0, 1.15, 0)
            desiredFov = 40
        case .timeStop:
            desiredPos = playerPos - dir * 2.4 + right * 0.5 + SIMD3<Float>(0, 1.4, 0)
            desiredLook = midpoint + SIMD3<Float>(0, 1.25, 0)
            desiredFov = 32
        case .victory:
            let angle = modeTime * 0.8
            let radius: Float = 3.9
            desiredPos = midpoint + SIMD3<Float>(cos(angle) * radius, 1.7, sin(angle) * radius)
            desiredLook = midpoint + SIMD3<Float>(0, 1.15, 0)
            desiredFov = 42
        }

        let blend = min(1, fdt * (cameraMode == .normal ? 5.5 : 3.2))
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

    func spawnSpark(at position: SCNVector3, color: UIColor, bossHit: Bool) {
        spawnBurst(at: position, color: color, bossHit: bossHit)
        spawnShockwave(at: SCNVector3(position.x, 0.06, position.z), color: color, scale: bossHit ? 1.0 : 0.65)
        spawnDebris(at: position, color: color, count: bossHit ? 6 : 3)
    }

    func spawnBurst(at position: SCNVector3, color: UIColor, bossHit: Bool) {
        let plane = SCNPlane(width: 1.0, height: 1.0)
        plane.materials = [billboardMaterial(image: VFXFactory.burst(color: color), add: true)]
        let node = SCNNode(geometry: plane)
        node.position = position
        node.constraints = [SCNBillboardConstraint()]
        node.renderingOrder = 40
        node.scale = SCNVector3(0.3, 0.3, 0.3)
        scene.rootNode.addChildNode(node)
        let target: CGFloat = bossHit ? 1.85 : 1.15
        let pop = SCNAction.group([
            SCNAction.scale(to: target, duration: 0.11),
            SCNAction.sequence([SCNAction.wait(duration: 0.04), SCNAction.fadeOut(duration: 0.16)])
        ])
        node.runAction(SCNAction.sequence([pop, SCNAction.removeFromParentNode()]))
    }

    func spawnSlash(at position: SCNVector3, color: UIColor, angle: Float = 0) {
        let plane = SCNPlane(width: 1.7, height: 1.7)
        plane.materials = [billboardMaterial(image: VFXFactory.slash(color: color), add: true)]
        let node = SCNNode(geometry: plane)
        node.position = position
        node.eulerAngles = SCNVector3(0, 0, angle)
        node.constraints = [SCNBillboardConstraint()]
        node.renderingOrder = 45
        node.scale = SCNVector3(0.5, 0.5, 0.5)
        scene.rootNode.addChildNode(node)
        let act = SCNAction.group([
            SCNAction.sequence([SCNAction.scale(to: 1.25, duration: 0.09), SCNAction.scale(to: 1.4, duration: 0.12)]),
            SCNAction.sequence([SCNAction.wait(duration: 0.07), SCNAction.fadeOut(duration: 0.14)])
        ])
        node.runAction(SCNAction.sequence([act, SCNAction.removeFromParentNode()]))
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

    /// Golden "Reality Overwrite" lightning: three jagged bolts around a target.
    func spawnLightning(at position: SCNVector3, color: UIColor) {
        let gold = color
        let mat = MaterialLibrary.shared.constant(gold)
        mat.blendMode = .add
        mat.writesToDepthBuffer = false
        for i in 0..<3 {
            let bolt = SCNBox(width: 0.055, height: 2.3, length: 0.055, chamferRadius: 0.01)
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
        spawnBurst(at: position, color: gold, bossHit: true)
    }

    /// A glowing projectile that travels from `from` to `to` (Emerald Splash, knives) and then calls back.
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

    /// Emerald Barrier / tripwire zone drawn on the floor.
    func spawnBarrierZone(at position: SIMD3<Float>, color: UIColor) {
        let holder = SCNNode()
        holder.name = "barrier"
        holder.position = SCNVector3(position.x, 0.05, position.z)
        let mat = MaterialLibrary.shared.constant(color)
        mat.blendMode = .add
        mat.writesToDepthBuffer = false
        for r in [0.42, 0.62, 0.82] {
            let torus = SCNTorus(ringRadius: CGFloat(r), pipeRadius: 0.018)
            torus.materials = [mat]
            let node = SCNNode(geometry: torus)
            holder.addChildNode(node)
        }
        for i in 0..<6 {
            let angle = Float(i) * .pi / 3
            let spike = SCNCone(topRadius: 0.0, bottomRadius: 0.07, height: 0.34)
            spike.materials = [mat]
            let node = SCNNode(geometry: spike)
            node.position = SCNVector3(cos(angle) * 0.62, 0.17, sin(angle) * 0.62)
            holder.addChildNode(node)
        }
        holder.renderingOrder = 30
        holder.opacity = 0
        scene.rootNode.addChildNode(holder)
        holder.runAction(SCNAction.fadeOpacity(to: 1.0, duration: 0.12))
    }

    func clearBarrierZones() {
        for node in scene.rootNode.childNodes where node.name == "barrier" {
            node.runAction(SCNAction.sequence([SCNAction.fadeOut(duration: 0.18), SCNAction.removeFromParentNode()]))
        }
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
