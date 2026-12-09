import 'dart:typed_data';
import 'package:flutter/material.dart';

enum ReviewStatus { idle, pending, published }

class AthleteModel {
  final String id;
  final String name;
  final String handle;
  final String academy;
  final String location;
  final String role;
  final String level;
  final String sessions;
  final String avgSpeed;
  final String lastActive;
  final String avatar;

  AthleteModel({
    required this.id,
    required this.name,
    required this.handle,
    required this.academy,
    required this.location,
    required this.role,
    required this.level,
    required this.sessions,
    required this.avgSpeed,
    required this.lastActive,
    required this.avatar,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'handle': handle,
        'academy': academy,
        'location': location,
        'role': role,
        'level': level,
        'sessions': sessions,
        'avgSpeed': avgSpeed,
        'lastActive': lastActive,
        'avatar': avatar,
      };
}

class SquadGroupModel {
  final String id;
  final String name;
  final String level;
  final String category;
  final String academy;
  final List<String> athleteIds;
  final String focusDrill;
  final String avgSpeed;
  final Color color;

  SquadGroupModel({
    required this.id,
    required this.name,
    required this.level,
    required this.category,
    required this.academy,
    required this.athleteIds,
    required this.focusDrill,
    required this.avgSpeed,
    this.color = const Color(0xFF0057FF),
  });
}

class DrillModel {
  final String id;
  final String title;
  final String reps;
  final String category;
  final String level;
  final String coach;
  final String? youtubeUrl;
  final String description;
  final List<String> targetGroups;

  DrillModel({
    required this.id,
    required this.title,
    required this.reps,
    required this.category,
    required this.level,
    required this.coach,
    this.youtubeUrl,
    this.description = '',
    this.targetGroups = const [],
  });

  Map<String, String> toMap() => {
        'id': id,
        'title': title,
        'reps': reps,
        'coach': coach,
        'category': category,
        'level': level,
        'youtubeUrl': youtubeUrl ?? '',
        'description': description,
      };
}

class PlayerReviewRequest {
  final String id;
  final String athleteId;
  final String athleteName;
  final String academy;
  final String location;
  final String sessionTitle;
  final String ballTitle;
  final String speed;
  final String line;
  final String length;
  final String swing;
  final String lane;
  final String time;
  final String avatar;
  final String aiAlert;
  final List<String> aiSuggestions;
  String status; // 'PENDING REVIEW' or 'REVIEWED'

  PlayerReviewRequest({
    required this.id,
    required this.athleteId,
    required this.athleteName,
    required this.academy,
    required this.location,
    required this.sessionTitle,
    required this.ballTitle,
    required this.speed,
    required this.line,
    required this.length,
    required this.swing,
    required this.lane,
    required this.time,
    required this.avatar,
    required this.aiAlert,
    required this.aiSuggestions,
    this.status = 'PENDING REVIEW',
  });
}

class DemoState extends ChangeNotifier {
  static final DemoState _instance = DemoState._internal();
  factory DemoState() => _instance;
  DemoState._internal();

  String playerName = 'Arjun Kumar';
  String coachId = 'madhu';
  String activeCoachName = 'Coach Madhu';
  String activeCoachHandle = '@coach.madhu';

  int allowance = 3;
  ReviewStatus status = ReviewStatus.published;

  Map<String, String>? draft;
  Map<String, String>? published = {
    'strength': 'High elbow alignment on front foot drive with stable body posture.',
    'focus': 'Maintain brace leg firmness on release to avoid falling over to off-side.',
    'note': '• Focus on elbow extension: Keep leading elbow pointed high towards mid-off.\n• Head position: Ensure head stays over the line of the ball upon impact.',
    'drill': '6 Slow Shadow Drives with High Elbow Focus',
  };

  void publishFeedback({
    required String strength,
    required String focus,
    required String note,
    required String drill,
  }) {
    published = {
      'strength': strength,
      'focus': focus,
      'note': note,
      'drill': drill,
    };
    status = ReviewStatus.published;
    notifyListeners();
  }

