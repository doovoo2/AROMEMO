import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'avatar_check/avatar_checks.dart';
import 'avatar_check/mannequin_spec.dart';

/// 아바타 에셋 검사.
///
/// - 검사 함수 자체가 맞게 재는지는 늘 확인합니다(가짜 그림으로).
/// - 실제 에셋 전체 검사는 결과 폴더를 줄 때만 돌립니다(아직 대부분 탈락이라 기본 테스트를 막지 않게):
///   `AVATAR_CHECK_DIR=build/avatar_check flutter test test/avatar_asset_check_test.dart`
///   → `report.md`(합격·탈락 목록)와 `overlays/`(문제 위치를 빨갛게 표시한 그림).
final _outDir = Platform.environment['AVATAR_CHECK_DIR'];

Rgba _blank() => Rgba(512, 1024, Uint8List(512 * 1024 * 4));

void _paint(Rgba img, Rect r, Color c) {
  for (var y = r.top.toInt(); y < r.bottom; y++) {
    for (var x = r.left.toInt(); x < r.right; x++) {
      final i = (y * 512 + x) * 4;
      img.bytes
        ..[i] = (c.r * 255).round()
        ..[i + 1] = (c.g * 255).round()
        ..[i + 2] = (c.b * 255).round()
        ..[i + 3] = (c.a * 255).round();
    }
  }
}

Future<Rgba> _read(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  return Rgba(image.width, image.height, data!.buffer.asUint8List());
}

