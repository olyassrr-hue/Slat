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

// MARK: - Material library (cel shader + Time Stop shader)

final class MaterialLibrary {
    static let shared = MaterialLibrary()

    private var celMaterials: [SCNMaterial] = []
    private var timeStopped = false
    private let celModifier: String?
    private let timeStopModifier: String?

    private init() {
        celModifier = MaterialLibrary.loadShader("cel-light")
        timeStopModifier = MaterialLibrary.loadShader("time-stop")
    }

    private static func loadShader(_ name: String) -> String? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "metal") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    /// Two-tone cel material. The lighting math lives in assets/shaders/cel-light.metal.
    func cel(_ color: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = color
        m.specular.contents = UIColor(white: 0.04, alpha: 1)
        m.shininess = 0.05
        if let celModifier = celModifier {
            var modifiers: [SCNShaderModifierEntryPoint: String] = [.lightingModel: celModifier]
            if timeStopped, let timeStopModifier = timeStopModifier {
                modifiers[.fragment] = timeStopModifier
            }
            m.shaderModifiers = modifiers
        }
        celMaterials.append(m)
        return m
    }

    /// Unlit material for emissive arena pieces, sparks and decals.
    func constant(_ color: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = color
        m.isDoubleSided = true
        return m
    }

    /// Swaps the Time Stop screen shader on every cel material (assets/shaders/time-stop.metal).
    func setTimeStop(_ on: Bool) {
        guard on != timeStopped else { return }
        timeStopped = on
        guard let timeStopModifier = timeStopModifier else { return }
        for m in celMaterials {
            var modifiers = m.shaderModifiers ?? [:]
            if on {
                modifiers[.fragment] = timeStopModifier
            } else {
                modifiers.removeValue(forKey: .fragment)
            }
            m.shaderModifiers = modifiers
        }
    }
}

// MARK: - Manga decal factory

enum DecalFactory {
    /// Draws bold, italic, black-outlined manga text into a transparent texture.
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
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: color,
                .strokeColor: UIColor.black,
                .strokeWidth: -9.0,
                .paragraphStyle: paragraph
            ]
            let string = text as NSString
            let bounds = string.size(withAttributes: attributes)
            let rect = CGRect(x: 0, y: (size.height - bounds.height) / 2.0, width: size.width, height: bounds.height)
            string.draw(in: rect, withAttributes: attributes)
        }
    }
}

