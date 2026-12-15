import 'package:flutter/widgets.dart';

/// The social networks' own logos, the same drawings as the website's
/// (src/shared/components/OrganizationSocialLinks.vue, 24x24), as Flutter paths: no icon font in
/// the app has brand logos, and this needs no extra package.
enum SocialNetwork { facebook, instagram, linkedin, x, youtube }

extension SocialNetworkLabel on SocialNetwork {
  String get label => switch (this) {
        SocialNetwork.facebook => 'Facebook',
        SocialNetwork.instagram => 'Instagram',
        SocialNetwork.linkedin => 'LinkedIn',
        SocialNetwork.x => 'X',
        SocialNetwork.youtube => 'YouTube',
      };
}

class SocialIcon extends StatelessWidget {
  final SocialNetwork network;
  final double size;
  final Color color;

  const SocialIcon(this.network, {super.key, this.size = 20, required this.color});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _SocialPainter(network, color));
}

class _SocialPainter extends CustomPainter {
  final SocialNetwork network;
  final Color color;

  _SocialPainter(this.network, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = switch (network) {
      SocialNetwork.facebook => _SocialPaths.facebook(),
      SocialNetwork.instagram => _SocialPaths.instagram(),
      SocialNetwork.linkedin => _SocialPaths.linkedin(),
      SocialNetwork.x => _SocialPaths.x(),
      SocialNetwork.youtube => _SocialPaths.youtube(),
    };
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(path, Paint()..color = color..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(_SocialPainter old) => old.network != network || old.color != color;
}

class _SocialPaths {
  static Path facebook() {
    final p = Path()..fillType = PathFillType.evenOdd;
    p.moveTo(24, 12.073);
    p.cubicTo(24, 5.446, 18.627, 0.073, 12, 0.073);
    p.cubicTo(5.373, 0.073, 0, 5.446, 0, 12.073);
    p.cubicTo(0, 18.063, 4.388, 23.027, 10.125, 23.927);
    p.lineTo(10.125, 15.542);
    p.lineTo(7.078, 15.542);
    p.lineTo(7.078, 12.072);
    p.lineTo(10.125, 12.072);
    p.lineTo(10.125, 9.43);
    p.cubicTo(10.125, 6.423, 11.917, 4.761, 14.658, 4.761);
    p.cubicTo(15.97, 4.761, 17.344, 4.996, 17.344, 4.996);
    p.lineTo(17.344, 7.949);
    p.lineTo(15.83, 7.949);
    p.cubicTo(14.339, 7.949, 13.874, 8.874, 13.874, 9.823);
    p.lineTo(13.874, 12.073);
    p.lineTo(17.202, 12.073);
    p.lineTo(16.67, 15.543);
    p.lineTo(13.874, 15.543);
    p.lineTo(13.874, 23.928);
    p.cubicTo(19.612, 23.027, 24, 18.062, 24, 12.073);
    p.close();
    return p;
  }

  static Path instagram() {
    final p = Path()..fillType = PathFillType.evenOdd;
    p.moveTo(12, 2.163);
    p.cubicTo(15.204, 2.163, 15.584, 2.175, 16.85, 2.233);
    p.cubicTo(20.102, 2.381, 21.621, 3.924, 21.769, 7.152);
    p.cubicTo(21.827, 8.417, 21.838, 8.797, 21.838, 12.001);
    p.cubicTo(21.838, 15.206, 21.826, 15.585, 21.769, 16.85);
    p.cubicTo(21.62, 20.075, 20.105, 21.621, 16.85, 21.769);
    p.cubicTo(15.584, 21.827, 15.206, 21.839, 12, 21.839);
    p.cubicTo(8.796, 21.839, 8.416, 21.827, 7.151, 21.769);
    p.cubicTo(3.891, 21.62, 2.38, 20.07, 2.232, 16.849);
    p.cubicTo(2.174, 15.584, 2.162, 15.205, 2.162, 12);
    p.cubicTo(2.162, 8.796, 2.175, 8.417, 2.232, 7.151);
    p.cubicTo(2.381, 3.924, 3.896, 2.38, 7.151, 2.232);
    p.cubicTo(8.417, 2.175, 8.796, 2.163, 12, 2.163);
    p.lineTo(12, 2.163);
    p.close();
    p.moveTo(12, 0);
    p.cubicTo(8.741, 0, 8.333, 0.014, 7.053, 0.072);
    p.cubicTo(2.695, 0.272, 0.273, 2.69, 0.073, 7.052);
    p.cubicTo(0.014, 8.333, -0, 8.741, -0, 12);
    p.cubicTo(-0, 15.259, 0.014, 15.668, 0.072, 16.948);
    p.cubicTo(0.272, 21.306, 2.69, 23.728, 7.052, 23.928);
    p.cubicTo(8.333, 23.986, 8.741, 24, 12, 24);
    p.cubicTo(15.259, 24, 15.668, 23.986, 16.948, 23.928);
    p.cubicTo(21.302, 23.728, 23.73, 21.31, 23.927, 16.948);
    p.cubicTo(23.986, 15.668, 24, 15.259, 24, 12);
    p.cubicTo(24, 8.741, 23.986, 8.333, 23.928, 7.053);
    p.cubicTo(23.732, 2.699, 21.311, 0.273, 16.949, 0.073);
    p.cubicTo(15.668, 0.014, 15.259, -0, 12, -0);
    p.lineTo(12, 0);
    p.close();
    p.moveTo(12, 5.838);
    p.cubicTo(8.597, 5.838, 5.838, 8.597, 5.838, 12);
    p.cubicTo(5.838, 15.403, 8.597, 18.163, 12, 18.163);
    p.cubicTo(15.403, 18.163, 18.162, 15.404, 18.162, 12);
    p.cubicTo(18.162, 8.597, 15.403, 5.838, 12, 5.838);
    p.close();
    p.moveTo(12, 16);
    p.cubicTo(9.791, 16, 8, 14.21, 8, 12);
    p.cubicTo(8, 9.791, 9.791, 8, 12, 8);
    p.cubicTo(14.209, 8, 16, 9.791, 16, 12);
    p.cubicTo(16, 14.21, 14.209, 16, 12, 16);
    p.close();
    p.moveTo(18.406, 4.155);
    p.cubicTo(17.61, 4.155, 16.965, 4.8, 16.965, 5.595);
    p.cubicTo(16.965, 6.39, 17.61, 7.035, 18.406, 7.035);
    p.cubicTo(19.201, 7.035, 19.845, 6.39, 19.845, 5.595);
    p.cubicTo(19.845, 4.8, 19.201, 4.155, 18.406, 4.155);
    p.close();
    return p;
  }

  static Path linkedin() {
    final p = Path()..fillType = PathFillType.evenOdd;
    p.moveTo(20.447, 20.452);
    p.lineTo(16.893, 20.452);
    p.lineTo(16.893, 14.883);
    p.cubicTo(16.893, 13.555, 16.866, 11.846, 15.041, 11.846);
    p.cubicTo(13.188, 11.846, 12.905, 13.291, 12.905, 14.785);
    p.lineTo(12.905, 20.452);
    p.lineTo(9.351, 20.452);
    p.lineTo(9.351, 9);
    p.lineTo(12.765, 9);
    p.lineTo(12.765, 10.561);
    p.lineTo(12.811, 10.561);
    p.cubicTo(13.288, 9.661, 14.448, 8.711, 16.181, 8.711);
    p.cubicTo(19.782, 8.711, 20.448, 11.081, 20.448, 14.166);
    p.lineTo(20.448, 20.452);
    p.lineTo(20.447, 20.452);
    p.close();
    p.moveTo(5.337, 7.433);
    p.cubicTo(4.193, 7.433, 3.274, 6.507, 3.274, 5.368);
    p.cubicTo(3.274, 4.23, 4.194, 3.305, 5.337, 3.305);
    p.cubicTo(6.477, 3.305, 7.401, 4.23, 7.401, 5.368);
    p.cubicTo(7.401, 6.507, 6.476, 7.433, 5.337, 7.433);
    p.close();
    p.moveTo(7.119, 20.452);
    p.lineTo(3.555, 20.452);
    p.lineTo(3.555, 9);
    p.lineTo(7.119, 9);
    p.lineTo(7.119, 20.452);
    p.close();
    p.moveTo(22.225, 0);
    p.lineTo(1.771, 0);
    p.cubicTo(0.792, 0, 0, 0.774, 0, 1.729);
    p.lineTo(0, 22.271);
    p.cubicTo(0, 23.227, 0.792, 24, 1.771, 24);
    p.lineTo(22.222, 24);
    p.cubicTo(23.2, 24, 24, 23.227, 24, 22.271);
    p.lineTo(24, 1.729);
    p.cubicTo(24, 0.774, 23.2, 0, 22.222, 0);
    p.lineTo(22.225, 0);
    p.close();
    return p;
  }

  static Path x() {
    final p = Path()..fillType = PathFillType.evenOdd;
    p.moveTo(18.244, 2.25);
    p.lineTo(21.552, 2.25);
    p.lineTo(14.325, 10.51);
    p.lineTo(22.827, 21.75);
    p.lineTo(16.17, 21.75);
    p.lineTo(10.956, 14.933);
    p.lineTo(4.99, 21.75);
    p.lineTo(1.68, 21.75);
    p.lineTo(9.41, 12.915);
    p.lineTo(1.254, 2.25);
    p.lineTo(8.08, 2.25);
    p.lineTo(12.793, 8.481);
    p.lineTo(18.244, 2.25);
    p.close();
    p.moveTo(17.083, 19.77);
    p.lineTo(18.916, 19.77);
    p.lineTo(7.084, 4.126);
    p.lineTo(5.117, 4.126);
    p.lineTo(17.083, 19.77);
    p.close();
    return p;
  }

  static Path youtube() {
    final p = Path()..fillType = PathFillType.evenOdd;
    p.moveTo(23.498, 6.186);
    p.cubicTo(23.431, 5.932, 23.33, 5.687, 23.199, 5.459);
    p.cubicTo(23.068, 5.231, 22.908, 5.021, 22.723, 4.834);
    p.cubicTo(22.537, 4.648, 22.328, 4.486, 22.101, 4.354);
    p.cubicTo(21.874, 4.221, 21.629, 4.119, 21.376, 4.05);
    p.cubicTo(19.505, 3.545, 12, 3.545, 12, 3.545);
    p.cubicTo(12, 3.545, 4.495, 3.545, 2.623, 4.05);
    p.cubicTo(2.37, 4.119, 2.125, 4.222, 1.899, 4.354);
    p.cubicTo(1.672, 4.486, 1.462, 4.648, 1.277, 4.835);
    p.cubicTo(1.092, 5.021, 0.931, 5.232, 0.801, 5.459);
    p.cubicTo(0.67, 5.687, 0.569, 5.932, 0.502, 6.186);
    p.cubicTo(0, 8.07, 0, 12, 0, 12);
    p.cubicTo(0, 12, 0, 15.93, 0.502, 17.814);
    p.cubicTo(0.569, 18.068, 0.67, 18.313, 0.801, 18.541);
    p.cubicTo(0.932, 18.769, 1.092, 18.979, 1.277, 19.166);
    p.cubicTo(1.463, 19.352, 1.672, 19.514, 1.899, 19.646);
    p.cubicTo(2.126, 19.779, 2.371, 19.881, 2.624, 19.95);
    p.cubicTo(4.495, 20.455, 12, 20.455, 12, 20.455);
    p.cubicTo(12, 20.455, 19.505, 20.455, 21.377, 19.95);
    p.cubicTo(21.63, 19.881, 21.875, 19.779, 22.102, 19.646);
    p.cubicTo(22.329, 19.514, 22.539, 19.352, 22.724, 19.166);
    p.cubicTo(22.909, 18.979, 23.07, 18.769, 23.2, 18.541);
    p.cubicTo(23.331, 18.313, 23.432, 18.068, 23.499, 17.814);
    p.cubicTo(24, 15.93, 24, 12, 24, 12);
    p.cubicTo(24, 12, 24, 8.07, 23.498, 6.186);
    p.close();
    p.moveTo(9.545, 15.568);
    p.lineTo(9.545, 8.432);
    p.lineTo(15.818, 12);
    p.lineTo(9.545, 15.568);
    p.close();
    return p;
  }
}