void main() {
  group('검사 함수', () {
    const skin = Color(0xFFE8B89A);
    const cloth = Color(0xFF8A9BC8);

    test('옷 옆으로 비친 얇은 맨살은 잡고, 원래 드러난 넓은 팔은 잡지 않는다', () {
      final base = _blank();
      final garment = _blank();
      _paint(base, const Rect.fromLTWH(100, 300, 40, 200), skin); // 팔
      _paint(garment, const Rect.fromLTWH(108, 300, 60, 100), cloth); // 소매가 8px 안쪽으로 밀림
      final hits = <(int, int)>[];
      // 소매 끝 3줄은 바로 아래가 맨팔이라 감싼 자리로 보지 않습니다.
      expect(slivers(base, garment, hits: hits), 8 * 97);
      expect(hits.every((p) => p.$1 >= 100 && p.$1 < 108), isTrue);

      // 민소매: 팔 전체(폭 40)가 드러나도 삐져나옴이 아니다.
      final sleeveless = _blank();
      _paint(sleeveless, const Rect.fromLTWH(140, 300, 60, 100), cloth);
      expect(slivers(base, sleeveless), 0);
    });

    test('구두 입구처럼 다리 일부만 덮는 옷 옆의 맨살은 세지 않는다', () {
      final base = _blank();
      final garment = _blank();
      _paint(base, const Rect.fromLTWH(200, 800, 30, 40), skin); // 발목
      _paint(garment, const Rect.fromLTWH(210, 800, 10, 40), cloth); // 뒷굽 위 좁은 부분
      expect(slivers(base, garment), 0);
      // 양말처럼 대부분 덮는데 옆에 맨살 띠가 남으면 잡는다.
      final sock = _blank();
      _paint(sock, const Rect.fromLTWH(204, 800, 26, 40), cloth);
      expect(slivers(base, sock), 4 * 40);
    });

    test('구두 앞코 아래로 나온 발가락을 잡는다', () {
      final base = _blank();
      final garment = _blank();
      _paint(base, const Rect.fromLTWH(200, 900, 30, 50), skin); // 발
      _paint(garment, const Rect.fromLTWH(196, 900, 38, 44), cloth); // 구두가 6px 짧음
      expect(slivers(base, garment), 30 * 6);
    });

    test('크로마키 잔여, 초록 번짐, 평평한 흰 덩어리, 흰 테두리를 잰다', () {
      final img = _blank();
      _paint(img, const Rect.fromLTWH(10, 10, 5, 5), const Color(0xFF00FF00));
      _paint(img, const Rect.fromLTWH(30, 10, 4, 4), const Color(0xFFFF00FF));
      expect(chromaPixels(img), 25 + 16);

      final hair = _blank();
      _paint(hair, const Rect.fromLTWH(100, 100, 10, 10), const Color(0xFF8A5A3C)); // 갈색
      _paint(
        hair,
        const Rect.fromLTWH(120, 100, 3, 3),
        const Color(0xFF82824F),
      ); // 올리브 번짐(실제 앞머리에서 잰 색)
      _paint(hair, const Rect.fromLTWH(140, 100, 3, 3), const Color(0xFFD9B98A)); // 금발은 번짐이 아님
      expect(greenSpill(hair), 9);

      final white = _blank();
      _paint(white, const Rect.fromLTWH(200, 200, 20, 20), const Color(0xFFFFFFFF));
      expect(flatWhite(white), 16 * 16);
      expect(whiteRim(white), 1.0);

      final inked = _blank();
      _paint(inked, const Rect.fromLTWH(200, 200, 20, 20), const Color(0xFF5A4030));
      _paint(inked, const Rect.fromLTWH(201, 201, 18, 18), const Color(0xFFFFFFFF));
      expect(whiteRim(inked), 0);
    });

    test('뒷면은 앞면을 좌우로 뒤집어 윤곽을 비교한다', () {
      final front = _blank();
      final back = _blank();
      _paint(front, const Rect.fromLTWH(100, 100, 50, 300), cloth);
      _paint(back, const Rect.fromLTWH(512 - 150, 100, 50, 300), cloth);
      expect(silhouetteIoU(silhouette(front), silhouette(back, mirror: true)), 1.0);
      final shorter = _blank();
      _paint(shorter, const Rect.fromLTWH(512 - 150, 100, 50, 150), cloth);
      expect(
        silhouetteIoU(silhouette(front), silhouette(shorter, mirror: true)),
        closeTo(0.5, 0.01),
      );
    });

    test('가장자리에 닿아 잘린 그림을 잡는다', () {
      final img = _blank();
      _paint(img, const Rect.fromLTWH(200, 0, 10, 5), cloth);
      expect(edgeTouch(img), 10);
    });
  });

  group('기준 마네킹 구역 지도', () {
    for (final m in Mannequin.all) {
      test('${m.id}: 구역이 모두 있고, 위아래 순서와 좌우 균형이 맞다', () async {
        final body = await _read('tool/avatar/mannequin/source_${m.id}.png');
        final zones = zoneMap(body, m);
        final count = {for (final z in Zone.values) z: 0};
        final sumY = {for (final z in Zone.values) z: 0};
        var left = 0, right = 0;
        for (var i = 0; i < zones.length; i++) {
          final z = Zone.values.where((z) => z.code == zones[i]).firstOrNull;
          if (z == null) continue;
          count[z] = count[z]! + 1;
          sumY[z] = sumY[z]! + i ~/ 512;
          if (z == Zone.forearm || z == Zone.hand) {
            if (i % 512 < 256) {
              left++;
            } else {
              right++;
            }
          }
        }
        for (final z in Zone.values) {
          expect(count[z], greaterThan(300), reason: '${z.name} 구역이 비었음');
        }
        double cy(Zone z) => sumY[z]! / count[z]!;
        expect(cy(Zone.head), lessThan(cy(Zone.neck)));
        expect(cy(Zone.neck), lessThan(cy(Zone.torso)));
        expect(cy(Zone.upperArm), lessThan(cy(Zone.forearm)));
        expect(cy(Zone.forearm), lessThan(cy(Zone.hand)));
        expect(cy(Zone.thigh), lessThan(cy(Zone.shin)));
        expect(cy(Zone.shin), lessThan(cy(Zone.foot)));
        // 왼팔·오른팔 아래쪽(전완+손) 넓이가 비슷해야 팔 추적이 한쪽으로 새지 않은 것입니다.
        expect(left / right, inInclusiveRange(0.8, 1.25));
        // 몸 픽셀은 모두 어떤 구역에 들어갑니다.
        var unlabeled = 0;
        for (var y = 0; y < 1024; y++) {
          for (var x = 0; x < 512; x++) {
            if (body.on(x, y) && zones[y * 512 + x] == 0) unlabeled++;
          }
        }
        expect(unlabeled, 0);
      });
    }
  });

  test(
    '실제 아바타 에셋 전체 검사',
    () async {
      final out = Directory(_outDir!)..createSync(recursive: true);
      final overlays = Directory('${out.path}/overlays')..createSync(recursive: true);
      // 다른 브랜치의 에셋을 검사하려면 AVATAR_ASSET_ROOT로 폴더를 줍니다.
      final root = Platform.environment['AVATAR_ASSET_ROOT'] ?? 'assets/avatars';
      List<File> pngs(String dir) => Directory(dir).existsSync()
          ? [
              for (final f in Directory(dir).listSync().whereType<File>())
                if (f.path.endsWith('.png')) f,
            ]
          : const [];

      // 기준 마네킹 구역 지도(의상 덮임 검사용)와 반드시 가려야 할 자리(예전 속옷 자리).
      final zoneMaps = <String, Uint8List>{};
      final modesty = <String, List<int>>{};
      final hands = <String, Set<int>>{};
      for (final m in Mannequin.all) {
        final src = await _read('tool/avatar/mannequin/source_${m.id}.png');
        zoneMaps[m.id] = zoneMap(src, m);
        modesty[m.id] = modestyPixels(src, m);
        // 손(소매 끝에서 나오는 자리)과 어깨(민소매의 드러난 어깨)는 맨살 띠로 세지 않습니다.
        hands[m.id] = {
          ...handPixels(zoneMaps[m.id]!, src.width),
          ...shoulderCapPixels(zoneMaps[m.id]!, src.width, m),
        };
      }
      // 의상마다 덮어야 하는 구역과 최소 비율.
      // 눈으로 확인해 디자인으로 판정한 항목(흰 양말·샌들 끈 등). 이유와 함께 보고서에 남기고 탈락으로 세지 않습니다.
      final exceptions = File(garmentCheckExceptionsPath).existsSync()
          ? jsonDecode(File(garmentCheckExceptionsPath).readAsStringSync()) as Map<String, dynamic>
          : const <String, dynamic>{};
      final viewExceptions = (exceptions['views'] ?? const {}) as Map<String, dynamic>;
      final pairExceptions = (exceptions['pairs'] ?? const {}) as Map<String, dynamic>;
      (List<String>, List<String>) waive(List<String> issues, Map<String, dynamic>? rules) {
        if (rules == null) return (issues, const []);
        final kept = <String>[], waived = <String>[];
        for (final i in issues) {
          final key = rules.keys.where(i.startsWith).firstOrNull;
          key == null ? kept.add(i) : waived.add('$i → ${rules[key]}');
        }
        return (kept, waived);
      }

      final coversFile = File(garmentCoversPath);
      final garmentCovers = <String, Map<Zone, double>>{
        if (coversFile.existsSync())
          for (final MapEntry(:key, :value)
              in (jsonDecode(coversFile.readAsStringSync()) as Map<String, dynamic>).entries)
            key: {
              for (final MapEntry(key: z, value: min) in (value as Map<String, dynamic>).entries)
                Zone.values.byName(z): (min as num).toDouble(),
            },
      };
      final report = _Report();

      // 같은 그림을 여러 번 읽지 않게 기억해 둡니다.
      final cache = <String, Rgba?>{};
      Future<Rgba?> load(String path) async {
        if (cache.containsKey(path)) return cache[path];
        final f = File(path);
        return cache[path] = f.existsSync() ? await _read(path) : null;
      }

      // ── 1) 베이스 몸(마네킹) ─────────────────────────────────────────
      const ethnicities = ['asian', 'western', 'black'];
      for (final g in ['female', 'male']) {
        for (final v in ['front', 'back']) {
          for (final e in ethnicities) {
            final id = '${g}_${e}_$v';
            final img = await load('$root/bases/$id.png');
            if (img == null) {
              report.add('베이스', id, ['파일 없음']);
              continue;
            }
            report.add('베이스', id, [
              if (!sizeOk(img)) '크기 ${img.width}×${img.height}',
              if (edgeTouch(img) > 0) '가장자리에 닿음(잘림) ${edgeTouch(img)}px',
              if (greenSpill(img) > AvatarCheckLimits.greenSpill) '초록 번짐 ${greenSpill(img)}px',
              if (chromaPixels(img) > AvatarCheckLimits.chroma) '크로마키 잔여 ${chromaPixels(img)}px',
              if (whiteRim(img) > AvatarCheckLimits.whiteRim)
                '흰 테두리 ${(whiteRim(img) * 100).toStringAsFixed(0)}%',
            ]);
          }
          // 같은 성별·방향은 하나의 마네킹이어야 합니다.
          final ref = await load('$root/bases/${g}_asian_$v.png');
          for (final e in ethnicities.skip(1)) {
            final other = await load('$root/bases/${g}_${e}_$v.png');
            if (ref == null || other == null) continue;
            final diff = alphaMismatch(ref, other);
            if (diff > AvatarCheckLimits.baseMismatch) {
              report.add('베이스 일치', '${g}_$v: asian ↔ $e', ['윤곽이 다름 ${diff}px']);
            } else {
              report.add('베이스 일치', '${g}_$v: asian ↔ $e', []);
            }
          }
        }
        // 뒷면 윤곽 = 앞면 좌우 반전
        for (final e in ethnicities) {
          final f = await load('$root/bases/${g}_${e}_front.png');
          final b = await load('$root/bases/${g}_${e}_back.png');
          if (f == null || b == null) continue;
          final iou = silhouetteIoU(silhouette(f), silhouette(b, mirror: true));
          report.add('베이스 앞뒤', '${g}_$e', [
            if (iou < AvatarCheckLimits.mirrorIoU) '앞뒤 윤곽 겹침 ${(iou * 100).toStringAsFixed(1)}%',
          ]);
        }
      }

      // ── 2) 의상 ──────────────────────────────────────────────────────
      final garmentIds = {
        for (final f in pngs('$root/garments'))
          f.uri.pathSegments.last.replaceAll(RegExp(r'_(front|back)\.png$'), ''),
      }.toList()..sort();
      for (final id in garmentIds) {
        final male = id.startsWith('masc_');
        final gender = male ? 'male' : 'female';
        Rgba? front, back;
        for (final v in ['front', 'back']) {
          final img = await load('$root/garments/${id}_$v.png');
          if (v == 'front') {
            front = img;
          } else {
            back = img;
          }
          if (img == null) {
            report.add('의상', '$id ($v)', ['파일 없음']);
            continue;
          }
          final issues = <String>[];
          if (!sizeOk(img)) issues.add('크기 ${img.width}×${img.height}');
          final chroma = chromaPixels(img);
          if (chroma > AvatarCheckLimits.chroma) issues.add('크로마키 잔여 ${chroma}px');
          final whiteHits = <(int, int)>[];
          final flat = flatWhite(img, hits: whiteHits);
          if (flat > AvatarCheckLimits.flatWhite) issues.add('평평한 흰 덩어리 ${flat}px');
          final rimHits = <(int, int)>[];
          final rim = whiteRim(img, hits: rimHits);
          if (rim > AvatarCheckLimits.whiteRim) {
            issues.add('흰 테두리 ${(rim * 100).toStringAsFixed(0)}%');
          }
          if (edgeTouch(img) > 0) issues.add('가장자리에 닿음 ${edgeTouch(img)}px');

          // 세 피부톤 베이스 모두에 입혀 봅니다.
          // 가림 마스크(신발 옆으로 나온 발을 앱이 가리는 자리)가 있으면 베이스에 적용해서 잽니다.
          final hide = await load('$root/hide/${id}_$v.png');
          final sliverHits = <(int, int)>[];
          final perBase = <String>[];
          for (final e in ethnicities) {
            final raw = await load('$root/bases/${gender}_${e}_$v.png');
            if (raw == null) continue;
            final base = hide == null ? raw : withHidden(raw, hide);
            final hits = e == 'asian' ? sliverHits : null;
            final n = slivers(base, img, hits: hits, ignore: hands['${gender}_$v']);
            if (n > AvatarCheckLimits.sliver) perBase.add('$e ${n}px');
          }
          if (perBase.isNotEmpty) issues.add('맨살 삐져나옴 ${perBase.join(', ')}');
          // 베이스에는 속옷이 없으므로, 예전 속옷 자리는 옷이 빈틈없이 덮어야 합니다.
          final exposedHits = <(int, int)>[];
          for (final i in modesty['${gender}_$v']!) {
            if (img.bytes[i * 4 + 3] <= 128) exposedHits.add((i % img.width, i ~/ img.width));
          }
          if (exposedHits.length > modestyExposedMax) {
            issues.add('가려야 할 자리 드러남 ${exposedHits.length}px');
            sliverHits.addAll(exposedHits);
          }

          // 색 바꾸기 레이어
          for (final part in ['top', 'bottom']) {
            final tint = await load('$root/wc/${id}_${v}_$part.png');
            if (tint == null) {
              issues.add('색 바꾸기 레이어 없음($part)');
              continue;
            }
            final out = tintOutside(tint, img);
            if (out > AvatarCheckLimits.tintOutside) {
              issues.add('색 바꾸기 레이어가 옷과 안 맞음($part ${(out * 100).toStringAsFixed(0)}% 밖)');
            }
          }
          // 선언한 구역을 빈틈없이 덮는지(규칙이 있는 의상만)
          final rule = garmentCovers[id];
          final missHits = <(int, int)>[];
          if (rule == null) {
            issues.add('덮는 구역 규칙 없음');
          } else {
            final zones = zoneMaps['${gender}_$v']!;
            for (final MapEntry(key: zone, value: min) in rule.entries) {
              final cov = zoneCoverage(zones, img, zone, misses: missHits);
              if (cov < min) {
                issues.add('${zone.name} 덜 덮음 ${(cov * 100).toStringAsFixed(1)}%');
              }
            }
          }
          final (kept, waived) = waive(issues, viewExceptions['${id}_$v'] as Map<String, dynamic>?);
          report.add('의상', '$id ($v)', kept, waived);

          if (issues.isNotEmpty) {
            final base = await load('$root/bases/${gender}_asian_$v.png');
            await _overlay(
              '${overlays.path}/garment_${id}_$v.png',
              [?base, img],
              red: [...sliverHits, ...missHits],
              blue: [...whiteHits, ...rimHits],
            );
          }
        }
        if (front != null && back != null) {
          final iou = silhouetteIoU(silhouette(front), silhouette(back, mirror: true));
          final pairIssues = [
            if (iou < AvatarCheckLimits.mirrorIoU)
              '앞뒤 윤곽 겹침 ${(iou * 100).toStringAsFixed(1)}% (앞뒤 디자인이 다를 가능성)',
          ];
          final reason = pairExceptions[id] as String?;
          final (kept, waived) = waive(pairIssues, reason == null ? null : {'앞뒤 윤곽': reason});
          report.add('의상 앞뒤', id, kept, waived);
        }
      }

      // ── 3) 헤어 ──────────────────────────────────────────────────────
      // 남녀 폴더(hairs/female, hairs/male)가 있으면 각자 자기 마네킹 두피로 잽니다(앱은 성별마다 따로 맞춘 헤어를 씀).
      // 없으면 예전처럼 hairs/ 하나를 남녀 공용으로 보고 두 두피 모두 잽니다.
      final split = Directory('$root/hairs/female').existsSync();
      final hairIds = <String>[
        for (final dir in split ? ['female/', 'male/'] : [''])
          ...({
            for (final f in pngs('$root/hairs/$dir'))
              if (f.path.endsWith('_front_over.png'))
                '$dir${f.uri.pathSegments.last.replaceAll('_front_over.png', '')}',
          }.toList()..sort()),
      ];
      // 두피: 민머리 기준 마네킹의 이마선(뒷모습은 귀 높이) 위 머리 픽셀.
      final bald = {
        for (final m in Mannequin.all) m.id: await _read('tool/avatar/mannequin/bald_${m.id}.png'),
      };
      final scalps = {for (final m in Mannequin.all) m.id: scalpPixels(bald[m.id]!, m)};
      for (final id in hairIds) {
        for (final layer in ['front_behind', 'front_over', 'back']) {
          final img = await load('$root/hairs/${id}_$layer.png');
          if (img == null) {
            // 몸 뒤로 흐르는 머리(front_behind)는 짧은 머리에는 없어도 됩니다(앱도 없으면 건너뜀).
            if (layer != 'front_behind') report.add('헤어', '$id ($layer)', ['파일 없음']);
            continue;
          }
          final issues = <String>[];
          if (!sizeOk(img)) issues.add('크기 ${img.width}×${img.height}');
          final spillHits = <(int, int)>[];
          final spill = greenSpill(img, hits: spillHits);
          if (spill > AvatarCheckLimits.greenSpill) issues.add('초록 번짐 ${spill}px');
          final chroma = chromaPixels(img);
          if (chroma > AvatarCheckLimits.chroma) issues.add('크로마키 잔여 ${chroma}px');
          final rimHits = <(int, int)>[];
          final rim = whiteRim(img, hits: rimHits);
          if (rim > AvatarCheckLimits.whiteRim) {
            issues.add('흰 테두리 ${(rim * 100).toStringAsFixed(0)}%');
          }
          final edge = edgeTouch(img);
          if (edge > 0) issues.add('가장자리에 닿음(잘림) ${edge}px');
          final whiteHits = <(int, int)>[];
          final flat = flatWhite(img, hits: whiteHits);
          if (flat > AvatarCheckLimits.flatWhite) {
            issues.add('헤어 파일에 흰 덩어리(머리가 아닌 조각) ${flat}px');
          }
          rimHits.addAll(whiteHits);
          final below = opaqueBelow(img, AvatarCheckLimits.hairMaxY);
          if (below > AvatarCheckLimits.hairBelowWaist) {
            issues.add('헤어 파일에 몸이 들어 있음(허리 아래 ${below}px)');
          }
          final mask = await load('$root/hairs/${id}_${layer}_mask.png');
          if (mask == null) {
            issues.add('색 바꾸기 마스크 없음');
          } else {
            final iou = alphaIoU(img, mask);
            if (iou < AvatarCheckLimits.hairMaskIoU) {
              issues.add('색 바꾸기 마스크가 헤어와 다름(겹침 ${(iou * 100).toStringAsFixed(0)}%)');
            }
          }
          // 두피 덮임: 앞모습은 머리 위에 그려지는 front_over만, 뒷모습은 back. 헤어는 남녀 공용이라 둘 다 잽니다.
          final scalpHits = <(int, int)>[];
          if (layer != 'front_behind') {
            final view = layer == 'back' ? 'back' : 'front';
            final parts = <String>[];
            final genders = !split
                ? ['female', 'male']
                : [id.startsWith('male/') ? 'male' : 'female'];
            for (final gender in genders) {
              final px = scalps['${gender}_$view']!;
              var covered = 0;
              for (final i in px) {
                final x = i % img.width, y = i ~/ img.width;
                if (img.on(x, y)) {
                  covered++;
                } else if (gender == genders.first) {
                  scalpHits.add((x, y));
                }
              }
              final ratio = covered / px.length;
              if (ratio < scalpCoverageMin) {
                parts.add('${gender == 'female' ? '여' : '남'} ${(ratio * 100).toStringAsFixed(0)}%');
              }
            }
            if (parts.isNotEmpty) issues.add('두피 덜 덮음 ${parts.join(' · ')}');
          }
          report.add('헤어', '$id ($layer)', issues);
          if (issues.isNotEmpty) {
            final base = bald['female_${layer == 'back' ? 'back' : 'front'}'];
            await _overlay(
              '${overlays.path}/hair_${id.replaceAll('/', '_')}_$layer.png',
              [?base, img],
              red: [...spillHits, ...scalpHits],
              blue: rimHits,
            );
          }
        }
      }

      // 구역 지도: 미리보기(결과 폴더)와 생성 마스크용 번호 지도(tool/avatar/mannequin/zones_*.png).
      for (final m in Mannequin.all) {
        final zones = zoneMaps[m.id]!;
        await _writeZones('${out.path}/zones_preview_${m.id}.png', zones, preview: true);
        await _writeZones('tool/avatar/mannequin/zones_${m.id}.png', zones, preview: false);
      }
      File('${out.path}/report.md').writeAsStringSync(report.markdown());
      // ignore: avoid_print
      print(report.summary());
    },
    skip: _outDir == null,
    timeout: const Timeout(Duration(minutes: 10)),
  );
}

