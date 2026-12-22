import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/photo_picker.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:image_picker/image_picker.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart'
    show ImagePickerOptions, ImagePickerPlatform, XFile;

import 'support/png.dart';

void main() {
  test('투명 PNG가 1MB 이하로 줄고 화면 크기보다 커지지 않는다', () async {
    final original = encodeRandomTransparentPng(900, 900);
    expect(original.length, greaterThan(SprayLog.maxPhotoBytes));

    final result = await processPickedPhotoBytes(original);

    expect(result.status, PhotoPickStatus.attached);
    final bytes = base64Decode(result.base64!);
    expect(bytes.length, lessThanOrEqualTo(SprayLog.maxPhotoBytes));
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    expect(image.width, lessThanOrEqualTo(640));
    expect(image.height, lessThanOrEqualTo(640));
    final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(rgba, isNotNull);
    var retainsTransparency = false;
    for (var offset = 3; offset < rgba!.lengthInBytes; offset += 4) {
      if (rgba.getUint8(offset) < 255) {
        retainsTransparency = true;
        break;
      }
    }
    expect(retainsTransparency, isTrue);
    image.dispose();
    codec.dispose();
  });

  test('한도 이내 JPEG 바이트는 다시 인코딩하지 않는다', () async {
    final original = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0x01, 0x02]);
    final result = await processPickedPhotoBytes(original);

    expect(result.status, PhotoPickStatus.attached);
    expect(base64Decode(result.base64!), original);
  });

  test('기록·병 사진에서 공용 사진 선택기가 이미지 크기와 품질 옵션을 전달한다', () async {
    final previousPlatform = ImagePickerPlatform.instance;
    final platform = _RecordingImagePickerPlatform();
    ImagePickerPlatform.instance = platform;
    addTearDown(() => ImagePickerPlatform.instance = previousPlatform);

    final result = await pickSprayPhotoBase64(ImageSource.gallery);

    expect(result.status, PhotoPickStatus.cancelled);
    expect(platform.options?.maxWidth, 900);
    expect(platform.options?.maxHeight, 900);
    expect(platform.options?.imageQuality, 72);
  });
  test('사진 선택 취소와 1MB 초과 사진 거부를 구분한다', () async {
    final cancelled = await processPickedPhotoBytes(null);
    final oversizedJpeg = Uint8List(SprayLog.maxPhotoBytes + 1)
      ..[0] = 0xFF
      ..[1] = 0xD8
      ..[2] = 0xFF;
    final rejected = await processPickedPhotoBytes(oversizedJpeg);

    expect(cancelled.status, PhotoPickStatus.cancelled);
    expect(rejected.status, PhotoPickStatus.rejected);
  });

  group('카메라 권한', () {
    Future<PhotoPickStatus> pickWith(Object error) async {
      final previous = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = _FailingPicker(error);
      addTearDown(() => ImagePickerPlatform.instance = previous);
      return (await pickSprayPhotoBase64(ImageSource.camera)).status;
    }

    test('꺼져 있으면 "사진을 읽지 못했어요"가 아니라 카메라가 꺼졌다고 알린다', () async {
      expect(
        await pickWith(PlatformException(code: 'camera_access_denied')),
        PhotoPickStatus.cameraDenied,
      );
      expect(
        await pickWith(PlatformException(code: 'camera_access_restricted')),
        PhotoPickStatus.cameraDenied,
      );
      expect(await pickWith(PlatformException(code: 'invalid_image')), PhotoPickStatus.failed);
      expect(await pickWith(StateError('x')), PhotoPickStatus.failed);
    });

    test('까닭마다 다른 문장이 세 언어로 있고, 붙였거나 취소했으면 알리지 않는다', () {
      addTearDown(() => L.current = AppLang.ko);
      for (final lang in AppLang.values) {
        L.current = lang;
        expect(photoPickProblem(PhotoPickStatus.attached), isNull);
        expect(photoPickProblem(PhotoPickStatus.cancelled), isNull);
        final said = {
          for (final s in [
            PhotoPickStatus.rejected,
            PhotoPickStatus.cameraDenied,
            PhotoPickStatus.failed,
          ])
            photoPickProblem(s),
        };
        expect(said, hasLength(3), reason: '$lang');
        expect(photoPickProblem(PhotoPickStatus.cameraDenied), contains('Aromemo'));
      }
    });
  });
}

class _RecordingImagePickerPlatform extends ImagePickerPlatform {
  ImagePickerOptions? options;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    this.options = options;
    return null;
  }
}

class _FailingPicker extends ImagePickerPlatform {
  _FailingPicker(this.error);

  final Object error;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => throw error;
}
