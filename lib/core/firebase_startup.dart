import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

bool get supportsNativeFirebase =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// 첫 접근 때만 초기화합니다. 인증과 오류 보고가 같은 결과를 기다리고,
/// 설정이 없을 때의 처리는 각 기능이 맡습니다.
final Future<FirebaseApp> firebaseApp = Firebase.initializeApp();