/// 구역 지도를 PNG로 씁니다. 미리보기는 구역마다 색을, 번호 지도는 빨강 채널에 구역 번호를 넣습니다.
Future<void> _writeZones(String path, Uint8List zones, {required bool preview}) async {
  final bytes = Uint8List(zones.length * 4);
  final byCode = {for (final z in Zone.values) z.code: z};
  for (var i = 0; i < zones.length; i++) {
    final z = byCode[zones[i]];
    if (z == null) continue;
    if (preview) {
      bytes[i * 4] = (z.color >> 16) & 0xFF;
      bytes[i * 4 + 1] = (z.color >> 8) & 0xFF;
      bytes[i * 4 + 2] = z.color & 0xFF;
    } else {
      bytes[i * 4] = z.code;
    }
    bytes[i * 4 + 3] = 255;
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final desc = ui.ImageDescriptor.raw(
    buffer,
    width: 512,
    height: zones.length ~/ 512,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final frame = await (await desc.instantiateCodec()).getNextFrame();
  final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

/// 겹친 그림 위에 문제 위치를 표시합니다(빨강: 맨살 삐져나옴·초록 번짐, 파랑: 흰 테두리·흰 덩어리).
Future<void> _overlay(
  String path,
  List<Rgba> layers, {
  List<(int, int)> red = const [],
  List<(int, int)> blue = const [],
}) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(const Rect.fromLTWH(0, 0, 512, 1024), Paint()..color = const Color(0xFFFFFFFF));
  for (final l in layers) {
    final buffer = await ui.ImmutableBuffer.fromUint8List(premultiplied(l.bytes));
    final desc = ui.ImageDescriptor.raw(
      buffer,
      width: l.width,
      height: l.height,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    final frame = await (await desc.instantiateCodec()).getNextFrame();
    c.drawImage(frame.image, Offset.zero, Paint());
  }
  final r = Paint()..color = const Color(0xDDFF0000);
  final b = Paint()..color = const Color(0xDD0066FF);
  for (final (x, y) in red) {
    c.drawRect(Rect.fromLTWH(x - 1.0, y - 1.0, 3, 3), r);
  }
  for (final (x, y) in blue) {
    c.drawRect(Rect.fromLTWH(x - 1.0, y - 1.0, 3, 3), b);
  }
  final img = await rec.endRecording().toImage(512, 1024);
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

class _Report {
  final _rows = <(String, String, List<String>, List<String>)>[];

  /// [waived]: 디자인으로 확인해 탈락에서 뺀 항목(이유 포함).
  void add(String kind, String id, List<String> issues, [List<String> waived = const []]) =>
      _rows.add((kind, id, issues, waived));

  String summary() {
    final buf = StringBuffer('아바타 에셋 검사\n');
    for (final kind in {for (final r in _rows) r.$1}) {
      final rows = _rows.where((r) => r.$1 == kind);
      final pass = rows.where((r) => r.$3.isEmpty).length;
      buf.writeln('$kind: 합격 $pass / ${rows.length}');
    }
    return buf.toString();
  }

  String markdown() {
    final buf = StringBuffer()
      ..writeln('# 아바타 에셋 검사 결과')
      ..writeln()
      ..writeln(
        '기준은 `test/avatar_check/avatar_checks.dart`의 `AvatarCheckLimits`. 문제 위치 그림은 `overlays/`.',
      )
      ..writeln()
      ..writeln('| 구분 | 합격 | 전체 |')
      ..writeln('| --- | --- | --- |');
    final kinds = {for (final r in _rows) r.$1};
    for (final kind in kinds) {
      final rows = _rows.where((r) => r.$1 == kind);
      buf.writeln('| $kind | ${rows.where((r) => r.$3.isEmpty).length} | ${rows.length} |');
    }
    // 문제 종류별 건수
    final counts = <String, int>{};
    for (final r in _rows) {
      for (final i in r.$3) {
        final key = i
            .replaceAll(RegExp(r'(asian|western|black)'), '')
            .replaceAll(RegExp(r'[\d.,%]+(px)?'), '')
            .replaceAll(RegExp(r'\(.*?\)'), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        counts[key] = (counts[key] ?? 0) + 1;
      }
    }
    buf
      ..writeln()
      ..writeln('## 문제 종류별 건수')
      ..writeln()
      ..writeln('| 문제 | 건수 |')
      ..writeln('| --- | --- |');
    for (final e in counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) {
      buf.writeln('| ${e.key} | ${e.value} |');
    }
    for (final kind in kinds) {
      buf
        ..writeln()
        ..writeln('## $kind')
        ..writeln()
        ..writeln('| 대상 | 결과 | 문제 |')
        ..writeln('| --- | --- | --- |');
      for (final r in _rows.where((r) => r.$1 == kind)) {
        final result = r.$3.isNotEmpty ? '**탈락**' : (r.$4.isEmpty ? '합격' : '합격(디자인 확인)');
        final notes = [...r.$3, for (final w in r.$4) '디자인: $w'];
        buf.writeln('| ${r.$2} | $result | ${notes.join(' · ')} |');
      }
    }
    return buf.toString();
  }
}