  // ── Academies and Athletes Roster ──────────────────────────────────────────
  final List<AthleteModel> athletes = [
    AthleteModel(
      id: 'HX-9821',
      name: 'Arjun Kumar',
      handle: '@arjun.crick',
      academy: 'HexGen Cricket Academy',
      location: 'Chennai, Tamil Nadu',
      role: 'Top-Order Batsman',
      level: 'Master Athlete',
      sessions: '22 Sessions',
      avgSpeed: '132 km/h',
      lastActive: 'Today • 06:00 PM',
      avatar: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=120&auto=format&fit=crop&q=80',
    ),
    AthleteModel(
      id: 'HX-4011',
      name: 'Rohan V.',
      handle: '@rohan.strike',
      academy: 'HexGen Cricket Academy',
      location: 'Chennai, Tamil Nadu',
      role: 'Aggressive Finisher & Bat',
      level: 'Master Athlete',
      sessions: '31 Sessions',
      avgSpeed: '138 km/h',
      lastActive: 'Today • 04:30 PM',
      avatar: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=120&auto=format&fit=crop&q=80',
    ),
    AthleteModel(
      id: 'HX-5512',
      name: 'Rahul Kumar',
      handle: '@rahul.k',
      academy: 'St. Bede\'s Sports Academy',
      location: 'Chennai - Santhome',
      role: 'Middle-Order Batsman',
      level: 'Pro Athlete',
      sessions: '14 Sessions',
      avgSpeed: '124 km/h',
      lastActive: 'Yesterday',
      avatar: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120&auto=format&fit=crop&q=80',
    ),
    AthleteModel(
      id: 'HX-7729',
      name: 'Dev Patel',
      handle: '@dev.pace',
      academy: 'St. Bede\'s Sports Academy',
      location: 'Chennai - Mylapore',
      role: 'Right-Arm Fast Seamer',
      level: 'Pro Athlete',
      sessions: '9 Sessions',
      avgSpeed: '121 km/h',
      lastActive: '2 days ago',
      avatar: 'https://images.unsplash.com/photo-1522075469751-3a6694fb2f61?w=120&auto=format&fit=crop&q=80',
    ),
    AthleteModel(
      id: 'HX-1940',
      name: 'Vihaan Sharma',
      handle: '@vihaan.crick',
      academy: 'Karnataka State Cricket Hub',
      location: 'Bangalore - Shanthinagar',
      role: 'Wicket-Keeper Batsman',
      level: 'Emerging Athlete',
      sessions: '11 Sessions',
      avgSpeed: '118 km/h',
      lastActive: '3 days ago',
      avatar: 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=120&auto=format&fit=crop&q=80',
    ),
  ];

  List<String> get academies {
    final list = athletes.map((a) => a.academy).toSet().toList();
    list.sort();
    return list;
  }

  void addAthlete({
    required String name,
    required String id,
    required String academy,
    required String location,
    required String role,
    required String level,
    String? handle,
  }) {
    final cleanHandle = handle != null && handle.isNotEmpty
        ? handle
        : '@${name.toLowerCase().replaceAll(' ', '.')}';
    final newAthlete = AthleteModel(
      id: id.toUpperCase(),
      name: name,
      handle: cleanHandle,
      academy: academy,
      location: location,
      role: role,
      level: level,
      sessions: '0 Sessions',
      avgSpeed: '110 km/h',
      lastActive: 'Just Enrolled',
      avatar: 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=120&auto=format&fit=crop&q=80',
    );
    athletes.insert(0, newAthlete);
    notifyListeners();
  }

