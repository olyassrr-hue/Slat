import Foundation
import SceneKit
import UIKit
import simd

// MARK: - Model catalog

/// Describes one bundled GLB model: exact file name, world height in scene units and a facing correction.
struct ModelSpec {
    let file: String
    let height: Float
    let yaw: Float

    init(_ file: String, height: Float, yaw: Float = .pi) {
        self.file = file
        self.height = height
        self.yaw = yaw
    }
}

/// One character entry: the exact fighter file and the exact Stand file (nil when no file exists).
struct CharacterModelEntry {
    let characterID: String
    let displayName: String
    let fighter: ModelSpec?
    let stand: ModelSpec?
}

/// Explicit character ID -> GLB filename table. Filenames are copied exactly from `ls *.glb`
/// at the repository root. Lookups are case-sensitive and exact: there is no fuzzy matching
/// and no character ever borrows another character's model.
enum ModelCatalog {
    static let jotaro = CharacterModelEntry(
        characterID: "jotaro", displayName: "Jotaro Kujo",
        fighter: ModelSpec("jotaro_kujo_-_idle_-_unity.glb", height: 1.92),
        stand: ModelSpec("star_platinum.glb", height: 2.18)
    )
    static let polnareff = CharacterModelEntry(
        characterID: "polnareff", displayName: "Jean Pierre Polnareff",
        fighter: ModelSpec("jean_pierre_polnareff.glb", height: 1.95),
        stand: ModelSpec("silver_chariot.glb", height: 2.12)
    )
    static let kakyoin = CharacterModelEntry(
        characterID: "kakyoin", displayName: "Noriaki Kakyoin",
        fighter: ModelSpec("kakyoin.glb", height: 1.86),
        stand: ModelSpec("hierophant_green.glb", height: 2.02)
    )
    /// Vampire DIO has no Stand GLB; his The World ghost stays procedural.
    static let vampireDIO = CharacterModelEntry(
        characterID: "dio", displayName: "Vampire DIO",
        fighter: ModelSpec("dio_brando_pb_part_1jjba.glb", height: 1.96),
        stand: nil
    )
    static let dioOverHeaven = CharacterModelEntry(
        characterID: "dio_over_heaven", displayName: "DIO Over Heaven",
        fighter: ModelSpec("dio_over_heaven__eyes_of_heaven_model.glb", height: 2.04),
        stand: ModelSpec("the_world_over_heaven__eyes_of_heaven_model.glb", height: 2.20)
    )

    /// Character IDs used by playable units (`SquadUnit.rigKey`).
    static let characters: [String: CharacterModelEntry] = [
        "jotaro": jotaro,
        "polnareff": polnareff,
        "kakyoin": kakyoin,
        "dio": vampireDIO,
        "dio_over_heaven": dioOverHeaven
    ]

    /// Boss IDs. `boss_dio` = Vampire DIO, `boss_dio_over_heaven` = DIO Over Heaven.
    static let bosses: [String: CharacterModelEntry] = [
        "boss_dio": vampireDIO,
        "boss_dio_over_heaven": dioOverHeaven
    ]

    /// Returns the explicit boss model entry for a stage. Returns nil for stages that have no
    /// GLB in the chart (they use the procedural boss only, never another character's model).
    static func bossEntry(forStageID stageID: String, mode: GameMode) -> CharacterModelEntry? {
        if mode == .raid || mode == .duel || mode == .tower || mode == .dungeon {
            return bosses["boss_dio_over_heaven"]
        }
        if stageID == "part1" || stageID == "part3" {
            return bosses["boss_dio"]
        }
        return nil
    }

    static func character(for key: String) -> CharacterModelEntry? {
        characters[key] ?? bosses[key]
    }

    static func userModel(for key: String) -> ModelSpec? {
        character(for: key)?.fighter
    }

    static func standModel(for key: String) -> ModelSpec? {
        character(for: key)?.stand
    }
}

// MARK: - Auto-generated humanoid skeleton

/// Bone indices of the humanoid rig that is built for every GLB model.
/// The order is the skinner bone array order and never changes.
enum RigBone: Int, CaseIterable {
    case pelvis = 0
    case spine
    case chest
    case neck
    case head
    case shoulderL
    case upperArmL
    case forearmL
    case handL
    case shoulderR
    case upperArmR
    case forearmR
    case handR
    case thighL
    case shinL
    case footL
    case thighR
    case shinR
    case footR

    static let count = 19

    static let names: [String] = [
        "pelvis", "spine", "chest", "neck", "head",
        "shoulderL", "upperArmL", "forearmL", "handL",
        "shoulderR", "upperArmR", "forearmR", "handR",
        "thighL", "shinL", "footL", "thighR", "shinR", "footR"
    ]
}

/// Rest directions of the 2-bone chains (rest pose, model space).
enum RigRestDir: Int {
    case armUpperL = 0
    case armForeL
    case armUpperR
    case armForeR
    case thighL
    case shinL
    case thighR
    case shinR
}

/// Rest layout of the auto-generated skeleton. All positions are in normalized model space:
/// height = `height`, feet on y = 0, centered on x/z, facing +Z.
struct RigSkeleton {
    let height: Float
    let restPositions: [SIMD3<Float>]
    let restLocal: [SIMD3<Float>]
    let restDirections: [SIMD3<Float>]
    let parents: [Int]

