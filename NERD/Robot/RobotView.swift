import SceneKit
import SwiftUI
import UIKit

struct RobotView: UIViewRepresentable {
    var state: RobotState

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.scene
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isUserInteractionEnabled = false
        view.rendersContinuously = true
        view.preferredFramesPerSecond = 60
        context.coordinator.apply(state)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.apply(state)
    }

    final class Coordinator {
        let scene = SCNScene()
        private let character = SCNNode()
        private let head = SCNNode()
        private var eyes: [SCNNode] = []
        private var applied: RobotState?

        init() {
            scene.background.contents = UIColor.clear
            build()
        }

        func apply(_ state: RobotState) {
            guard applied != state else { return }
            applied = state
            character.removeAction(forKey: "move")
            head.removeAction(forKey: "head")
            character.position = vec(0, 0, 0)
            character.eulerAngles = vec(0, 0, 0)
            character.scale = vec(1, 1, 1)
            head.eulerAngles = vec(0, 0, 0)
            let reduceMotion = UIAccessibility.isReduceMotionEnabled
            for eye in eyes {
                eye.removeAction(forKey: "blink")
                eye.scale = vec(1, 1, 1)
                if !reduceMotion {
                    eye.runAction(blinkAction(), forKey: "blink")
                }
            }
            guard !reduceMotion else { return }

            switch state {
            case .idle:
                character.runAction(.repeatForever(float(distance: 0.05, duration: 1.7)), forKey: "move")
            case .listening:
                character.runAction(.repeatForever(float(distance: 0.03, duration: 1.4)), forKey: "move")
                head.runAction(.repeatForever(tilt()), forKey: "head")
            case .thinking:
                character.runAction(.repeatForever(float(distance: 0.025, duration: 1.5)), forKey: "move")
                let spin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 2.3)
                spin.timingMode = .linear
                head.runAction(.repeatForever(spin), forKey: "head")
            case .speaking:
                let grow = SCNAction.scale(to: 1.06, duration: 0.2)
                grow.timingMode = .easeInEaseOut
                let shrink = SCNAction.scale(to: 1, duration: 0.2)
                shrink.timingMode = .easeInEaseOut
                character.runAction(.repeatForever(.sequence([grow, shrink])), forKey: "move")
            }
        }

        private func build() {
            let root = scene.rootNode
            root.addChildNode(makeCamera())
            root.addChildNode(makeLight(intensity: 240, kind: .ambient, color: UIColor(white: 0.72, alpha: 1), angles: vec(0, 0, 0)))
            root.addChildNode(makeLight(intensity: 860, kind: .directional, color: UIColor(red: 0.94, green: 0.96, blue: 1, alpha: 1), angles: vec(-0.7, 0.45, 0)))
            root.addChildNode(makeLight(intensity: 300, kind: .directional, color: UIColor(red: 0.72, green: 0.8, blue: 0.82, alpha: 1), angles: vec(0.15, -1.3, 0)))
            root.addChildNode(makeLight(intensity: 460, kind: .directional, color: .white, angles: vec(-0.25, 2.5, 0)))

            let shell = box(1.78, 1.26, 0.56, chamfer: 0.28, material: clay(0.55, 0.64, 0.63, roughness: 0.48))
            let lip = box(1.48, 0.98, 0.04, chamfer: 0.18, material: clay(0.70, 0.76, 0.75, roughness: 0.34))
            lip.position = vec(0, 0, 0.30)
            let screen = box(1.36, 0.88, 0.05, chamfer: 0.16, material: glass())
            screen.position = vec(0, 0, 0.355)
            let leftEye = eye(x: -0.15)
            let rightEye = eye(x: 0.15)
            eyes = [leftEye, rightEye]
            head.addChildNode(shell)
            head.addChildNode(lip)
            head.addChildNode(screen)
            head.addChildNode(leftEye)
            head.addChildNode(rightEye)

            let leftHand = hand(x: -1.18)
            let rightHand = hand(x: 1.18)
            character.addChildNode(head)
            character.addChildNode(leftHand)
            character.addChildNode(rightHand)
            root.addChildNode(character)
            root.addChildNode(shadow())
        }

        private func makeCamera() -> SCNNode {
            let camera = SCNCamera()
            camera.fieldOfView = 36
            camera.zNear = 0.1
            camera.zFar = 40
            camera.wantsHDR = true
            let node = SCNNode()
            node.camera = camera
            node.position = vec(0, 0.05, 3.55)
            node.look(at: vec(0, 0, 0))
            return node
        }

        private func makeLight(intensity: CGFloat, kind: SCNLight.LightType, color: UIColor, angles: SCNVector3) -> SCNNode {
            let light = SCNLight()
            light.type = kind
            light.intensity = intensity
            light.color = color
            let node = SCNNode()
            node.light = light
            node.eulerAngles = angles
            return node
        }

        private func box(_ width: CGFloat, _ height: CGFloat, _ length: CGFloat, chamfer: CGFloat, material: SCNMaterial) -> SCNNode {
            let geometry = SCNBox(width: width, height: height, length: length, chamferRadius: chamfer)
            geometry.materials = [material]
            return SCNNode(geometry: geometry)
        }

        private func eye(x: Double) -> SCNNode {
            let capsule = SCNCapsule(capRadius: 0.052, height: 0.28)
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = UIColor.white
            capsule.materials = [material]
            let node = SCNNode(geometry: capsule)
            node.position = vec(x, 0.03, 0.46)
            return node
        }

        private func hand(x: Double) -> SCNNode {
            let sphere = SCNSphere(radius: 0.165)
            sphere.segmentCount = 48
            sphere.materials = [clay(0.52, 0.60, 0.60, roughness: 0.5)]
            let node = SCNNode(geometry: sphere)
            node.position = vec(x, -0.04, 0.02)
            return node
        }

        private func shadow() -> SCNNode {
            let sphere = SCNSphere(radius: 0.46)
            sphere.segmentCount = 32
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = UIColor.black
            material.transparency = 0.4
            material.isDoubleSided = true
            sphere.materials = [material]
            let node = SCNNode(geometry: sphere)
            node.scale = vec(1.45, 0.055, 0.5)
            node.position = vec(0, -0.86, 0)
            return node
        }

        private func clay(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, roughness: CGFloat) -> SCNMaterial {
            let material = SCNMaterial()
            material.lightingModel = .physicallyBased
            material.diffuse.contents = UIColor(red: red, green: green, blue: blue, alpha: 1)
            material.roughness.contents = NSNumber(value: Float(roughness))
            material.metalness.contents = NSNumber(value: 0.04)
            material.specular.contents = UIColor(white: 0.32, alpha: 1)
            return material
        }

        private func glass() -> SCNMaterial {
            let material = SCNMaterial()
            material.lightingModel = .physicallyBased
            material.diffuse.contents = UIColor(red: 0.045, green: 0.047, blue: 0.052, alpha: 1)
            material.roughness.contents = NSNumber(value: 0.2)
            material.metalness.contents = NSNumber(value: 0.02)
            material.specular.contents = UIColor(white: 0.62, alpha: 1)
            return material
        }

        private func float(distance: CGFloat, duration: TimeInterval) -> SCNAction {
            let up = SCNAction.moveBy(x: 0, y: distance, z: 0, duration: duration)
            up.timingMode = .easeInEaseOut
            let down = SCNAction.moveBy(x: 0, y: -distance, z: 0, duration: duration)
            down.timingMode = .easeInEaseOut
            return .sequence([up, down])
        }

        private func tilt() -> SCNAction {
            let left = SCNAction.rotateTo(x: 0, y: 0, z: 0.14, duration: 0.55, usesShortestUnitArc: true)
            left.timingMode = .easeInEaseOut
            let right = SCNAction.rotateTo(x: 0, y: 0, z: -0.14, duration: 0.7, usesShortestUnitArc: true)
            right.timingMode = .easeInEaseOut
            return .sequence([left, right])
        }

        private func blinkAction() -> SCNAction {
            let close = SCNAction.customAction(duration: 0.07) { node, time in
                let progress = Double(time) / 0.07
                node.scale = vec(1, max(0.06, 1 - progress * 0.94), 1)
            }
            let open = SCNAction.customAction(duration: 0.09) { node, time in
                let progress = Double(time) / 0.09
                node.scale = vec(1, max(0.06, 0.06 + progress * 0.94), 1)
            }
            return .repeatForever(.sequence([.wait(duration: 3.5), close, open]))
        }
    }
}

private func vec(_ x: Double, _ y: Double, _ z: Double) -> SCNVector3 {
    SCNVector3(Float(x), Float(y), Float(z))
}
