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

// MARK: - Embedded GLB animation clips

/// One animated channel (node TRS track) from a glTF animation.
struct GLBClipChannel {
    let nodeIndex: Int
    let path: String
    let times: [Float]
    let values: [Float]
    let components: Int
    let step: Bool
}

/// One embedded glTF animation clip (idle, walk, attack, ...).
struct GLBClip {
    let name: String
    let duration: Float
    let channels: [GLBClipChannel]
}

/// A parsed GLB model with its glTF node references and embedded clips.
struct LoadedModel {
    let node: SCNNode
    let nodeRefs: [SCNNode]
    let clips: [GLBClip]
}

/// Plays embedded glTF animation clips by sampling node TRS keyframes every frame.
final class EmbeddedClipPlayer {
    let characterID: String
    let file: String
    let clipNames: [String]
    private let clips: [GLBClip]
    private let refs: [SCNNode]
    private var clipIndex: Int = 0
    private var time: Float = 0

    init?(model: LoadedModel, characterID: String, file: String, preferred: [String]) {
        guard !model.clips.isEmpty else { return nil }
        self.characterID = characterID
        self.file = file
        self.clips = model.clips
        self.refs = model.nodeRefs
        self.clipNames = model.clips.map { $0.name }
        self.clipIndex = EmbeddedClipPlayer.pick(clips: model.clips, preferred: preferred)
        let chosen = model.clips[clipIndex]
        print("[AnimationLoad] characterID=\(characterID) file=\(file) clipCount=\(model.clips.count) clips=\(clipNames.joined(separator: "|")) selected=\(chosen.name) duration=\(String(format: "%.2f", chosen.duration))s channels=\(chosen.channels.count)")
    }

    private static func pick(clips: [GLBClip], preferred: [String]) -> Int {
        for key in preferred {
            let lower = key.lowercased()
            if let idx = clips.firstIndex(where: { $0.name.lowercased().contains(lower) }) {
                return idx
            }
        }
        return 0
    }

    /// Switches to a clip that matches one of the keywords. Returns false when none matches.
    @discardableResult
    func selectClip(matching keywords: [String]) -> Bool {
        for key in keywords {
            let lower = key.lowercased()
            if let idx = clips.firstIndex(where: { $0.name.lowercased().contains(lower) }) {
                if idx != clipIndex {
                    clipIndex = idx
                    time = 0
                    print("[AnimationLoad] characterID=\(characterID) file=\(file) selected=\(clips[idx].name)")
                }
                return true
            }
        }
        return false
    }

    func tick(dt: Float) {
        guard !clips.isEmpty else { return }
        let clip = clips[clipIndex]
        time += max(0, dt)
        let duration = max(clip.duration, 0.0001)
        let t = time.truncatingRemainder(dividingBy: duration)
        for channel in clip.channels {
            guard channel.nodeIndex >= 0, channel.nodeIndex < refs.count else { continue }
            let node = refs[channel.nodeIndex]
            let v = sample(channel, at: t)
            switch channel.path {
            case "translation":
                if v.count >= 3 { node.simdPosition = SIMD3<Float>(v[0], v[1], v[2]) }
            case "rotation":
                if v.count >= 4 { node.simdOrientation = simd_quatf(ix: v[0], iy: v[1], iz: v[2], r: v[3]) }
            case "scale":
                if v.count >= 3 { node.simdScale = SIMD3<Float>(v[0], v[1], v[2]) }
            default:
                break
            }
        }
    }

    private func sample(_ channel: GLBClipChannel, at t: Float) -> [Float] {
        let count = channel.components
        guard count > 0, !channel.times.isEmpty, channel.values.count >= count else { return [] }
        let keyCount = channel.times.count
        if keyCount == 1 || t <= channel.times[0] {
            return Array(channel.values[0..<count])
        }
        if t >= channel.times[keyCount - 1] {
            let base = (keyCount - 1) * count
            return Array(channel.values[base..<(base + count)])
        }
        var hi = 1
        while hi < keyCount && channel.times[hi] < t { hi += 1 }
        let lo = max(0, hi - 1)
        let t0 = channel.times[lo]
        let t1 = channel.times[hi]
        let span = max(0.00001, t1 - t0)
        let f = channel.step ? 0 : (t - t0) / span
        let base0 = lo * count
        let base1 = hi * count
        var out = [Float](repeating: 0, count: count)
        for c in 0..<count {
            let a = channel.values[base0 + c]
            let b = channel.values[base1 + c]
            out[c] = a + (b - a) * f
        }
        return out
    }
}