    /// Fits shoulder, elbow, wrist and arm droop from the mesh vertices (T-pose or A-pose).
    static func auto(height H: Float, vertices: [SIMD3<Float>]) -> RigSkeleton {
        var parents = [Int](repeating: -1, count: RigBone.count)
        parents[RigBone.spine.rawValue] = RigBone.pelvis.rawValue
        parents[RigBone.chest.rawValue] = RigBone.spine.rawValue
        parents[RigBone.neck.rawValue] = RigBone.chest.rawValue
        parents[RigBone.head.rawValue] = RigBone.neck.rawValue
        parents[RigBone.shoulderL.rawValue] = RigBone.chest.rawValue
        parents[RigBone.upperArmL.rawValue] = RigBone.shoulderL.rawValue
        parents[RigBone.forearmL.rawValue] = RigBone.upperArmL.rawValue
        parents[RigBone.handL.rawValue] = RigBone.forearmL.rawValue
        parents[RigBone.shoulderR.rawValue] = RigBone.chest.rawValue
        parents[RigBone.upperArmR.rawValue] = RigBone.shoulderR.rawValue
        parents[RigBone.forearmR.rawValue] = RigBone.upperArmR.rawValue
        parents[RigBone.handR.rawValue] = RigBone.forearmR.rawValue
        parents[RigBone.thighL.rawValue] = RigBone.pelvis.rawValue
        parents[RigBone.shinL.rawValue] = RigBone.thighL.rawValue
        parents[RigBone.footL.rawValue] = RigBone.shinL.rawValue
        parents[RigBone.thighR.rawValue] = RigBone.pelvis.rawValue
        parents[RigBone.shinR.rawValue] = RigBone.thighR.rawValue
        parents[RigBone.footR.rawValue] = RigBone.shinR.rawValue

        // Arm shape: regress height on |x| over the arm vertices (0.21H .. 0.60H, upper body).
        var sumX: Float = 0, sumY: Float = 0, sumXX: Float = 0, sumXY: Float = 0, count: Float = 0
        var armMaxX: Float = 0.40 * H
        for p in vertices {
            let ax = abs(p.x)
            if ax > armMaxX && p.y > 0.30 * H && p.y < 0.95 * H { armMaxX = ax }
            if ax > 0.21 * H, ax < 0.60 * H, p.y > 0.30 * H, p.y < 0.92 * H {
                sumX += ax
                sumY += p.y
                sumXX += ax * ax
                sumXY += ax * p.y
                count += 1
            }
        }
        var droop: Float = 0
        var shoulderY: Float = 0.80 * H
        if count > 8 {
            let xb = sumX / count
            let yb = sumY / count
            let den = sumXX - count * xb * xb
            if den > 0.000001 {
                let num = sumXY - count * xb * yb
                let slope = max(-2.2, min(1.2, num / den))
                droop = max(-0.30, min(1.45, atan(-slope)))
                shoulderY = max(0.70 * H, min(0.84 * H, yb + slope * (0.165 * H - xb)))
            }
        }
        let clampedMax = max(0.30 * H, min(0.64 * H, armMaxX))
        let armLength = (clampedMax - 0.165 * H) / max(0.30, cos(droop))

        var pos = [SIMD3<Float>](repeating: .zero, count: RigBone.count)
        pos[RigBone.pelvis.rawValue] = SIMD3<Float>(0, 0.53 * H, 0)
        pos[RigBone.spine.rawValue] = SIMD3<Float>(0, 0.60 * H, 0)
        pos[RigBone.chest.rawValue] = SIMD3<Float>(0, 0.70 * H, 0)
        pos[RigBone.neck.rawValue] = SIMD3<Float>(0, 0.795 * H, 0)
        pos[RigBone.head.rawValue] = SIMD3<Float>(0, 0.845 * H, 0)

        let dirL = SIMD3<Float>(cos(droop), -sin(droop), 0)
        let shoulderL = SIMD3<Float>(0.055 * H, 0.79 * H, 0)
        let upperArmL = SIMD3<Float>(0.165 * H, shoulderY, 0)
        let elbowL = upperArmL + dirL * (0.47 * armLength)
        let wristL = upperArmL + dirL * (0.90 * armLength)
        pos[RigBone.shoulderL.rawValue] = shoulderL
        pos[RigBone.upperArmL.rawValue] = upperArmL
        pos[RigBone.forearmL.rawValue] = elbowL
        pos[RigBone.handL.rawValue] = wristL
        pos[RigBone.shoulderR.rawValue] = SIMD3<Float>(-shoulderL.x, shoulderL.y, 0)
        pos[RigBone.upperArmR.rawValue] = SIMD3<Float>(-upperArmL.x, upperArmL.y, 0)
        pos[RigBone.forearmR.rawValue] = SIMD3<Float>(-elbowL.x, elbowL.y, 0)
        pos[RigBone.handR.rawValue] = SIMD3<Float>(-wristL.x, wristL.y, 0)

        pos[RigBone.thighL.rawValue] = SIMD3<Float>(0.068 * H, 0.50 * H, 0)
        pos[RigBone.shinL.rawValue] = SIMD3<Float>(0.072 * H, 0.27 * H, 0)
        pos[RigBone.footL.rawValue] = SIMD3<Float>(0.075 * H, 0.05 * H, 0)
        pos[RigBone.thighR.rawValue] = SIMD3<Float>(-0.068 * H, 0.50 * H, 0)
        pos[RigBone.shinR.rawValue] = SIMD3<Float>(-0.072 * H, 0.27 * H, 0)
        pos[RigBone.footR.rawValue] = SIMD3<Float>(-0.075 * H, 0.05 * H, 0)

        var local = [SIMD3<Float>](repeating: .zero, count: RigBone.count)
        for i in 0..<RigBone.count {
            let p = parents[i]
            local[i] = p >= 0 ? pos[i] - pos[p] : pos[i]
        }

        func unit(_ v: SIMD3<Float>) -> SIMD3<Float> {
            let l = simd_length(v)
            return l > 0.000001 ? v / l : SIMD3<Float>(0, -1, 0)
        }
        var dirs = [SIMD3<Float>](repeating: .zero, count: 8)
        let upperL = unit(pos[RigBone.forearmL.rawValue] - pos[RigBone.upperArmL.rawValue])
        let foreL = unit(pos[RigBone.handL.rawValue] - pos[RigBone.forearmL.rawValue])
        let thighL = unit(pos[RigBone.shinL.rawValue] - pos[RigBone.thighL.rawValue])
        let shinL = unit(pos[RigBone.footL.rawValue] - pos[RigBone.shinL.rawValue])
        let flip = SIMD3<Float>(-1, 1, 1)
        dirs[RigRestDir.armUpperL.rawValue] = upperL
        dirs[RigRestDir.armForeL.rawValue] = foreL
        dirs[RigRestDir.armUpperR.rawValue] = upperL * flip
        dirs[RigRestDir.armForeR.rawValue] = foreL * flip
        dirs[RigRestDir.thighL.rawValue] = thighL
        dirs[RigRestDir.shinL.rawValue] = shinL
        dirs[RigRestDir.thighR.rawValue] = thighL * flip
        dirs[RigRestDir.shinR.rawValue] = shinL * flip

        return RigSkeleton(height: H, restPositions: pos, restLocal: local, restDirections: dirs, parents: parents)
    }