// MARK: - Procedural fighter figure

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
/// Drop a USDZ model named "<rigKey>.usdz" into the bundle to replace a figure later.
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
                m.transparency = 0.55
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

        // Legs (hidden for Stand ghosts)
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

        // Torso
        bodyNode.addChildNode(capsuleNode(radius: 0.235, height: 0.8, material: bodyMat, at: SCNVector3(0, 1.3, 0)))

        // Long coat (tapers from the shoulders down)
        let coatLength = max(0.2, blueprint.coatLength)
        let coatGeo = SCNCylinder(radiusTop: 0.25, radiusBottom: 0.37, height: CGFloat(coatLength))
        coatGeo.materials = [coatMat]
        let coatNode = SCNNode(geometry: coatGeo)
        coatNode.position = SCNVector3(0, 1.62 - coatLength / 2, 0)
        bodyNode.addChildNode(coatNode)

        // Waist belt / aura ring
        let beltGeo = SCNTorus(ringRadius: 0.25, pipeRadius: 0.035)
        beltGeo.materials = [auraMat]
        let belt = SCNNode(geometry: beltGeo)
        belt.position = SCNVector3(0, 1.02, 0)
        bodyNode.addChildNode(belt)

        // Arms: pivots sit at the shoulders; the arm hangs down along -Y.
        let shoulderGeo = SCNSphere(radius: 0.12)
        shoulderGeo.materials = [bodyMat]
        let leftArm = pivot(at: SCNVector3(-0.34, 1.62, 0), child: capsuleNode(radius: 0.075, height: 0.72, material: coatMat, at: SCNVector3(0, -0.36, 0)))
        let rightArm = pivot(at: SCNVector3(0.34, 1.62, 0), child: capsuleNode(radius: 0.075, height: 0.72, material: coatMat, at: SCNVector3(0, -0.36, 0)))
        let leftShoulder = SCNNode(geometry: shoulderGeo)
        leftArm.addChildNode(leftShoulder)

        let rightShoulderGeo = SCNSphere(radius: 0.12)
        rightShoulderGeo.materials = [bodyMat]
        let rightShoulder = SCNNode(geometry: rightShoulderGeo)
        rightArm.addChildNode(rightShoulder)

        // Gloves (the part that punches)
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

        // Head + hair style
        let head = SCNNode()
        head.position = SCNVector3(0, 1.92, 0)
        let headGeo = SCNSphere(radius: 0.205)
        headGeo.materials = [skinMat]
        head.addChildNode(SCNNode(geometry: headGeo))

        switch blueprint.hair {
        case "tower":
            let towerGeo = SCNCylinder(radiusTop: 0.1, radiusBottom: 0.225, height: 0.52)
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

        default: // "cap"
            let capGeo = SCNCylinder(radiusTop: 0.215, radiusBottom: 0.228, height: 0.14)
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

// MARK: - Animated fighter rig

final class FighterRig {
    let root = SCNNode()
    let body: SCNNode
    let head: SCNNode
    let leftArm: SCNNode
    let rightArm: SCNNode

    private let leftLeg: SCNNode?
    private let rightLeg: SCNNode?

    private let ghostPivot = SCNNode()
    private let ghostParts: FigureParts?
    private var bodyMaterials: [SCNMaterial] = []
    private var coatMaterials: [SCNMaterial] = []
    private var accentMaterials: [SCNMaterial] = []
    private var auraMaterials: [SCNMaterial] = []
    private var ghostMaterials: [SCNMaterial] = []
    private let ringMaterial: SCNMaterial
    private let ringNode: SCNNode

    var standGlow: Float = 1.0
    var windup: Float = 0.0
    var staggerTimer: Float = 0.0

    private var punchTimer: Float = 0.0
    private var punchLeft = false
    private var hitTimer: Float = 0.0
    private var collapsed = false
    private let phaseOffset: Float
    private let punchDuration: Float = 0.2

    init(
        blueprint: RigBlueprint,
        body: UIColor,
        coat: UIColor,
        accent: UIColor,
        skin: UIColor,
        hair: UIColor,
        aura: UIColor,
        ringColor: UIColor,
        withGhost: Bool
    ) {
        let parts = ProceduralFigure.build(blueprint: blueprint, body: body, coat: coat, accent: accent, skin: skin, hair: hair, aura: aura, ghost: false)
        let ghost: FigureParts? = withGhost
            ? ProceduralFigure.build(blueprint: blueprint, body: aura, coat: aura, accent: aura, skin: aura, hair: aura, aura: aura, ghost: true)
            : nil

        self.body = parts.body
        self.head = parts.head
        self.leftArm = parts.leftArm
        self.rightArm = parts.rightArm
        self.leftLeg = parts.leftLeg
        self.rightLeg = parts.rightLeg
        self.bodyMaterials = parts.bodyMaterials
        self.coatMaterials = parts.coatMaterials
        self.accentMaterials = parts.accentMaterials
        self.auraMaterials = parts.auraMaterials
        self.ghostParts = ghost
        self.phaseOffset = Float.random(in: 0..<6.28)
        let ringMat = MaterialLibrary.shared.constant(ringColor)
        self.ringMaterial = ringMat
        let ringGeo = SCNTorus(ringRadius: 0.42, pipeRadius: 0.028)
        ringGeo.materials = [ringMat]
        let ring = SCNNode(geometry: ringGeo)
        ring.position = SCNVector3(0, 0.04, 0)
        self.ringNode = ring

        // All stored properties are set: assemble the node tree.
        root.name = "fighter"
        root.addChildNode(body)
        root.addChildNode(ringNode)

        if let ghost = ghost {
            ghostPivot.addChildNode(ghost.body)
            ghostPivot.position = SCNVector3(0, 0.16, 0.44)
            ghostPivot.opacity = 0
            root.addChildNode(ghostPivot)
            ghostMaterials = ghost.bodyMaterials + ghost.coatMaterials + ghost.accentMaterials + ghost.auraMaterials
        }
    }

    // MARK: Retint

    func applyUnit(_ unit: SquadUnit) {
        applyPalette(body: unit.bodyColor, coat: unit.coatColor, accent: unit.accentColor, aura: unit.auraColor)
    }

    func applyPalette(body bodyColor: UIColor, coat coatColor: UIColor, accent accentColor: UIColor, aura auraColor: UIColor) {
        retint(body: bodyColor, coat: coatColor, accent: accentColor, aura: auraColor)
    }

    private func retint(body bodyColor: UIColor, coat coatColor: UIColor, accent accentColor: UIColor, aura auraColor: UIColor) {
        for m in bodyMaterials { m.diffuse.contents = bodyColor }
        for m in coatMaterials { m.diffuse.contents = coatColor }
        for m in accentMaterials { m.diffuse.contents = accentColor }
        for m in auraMaterials { m.diffuse.contents = auraColor }
        for m in ghostMaterials { m.diffuse.contents = auraColor }
        ringMaterial.diffuse.contents = auraColor
        ringMaterial.emission.contents = auraColor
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
        ghostPivot.opacity = 0
        ghostPivot.scale = SCNVector3(1, 1, 1)
        ringNode.opacity = 1
    }

    // MARK: World helpers

    var staggerTotal: Float { Float(CombatRules.clashStagger) }

    func fistWorldPosition(left: Bool) -> SCNVector3 {
        let arm = left ? leftArm : rightArm
        return arm.convertPosition(SCNVector3(0, -0.82, 0), to: nil)
    }

    func headWorldPosition() -> SCNVector3 {
        head.convertPosition(SCNVector3(0, 0.55, 0), to: nil)
    }

    // MARK: Per-frame pose

    func tick(dt: Double, time: Float, move: Float, attacking: Bool) {
        let fdt = Float(dt)

        if collapsed {
            body.position = SCNVector3(0, 0, 0)
            body.eulerAngles = SCNVector3(1.2, 0, 0.18)
            leftArm.eulerAngles = SCNVector3(0.4, 0, -0.7)
            rightArm.eulerAngles = SCNVector3(0.3, 0, 0.7)
            leftLeg?.eulerAngles = SCNVector3(-0.2, 0, 0)
            rightLeg?.eulerAngles = SCNVector3(0.2, 0, 0)
            head.eulerAngles = SCNVector3(0.4, 0, 0)
            ghostPivot.opacity = 0
            ringNode.opacity = 0.25
            return
        }

        punchTimer = max(0, punchTimer - fdt)
        hitTimer = max(0, hitTimer - fdt)
        staggerTimer = max(0, staggerTimer - fdt)

        // Idle bob + run lean + hit reactions
        let bob = sin(time * 2.5 + phaseOffset) * 0.022
        body.position = SCNVector3(0, bob, 0)
        var pitch: Float = -0.10 * move + windup * 0.16
        if staggerTimer > 0 {
            pitch += 0.38
        } else if hitTimer > 0 {
            pitch += 0.2 * (hitTimer / 0.16)
        }
        if attacking {
            pitch -= 0.08
        }
        body.eulerAngles = SCNVector3(pitch, sin(time * 0.9 + phaseOffset) * 0.05, sin(time * 1.3 + phaseOffset) * 0.03)

        let swing = sin(time * 11.0) * 0.62 * move
        leftLeg?.eulerAngles = SCNVector3(swing, 0, 0)
        rightLeg?.eulerAngles = SCNVector3(-swing, 0, 0)

        // Arms: relaxed guard stance. A positive X rotation swings the hanging arm forward (-Z).
        var leftX: Float = 0.22 + 0.05 * sin(time * 2.4 + phaseOffset)
        var rightX: Float = 0.22 - 0.05 * sin(time * 2.4 + phaseOffset)
        var leftZ: Float = -0.18
        var rightZ: Float = 0.18

        // Wind-up: pull both arms back
        leftX -= windup * 0.95
        rightX -= windup * 0.95

        if staggerTimer > 0 {
            leftX = 0.45
            rightX = 0.45
            leftZ = -0.55
            rightZ = 0.55
        } else if attacking {
            // ORA barrage: alternating piston punches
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
            let reach: Float = 0.6 + 1.05 * sin(k * .pi)
            if punchLeft {
                leftX = reach
                leftZ = -0.04
            } else {
                rightX = reach
                rightZ = 0.04
            }
        }

        leftArm.eulerAngles = SCNVector3(leftX, 0, leftZ)
        rightArm.eulerAngles = SCNVector3(rightX, 0, rightZ)
        head.eulerAngles = SCNVector3(-windup * 0.12 + sin(time * 1.7 + phaseOffset) * 0.03, sin(time * 0.8 + phaseOffset) * 0.06, 0)

        // Stand ghost: floats behind the user and mirrors the punches
        if let ghost = ghostParts {
            let glow = max(0, min(1, standGlow))
            ghostPivot.opacity = CGFloat(glow * 0.62)
            let gs = 0.75 + 0.37 * glow
            ghostPivot.scale = SCNVector3(gs, gs, gs)
            ghostPivot.position = SCNVector3(sin(time * 1.5) * 0.05, 0.16 + sin(time * 2.1) * 0.06, 0.44)
            ghost.body.eulerAngles = SCNVector3(-0.05 + (attacking ? -0.12 : 0), 0.12 * sin(time * 0.7), 0.03 * sin(time * 1.2))
            ghost.leftArm.eulerAngles = SCNVector3(attacking ? leftX : leftX + 0.4, 0, leftZ - 0.25)
            ghost.rightArm.eulerAngles = SCNVector3(attacking ? rightX : rightX + 0.4, 0, rightZ + 0.25)
            ghost.head.eulerAngles = SCNVector3(head.eulerAngles.x, head.eulerAngles.y, 0)
        }
    }
}

// MARK: - Battlefield (camera, arena, lights, effects)

final class Battlefield {
    let scene: SCNScene
    let player: FighterRig
    let boss: FighterRig

    private let cameraNode = SCNNode()
    private let cameraBase = SCNVector3(0, 3.4, 10.4)
    private let cameraBaseEuler = SCNVector3(-0.2, 0, 0)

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

    // Stage materials (retinted per stage theme)
    private let floorMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.07, green: 0.07, blue: 0.16, alpha: 1))
    private let discMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.11, green: 0.09, blue: 0.24, alpha: 1))
    private let ringMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.55, green: 0.35, blue: 1.0, alpha: 1))
    private let innerRingMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.25, green: 0.7, blue: 0.95, alpha: 1))
    private let glowMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.5, green: 0.3, blue: 1.0, alpha: 1))
    private let windowMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.95, green: 0.3, blue: 0.6, alpha: 1))
    private let haloMaterial = MaterialLibrary.shared.constant(UIColor(red: 0.95, green: 0.75, blue: 0.35, alpha: 1))

    init(unit: SquadUnit) {
        let skin = UIColor(red: 0.96, green: 0.80, blue: 0.68, alpha: 1)
        scene = SCNScene()
        scene.background.contents = UIColor(red: 0.02, green: 0.02, blue: 0.06, alpha: 1)
        scene.fogStartDistance = 11
        scene.fogEndDistance = 24
        scene.fogColor = UIColor(red: 0.04, green: 0.03, blue: 0.12, alpha: 1)

        let camera = SCNCamera()
        camera.fieldOfView = 48
        camera.zNear = 0.1
        camera.zFar = 80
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

        // Every stored property is set now.
        cameraNode.position = cameraBase
        cameraNode.eulerAngles = cameraBaseEuler
        scene.rootNode.addChildNode(cameraNode)
        buildArena()
        buildLights()
        scene.rootNode.addChildNode(player.root)
        scene.rootNode.addChildNode(boss.root)
        resetActors(playerPos: CombatRules.startPlayer, bossPos: CombatRules.startBoss)
    }

    // MARK: Scene construction

    private func buildArena() {
        let lib = MaterialLibrary.shared

        let floorGeo = SCNBox(width: 10, height: 0.1, length: 14, chamferRadius: 0)
        floorGeo.materials = [floorMaterial]
        let floor = SCNNode(geometry: floorGeo)
        floor.position = SCNVector3(0, -0.05, -1.5)
        scene.rootNode.addChildNode(floor)

        let discGeo = SCNCylinder(radius: 2.55, height: 0.05)
        discGeo.materials = [discMaterial]
        let disc = SCNNode(geometry: discGeo)
        disc.position = SCNVector3(0, 0.02, -0.35)
        scene.rootNode.addChildNode(disc)

        let ringGeo = SCNTorus(ringRadius: 2.55, pipeRadius: 0.035)
        ringGeo.materials = [ringMaterial]
        let ring = SCNNode(geometry: ringGeo)
        ring.position = SCNVector3(0, 0.06, -0.35)
        scene.rootNode.addChildNode(ring)

        let innerRingGeo = SCNTorus(ringRadius: 1.6, pipeRadius: 0.018)
        innerRingGeo.materials = [innerRingMaterial]
        let innerRing = SCNNode(geometry: innerRingGeo)
        innerRing.position = SCNVector3(0, 0.06, -0.35)
        scene.rootNode.addChildNode(innerRing)

        // Arena pillars with glow strips
        let pillarGeo = SCNCylinder(radius: 0.16, height: 3.6)
        pillarGeo.materials = [lib.constant(UIColor(red: 0.09, green: 0.08, blue: 0.2, alpha: 1))]
        let glowGeo = SCNBox(width: 0.06, height: 2.6, length: 0.06, chamferRadius: 0.02)
        glowGeo.materials = [glowMaterial]
        let pillarSpots: [(Float, Float)] = [(-3.1, -1.6), (3.1, -1.6), (-2.9, -4.4), (2.9, -4.4)]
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
        let towers: [(Float, Float, Float)] = [(-3.4, -7.5, 7.5), (-1.5, -9.5, 9.0), (1.3, -10.0, 8.0), (3.6, -8.0, 7.0)]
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
        let haloGeo = SCNTorus(ringRadius: 1.9, pipeRadius: 0.05)
        haloGeo.materials = [haloMaterial]
        let halo = SCNNode(geometry: haloGeo)
        halo.position = SCNVector3(0, 3.0, -6.2)
        halo.eulerAngles = SCNVector3(1.2, 0, 0)
        scene.rootNode.addChildNode(halo)

        // Breakable stage props: they shatter on clashes, armor breaks and ultimates.
        let crateGeo = SCNBox(width: 0.4, height: 0.4, length: 0.4, chamferRadius: 0.04)
        crateGeo.materials = [lib.cel(UIColor(red: 0.32, green: 0.28, blue: 0.52, alpha: 1))]
        let crateSpots: [(Float, Float)] = [(-2.15, 0.4), (2.15, 0.4), (-2.25, -1.9), (2.25, -1.9), (-1.5, 0.65), (1.5, 0.65)]
        for spot in crateSpots {
            let crate = SCNNode(geometry: crateGeo)
            crate.position = SCNVector3(spot.0, 0.2, spot.1)
            scene.rootNode.addChildNode(crate)
            breakables.append(crate)
        }
    }

    private func buildLights() {
        let key = SCNLight()
        key.type = .directional
        key.color = UIColor(red: 1.0, green: 0.97, blue: 0.92, alpha: 1)
        key.intensity = 1400
        key.castsShadow = true
        key.shadowRadius = 3
        key.shadowColor = UIColor(white: 0, alpha: 0.55)
        key.shadowMapSize = CGSize(width: 1024, height: 1024)
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.position = SCNVector3(3, 8, 7)
        keyNode.eulerAngles = SCNVector3(-0.95, 0.45, 0)
        scene.rootNode.addChildNode(keyNode)

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = UIColor(red: 0.35, green: 0.32, blue: 0.6, alpha: 1)
        ambient.intensity = 250
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)
    }

    // MARK: State injection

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
        cameraNode.position = cameraBase
        cameraNode.eulerAngles = cameraBaseEuler
        for crate in breakables where crate.parent == nil {
            scene.rootNode.addChildNode(crate)
        }
    }

    func applyUnit(_ unit: SquadUnit) {
        player.applyUnit(unit)
    }

    /// Retints the arena and the boss for the current stage theme.
    func applyStage(_ spec: StageSpec) {
        let theme = spec.theme
        floorMaterial.diffuse.contents = theme.floorColor
        discMaterial.diffuse.contents = theme.floorColor
        ringMaterial.diffuse.contents = theme.ringColor
        innerRingMaterial.diffuse.contents = theme.accentColor
        glowMaterial.diffuse.contents = theme.ringColor
        windowMaterial.diffuse.contents = theme.accentColor
        haloMaterial.diffuse.contents = theme.accentColor
        scene.fogColor = theme.fogColor
        scene.background.contents = theme.fogColor
        boss.applyPalette(
            body: UIColor(red: 0.14, green: 0.05, blue: 0.10, alpha: 1),
            coat: UIColor(red: 0.07, green: 0.02, blue: 0.06, alpha: 1),
            accent: theme.accentColor,
            aura: theme.bossAura
        )
    }

    /// 0 = normal over-the-shoulder camera, 1 = tight dramatic zoom (clash / ultimate).
    func setDrama(_ value: Float) {
        dramaTarget = max(0, min(1, value))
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

        // Positions follow the gameplay state closely
        let follow = min(1, fdt * 20)
        playerDisplay = simd_mix(playerDisplay, playerTarget, SIMD3<Float>(repeating: follow))
        bossDisplay = simd_mix(bossDisplay, bossTarget, SIMD3<Float>(repeating: follow))
        player.root.simdPosition = playerDisplay
        boss.root.simdPosition = bossDisplay

        // Yaw: the figures' front is -Z, so aim the front at the opponent
        let playerTargetYaw = yawFacing(from: playerDisplay, to: bossDisplay)
        playerYaw = lerpAngle(playerYaw, playerTargetYaw, min(1, fdt * 12))
        player.root.eulerAngles = SCNVector3(0, playerYaw, 0)
        if !bossFrozen {
            let bossTargetYaw = yawFacing(from: bossDisplay, to: playerDisplay)
            bossYaw = lerpAngle(bossYaw, bossTargetYaw, min(1, fdt * 8))
        }
        boss.root.eulerAngles = SCNVector3(0, bossYaw, 0)

        // Boss walk weight from how far the gameplay target moved
        let bossStep = simd_distance(bossTarget, lastBossTarget)
        lastBossTarget = bossTarget
        let bossSpeed = fdt > 0 ? bossStep / fdt : 0
        let bossMoveTarget: Float = bossFrozen ? 0 : min(1, bossSpeed * 0.9)
        bossMove += (bossMoveTarget - bossMove) * min(1, fdt * 8)

        player.tick(dt: dt, time: elapsed, move: min(1, playerMoving), attacking: playerBarraging)
        boss.tick(dt: bossFrozen ? 0 : dt, time: bossClock, move: bossMove, attacking: false)

        // Camera: over-the-shoulder drift + dramatic zoom + shake
        drama += (dramaTarget - drama) * min(1, fdt * 4)
        let shoulder = playerDisplay.x * 0.22
        var camX = cameraBase.x + shoulder
        var camY = cameraBase.y + drama * 0.3
        var camZ = cameraBase.z - drama * 1.8
        var roll: Float = 0
        if shakeAmount > 0.001 {
            shakeAmount = max(0, shakeAmount - fdt * 2.4)
            camX += Float.random(in: -1...1) * shakeAmount * 0.18
            camY += Float.random(in: -1...1) * shakeAmount * 0.14
            roll = Float.random(in: -1...1) * shakeAmount * 0.04
        }
        cameraNode.position = SCNVector3(camX, camY, camZ)
        cameraNode.eulerAngles = SCNVector3(cameraBaseEuler.x + drama * 0.04, playerDisplay.x * -0.045, roll)
    }

    // MARK: Effects

    func spawnSpark(at position: SCNVector3, color: UIColor, bossHit: Bool) {
        let geo = SCNSphere(radius: 0.16)
        geo.segmentCount = 8
        let mat = MaterialLibrary.shared.constant(color)
        mat.blendMode = .add
        mat.writesToDepthBuffer = false
        geo.materials = [mat]
        let node = SCNNode(geometry: geo)
        node.position = position
        node.renderingOrder = 40
        node.scale = SCNVector3(0.4, 0.4, 0.4)
        scene.rootNode.addChildNode(node)
        let pop = SCNAction.group([
            SCNAction.scale(to: bossHit ? 1.5 : 1.0, duration: 0.12),
            SCNAction.fadeOut(duration: 0.18)
        ])
        node.runAction(SCNAction.sequence([pop, SCNAction.removeFromParent()]))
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
        node.runAction(SCNAction.sequence([popIn, wait, fadeOut, SCNAction.removeFromParent()]))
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