  // ── Incoming Player Review Requests ────────────────────────────────────────
  final List<PlayerReviewRequest> playerRequests = [
    PlayerReviewRequest(
      id: 'REQ-101',
      athleteId: 'HX-9821',
      athleteName: 'Arjun Kumar',
      academy: 'HexGen Cricket Academy',
      location: 'Chennai, Tamil Nadu',
      sessionTitle: 'High Elbow Front Foot Drive Analysis',
      ballTitle: 'Over 1 - Ball 3 (Cover Drive)',
      speed: '112 km/h',
      line: 'Outside off stump',
      length: 'Full pitched',
      swing: '2.4° away shape',
      lane: 'Right-Hand Lane 3 (Hexgen Turf Arena)',
      time: 'Today • 06:00 PM',
      avatar: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=120&auto=format&fit=crop&q=80',
      aiAlert: 'Elbow angle at impact: 138° (Ideal: 165°-175°). Leading arm dropped early.',
      aiSuggestions: [
        'AI Biomechanics: Leading elbow dropped to 138° at impact. Elevate elbow pointing towards mid-off.',
        'AI Posture: Head shifted 10cm to off-side outside the line of ball.',
        'AI Footwork: Front foot heel landed slightly across, restricting follow-through arc.',
      ],
      status: 'PENDING REVIEW',
    ),
    PlayerReviewRequest(
      id: 'REQ-102',
      athleteId: 'HX-5512',
      athleteName: 'Rahul Kumar',
      academy: 'St. Bede\'s Sports Academy',
      location: 'Chennai - Santhome',
      sessionTitle: 'Pace Defense & Stance Stability Hold',
      ballTitle: 'Over 2 - Ball 1 (In-Swinger)',
      speed: '124 km/h',
      line: 'Middle & leg stump',
      length: 'Good length',
      swing: '1.8° in-swinger',
      lane: 'Lane 1 • Hybrid Synthetic Track',
      time: 'Yesterday • 07:30 PM',
      avatar: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120&auto=format&fit=crop&q=80',
      aiAlert: 'Brace knee collapsed 14° on front foot entry. Weight shifted back prematurely.',
      aiSuggestions: [
        'AI Biomechanics: Front knee collapsed under impact, reducing stroke stability.',
        'AI Grip Telemetry: Bottom hand grip too tight, causing closed bat face.',
      ],
      status: 'PENDING REVIEW',
    ),
    PlayerReviewRequest(
      id: 'REQ-103',
      athleteId: 'HX-1940',
      athleteName: 'Vihaan Sharma',
      academy: 'Karnataka State Cricket Hub',
      location: 'Bangalore - Shanthinagar',
      sessionTitle: 'Flight & Turning Ball Execution',
      ballTitle: 'Over 1 - Ball 5 (Flighted Turn)',
      speed: '78 km/h',
      line: 'Outside off stump',
      length: 'Flighted full',
      swing: '5.2° off-break turn',
      lane: 'Spin Pitch 2 • Hexgen Turf Arena',
      time: '2 days ago',
      avatar: 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=120&auto=format&fit=crop&q=80',
      aiAlert: 'Lunged with hands ahead of front pad. Bat-pad gap of 8.5cm detected.',
      aiSuggestions: [
        'AI Biomechanics: Bat-pad gap measured 8.5cm; bring hands closer to front knee.',
        'AI Contact Point: Contact occurred too far ahead of eyes.',
      ],
      status: 'PENDING REVIEW',
    ),
  ];

  // ── Published Coach Reviews & Reports ──────────────────────────────────────
  final List<Map<String, dynamic>> allReviews = [
    {
      'coachName': 'Coach Madhu',
      'coachHandle': '@coach.madhu',
      'athleteId': 'HX-9821',
      'athleteName': 'Arjun Kumar',
      'date': 'TODAY • 15 SEP 2023',
      'session': 'SESSION U15S125',
      'status': 'PUBLISHED',
      'rating': '4.9',
      'focus': 'Maintain leading elbow elevation towards mid-off during drive completion.',
      'drill': '6 Slow Shadow Drives with High Elbow Focus',
      'suggestedShots': ['Cover Drive', 'Straight Drive'],
    },
    {
      'coachName': 'Coach Rahul Menon',
      'coachHandle': '@coach.rahul',
      'athleteId': 'HX-5512',
      'athleteName': 'Rahul Kumar',
      'date': '12 SEP 2023',
      'session': 'SESSION U15S121',
      'status': 'PUBLISHED',
      'rating': '4.8',
      'focus': 'Keep front wrist firm on impact to control swing direction.',
      'drill': 'Cone Target In-Swing Drives',
      'suggestedShots': ['Forward Defense'],
    },
  ];