    /// Capsule segments used for automatic skin weights (one per bone).
    func weightSegments() -> [(SIMD3<Float>, SIMD3<Float>)] {
        let H = height
        let p = restPositions
        let flip = SIMD3<Float>(-1, 1, 1)
        func mir(_ v: SIMD3<Float>) -> SIMD3<Float> { v * flip }
        let handTipL = p[RigBone.handL.rawValue] + (restDirections[RigRestDir.armForeL.rawValue] * (0.10 * H))
        let footTipL = p[RigBone.footL.rawValue] + SIMD3<Float>(0, -0.03 * H, 0.05 * H)
        var segs = [(SIMD3<Float>, SIMD3<Float>)](repeating: (.zero, .zero), count: RigBone.count)
        segs[RigBone.pelvis.rawValue] = (SIMD3<Float>(0, 0.46 * H, 0), SIMD3<Float>(0, 0.555 * H, 0))
        segs[RigBone.spine.rawValue] = (SIMD3<Float>(0, 0.555 * H, 0), SIMD3<Float>(0, 0.65 * H, 0))
        segs[RigBone.chest.rawValue] = (SIMD3<Float>(0, 0.65 * H, 0), SIMD3<Float>(0, 0.795 * H, 0))
        segs[RigBone.neck.rawValue] = (p[RigBone.neck.rawValue], p[RigBone.head.rawValue])
        segs[RigBone.head.rawValue] = (p[RigBone.head.rawValue], SIMD3<Float>(0, 0.99 * H, 0))
        segs[RigBone.shoulderL.rawValue] = (p[RigBone.shoulderL.rawValue], p[RigBone.upperArmL.rawValue])
        segs[RigBone.upperArmL.rawValue] = (p[RigBone.upperArmL.rawValue], p[RigBone.forearmL.rawValue])
        segs[RigBone.forearmL.rawValue] = (p[RigBone.forearmL.rawValue], p[RigBone.handL.rawValue])
        segs[RigBone.handL.rawValue] = (p[RigBone.handL.rawValue], handTipL)
        segs[RigBone.thighL.rawValue] = (p[RigBone.thighL.rawValue], p[RigBone.shinL.rawValue])
        segs[RigBone.shinL.rawValue] = (p[RigBone.shinL.rawValue], p[RigBone.footL.rawValue])
        segs[RigBone.footL.rawValue] = (p[RigBone.footL.rawValue], footTipL)
        segs[RigBone.shoulderR.rawValue] = (mir(p[RigBone.shoulderL.rawValue]), mir(p[RigBone.upperArmL.rawValue]))
        segs[RigBone.upperArmR.rawValue] = (mir(p[RigBone.upperArmL.rawValue]), mir(p[RigBone.forearmL.rawValue]))
        segs[RigBone.forearmR.rawValue] = (mir(p[RigBone.forearmL.rawValue]), mir(p[RigBone.handL.rawValue]))
        segs[RigBone.handR.rawValue] = (mir(p[RigBone.handL.rawValue]), mir(handTipL))
        segs[RigBone.thighR.rawValue] = (mir(p[RigBone.thighL.rawValue]), mir(p[RigBone.shinL.rawValue]))
        segs[RigBone.shinR.rawValue] = (mir(p[RigBone.shinL.rawValue]), mir(p[RigBone.footL.rawValue]))
        segs[RigBone.footR.rawValue] = (mir(p[RigBone.footL.rawValue]), mir(footTipL))
        return segs
    }
}

/// One skinned mesh primitive of a model asset, with per-vertex skin weights already computed.
struct RigPrimitive {
    let positions: [SIMD3<Float>]
    let normals: [SIMD3<Float>]
    let uvs: [SIMD2<Float>]?
    let indices: [UInt32]
    let material: SCNMaterial
    let boneIndices: [UInt8]   // 4 entries per vertex
    let boneWeights: [Float]   // 4 entries per vertex
}

/// A loaded model: container node plus its skeleton bones (skinner bone order = `RigBone`).
final class LoadedModel {
    let node: SCNNode
    let bones: [SCNNode]
    let restLocal: [SIMD3<Float>]
    let restDirections: [SIMD3<Float>]
    let height: Float

    init(node: SCNNode, bones: [SCNNode], restLocal: [SIMD3<Float>], restDirections: [SIMD3<Float>], height: Float) {
        self.node = node
        self.bones = bones
        self.restLocal = restLocal
        self.restDirections = restDirections
        self.height = height
    }
}

// MARK: - Runtime GLB loader (SceneKit has no native GLB support)

/// Parses a binary glTF 2.0 (.glb) file, fits an auto-generated humanoid skeleton to the mesh
/// and builds SceneKit skinned geometry so the model can be posed like a fighting-game fighter.
enum GLBLoader {
    private struct Document {
        let json: [String: Any]
        let bin: Data
        let nodes: [[String: Any]]
        let meshes: [[String: Any]]
        let materials: [[String: Any]]
        let accessors: [[String: Any]]
        let bufferViews: [[String: Any]]
        let textures: [[String: Any]]
        let images: [[String: Any]]
        let animationCount: Int
    }

    /// Finds the exact, case-sensitive file in `Bundle.main`. No fuzzy matching.
    static func bundleURL(forExactFile file: String) -> URL? {
        let ns = file as NSString
        let name = ns.deletingPathExtension
        let ext = ns.pathExtension
        if let url = Bundle.main.url(forResource: name, withExtension: ext),
           url.lastPathComponent == file {
            return url
        }
        if let direct = Bundle.main.resourceURL?.appendingPathComponent(file),
           FileManager.default.fileExists(atPath: direct.path) {
            return direct
        }
        return nil
    }

