class Keypoint {
  final double x;
  final double y;
  final double z;
  final double score;

  const Keypoint({
    required this.x,
    required this.y,
    required this.z,
    required this.score,
  });

  factory Keypoint.fromJson(dynamic value) {
    if (value is List) {
      if (value.length >= 4) {
        return Keypoint(
          x: (value[0] as num).toDouble(),
          y: (value[1] as num).toDouble(),
          z: (value[2] as num).toDouble(),
          score: (value[3] as num).toDouble(),
        );
      } else if (value.length == 3) {
        return Keypoint(
          x: (value[0] as num).toDouble(),
          y: (value[1] as num).toDouble(),
          z: 0.0,
          score: (value[2] as num).toDouble(),
        );
      } else if (value.length >= 2) {
        return Keypoint(
          x: (value[0] as num).toDouble(),
          y: (value[1] as num).toDouble(),
          z: 0.0,
          score: 1.0,
        );
      }
    }
    if (value is Map<String, dynamic>) {
      return Keypoint(
        x: (value['x'] as num).toDouble(),
        y: (value['y'] as num).toDouble(),
        z: (value['z'] as num?)?.toDouble() ?? 0,
        score: (value['score'] as num?)?.toDouble() ?? 1,
      );
    }
    throw const FormatException('Invalid pose keypoint; expected [x, y, (z), score].');
  }
}

class PoseFrame {
  final double t;
  final Map<String, Keypoint> kp;
  final Map<String, double> angles;

  const PoseFrame({required this.t, this.kp = const {}, this.angles = const {}});

  factory PoseFrame.fromJson(Map<String, dynamic> json) {
    final rawPoints = json['kp'];
    final rawAngles = json['angles'];
    return PoseFrame(
      t: (json['t'] as num).toDouble(),
      kp: rawPoints is Map
          ? rawPoints.map((name, value) => MapEntry(
                name.toString(),
                Keypoint.fromJson(value),
              ))
          : const {},
      angles: rawAngles is Map
          ? rawAngles.map((name, value) =>
              MapEntry(name.toString(), (value as num).toDouble()))
          : const {},
    );
  }
}

class PoseData {
  final String? clip;
  final double fps;
  final List<PoseFrame> frames;

  const PoseData({this.clip, this.fps = 0, this.frames = const []});

  factory PoseData.fromJson(Map<String, dynamic> json) => PoseData(
        clip: json['clip'] as String?,
        fps: (json['fps'] as num?)?.toDouble() ?? 0,
        frames: json['frames'] is List
            ? (json['frames'] as List)
                .whereType<Map>()
                .map((frame) => PoseFrame.fromJson(
                    Map<String, dynamic>.from(frame)))
                .toList(growable: false)
            : const [],
      );

  PoseFrame? frameAt(double seconds) {
    if (frames.isEmpty) return null;
    var low = 0;
    var high = frames.length - 1;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (frames[mid].t < seconds) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low > 0 && (frames[low - 1].t - seconds).abs() <
        (frames[low].t - seconds).abs()) {
      return frames[low - 1];
    }
    return frames[low];
  }
}

Map<String, Keypoint> sampleSessionPose() => const {
      'nose': Keypoint(x: .5095, y: .3881, z: 1, score: 1),
      'l_shoulder': Keypoint(x: .5316, y: .4211, z: 1, score: 1),
      'r_shoulder': Keypoint(x: .5265, y: .3921, z: 1, score: 1),
      'l_elbow': Keypoint(x: .5382, y: .4792, z: 1, score: .8),
      'r_elbow': Keypoint(x: .5357, y: .4322, z: 1, score: .01),
      'l_wrist': Keypoint(x: .5185, y: .4604, z: 1, score: .54),
      'r_wrist': Keypoint(x: .5226, y: .4352, z: 1, score: .05),
      'l_hip': Keypoint(x: .5531, y: .4856, z: 1, score: 1),
      'r_hip': Keypoint(x: .5479, y: .4732, z: 1, score: 1),
      'l_knee': Keypoint(x: .5339, y: .5505, z: 1, score: .91),
      'r_knee': Keypoint(x: .5273, y: .5229, z: 1, score: .09),
      'l_ankle': Keypoint(x: .5418, y: .6224, z: 1, score: .96),
      'r_ankle': Keypoint(x: .5293, y: .5834, z: 1, score: .37),
      'l_heel': Keypoint(x: .5471, y: .6324, z: 1, score: .89),
      'r_heel': Keypoint(x: .5333, y: .5938, z: 1, score: .42),
      'l_foot': Keypoint(x: .5224, y: .6341, z: 1, score: .96),
      'r_foot': Keypoint(x: .513, y: .5933, z: 1, score: .45),
      'l_ear': Keypoint(x: .5194, y: .3801, z: 1, score: 1),
      'r_ear': Keypoint(x: .5132, y: .3789, z: 1, score: 1),
    };
