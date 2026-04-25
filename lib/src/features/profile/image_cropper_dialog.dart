import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';

import 'package:barber_shop_booking_mvp/src/core/app_theme.dart';

Future<Uint8List?> showImageCropperDialog(
  BuildContext context, {
  required Uint8List image,
}) {
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ImageCropperDialog(image: image),
  );
}

class _ImageCropperDialog extends StatefulWidget {
  const _ImageCropperDialog({required this.image});

  final Uint8List image;

  @override
  State<_ImageCropperDialog> createState() => _ImageCropperDialogState();
}

class _ImageCropperDialogState extends State<_ImageCropperDialog> {
  final CropController _controller = CropController();
  bool _cropping = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.card,
      title: const Text('Crop Image'),
      content: SizedBox(
        width: 420,
        height: 420,
        child: Crop(
          image: widget.image,
          controller: _controller,
          aspectRatio: 1,
          withCircleUi: true,
          interactive: true,
          fixCropRect: true,
          baseColor: AppTheme.background,
          maskColor: Colors.black.withValues(alpha: 0.55),
          cornerDotBuilder: (_, __) => const SizedBox.shrink(),
          onCropped: (result) {
            switch (result) {
              case CropSuccess(:final croppedImage):
                Navigator.of(context).pop(croppedImage);
              case CropFailure():
                setState(() => _cropping = false);
            }
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _cropping ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _cropping
              ? null
              : () {
                  setState(() => _cropping = true);
                  _controller.cropCircle();
                },
          child: _cropping
              ? const CircularProgressIndicator(color: Colors.black)
              : const Text('Use Image'),
        ),
      ],
    );
  }
}