    /// Loads one model with explicit diagnostics. Prints character ID, filename, bundle lookup and parse result.
    static func loadAsset(_ spec: ModelSpec, characterID: String, role: String) -> ModelAsset? {
        guard let url = bundleURL(forExactFile: spec.file) else {
            print("[ModelLoad] characterID=\(characterID) role=\(role) file=\(spec.file) bundleFound=NO error=file not found in Bundle.main")
            return nil
        }
        print("[ModelLoad] characterID=\(characterID) role=\(role) file=\(spec.file) bundleFound=YES path=\(url.lastPathComponent)")
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            print("[ModelLoad] characterID=\(characterID) role=\(role) file=\(spec.file) error=read failed: \(error.localizedDescription)")
            return nil
        }
        let declaredTotal = Int(u32(data, 8))
        if declaredTotal > data.count {
            print("[ModelLoad] characterID=\(characterID) role=\(role) file=\(spec.file) note=GLB truncated header=\(declaredTotal) bytes file=\(data.count) bytes; using the bytes that exist")
        }
        guard let doc = parse(data) else {
            print("[ModelLoad] characterID=\(characterID) role=\(role) file=\(spec.file) error=GLB parse failed (size=\(data.count) bytes)")
            return nil
        }
        guard let asset = build(doc: doc, spec: spec, characterID: characterID, role: role) else {
            print("[ModelLoad] characterID=\(characterID) role=\(role) file=\(spec.file) error=GLB build produced no geometry")
            return nil
        }
        print("[ModelLoad] characterID=\(characterID) role=\(role) file=\(spec.file) parse=OK bones=\(RigBone.count) primitives=\(asset.primitives.count) vertices=\(asset.vertexCount) sourceClips=\(doc.animationCount) skin=autoRig")
        return asset
    }

    private static func parse(_ data: Data) -> Document? {
        guard data.count > 20 else { return nil }
        guard u32(data, 0) == 0x46546C67 else { return nil } // "glTF"
        let jsonLength = Int(u32(data, 12))
        guard jsonLength > 0, 20 + jsonLength <= data.count else { return nil }
        let jsonData = data.subdata(in: 20..<(20 + jsonLength))
        guard let root = (try? JSONSerialization.jsonObject(with: jsonData)) as? [String: Any] else { return nil }

        var bin = Data()
        let binHeader = 20 + jsonLength
        if binHeader + 8 <= data.count {
            let declaredLength = Int(u32(data, binHeader))
            let binStart = binHeader + 8
            // Some uploaded GLBs are cut short: the chunk header declares more bytes than the file has.
            // Clamp to the bytes that exist so geometry stored before the cut still loads.
            let take = min(declaredLength, data.count - binStart)
            if take > 0 {
                bin = data.subdata(in: binStart..<(binStart + take))
            }
        }

        return Document(
            json: root,
            bin: bin,
            nodes: root["nodes"] as? [[String: Any]] ?? [],
            meshes: root["meshes"] as? [[String: Any]] ?? [],
            materials: root["materials"] as? [[String: Any]] ?? [],
            accessors: root["accessors"] as? [[String: Any]] ?? [],
            bufferViews: root["bufferViews"] as? [[String: Any]] ?? [],
            textures: root["textures"] as? [[String: Any]] ?? [],
            images: root["images"] as? [[String: Any]] ?? [],
            animationCount: (root["animations"] as? [[String: Any]])?.count ?? 0
        )
    }

    private static func u32(_ data: Data, _ offset: Int) -> UInt32 {
        guard offset >= 0, offset + 4 <= data.count else { return 0 }
        var value: UInt32 = 0
        _ = withUnsafeMutableBytes(of: &value) { dest in
            data.copyBytes(to: dest, from: offset..<(offset + 4))
        }
        return UInt32(littleEndian: value)
    }

    private static func readFloat(_ data: Data, offset: Int, componentType: Int, normalized: Bool) -> Float {
        switch componentType {
        case 5126: // float
            guard offset + 4 <= data.count else { return 0 }
            return Float(bitPattern: u32(data, offset))
        case 5123: // unsigned short
            guard offset + 2 <= data.count else { return 0 }
            var value: UInt16 = 0
            _ = withUnsafeMutableBytes(of: &value) { dest in
                data.copyBytes(to: dest, from: offset..<(offset + 2))
            }
            let raw = UInt16(littleEndian: value)
            return normalized ? Float(raw) / 65535.0 : Float(raw)
        case 5121: // unsigned byte
            guard offset >= 0, offset < data.count else { return 0 }
            let raw = data[data.startIndex + offset]
            return normalized ? Float(raw) / 255.0 : Float(raw)
        case 5122: // short
            guard offset + 2 <= data.count else { return 0 }
            var value: Int16 = 0
            _ = withUnsafeMutableBytes(of: &value) { dest in
                data.copyBytes(to: dest, from: offset..<(offset + 2))
            }
            let raw = Int16(littleEndian: value)
            return normalized ? max(-1, Float(raw) / 32767.0) : Float(raw)
        case 5120: // byte
            guard offset >= 0, offset < data.count else { return 0 }
            let raw = Int8(bitPattern: data[data.startIndex + offset])
            return normalized ? max(-1, Float(raw) / 127.0) : Float(raw)
        default:
            return 0
        }
    }

    private static func floatArray(_ doc: Document, accessor index: Int, components: Int) -> [Float] {
        guard index >= 0, index < doc.accessors.count else { return [] }
        let acc = doc.accessors[index]
        guard let count = acc["count"] as? Int, count > 0,
              let bvIndex = acc["bufferView"] as? Int, bvIndex < doc.bufferViews.count else { return [] }
        let bv = doc.bufferViews[bvIndex]
        let componentType = acc["componentType"] as? Int ?? 5126
        let normalized = acc["normalized"] as? Bool ?? false
        let componentSize: Int
        switch componentType {
        case 5126: componentSize = 4
        case 5123, 5122: componentSize = 2
        default: componentSize = 1
        }
        let base = (bv["byteOffset"] as? Int ?? 0) + (acc["byteOffset"] as? Int ?? 0)
        let stride = (bv["byteStride"] as? Int) ?? (componentSize * components)
        var result = [Float](repeating: 0, count: count * components)
        let bin = doc.bin
        for i in 0..<count {
            let row = base + i * stride
            for c in 0..<components {
                result[i * components + c] = readFloat(bin, offset: row + c * componentSize, componentType: componentType, normalized: normalized)
            }
        }
        return result
    }

    private static func indexArray(_ doc: Document, accessor index: Int) -> [UInt32] {
        guard index >= 0, index < doc.accessors.count else { return [] }
        let acc = doc.accessors[index]
        guard let count = acc["count"] as? Int, count > 0,
              let bvIndex = acc["bufferView"] as? Int, bvIndex < doc.bufferViews.count else { return [] }
        let bv = doc.bufferViews[bvIndex]
        let componentType = acc["componentType"] as? Int ?? 5125
        let componentSize: Int
        switch componentType {
        case 5125: componentSize = 4
        case 5123: componentSize = 2
        default: componentSize = 1
        }
        let base = (bv["byteOffset"] as? Int ?? 0) + (acc["byteOffset"] as? Int ?? 0)
        let stride = (bv["byteStride"] as? Int) ?? componentSize
        var result = [UInt32](repeating: 0, count: count)
        let bin = doc.bin
        for i in 0..<count {
            let off = base + i * stride
            switch componentType {
            case 5125:
                result[i] = u32(bin, off)
            case 5123:
                guard off + 2 <= bin.count else { continue }
                var value: UInt16 = 0
                _ = withUnsafeMutableBytes(of: &value) { dest in
                    bin.copyBytes(to: dest, from: off..<(off + 2))
                }
                result[i] = UInt32(UInt16(littleEndian: value))
            default:
                if off >= 0, off < bin.count { result[i] = UInt32(bin[bin.startIndex + off]) }
            }
        }
        return result
    }

    // MARK: Textures and materials

    private static func textureImage(_ doc: Document, textureIndex: Int, cache: inout [Int: UIImage]) -> UIImage? {
        guard textureIndex >= 0, textureIndex < doc.textures.count else { return nil }
        guard let source = doc.textures[textureIndex]["source"] as? Int, source < doc.images.count else { return nil }
        if let cached = cache[source] { return cached }
        let image = doc.images[source]
        guard let bvIndex = image["bufferView"] as? Int, bvIndex < doc.bufferViews.count else { return nil }
        let bv = doc.bufferViews[bvIndex]
        let offset = bv["byteOffset"] as? Int ?? 0
        let length = bv["byteLength"] as? Int ?? 0
        guard offset >= 0, length > 0, offset + length <= doc.bin.count else { return nil }
        let decoded = UIImage(data: doc.bin.subdata(in: offset..<(offset + length)))
        cache[source] = decoded
        return decoded
    }

    private static func material(_ doc: Document, index: Int, cache: inout [Int: SCNMaterial], images: inout [Int: UIImage]) -> SCNMaterial {
        guard index >= 0, index < doc.materials.count else {
            return MaterialLibrary.shared.fallback(UIColor(white: 0.78, alpha: 1))
        }
        if let cached = cache[index] { return cached }
        let info = doc.materials[index]
        let pbr = info["pbrMetallicRoughness"] as? [String: Any] ?? [:]
        let m = SCNMaterial()
        m.name = info["name"] as? String
        m.isDoubleSided = (info["doubleSided"] as? Bool) ?? true

        var usedTexture = false
        if let texInfo = pbr["baseColorTexture"] as? [String: Any],
           let texIndex = texInfo["index"] as? Int,
           let image = textureImage(doc, textureIndex: texIndex, cache: &images) {
            m.diffuse.contents = image
            m.lightingModel = .lambert
            usedTexture = true
        }
        if let factor = pbr["baseColorFactor"] as? [NSNumber], factor.count >= 3 {
            let color = UIColor(
                red: CGFloat(factor[0].doubleValue),
                green: CGFloat(factor[1].doubleValue),
                blue: CGFloat(factor[2].doubleValue),
                alpha: 1
            )
            if usedTexture {
                m.multiply.contents = color
            } else {
                m.diffuse.contents = color
                m.lightingModel = .physicallyBased
            }
        }
        if !usedTexture && pbr["baseColorFactor"] == nil {
            m.diffuse.contents = UIColor(white: 0.82, alpha: 1)
            m.lightingModel = .physicallyBased
        }

        // Readable metal / cloth balance so textures pop under the warm key + cool rim lights.
        let metallic = (pbr["metallicFactor"] as? Double) ?? 0.12
        let roughness = (pbr["roughnessFactor"] as? Double) ?? 0.62
        m.metalness.contents = NSNumber(value: min(0.55, max(0.0, metallic)))
        m.roughness.contents = NSNumber(value: min(1.0, max(0.35, roughness)))
        m.specular.contents = UIColor(white: 0.35, alpha: 1)
        m.shininess = 0.4

        // Low-poly anime source art reads best with a slight self-fill.
        if let base = m.diffuse.contents as? UIColor {
            m.emission.contents = base.withAlphaComponent(1).dimmed(0.14)
        } else if usedTexture {
            m.emission.contents = UIColor(white: 0.07, alpha: 1)
        }
        MaterialLibrary.shared.register(m)
        cache[index] = m
        return m
    }

    // MARK: Scene assembly

    private struct SourcePrimitive {
        var positions: [SIMD3<Float>]
        var normals: [SIMD3<Float>]
        let uvs: [SIMD2<Float>]?
        let indices: [UInt32]
        let material: SCNMaterial
    }

    private static func localMatrix(_ info: [String: Any]) -> simd_float4x4 {
        if let matrix = info["matrix"] as? [NSNumber], matrix.count == 16 {
            let v = matrix.map { Float($0.doubleValue) }
            // glTF stores matrices in column-major order.
            return simd_float4x4(columns: (
                SIMD4<Float>(v[0], v[1], v[2], v[3]),
                SIMD4<Float>(v[4], v[5], v[6], v[7]),
                SIMD4<Float>(v[8], v[9], v[10], v[11]),
                SIMD4<Float>(v[12], v[13], v[14], v[15])
            ))
        }
        var t = SIMD3<Float>(0, 0, 0)
        var r = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
        var s = SIMD3<Float>(1, 1, 1)
        if let tr = info["translation"] as? [NSNumber], tr.count == 3 {
            t = SIMD3<Float>(Float(tr[0].doubleValue), Float(tr[1].doubleValue), Float(tr[2].doubleValue))
        }
        if let ro = info["rotation"] as? [NSNumber], ro.count == 4 {
            r = simd_quatf(ix: Float(ro[0].doubleValue), iy: Float(ro[1].doubleValue), iz: Float(ro[2].doubleValue), r: Float(ro[3].doubleValue))
        }
        if let sc = info["scale"] as? [NSNumber], sc.count == 3 {
            s = SIMD3<Float>(Float(sc[0].doubleValue), Float(sc[1].doubleValue), Float(sc[2].doubleValue))
        }
        let rot = simd_float3x3(r)
        let c0 = rot.columns.0 * s.x
        let c1 = rot.columns.1 * s.y
        let c2 = rot.columns.2 * s.z
        return simd_float4x4(columns: (
            SIMD4<Float>(c0.x, c0.y, c0.z, 0),
            SIMD4<Float>(c1.x, c1.y, c1.z, 0),
            SIMD4<Float>(c2.x, c2.y, c2.z, 0),
            SIMD4<Float>(t.x, t.y, t.z, 1)
        ))
    }

    private static func build(doc: Document, spec: ModelSpec, characterID: String, role: String) -> ModelAsset? {
        let nodes = doc.nodes
        var parentOf = [Int](repeating: -1, count: nodes.count)
        for (i, node) in nodes.enumerated() {
            if let children = node["children"] as? [Int] {
                for c in children where c >= 0 && c < nodes.count { parentOf[c] = i }
            }
        }
        var worldCache = [simd_float4x4?](repeating: nil, count: nodes.count)
        func worldMatrix(_ index: Int) -> simd_float4x4 {
            if let cached = worldCache[index] { return cached }
            let local = localMatrix(nodes[index])
            var result = local
            let p = parentOf[index]
            if p >= 0, p < nodes.count {
                result = simd_mul(worldMatrix(p), local)
            }
            worldCache[index] = result
            return result
        }

        var materialCache: [Int: SCNMaterial] = [:]
        var imageCache: [Int: UIImage] = [:]
        var source: [SourcePrimitive] = []

        for (nodeIndex, node) in nodes.enumerated() {
            guard let meshIndex = node["mesh"] as? Int, meshIndex >= 0, meshIndex < doc.meshes.count else { continue }
            let primitives = doc.meshes[meshIndex]["primitives"] as? [[String: Any]] ?? []
            // Skinned meshes store their bind pose in model space already (Y-up, feet near 0).
            let skinned = node["skin"] != nil
            let m = skinned ? matrix_identity_float4x4 : worldMatrix(nodeIndex)
            for primitive in primitives {
                guard let attrs = primitive["attributes"] as? [String: Any], let posIndex = attrs["POSITION"] as? Int else { continue }
                let rawPos = floatArray(doc, accessor: posIndex, components: 3)
                let vCount = rawPos.count / 3
                guard vCount >= 3 else { continue }
                var positions = [SIMD3<Float>](repeating: .zero, count: vCount)
                for i in 0..<vCount {
                    let p4 = m * SIMD4<Float>(rawPos[i * 3], rawPos[i * 3 + 1], rawPos[i * 3 + 2], 1)
                    positions[i] = SIMD3<Float>(p4.x, p4.y, p4.z)
                }
                var normals = [SIMD3<Float>](repeating: SIMD3<Float>(0, 1, 0), count: vCount)
                if let nIndex = attrs["NORMAL"] as? Int {
                    let rawN = floatArray(doc, accessor: nIndex, components: 3)
                    if rawN.count / 3 == vCount {
                        for i in 0..<vCount {
                            let n4 = m * SIMD4<Float>(rawN[i * 3], rawN[i * 3 + 1], rawN[i * 3 + 2], 0)
                            let v = SIMD3<Float>(n4.x, n4.y, n4.z)
                            let l = simd_length(v)
                            normals[i] = l > 0.000001 ? v / l : SIMD3<Float>(0, 1, 0)
                        }
                    }
                }
                var uvs: [SIMD2<Float>]? = nil
                if let uvIndex = attrs["TEXCOORD_0"] as? Int {
                    let rawUV = floatArray(doc, accessor: uvIndex, components: 2)
                    if rawUV.count / 2 == vCount {
                        var out = [SIMD2<Float>](repeating: .zero, count: vCount)
                        for i in 0..<vCount { out[i] = SIMD2<Float>(rawUV[i * 2], 1.0 - rawUV[i * 2 + 1]) }
                        uvs = out
                    }
                }
                var indices = indexArray(doc, accessor: (primitive["indices"] as? Int) ?? -1)
                if indices.isEmpty { indices = (0..<UInt32(vCount)).map { $0 } }
                guard indices.count >= 3 else { continue }
                let clamped = indices.map { min($0, UInt32(vCount - 1)) }
                let matIndex = primitive["material"] as? Int ?? -1
                let mat = material(doc, index: matIndex, cache: &materialCache, images: &imageCache)
                source.append(SourcePrimitive(positions: positions, normals: normals, uvs: uvs, indices: clamped, material: mat))
            }
        }
        guard !source.isEmpty else { return nil }

        // Bounds and Y-up fix: some exports are Z-up. If the depth axis is far longer than the
        // vertical axis, rotate 90 degrees so the height runs along +Y.
        func bounds(_ list: [SourcePrimitive]) -> (SIMD3<Float>, SIMD3<Float>) {
            var lo = SIMD3<Float>(repeating: Float.greatestFiniteMagnitude)
            var hi = SIMD3<Float>(repeating: -Float.greatestFiniteMagnitude)
            for prim in list {
                for p in prim.positions {
                    lo = simd_min(lo, p)
                    hi = simd_max(hi, p)
                }
            }
            return (lo, hi)
        }
        let initialBounds = bounds(source)
        var lo = initialBounds.0
        var hi = initialBounds.1
        let size = hi - lo
        if size.z > 1.6 * size.y {
            for i in 0..<source.count {
                for j in 0..<source[i].positions.count {
                    let p = source[i].positions[j]
                    source[i].positions[j] = SIMD3<Float>(p.x, -p.z, p.y)
                    let n = source[i].normals[j]
                    source[i].normals[j] = SIMD3<Float>(n.x, -n.z, n.y)
                }
            }
            (lo, hi) = bounds(source)
        }
        let newSize = hi - lo
        guard newSize.y > 0.0001 else { return nil }
        let scale = spec.height / newSize.y
        let cx = (lo.x + hi.x) * 0.5
        let cz = (lo.z + hi.z) * 0.5
        var allVerts: [SIMD3<Float>] = []
        var totalVerts = 0
        for prim in source { totalVerts += prim.positions.count }
        allVerts.reserveCapacity(totalVerts)
        for i in 0..<source.count {
            for j in 0..<source[i].positions.count {
                let p = source[i].positions[j]
                let q = SIMD3<Float>((p.x - cx) * scale, (p.y - lo.y) * scale, (p.z - cz) * scale)
                source[i].positions[j] = q
                allVerts.append(q)
            }
        }

        // Auto-rig: skeleton fitted to the normalized mesh, then skin weights from bone segments.
        let skeleton = RigSkeleton.auto(height: spec.height, vertices: allVerts)
        let segments = skeleton.weightSegments()
        let H = spec.height
        let eps2 = (0.018 * H) * (0.018 * H)
        func segmentDistSq(_ p: SIMD3<Float>, _ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
            let ab = b - a
            let len2 = simd_length_squared(ab)
            let t = len2 > 0.0000001 ? max(0, min(1, simd_dot(p - a, ab) / len2)) : 0
            let q = a + ab * t
            return simd_length_squared(p - q)
        }

        var primitives: [RigPrimitive] = []
        primitives.reserveCapacity(source.count)
        for prim in source {
            let vCount = prim.positions.count
            var boneIndices = [UInt8](repeating: 0, count: vCount * 4)
            var boneWeights = [Float](repeating: 0, count: vCount * 4)
            for i in 0..<vCount {
                let p = prim.positions[i]
                // Keep the strongest four bone influences.
                var bestW = [Float](repeating: 0, count: 4)
                var bestB = [Int](repeating: 0, count: 4)
                for b in 0..<RigBone.count {
                    let seg = segments[b]
                    let d2 = segmentDistSq(p, seg.0, seg.1)
                    let raw = 1.0 / ((d2 + eps2) * (d2 + eps2))
                    if raw > bestW[3] {
                        var slot = 3
                        while slot > 0 && raw > bestW[slot - 1] {
                            bestW[slot] = bestW[slot - 1]
                            bestB[slot] = bestB[slot - 1]
                            slot -= 1
                        }
                        bestW[slot] = raw
                        bestB[slot] = b
                    }
                }
                var sum: Float = bestW[0] + bestW[1] + bestW[2] + bestW[3]
                if sum < 0.0000001 {
                    bestW = [1, 0, 0, 0]
                    bestB = [RigBone.pelvis.rawValue, 0, 0, 0]
                    sum = 1
                }
                for k in 0..<4 {
                    boneIndices[i * 4 + k] = UInt8(bestB[k])
                    boneWeights[i * 4 + k] = bestW[k] / sum
                }
            }
            primitives.append(RigPrimitive(
                positions: prim.positions,
                normals: prim.normals,
                uvs: prim.uvs,
                indices: prim.indices,
                material: prim.material,
                boneIndices: boneIndices,
                boneWeights: boneWeights
            ))
        }

        print("[AutoRig] characterID=\(characterID) role=\(role) file=\(spec.file) bones=\(RigBone.count) height=\(String(format: "%.2f", spec.height)) yUpFix=\(size.z > 1.6 * size.y ? "YES" : "NO")")
        return ModelAsset(characterID: characterID, file: spec.file, forwardYaw: spec.yaw, skeleton: skeleton, primitives: primitives, sourceClipCount: doc.animationCount)
    }
}