// MARK: - Runtime GLB loader (SceneKit has no native GLB support)

/// Parses a binary glTF 2.0 (.glb) file into a normalized `SCNNode` tree.
/// Geometry is rendered in its bind pose (skinning and animation clips are not evaluated);
/// fighters are animated as rigid bodies with root motion, lunge and hit reactions.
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
        let animations: [[String: Any]]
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
    static func loadDetailed(_ spec: ModelSpec, characterID: String, role: String) -> LoadedModel? {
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
        guard let loaded = build(doc: doc, targetHeight: spec.height, forwardYaw: spec.yaw) else {
            print("[ModelLoad] characterID=\(characterID) role=\(role) file=\(spec.file) error=GLB build produced no geometry")
            return nil
        }
        print("[ModelLoad] characterID=\(characterID) role=\(role) file=\(spec.file) parse=OK nodes=\(loaded.nodeRefs.count) clips=\(loaded.clips.count)")
        return loaded
    }

    /// Loads and normalizes one model. Returns `nil` when the file is missing or unreadable.
    static func load(_ spec: ModelSpec, characterID: String = "?", role: String = "model") -> SCNNode? {
        loadDetailed(spec, characterID: characterID, role: role)?.node
    }

    static func load(url: URL, targetHeight: Float, forwardYaw: Float) -> SCNNode? {
        guard let data = try? Data(contentsOf: url), let doc = parse(data) else { return nil }
        return build(doc: doc, targetHeight: targetHeight, forwardYaw: forwardYaw)?.node
    }

    // MARK: Parsing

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
            animations: root["animations"] as? [[String: Any]] ?? []
        )
    }

    private static func parseClips(_ doc: Document) -> [GLBClip] {
        var clips: [GLBClip] = []
        for (clipIndex, anim) in doc.animations.enumerated() {
            let name = (anim["name"] as? String) ?? "clip\(clipIndex)"
            let samplers = anim["samplers"] as? [[String: Any]] ?? []
            let channels = anim["channels"] as? [[String: Any]] ?? []
            var out: [GLBClipChannel] = []
            var duration: Float = 0
            for ch in channels {
                guard let target = ch["target"] as? [String: Any],
                      let nodeIndex = target["node"] as? Int,
                      let path = target["path"] as? String,
                      let samplerIndex = ch["sampler"] as? Int,
                      samplerIndex >= 0, samplerIndex < samplers.count else { continue }
                let sampler = samplers[samplerIndex]
                guard let input = sampler["input"] as? Int, let output = sampler["output"] as? Int else { continue }
                let times = floatArray(doc, accessor: input, components: 1)
                let comps: Int
                switch path {
                case "translation", "scale": comps = 3
                case "rotation": comps = 4
                default: comps = 1
                }
                let values = floatArray(doc, accessor: output, components: comps)
                guard !times.isEmpty, values.count >= comps else { continue }
                let interpolation = (sampler["interpolation"] as? String) ?? "LINEAR"
                out.append(GLBClipChannel(
                    nodeIndex: nodeIndex, path: path, times: times, values: values,
                    components: comps, step: interpolation == "STEP"
                ))
                if let last = times.last { duration = max(duration, last) }
            }
            if !out.isEmpty {
                clips.append(GLBClip(name: name, duration: duration, channels: out))
            }
        }
        return clips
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
            guard offset + 1 <= data.count else { return 0 }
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
            guard offset + 1 <= data.count else { return 0 }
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
                if off < bin.count { result[i] = UInt32(bin[bin.startIndex + off]) }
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

    // MARK: Geometry

    private static func primitiveGeometry(_ doc: Document, primitive: [String: Any], material: SCNMaterial) -> (geometry: SCNGeometry, min: SIMD3<Float>, max: SIMD3<Float>)? {
        guard let attrs = primitive["attributes"] as? [String: Any], let posIndex = attrs["POSITION"] as? Int else { return nil }
        let positions = floatArray(doc, accessor: posIndex, components: 3)
        let vertexCount = positions.count / 3
        guard vertexCount >= 3 else { return nil }

        var vertices = [SCNVector3](repeating: SCNVector3Zero, count: vertexCount)
        var minV = SIMD3<Float>(repeating: Float.greatestFiniteMagnitude)
        var maxV = SIMD3<Float>(repeating: -Float.greatestFiniteMagnitude)
        for i in 0..<vertexCount {
            let v = SIMD3<Float>(positions[i * 3], positions[i * 3 + 1], positions[i * 3 + 2])
            vertices[i] = SCNVector3(v.x, v.y, v.z)
            minV = simd_min(minV, v)
            maxV = simd_max(maxV, v)
        }

        var sourceList: [SCNGeometrySource] = [SCNGeometrySource(vertices: vertices)]

        var normals = [SCNVector3]()
        if let normalIndex = attrs["NORMAL"] as? Int {
            let raw = floatArray(doc, accessor: normalIndex, components: 3)
            if raw.count / 3 == vertexCount {
                normals.reserveCapacity(vertexCount)
                for i in 0..<vertexCount {
                    normals.append(SCNVector3(raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2]))
                }
            }
        }
        if normals.isEmpty {
            normals = computeNormals(vertices: vertices, indices: indexArray(doc, accessor: (primitive["indices"] as? Int) ?? -1))
        }
        if !normals.isEmpty {
            sourceList.append(SCNGeometrySource(normals: normals))
        }

        if let uvIndex = attrs["TEXCOORD_0"] as? Int {
            let raw = floatArray(doc, accessor: uvIndex, components: 2)
            if raw.count / 2 == vertexCount {
                var uvs = [CGPoint](repeating: CGPoint.zero, count: vertexCount)
                for i in 0..<vertexCount {
                    // glTF uses a top-left UV origin; SceneKit samples from the bottom left.
                    uvs[i] = CGPoint(x: CGFloat(raw[i * 2]), y: CGFloat(1.0 - raw[i * 2 + 1]))
                }
                sourceList.append(SCNGeometrySource(textureCoordinates: uvs))
            }
        }

        var indices = indexArray(doc, accessor: (primitive["indices"] as? Int) ?? -1)
        if indices.isEmpty {
            indices = (0..<UInt32(vertexCount)).map { $0 }
        }
        guard indices.count >= 3 else { return nil }
        indices = indices.map { min($0, UInt32(vertexCount - 1)) }

        let indexData = indices.withUnsafeBufferPointer { Data(buffer: $0) }
        let element = SCNGeometryElement(
            data: indexData,
            primitiveType: .triangles,
            primitiveCount: indices.count / 3,
            bytesPerIndex: MemoryLayout<UInt32>.size
        )
        let geometry = SCNGeometry(sources: sourceList, elements: [element])
        geometry.materials = [material]
        return (geometry, minV, maxV)
    }

    private static func computeNormals(vertices: [SCNVector3], indices: [UInt32]) -> [SCNVector3] {
        var normals = [SCNVector3](repeating: SCNVector3Zero, count: vertices.count)
        guard indices.count >= 3 else { return normals }
        var i = 0
        while i + 2 < indices.count {
            let ia = Int(indices[i]), ib = Int(indices[i + 1]), ic = Int(indices[i + 2])
            if ia < vertices.count, ib < vertices.count, ic < vertices.count {
                let a = vertices[ia], b = vertices[ib], c = vertices[ic]
                let u = SCNVector3(b.x - a.x, b.y - a.y, b.z - a.z)
                let v = SCNVector3(c.x - a.x, c.y - a.y, c.z - a.z)
                let n = SCNVector3(
                    u.y * v.z - u.z * v.y,
                    u.z * v.x - u.x * v.z,
                    u.x * v.y - u.y * v.x
                )
                for idx in [ia, ib, ic] {
                    normals[idx] = SCNVector3(normals[idx].x + n.x, normals[idx].y + n.y, normals[idx].z + n.z)
                }
            }
            i += 3
        }
        for idx in 0..<normals.count {
            let n = normals[idx]
            let length = sqrt(n.x * n.x + n.y * n.y + n.z * n.z)
            normals[idx] = length > 0.00001 ? SCNVector3(n.x / length, n.y / length, n.z / length) : SCNVector3(0, 1, 0)
        }
        return normals
    }

    // MARK: Scene assembly

    private struct BoxEntry {
        let node: SCNNode
        let min: SIMD3<Float>
        let max: SIMD3<Float>
    }

    private static func build(doc: Document, targetHeight: Float, forwardYaw: Float) -> LoadedModel? {
        let content = SCNNode()
        content.name = "glbContent"
        let skinnedHolder = SCNNode()
        skinnedHolder.name = "glbSkinned"
        var materialCache: [Int: SCNMaterial] = [:]
        var imageCache: [Int: UIImage] = [:]
        var boxes: [BoxEntry] = []
        var nodeRefs: [SCNNode?] = Array(repeating: nil, count: doc.nodes.count)

        func addGeometry(meshIndex: Int, to parent: SCNNode) {
            guard meshIndex >= 0, meshIndex < doc.meshes.count else { return }
            let primitives = doc.meshes[meshIndex]["primitives"] as? [[String: Any]] ?? []
            for primitive in primitives {
                let matIndex = primitive["material"] as? Int ?? -1
                let mat = material(doc, index: matIndex, cache: &materialCache, images: &imageCache)
                guard let built = primitiveGeometry(doc, primitive: primitive, material: mat) else { continue }
                let geoNode = SCNNode(geometry: built.geometry)
                geoNode.name = "mesh"
                parent.addChildNode(geoNode)
                boxes.append(BoxEntry(node: geoNode, min: built.min, max: built.max))
            }
        }

        func makeNode(_ index: Int, depth: Int) -> SCNNode {
            guard index >= 0, index < doc.nodes.count else { return SCNNode() }
            let info = doc.nodes[index]
            let node = SCNNode()
            node.name = info["name"] as? String
            if index < nodeRefs.count { nodeRefs[index] = node }
            if let matrix = info["matrix"] as? [NSNumber], matrix.count == 16 {
                let v = matrix.map { Float($0.doubleValue) }
                node.simdTransform = simd_float4x4(columns: (
                    SIMD4<Float>(v[0], v[1], v[2], v[3]),
                    SIMD4<Float>(v[4], v[5], v[6], v[7]),
                    SIMD4<Float>(v[8], v[9], v[10], v[11]),
                    SIMD4<Float>(v[12], v[13], v[14], v[15])
                ))
            } else {
                if let t = info["translation"] as? [NSNumber], t.count == 3 {
                    node.simdPosition = SIMD3<Float>(Float(t[0].doubleValue), Float(t[1].doubleValue), Float(t[2].doubleValue))
                }
                if let r = info["rotation"] as? [NSNumber], r.count == 4 {
                    node.simdOrientation = simd_quatf(ix: Float(r[0].doubleValue), iy: Float(r[1].doubleValue), iz: Float(r[2].doubleValue), r: Float(r[3].doubleValue))
                }
                if let s = info["scale"] as? [NSNumber], s.count == 3 {
                    node.simdScale = SIMD3<Float>(Float(s[0].doubleValue), Float(s[1].doubleValue), Float(s[2].doubleValue))
                }
            }

            if let meshIndex = info["mesh"] as? Int {
                if info["skin"] != nil {
                    // Skinned bind-pose vertices are already in model space.
                    addGeometry(meshIndex: meshIndex, to: skinnedHolder)
                } else {
                    addGeometry(meshIndex: meshIndex, to: node)
                }
            }

            if depth < 64, let children = info["children"] as? [Int] {
                for child in children {
                    node.addChildNode(makeNode(child, depth: depth + 1))
                }
            }
            return node
        }

        let scenes = doc.json["scenes"] as? [[String: Any]] ?? []
        let sceneIndex = doc.json["scene"] as? Int ?? 0
        let roots: [Int]
        if sceneIndex >= 0, sceneIndex < scenes.count, let list = scenes[sceneIndex]["nodes"] as? [Int] {
            roots = list
        } else {
            roots = Array(0..<doc.nodes.count)
        }
        for rootIndex in roots {
            content.addChildNode(makeNode(rootIndex, depth: 0))
        }
        if !skinnedHolder.childNodes.isEmpty {
            content.addChildNode(skinnedHolder)
        }
        guard !boxes.isEmpty else { return nil }

        // Measure the real bounds through the node hierarchy.
        content.simdPosition = SIMD3<Float>(repeating: 0)
        content.simdScale = SIMD3<Float>(repeating: 1)
        var worldMin = SIMD3<Float>(repeating: Float.greatestFiniteMagnitude)
        var worldMax = SIMD3<Float>(repeating: -Float.greatestFiniteMagnitude)
        for entry in boxes {
            for corner in 0..<8 {
                let point = SCNVector3(
                    corner & 1 == 0 ? entry.min.x : entry.max.x,
                    corner & 2 == 0 ? entry.min.y : entry.max.y,
                    corner & 4 == 0 ? entry.min.z : entry.max.z
                )
                let converted = entry.node.convertPosition(point, to: content)
                let v = SIMD3<Float>(Float(converted.x), Float(converted.y), Float(converted.z))
                worldMin = simd_min(worldMin, v)
                worldMax = simd_max(worldMax, v)
            }
        }
        let size = worldMax - worldMin
        guard size.y > 0.0001 else { return nil }
        let scale = targetHeight / size.y
        let centerX = (worldMin.x + worldMax.x) * 0.5
        let centerZ = (worldMin.z + worldMax.z) * 0.5
        content.simdScale = SIMD3<Float>(repeating: scale)
        content.simdPosition = SIMD3<Float>(-centerX * scale, -worldMin.y * scale, -centerZ * scale)

        let container = SCNNode()
        container.name = "model"
        container.addChildNode(content)
        container.eulerAngles = SCNVector3(0, forwardYaw, 0)
        let refs = nodeRefs.map { $0 ?? SCNNode() }
        let clips = parseClips(doc)
        return LoadedModel(node: container, nodeRefs: refs, clips: clips)
    }
}

