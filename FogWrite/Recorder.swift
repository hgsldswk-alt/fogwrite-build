import Combine
import ReplayKit

final class Recorder: ObservableObject {
    @Published var recording = false
    @Published var clip: URL?

    func toggle() {
        let recorder = RPScreenRecorder.shared()
        if recording {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("fog-\(Int(Date().timeIntervalSince1970)).mp4")
            recorder.stopRecording(withOutput: url) { error in
                DispatchQueue.main.async {
                    self.recording = false
                    if error == nil { self.clip = url }
                }
            }
        } else {
            guard recorder.isAvailable else { return }
            clip = nil
            recorder.isMicrophoneEnabled = false
            recorder.startRecording { error in
                DispatchQueue.main.async { self.recording = error == nil }
            }
        }
    }
}