// MARK: - Model asset and cache

/// Immutable parsed model. Every call to `instantiate()` builds fresh skinned nodes (fresh bones,
/// fresh skinners) so two fighters never share a skeleton.
final class ModelAsset {
    let characterID: String
    let file: String
    let forwardYaw: Float
    let skeleton: RigSkeleton
    let primitives: [RigPrimitive]
    let sourceClipCount: Int
    let vertexCount: Int

    init(characterID: String, file: String, forwardYaw: Float, skeleton: RigSkeleton, primitives: [RigPrimitive], sourceClipCount: Int) {
        self.characterID = characterID
        self.file = file
        self.forwardYaw = forwardYaw
        self.skeleton = skeleton
        self.primitives = primitives
        self.sourceClipCount = sourceClipCount
        self.vertexCount = primitives.reduce(0) { $0 + $1.positions.count }
    }

    /// Builds a model node with its own skeleton, skinned geometry and skinner objects.
    func instantiate() -> LoadedModel {
        let content = SCNNode()
        content.name = "glbRig"

        let rigRoot = SCNNode()
        rigRoot.name = "rigRoot"
        content.addChildNode(rigRoot)

        let ik = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
        var bones = [SCNNode]()
        bones.reserveCapacity(RigBone.count)
        for i in 0..<RigBone.count {
            let bone = SCNNode()
            bone.name = RigBone.names[i]
            bone.simdPosition = skeleton.restLocal[i]
            bone.simdOrientation = ik
            bones.append(bone)
        }
        for i in 0..<RigBone.count {
            let p = skeleton.parents[i]
            if p >= 0 && p < RigBone.count {
                bones[p].addChildNode(bones[i])
            } else {
                rigRoot.addChildNode(bones[i])
            }
        }

        var inverseBind: [NSValue] = []
        inverseBind.reserveCapacity(RigBone.count)
        for i in 0..<RigBone.count {
            let r = skeleton.restPositions[i]
            inverseBind.append(NSValue(scnMatrix4: SCNMatrix4MakeTranslation(-r.x, -r.y, -r.z)))
        }

        for prim in primitives {
            let vCount = prim.positions.count
            let vertices = prim.positions.map { SCNVector3($0.x, $0.y, $0.z) }
            let normals = prim.normals.map { SCNVector3($0.x, $0.y, $0.z) }
            var sources: [SCNGeometrySource] = [SCNGeometrySource(vertices: vertices), SCNGeometrySource(normals: normals)]
            if let uvs = prim.uvs {
                let points = uvs.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.y)) }
                sources.append(SCNGeometrySource(textureCoordinates: points))
            }
            let indexData = prim.indices.withUnsafeBufferPointer { Data(buffer: $0) }
            let element = SCNGeometryElement(
                data: indexData,
                primitiveType: .triangles,
                primitiveCount: prim.indices.count / 3,
                bytesPerIndex: MemoryLayout<UInt32>.size
            )
            let geometry = SCNGeometry(sources: sources, elements: [element])
            geometry.materials = [prim.material]

            let boneIndexData = prim.boneIndices.withUnsafeBufferPointer { Data(buffer: $0) }
            let boneIndexSource = SCNGeometrySource(
                data: boneIndexData,
                semantic: .boneIndices,
                vectorCount: vCount,
                usesFloatComponents: false,
                componentsPerVector: 4,
                bytesPerComponent: MemoryLayout<UInt8>.size,
                dataOffset: 0,
                dataStride: MemoryLayout<UInt8>.size * 4
            )
            let boneWeightData = prim.boneWeights.withUnsafeBufferPointer { Data(buffer: $0) }
            let boneWeightSource = SCNGeometrySource(
                data: boneWeightData,
                semantic: .boneWeights,
                vectorCount: vCount,
                usesFloatComponents: true,
                componentsPerVector: 4,
                bytesPerComponent: MemoryLayout<Float>.size,
                dataOffset: 0,
                dataStride: MemoryLayout<Float>.size * 4
            )
            let skinner = SCNSkinner(
                baseGeometry: geometry,
                bones: bones,
                boneInverseBindTransforms: inverseBind,
                boneWeights: boneWeightSource,
                boneIndices: boneIndexSource
            )
            skinner.skeleton = rigRoot
            let meshNode = SCNNode(geometry: geometry)
            meshNode.name = "mesh"
            meshNode.skinner = skinner
            content.addChildNode(meshNode)
        }

        let container = SCNNode()
        container.name = "model"
        container.addChildNode(content)
        container.eulerAngles = SCNVector3(0, forwardYaw, 0)
        return LoadedModel(
            node: container,
            bones: bones,
            restLocal: skeleton.restLocal,
            restDirections: skeleton.restDirections,
            height: skeleton.height
        )
    }
}

