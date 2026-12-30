import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// QR code that opens a page in the phone.
class QrCodeImage extends StatelessWidget {
  /// Creates the image of [data].
  const new({required this.data, super.key});

  /// Address of the page.
  final String data;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Código QR para abrir la página en el móvil',
    child: CustomPaint(size: const Size.square(260), painter: _QrPainter(data)),
  );
}

/// Black on white with the margin readers need, whatever the theme.
class _QrPainter extends CustomPainter {
  new(this.data)
    : _image = QrImage(QrCode(payload: QrPayload.fromString(data)));

  final String data;
  final QrImage _image;

  @override
  void paint(Canvas canvas, Size size) {
    const margin = 4;
    final module = size.width / (_image.moduleCount + margin * 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      Paint()..color = Colors.white,
    );
    final dark = Path();
    for (var row = 0; row < _image.moduleCount; row++) {
      for (var column = 0; column < _image.moduleCount; column++) {
        if (!_image.isDark(row, column)) continue;
        dark.addRect(
          Rect.fromLTWH(
            (column + margin) * module,
            (row + margin) * module,
            module,
            module,
          ),
        );
      }
    }
    canvas.drawPath(
      dark,
      Paint()
        ..color = Colors.black
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => oldDelegate.data != data;
}