// MARK: - Model cache

/// Caches parsed model templates so switching fighters and respawning bosses stays instant.
/// Each cache key contains the role, character ID and exact filename, so models never mix.
enum ModelCache {
    private static var templates: [String: LoadedModel] = [:]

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
        if let template = templates[cacheKey] {
            print("[ModelCache] characterID=\(characterID) role=\(role) file=\(spec.file) cache=HIT")
            let clone = template.node.clone()
            let mapped = mapRefs(template: template.node, templateRefs: template.nodeRefs, clone: clone)
            return LoadedModel(node: clone, nodeRefs: mapped, clips: template.clips)
        }
        guard let loaded = GLBLoader.loadDetailed(spec, characterID: characterID, role: role) else { return nil }
        templates[cacheKey] = loaded
        let clone = loaded.node.clone()
        let mapped = mapRefs(template: loaded.node, templateRefs: loaded.nodeRefs, clone: clone)
        return LoadedModel(node: clone, nodeRefs: mapped, clips: loaded.clips)
    }

    /// Maps the template's glTF node references to the matching nodes inside a clone.
    private static func mapRefs(template: SCNNode, templateRefs: [SCNNode], clone: SCNNode) -> [SCNNode] {
        var indexByTemplate: [ObjectIdentifier: Int] = [:]
        for (i, n) in templateRefs.enumerated() {
            indexByTemplate[ObjectIdentifier(n)] = i
        }
        var result = [SCNNode?](repeating: nil, count: templateRefs.count)
        func walk(_ a: SCNNode, _ b: SCNNode) {
            if let idx = indexByTemplate[ObjectIdentifier(a)] {
                result[idx] = b
            }
            let ac = a.childNodes
            let bc = b.childNodes
            let count = min(ac.count, bc.count)
            if count > 0 {
                for i in 0..<count {
                    walk(ac[i], bc[i])
                }
            }
        }
        walk(template, clone)
        return result.map { $0 ?? SCNNode() }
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