  void submitCoachReport({
    required String requestId,
    required String athleteId,
    required String athleteName,
    required String sessionTitle,
    required String ballTitle,
    required double rating,
    required String strength,
    required String focus,
    required String note,
    required Map<String, String> checklist,
    required List<String> suggestedShots,
    required String? referenceImage,
    required String? voiceNoteDuration,
    String? voiceNotePath,
    required String drill,
    Uint8List? snappedBytes,
    Uint8List? referenceBytes,
  }) {
    // 1. Mark request as reviewed or remove from pending
    playerRequests.removeWhere((r) => r.id == requestId || (r.athleteId == athleteId && r.ballTitle == ballTitle));

    // 2. Add to allReviews
    allReviews.insert(0, {
      'coachName': activeCoachName,
      'coachHandle': activeCoachHandle,
      'athleteId': athleteId,
      'athleteName': athleteName,
      'date': 'TODAY • JUST NOW',
      'session': sessionTitle,
      'ball': ballTitle,
      'status': 'PUBLISHED',
      'rating': rating.toStringAsFixed(1),
      'strength': strength,
      'focus': focus,
      'note': note,
      'checklist': checklist,
      'suggestedShots': suggestedShots,
      'referenceImage': referenceImage,
      'voiceNote': voiceNoteDuration,
      'voiceNotePath': voiceNotePath,
      'drill': drill,
      'snappedBytes': snappedBytes,
      'referenceBytes': referenceBytes,
    });

    // 3. Update global published state for player view
    published = {
      'strength': strength,
      'focus': focus,
      'note': note,
      'drill': drill,
    };
    status = ReviewStatus.published;

    notifyListeners();
  }

  final List<Map<String, dynamic>> verifiedCoaches = [
    {
      'id': 'madhu',
      'name': 'Coach Madhu',
      'handle': '@coach.madhu',
      'role': 'Batting Biomechanics Expert',
      'rating': '★ 4.9 (184)',
      'status': 'ONLINE NOW',
      'statusColor': const Color(0xFF00E676),
      'experience': '12+ Yrs Coaching',
      'image': 'assets/coach.png',
      'spec': 'Batting & Power Hitting',
    },
    {
      'id': 'rahul',
      'name': 'Coach Rahul Menon',
      'handle': '@coach.rahul',
      'role': 'Pace Bowling Specialist',
      'rating': '★ 4.8 (142)',
      'status': 'AVAILABLE',
      'statusColor': const Color(0xFF3B82F6),
      'experience': '10+ Yrs Coaching',
      'image': 'assets/coach.png',
      'spec': 'Pace Bowling & Seam',
    },
    {
      'id': 'priya',
      'name': 'Coach Priya Sharma',
      'handle': '@coach.priya',
      'role': 'Spin & Technical Analyst',
      'rating': '★ 4.9 (96)',
      'status': 'AVAILABLE',
      'statusColor': const Color(0xFF3B82F6),
      'experience': '8+ Yrs Coaching',
      'image': 'assets/coach.png',
      'spec': 'Spin Bowling & Flight',
    },
  ];

  final List<Map<String, String>> assignedCustomDrills = [
    {
      'title': '6 Slow Shadow Drives with High Elbow Focus',
      'reps': '3 Sets • 12 Reps',
      'coach': 'Coach Madhu',
    },
    {
      'title': 'Brace Leg Stability Hold at Impact',
      'reps': '4 Sets • 10 Reps',
      'coach': 'Coach Madhu',
    },
    {
      'title': 'Cone Target In-Swing Defense',
      'reps': '3 Sets • 15 Reps',
      'coach': 'Coach Rahul Menon',
    },
  ];

