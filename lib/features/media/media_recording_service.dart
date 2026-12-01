import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../core/native/android_native_bridge.dart';

class MediaRecordingService {
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isRecordingAudio = false;
  bool _isRecordingScreen = false;

  bool get isRecordingAudio => _isRecordingAudio;
  bool get isRecordingScreen => _isRecordingScreen;

  Future<bool> startAudioRecording(String pageId) async {
    if (!await _audioRecorder.hasPermission()) return false;
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'audio_${pageId}_${DateTime.now().millisecondsSinceEpoch}.m4a');
    await _audioRecorder.start(const RecordConfig(), path: path);
    _isRecordingAudio = true;
    return true;
  }

  Future<String?> stopAudioRecording() async {
    if (!_isRecordingAudio) return null;
    final path = await _audioRecorder.stop();
    _isRecordingAudio = false;
    return path;
  }

  Future<void> playAudio(String path) async {
    await _audioPlayer.setFilePath(path);
    await _audioPlayer.play();
  }

  Future<void> stopAudioPlayback() async {
    await _audioPlayer.stop();
  }

  Future<bool> startScreenRecording() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'screen_${DateTime.now().millisecondsSinceEpoch}.mp4');
    final res = await AndroidNativeBridge.startScreenRecording(outputPath: path);
    _isRecordingScreen = res['started'] == true;
    return _isRecordingScreen;
  }

  Future<String?> stopScreenRecording() async {
    if (!_isRecordingScreen) return null;
    _isRecordingScreen = false;
    return AndroidNativeBridge.stopScreenRecording();
  }

  void dispose() {
    _audioRecorder.dispose();
    _audioPlayer.dispose();
  }
}