/// Caches parsed model assets (geometry, skin weights, skeleton) so switching fighters and
/// respawning bosses stays fast. Each cache key contains the role, character ID and exact
/// filename, so models never mix.
enum ModelCache {
    private static var assets: [String: ModelAsset] = [:]

    static func model(userKey: String, role: String = "fighter") -> LoadedModel? {
        guard let entry = ModelCatalog.character(for: userKey) else {
            print("[ModelCache] characterID=\(userKey) role=\(role) error=unknown character ID (no GLB mapping); procedural fallback only")
            return nil
        }
        guard let spec = entry.fighter else {
            print("[ModelCache] characterID=\(userKey) role=\(role) error=no fighter GLB for this character; procedural fallback only")
            return nil
        }
        return instance(spec: spec, cacheKey: "\(role):\(entry.characterID):\(spec.file)", characterID: entry.characterID, role: role)
    }

    static func standModel(standKey: String, role: String = "stand") -> LoadedModel? {
        guard let entry = ModelCatalog.character(for: standKey) else {
            print("[ModelCache] characterID=\(standKey) role=\(role) error=unknown character ID (no Stand GLB mapping); procedural Stand only")
            return nil
        }
        guard let spec = entry.stand else {
            print("[ModelCache] characterID=\(standKey) role=\(role) bundleFound=N/A error=no Stand GLB for this character (procedural Stand only)")
            return nil
        }
        return instance(spec: spec, cacheKey: "\(role):\(entry.characterID):\(spec.file)", characterID: entry.characterID, role: role)
    }

    static func node(userKey: String, role: String = "fighter") -> SCNNode? {
        model(userKey: userKey, role: role)?.node
    }

    static func node(standKey: String, role: String = "stand") -> SCNNode? {
        standModel(standKey: standKey, role: role)?.node
    }

    private static func instance(spec: ModelSpec, cacheKey: String, characterID: String, role: String) -> LoadedModel? {
        if let cached = assets[cacheKey] {
            print("[ModelCache] characterID=\(characterID) role=\(role) file=\(spec.file) cache=HIT")
            return cached.instantiate()
        }
        guard let asset = GLBLoader.loadAsset(spec, characterID: characterID, role: role) else { return nil }
        assets[cacheKey] = asset
        return asset.instantiate()
    }
}

// MARK: - Color helper

extension UIColor {
    /// Returns the same hue at a lower brightness, used for soft emission fill.
    func dimmed(_ factor: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if getRed(&r, green: &g, blue: &b, alpha: &a) {
            return UIColor(red: r * factor, green: g * factor, blue: b * factor, alpha: 1)
        }
        var w: CGFloat = 0
        if getWhite(&w, alpha: &a) {
            return UIColor(white: w * factor, alpha: 1)
        }
        return self
    }
}