  // ── Training Squad Groups (Level-Wise Cohorts) ────────────────────────────
  final List<SquadGroupModel> squadGroups = [
    SquadGroupModel(
      id: 'SQ-101',
      name: 'U-19 Elite Stroke Makers',
      level: 'Master Athlete',
      category: 'Batting Biomechanics & Power Arc',
      academy: 'HexGen Cricket Academy',
      athleteIds: ['HX-9821', 'HX-4011'],
      focusDrill: '6 Slow Shadow Drives with High Elbow Focus',
      avgSpeed: '135 km/h',
      color: const Color(0xFF0057FF),
    ),
    SquadGroupModel(
      id: 'SQ-102',
      name: 'Pace Seam & In-Swing Battery',
      level: 'Pro Athlete',
      category: 'Pace Bowling & Seam Control',
      academy: 'St. Bede\'s Sports Academy',
      athleteIds: ['HX-5512', 'HX-7729'],
      focusDrill: 'Brace Leg Stability Hold at Impact',
      avgSpeed: '123 km/h',
      color: const Color(0xFF10B981),
    ),
    SquadGroupModel(
      id: 'SQ-103',
      name: 'Junior Spin & Wrist Control Cohort',
      level: 'Emerging Athlete',
      category: 'Spin Bowling & Flight',
      academy: 'Karnataka State Cricket Hub',
      athleteIds: ['HX-1940'],
      focusDrill: 'Cone Target In-Swing Defense',
      avgSpeed: '118 km/h',
      color: const Color(0xFFF59E0B),
    ),
  ];

  // ── Rich Curated Drills Library ───────────────────────────────────────────
  final List<DrillModel> drillsLibrary = [
    DrillModel(
      id: 'DR-101',
      title: '6 Slow Shadow Drives with High Elbow Focus',
      reps: '3 Sets • 12 Reps',
      category: 'Batting Biomechanics',
      level: 'Master Athlete',
      coach: 'Coach Madhu',
      youtubeUrl: 'https://youtu.be/cricket_high_elbow_drive_drill',
      description: 'Isolate leading arm elevation at 165° through impact arc. Complete in front of mirror.',
      targetGroups: ['U-19 Elite Stroke Makers'],
    ),
    DrillModel(
      id: 'DR-102',
      title: 'Brace Leg Stability Hold at Impact',
      reps: '4 Sets • 10 Reps',
      category: 'Pace Bowling',
      level: 'Pro Athlete',
      coach: 'Coach Madhu',
      youtubeUrl: 'https://youtu.be/front_knee_brace_cricket',
      description: 'Hold front-knee locked at 165°+ on landing to transfer ground reaction force.',
      targetGroups: ['Pace Seam & In-Swing Battery'],
    ),
    DrillModel(
      id: 'DR-103',
      title: 'Cone Target In-Swing Defense & Soft Hands',
      reps: '3 Sets • 15 Reps',
      category: 'Batting Biomechanics',
      level: 'All Levels',
      coach: 'Coach Rahul Menon',
      youtubeUrl: 'https://youtu.be/soft_hands_defense_drill',
      description: 'Place 3 cones on off-stump channel. Defend with bottom hand finger-tip grip.',
      targetGroups: ['U-19 Elite Stroke Makers', 'Junior Spin & Wrist Control Cohort'],
    ),
    DrillModel(
      id: 'DR-104',
      title: 'Kinetic Chain Hip-Shoulder Separation Snaps',
      reps: '4 Sets • 8 Reps',
      category: 'Kinetic Chain',
      level: 'Master Athlete',
      coach: 'Coach Madhu',
      youtubeUrl: 'https://youtu.be/kinetic_chain_power_hitting',
      description: 'Medicine ball rotational release holding back-foot anchor till 0.15s after release.',
      targetGroups: ['U-19 Elite Stroke Makers'],
    ),
  ];

  void createSquadGroup({
    required String name,
    required String level,
    required String category,
    required String academy,
    required List<String> athleteIds,
    required String focusDrill,
  }) {
    final newGroup = SquadGroupModel(
      id: 'SQ-${DateTime.now().millisecondsSinceEpoch % 10000}',
      name: name,
      level: level,
      category: category,
      academy: academy,
      athleteIds: athleteIds,
      focusDrill: focusDrill,
      avgSpeed: '125 km/h',
    );
    squadGroups.insert(0, newGroup);
    notifyListeners();
  }

  void updateSquadGroup({
    required String squadId,
    required String name,
    required String level,
    required String category,
    required String academy,
    required List<String> athleteIds,
  }) {
    final idx = squadGroups.indexWhere((g) => g.id == squadId);
    if (idx != -1) {
      final old = squadGroups[idx];
      squadGroups[idx] = SquadGroupModel(
        id: old.id,
        name: name,
        level: level,
        category: category,
        academy: academy,
        athleteIds: athleteIds,
        focusDrill: old.focusDrill,
        avgSpeed: old.avgSpeed,
        color: old.color,
      );
      notifyListeners();
    }
  }

  void deleteSquadGroup(String squadId) {
    squadGroups.removeWhere((g) => g.id == squadId);
    notifyListeners();
  }

  void dispatchDrillToSquad({
    required String squadId,
    required String drillTitle,
    required String reps,
  }) {
    final idx = squadGroups.indexWhere((g) => g.id == squadId);
    if (idx != -1) {
      final old = squadGroups[idx];
      squadGroups[idx] = SquadGroupModel(
        id: old.id,
        name: old.name,
        level: old.level,
        category: old.category,
        academy: old.academy,
        athleteIds: old.athleteIds,
        focusDrill: drillTitle,
        avgSpeed: old.avgSpeed,
        color: old.color,
      );
      assignedCustomDrills.insert(0, {
        'title': drillTitle,
        'reps': reps,
        'coach': activeCoachName,
        'target': old.name,
      });
      notifyListeners();
    }
  }

  void addDrillToLibrary({
    required String title,
    required String reps,
    required String category,
    required String level,
    String? youtubeUrl,
    String description = '',
  }) {
    final newDrill = DrillModel(
      id: 'DR-${DateTime.now().millisecondsSinceEpoch % 10000}',
      title: title,
      reps: reps,
      category: category,
      level: level,
      coach: activeCoachName,
      youtubeUrl: youtubeUrl,
      description: description,
    );
    drillsLibrary.insert(0, newDrill);
    assignedCustomDrills.insert(0, {
      'title': title,
      'reps': reps,
      'coach': activeCoachName,
    });
    notifyListeners();
  }

  void assignDrillToAthlete({
    required String title,
    required String reps,
    required String coach,
    required String athleteName,
    String? youtubeUrl,
  }) {
    assignedCustomDrills.insert(0, {
      'title': title,
      'reps': reps,
      'coach': coach,
      'target': athleteName,
      'youtubeUrl': youtubeUrl ?? '',
    });
    notifyListeners();
  }

  Future<void> load() async {
    notifyListeners();
  }

  Future<void> save() async {
    notifyListeners();
  }

  void submitReview(String notes, {required String targetCoach, required String targetCoachHandle}) {
    status = ReviewStatus.pending;
    activeCoachName = targetCoach;
    activeCoachHandle = targetCoachHandle;
    draft = {
      'strength': 'Session clip submitted to $targetCoach. Awaiting biomechanical analysis.',
      'focus': 'Pose telemetry data uploaded successfully. Awaiting coach notes.',
      'note': '• Session Video: Uploaded (HD Pose Stream)\n• Status: In queue with $targetCoach',
      'drill': 'Shadow Practice & Stance Hold',
    };
    notifyListeners();
  }

  void reset() {
    status = ReviewStatus.published;
    draft = null;
    notifyListeners();
  }
}
